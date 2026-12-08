-- mig_415 — BE389: Permanent resolution of the CJ execution blocker (reuse-first).
-- APPLIED to production 2026-12-08 via Supabase apply_migration (name: be389_cj_server_authorized_dispatch).
--
-- Problem: the only sanctioned CJ execution path (the cj-execute edge) identified the caller from a
-- founder USER JWT (auth.getUser) and returned 401 without one. Automation / scheduler / server contexts
-- cannot present a founder JWT, so CJ could not be executed without the founder manually calling the API,
-- and there was no founder-facing CJ action.
--
-- Fix (smallest, reuse-faithful): a server-authorized backend dispatch that mirrors fn_invoke_provider_broker
-- + the kalodata_invoke_nonce pattern. A SECURITY DEFINER dispatch RPC mints a single-use nonce and calls the
-- edge via net.http_post; the edge (v2) accepts that nonce as the authorized-caller signal and runs the SAME
-- fn_cj_execute_gate unchanged (founder-only + master switch + single budget consume + dedup + audit).
-- Budget is consumed ONCE by the edge gate (no new double-consume). Founder-only admin control preserved;
-- bounded to the CJ method allowlist; no general-purpose service-role executor; no frontend. The dispatch is
-- server-authorized (no auth.uid() dependency), so it supports the founder trial now and future automated
-- supplier verification / scheduled AWD.01 discovery / entitled-subscriber research via the same primitive.
--
-- Paired edge change: supabase/functions/cj-execute/index.ts (v2) — additive nonce path; the founder-JWT path
-- and fn_cj_execute_gate are unchanged. CJ credentials remain server-side edge env only; never exposed.

-- (1) Single-use nonce consumer returning the authorized subject (5-min TTL). Reuses kalodata_invoke_nonce.
CREATE OR REPLACE FUNCTION public.fn_cj_consume_invoke_nonce(p_token text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_uid uuid; v_mkt text;
BEGIN
  IF p_token IS NULL OR length(p_token) < 32 THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'bad_token');
  END IF;
  UPDATE public.kalodata_invoke_nonce
     SET used_at = now()
   WHERE token = p_token AND used_at IS NULL AND created_at > now() - interval '5 minutes'
   RETURNING user_id, market INTO v_uid, v_mkt;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'invalid_or_expired');
  END IF;
  RETURN jsonb_build_object('ok', true, 'user_id', v_uid, 'market', v_mkt);
END; $fn$;
REVOKE ALL ON FUNCTION public.fn_cj_consume_invoke_nonce(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_cj_consume_invoke_nonce(text) TO service_role;

-- (2) Server-authorized CJ dispatch. Founder-only subject. No budget consume here (edge gate is the single consumer).
CREATE OR REPLACE FUNCTION public.fn_cj_execute_dispatch(
  p_method text, p_user_id uuid, p_market text,
  p_pid text DEFAULT NULL, p_vid text DEFAULT NULL,
  p_external_url text DEFAULT NULL, p_source_id text DEFAULT NULL,
  p_extra jsonb DEFAULT '{}'::jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE
  v_base text; v_key text; v_token text; v_req bigint; v_payload jsonb;
  v_allowed text[] := ARRAY['setting.get','product.query','stock.query_by_vid','sourcing.create','sourcing.query_list'];
BEGIN
  IF p_user_id IS NULL OR NOT public.fn_is_founder_uid(p_user_id) THEN
    RAISE EXCEPTION 'cj_dispatch_founder_only' USING ERRCODE='22023';
  END IF;
  IF lower(btrim(coalesce(p_method,''))) <> ALL(v_allowed) THEN
    RAISE EXCEPTION 'cj_dispatch_method_not_allowed' USING ERRCODE='22023';
  END IF;
  SELECT url, secret INTO v_base, v_key FROM public.server_integration_config WHERE key='edge_gateway';
  IF coalesce(btrim(v_base),'')='' OR coalesce(btrim(v_key),'')='' THEN
    RAISE EXCEPTION 'edge_gateway_unconfigured' USING ERRCODE='22023';
  END IF;
  v_token := replace(gen_random_uuid()::text,'-','')||replace(gen_random_uuid()::text,'-','');
  INSERT INTO public.kalodata_invoke_nonce(token, user_id, market)
    VALUES (v_token, p_user_id, upper(btrim(coalesce(p_market,''))));
  v_payload := jsonb_strip_nulls(coalesce(p_extra,'{}'::jsonb) || jsonb_build_object(
      'method', lower(btrim(p_method)),
      'market', upper(btrim(coalesce(p_market,''))),
      'pid', p_pid, 'vid', p_vid, 'external_url', p_external_url, 'source_id', p_source_id));
  SELECT net.http_post(
      url := rtrim(v_base,'/')||'/functions/v1/cj-execute',
      body := v_payload,
      headers := jsonb_build_object(
        'Content-Type','application/json','apikey',v_key,
        'Authorization','Bearer '||v_key,'x-pulse-nonce',v_token),
      timeout_milliseconds := 60000
  ) INTO v_req;
  RETURN jsonb_build_object('ok', true, 'net_request_id', v_req,
    'method', lower(btrim(p_method)), 'market', upper(btrim(coalesce(p_market,''))),
    'contract', 'pulse_cj_execute_dispatch_v1');
END; $fn$;
REVOKE ALL ON FUNCTION public.fn_cj_execute_dispatch(text,uuid,text,text,text,text,text,jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_cj_execute_dispatch(text,uuid,text,text,text,text,text,jsonb) TO service_role;
