-- mig_464 — PricesAPI targeted single-product research dispatch (Assignment E §4)
--
-- GAP CLOSED: the only orchestrated path to pricesapi-execute was fn_pricesapi_monitor_trial_tick(),
-- which loops over MONITORING assignments (pricesapi_monitor_trial_assignment). There was no way to
-- acquire ONE targeted price observation for a specific research product without enrolling it in
-- monitoring (which the founder prohibits as "unrelated monitoring acquisition").
--
-- SMALLEST SAFE CORRECTION: a thin founder-only RPC that reuses the EXISTING execution architecture —
-- the pricesapi-execute edge (which itself enforces authz, emergency_stop, action allowlist, nonce
-- replay protection, and reserve→reconcile metering against the PRICESAPI AUTOMATION trial budget) and
-- the EXISTING fn_pricesapi_ingest_observations — to perform ONE targeted search + ingest into a
-- research product's evidence. It does NOT create a monitoring assignment and does NOT touch
-- pricesapi_monitor_trial.searches_dispatched. A free, non-paid probe mode validates the full gate
-- chain (action:'limits', 0 credits) before any billable call.
--
-- Preserves: tenant isolation (founder-only research initiator), trial limits + metering (edge
-- reserve/reconcile against the AUTOMATION budget), provider rights (server-held secret, never exposed),
-- emergency stop (edge gate 4 + local pre-check), replay protection (single-use x-pulse-nonce).
-- No duplicate PricesAPI integration; no new provider; no schema for a second monitoring loop.

create or replace function public.fn_pricesapi_targeted_research_dispatch(
  p_tenant       uuid,
  p_product      uuid,
  p_market       text,
  p_query        text,
  p_scope_label  text default 'COMPARABLE',   -- 'EXACT' -> EXACT_PRODUCT_MATCH else COMPARABLE_PRODUCT
  p_limit        int  default 3,
  p_probe        boolean default false         -- true: free action:'limits' authz/gate check, no spend, no ingest
) returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_url text := 'https://nxaunmyihhjixxxljcqt.supabase.co/functions/v1/pricesapi-execute';
  v_anon text := 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im54YXVubXlpaGhqaXh4eGxqY3F0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODI2Nzk1ODcsImV4cCI6MjA5ODI1NTU4N30.K17MFaFZSTrJwzHetNijeA188GaxvEXxwgZWIrSLBoQ';
  v_secret text; v_bud public.provider_call_budget%rowtype; v_market text := lower(btrim(coalesce(p_market,'')));
  v_q text := btrim(coalesce(p_query,'')); v_lim int := greatest(1, least(10, coalesce(p_limit,3)));
  v_nonce text; v_resp extensions.http_response; v_body jsonb; v_result jsonb; v_ing jsonb;
begin
  -- Tenant isolation: targeted RESEARCH acquisition is founder-initiated only (same posture as the
  -- monitoring automation). Subscribers never acquire; they read persisted evidence via the reader RPCs.
  if p_tenant is null or not public.fn_is_founder_uid(p_tenant) then
    raise exception 'pricesapi_targeted_founder_only' using errcode='42501';
  end if;
  if p_product is null then raise exception 'pricesapi_targeted_product_required' using errcode='22023'; end if;
  if v_market !~ '^[a-z]{2}$' then raise exception 'pricesapi_targeted_bad_market' using errcode='22023'; end if;

  -- Emergency stop (edge also enforces; fail fast locally).
  if exists (select 1 from public.discovery_orchestration_control where singleton=true and emergency_stop=true) then
    return jsonb_build_object('ok',false,'reason','emergency_stop');
  end if;

  -- Trial budget must be ACTIVE + not expired (edge meters against it; we gate the attempt).
  select * into v_bud from public.provider_call_budget
    where provider='PRICESAPI' and market='AUTOMATION' and active=true
    order by created_at desc limit 1;
  if not found then return jsonb_build_object('ok',false,'reason','no_active_pricesapi_trial_budget'); end if;
  if v_bud.expires_at is not null and v_bud.expires_at <= now() then
    return jsonb_build_object('ok',false,'reason','trial_budget_expired'); end if;
  if not p_probe and v_bud.consumed_calls >= v_bud.max_calls then
    return jsonb_build_object('ok',false,'reason','trial_budget_exhausted'); end if;

  select decrypted_secret into v_secret from vault.decrypted_secrets where name='pricesapi_automation_secret';
  if v_secret is null then return jsonb_build_object('ok',false,'reason','vault_secret_missing'); end if;

  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT_MS', '25000');

  -- ---- NON-PAID PROBE: free action:'limits' (0 credits, no nonce) validates authz + gate chain ----
  if p_probe then
    select * into v_resp from extensions.http(ROW(
      'POST', v_url,
      ARRAY[ extensions.http_header('Authorization','Bearer '||v_anon),
             extensions.http_header('x-pulse-automation', v_secret) ]::extensions.http_header[],
      'application/json',
      jsonb_build_object('action','limits')::text
    )::extensions.http_request);
    v_body := v_resp.content::jsonb;
    return jsonb_build_object('ok', coalesce((v_body->>'ok')::boolean,false), 'mode','PROBE_NON_PAID',
      'authorized', coalesce((v_body->>'ok')::boolean,false),
      'principal', v_body->>'principal',
      'remaining_free_credits', v_body->'remaining_free_credits',
      'budget', v_body->'budget', 'cost_credits', 0,
      'note','free /account/limits authz+gate validation; no billable call; no ingestion');
  end if;

  -- ---- BILLABLE: ONE targeted search, metered by the edge (reserve->reconcile), then ingest ----
  if v_q = '' then raise exception 'pricesapi_targeted_query_required' using errcode='22023'; end if;
  v_nonce := 'patgt-'||replace(p_product::text,'-','')||'-'||to_char((now() at time zone 'utc'),'YYYYMMDDHH24MISS')||'-'||substr(md5(random()::text),1,8);

  select * into v_resp from extensions.http(ROW(
    'POST', v_url,
    ARRAY[ extensions.http_header('Authorization','Bearer '||v_anon),
           extensions.http_header('x-pulse-automation', v_secret),
           extensions.http_header('x-pulse-nonce', v_nonce) ]::extensions.http_header[],
    'application/json',
    jsonb_build_object('action','search','q',v_q,'market',v_market,'limit',v_lim)::text
  )::extensions.http_request);
  v_body := v_resp.content::jsonb;
  v_result := v_body->'result';

  if coalesce((v_body->>'ok')::boolean,false) and v_result is not null then
    v_ing := public.fn_pricesapi_ingest_observations(
      p_tenant, p_product, v_market, v_result,
      case when upper(coalesce(p_scope_label,''))='EXACT' then 'EXACT_PRODUCT_MATCH' else 'COMPARABLE_PRODUCT' end,
      v_q, now());
    return jsonb_build_object('ok',true,'mode','TARGETED_RESEARCH','product_id',p_product,'market',v_market,
      'query',v_q,'nonce',v_nonce,'metering',v_body->'metering','ingested',v_ing,
      'note','single targeted research observation; edge-metered against AUTOMATION trial budget; ingested via fn_pricesapi_ingest_observations; NOT enrolled in monitoring');
  else
    return jsonb_build_object('ok',false,'mode','TARGETED_RESEARCH','reason',coalesce(v_body->>'reason','search_failed'),
      'http_status',v_body->>'http_status','metering',v_body->'metering','raw_ok',v_body->>'ok');
  end if;
end; $function$;

revoke all on function public.fn_pricesapi_targeted_research_dispatch(uuid,uuid,text,text,text,int,boolean) from public, anon, authenticated;
