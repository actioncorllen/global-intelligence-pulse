-- mig_548 — H.03 closeout §1: atomic single-flight reservation (concurrent duplicate-charge race fix).
--
-- H.03D documented that two SIMULTANEOUS identical billable PricesAPI requests BOTH charged: the durable
-- response cache (mig_546) dedups SEQUENTIAL retries (cache hit, cost 0) but NOT concurrent in-flight
-- duplicates, because both miss the cache before either writes it. This adds request-coalescing single-flight:
-- the first concurrent request atomically claims the request fingerprint (becomes 'leader') and makes the one
-- charged provider call; any concurrent identical request ('follower') waits for and returns the leader's
-- result at cost 0. Atomicity is a single INSERT ... ON CONFLICT DO UPDATE with a guarded WHERE — only ONE
-- caller can hold a given fingerprint at a time. A crashed/hung leader's claim becomes stealable after its TTL
-- so the path never deadlocks. Defence-in-depth: the production monitoring + dispatch paths are sequential.
--
-- LIVE PROOF (2026-12-21): two concurrent identical requests (no_cache=true) produced exactly ONE provider
-- call (one reconcile ledger row, http 200) and ONE 'coalesced_single_flight' ledger row (cost 0, no call,
-- no reserve). Before this change the same burst produced two calls / two charges.
--
-- Applied via MCP execute_sql on prod (nxaunmyihhjixxxljcqt); reconciled into schema_migrations.

CREATE TABLE IF NOT EXISTS public.pricesapi_request_reservation (
  cache_key    text PRIMARY KEY,
  status       text NOT NULL DEFAULT 'in_flight' CHECK (status IN ('in_flight','done','failed')),
  leader_token text NOT NULL,
  reserved_at  timestamptz NOT NULL DEFAULT now(),
  expires_at   timestamptz NOT NULL,
  result       jsonb,
  credits_used numeric,
  http_status  int,
  completed_at timestamptz
);
COMMENT ON TABLE public.pricesapi_request_reservation IS
  'H.03 closeout: single-flight coalescing of concurrent identical PricesAPI billable requests. Ephemeral; provider public data only (no tenant identifiers).';
REVOKE ALL ON public.pricesapi_request_reservation FROM anon, authenticated, public;

-- Atomically claim a request fingerprint. Returns {role:'leader',leader_token,...} to the first caller;
-- {role:'follower',status,result,...} to a concurrent caller; {role:'retry'} on a rare lost-row race.
CREATE OR REPLACE FUNCTION public.fn_pricesapi_request_claim(p_cache_key text, p_ttl_seconds int DEFAULT 90)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $fn$
DECLARE
  v_token   text := gen_random_uuid()::text;
  v_now     timestamptz := now();
  v_exp     timestamptz := now() + make_interval(secs => greatest(10, least(coalesce(p_ttl_seconds,90), 300)));
  v_claimed boolean;
  v_row     public.pricesapi_request_reservation%ROWTYPE;
BEGIN
  -- opportunistic bounded cleanup of finished / long-expired rows
  DELETE FROM public.pricesapi_request_reservation
   WHERE (status IN ('done','failed') AND completed_at IS NOT NULL AND completed_at < v_now - interval '5 minutes')
      OR (status = 'in_flight' AND expires_at < v_now - interval '10 minutes');

  INSERT INTO public.pricesapi_request_reservation(cache_key,status,leader_token,reserved_at,expires_at)
  VALUES (p_cache_key,'in_flight',v_token,v_now,v_exp)
  ON CONFLICT (cache_key) DO UPDATE
     SET status='in_flight', leader_token=v_token, reserved_at=v_now, expires_at=v_exp,
         result=NULL, credits_used=NULL, http_status=NULL, completed_at=NULL
   WHERE public.pricesapi_request_reservation.status='failed'
      OR public.pricesapi_request_reservation.expires_at < v_now
  RETURNING (leader_token = v_token) INTO v_claimed;

  IF v_claimed IS TRUE THEN
    RETURN jsonb_build_object('role','leader','leader_token',v_token,'expires_at',v_exp);
  END IF;

  SELECT * INTO v_row FROM public.pricesapi_request_reservation WHERE cache_key=p_cache_key;
  IF NOT FOUND THEN RETURN jsonb_build_object('role','retry'); END IF;
  RETURN jsonb_build_object('role','follower','status',v_row.status,'result',v_row.result,
                            'credits_used',v_row.credits_used,'http_status',v_row.http_status);
END $fn$;

-- Follower poll: current status + (when done) the leader's result.
CREATE OR REPLACE FUNCTION public.fn_pricesapi_request_poll(p_cache_key text)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, pg_temp AS $fn$
DECLARE v_row public.pricesapi_request_reservation%ROWTYPE;
BEGIN
  SELECT * INTO v_row FROM public.pricesapi_request_reservation WHERE cache_key=p_cache_key;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','gone'); END IF;
  RETURN jsonb_build_object('status',v_row.status,'result',v_row.result,'credits_used',v_row.credits_used,'http_status',v_row.http_status);
END $fn$;

-- Leader completion: only the current leader_token may write the result (a stale/stolen leader cannot clobber).
CREATE OR REPLACE FUNCTION public.fn_pricesapi_request_complete(
  p_cache_key text, p_leader_token text, p_status text, p_result jsonb, p_credits numeric, p_http int)
RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $fn$
DECLARE v_n int;
BEGIN
  IF p_status NOT IN ('done','failed') THEN RAISE EXCEPTION 'bad status %', p_status; END IF;
  UPDATE public.pricesapi_request_reservation
     SET status=p_status, result=p_result, credits_used=p_credits, http_status=p_http,
         completed_at=now(), expires_at=now() + interval '2 minutes'
   WHERE cache_key=p_cache_key AND leader_token=p_leader_token;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  RETURN v_n > 0;
END $fn$;

REVOKE ALL ON FUNCTION public.fn_pricesapi_request_claim(text,int) FROM public, anon, authenticated;
REVOKE ALL ON FUNCTION public.fn_pricesapi_request_poll(text) FROM public, anon, authenticated;
REVOKE ALL ON FUNCTION public.fn_pricesapi_request_complete(text,text,text,jsonb,numeric,int) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_pricesapi_request_claim(text,int) TO service_role;
GRANT EXECUTE ON FUNCTION public.fn_pricesapi_request_poll(text) TO service_role;
GRANT EXECUTE ON FUNCTION public.fn_pricesapi_request_complete(text,text,text,jsonb,numeric,int) TO service_role;
NOTIFY pgrst, 'reload schema';
