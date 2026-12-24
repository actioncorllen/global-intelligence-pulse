-- mig_569 — LEAN.08 provider cost governance: close the Kalodata op-path max_calls gap (BE674 §19)
-- Gap (confirmed): fn_kalodata_op_reserve (PRODUCT_DETAIL / PRODUCT_IMAGES / VIDEO_DETAIL / VIDEO_RANK) only
--   READS consumed_calls < max_calls in fn_discovery_refresh_quote but never increments it, so max_calls was
--   unenforced for the op path. The AWD discovery path (fn_kalodata_run_discovery) already enforces via
--   fn_provider_budget_try_consume, so this is isolated to op_reserve.
-- Smallest safe correction: route op_reserve through the EXISTING atomic primitive
--   fn_provider_budget_try_consume('KALODATA', uid, market) after the quote passes and before creating the
--   request + credit reservation. No duplicate infrastructure; no double-count (op path never called
--   try_consume; discovery path never calls op_reserve). The quote already requires a KALODATA budget to exist,
--   so this only ENFORCES the cap on that budget — it blocks nothing the quote previously admitted.
-- $0, no live calls. Rollback: restore the prior fn_kalodata_op_reserve (without the try_consume gate).

create or replace function public.fn_kalodata_op_reserve(p_operation text, p_market text, p_idempotency_key text, p_page_number integer DEFAULT 1)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_op  text := upper(btrim(coalesce(p_operation,'')));
  v_mkt text := nullif(upper(btrim(coalesce(p_market,''))),'');
  v_idem text := nullif(btrim(coalesce(p_idempotency_key,'')),'');
  v_q jsonb; v_price int; v_req public.discovery_refresh_request; v_page int := greatest(0, coalesce(p_page_number,1));
  v_consume jsonb;
BEGIN
  IF v_uid IS NULL OR v_mkt IS NULL OR v_idem IS NULL
     OR v_op NOT IN ('PRODUCT_DETAIL','VIDEO_RANK','VIDEO_DETAIL','PRODUCT_IMAGES') THEN
    RETURN jsonb_build_object('status','error','reason','UNAUTHENTICATED_OR_BAD_ARGS','contract','pulse_kalodata_op_reserve_v1');
  END IF;
  SELECT * INTO v_req FROM public.discovery_refresh_request WHERE tenant_id=v_uid AND idempotency_key=v_idem;
  IF FOUND THEN
    RETURN jsonb_build_object('status','ok','idempotent_replay',true,'request_id',v_req.id,'state',v_req.status,
      'operation',v_req.operation,'credits_cost',v_req.credits_cost,'market',v_req.market,'contract','pulse_kalodata_op_reserve_v1');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.discovery_provider_market_config
                 WHERE provider='KALODATA' AND market=v_mkt AND supported AND enabled) THEN
    RETURN jsonb_build_object('status','denied','reason','UNSUPPORTED_MARKET','market',v_mkt,'contract','pulse_kalodata_op_reserve_v1');
  END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_uid::text,42));
  v_q := public.fn_discovery_refresh_quote(v_mkt);
  IF (v_q->>'can_refresh') <> 'true' THEN
    RETURN jsonb_build_object('status','denied','reason',v_q->>'reason','quote',v_q,'contract','pulse_kalodata_op_reserve_v1');
  END IF;
  -- LEAN.08: atomically consume one authorized call against the per-market KALODATA budget (enforces
  -- max_calls / expiry / market / active via the shared primitive). Was missing for the op path.
  v_consume := public.fn_provider_budget_try_consume('KALODATA', v_uid, v_mkt);
  IF (v_consume->>'allowed') <> 'true' THEN
    RETURN jsonb_build_object('status','denied','reason','BUDGET_CALL_LIMIT','budget',v_consume,'contract','pulse_kalodata_op_reserve_v1');
  END IF;
  v_price := (v_q->>'required_credits')::int;
  INSERT INTO public.discovery_refresh_request(tenant_id,market,idempotency_key,status,provider,credits_cost,page_number,operation)
    VALUES (v_uid,v_mkt,v_idem,'RESERVED','KALODATA',v_price,v_page,v_op)
  RETURNING * INTO v_req;
  INSERT INTO public.discovery_credit_ledger(tenant_id,entry_type,credits,refresh_request_id,idempotency_key,reason)
    VALUES (v_uid,'RESERVE',-v_price,v_req.id,v_idem,lower(v_op)||' '||v_mkt);
  RETURN jsonb_build_object('status','ok','reserved',true,'request_id',v_req.id,'operation',v_op,'credits_cost',v_price,
    'balance_after',public.fn_discovery_credit_balance(),'budget_remaining',(v_consume->>'remaining'),'market',v_mkt,
    'contract','pulse_kalodata_op_reserve_v1');
END; $function$;

-- LEAN.08 selftest: provider cost governance / execution controls (isolated fixtures; rolled back; $0).
create or replace function public.fn_lean08_provider_cost_governance_selftest()
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare
  v jsonb := '[]'::jsonb;
  u uuid := 'dddddddd-dddd-dddd-dddd-dddddddddddd';   -- fixture tenant A
  u2 uuid := 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee';  -- fixture tenant B
  r jsonb;
begin
  begin
    -- fixture budgets (provider_call_budget has no FK on user_id); all rolled back
    insert into public.provider_call_budget(id,provider,user_id,market,approval_key,max_calls,consumed_calls,active,note,created_at,expires_at)
      values (gen_random_uuid(),'KALODATA',u,'GB',md5(gen_random_uuid()::text),2,0,true,'lean08-fx-gb',now(),now()+interval '1 hour');
    insert into public.provider_call_budget(id,provider,user_id,market,approval_key,max_calls,consumed_calls,active,note,created_at,expires_at)
      values (gen_random_uuid(),'KALODATA',u,'DE',md5(gen_random_uuid()::text),5,0,true,'lean08-fx-de-expired',now(),now()-interval '5 minutes');
    insert into public.provider_call_budget(id,provider,user_id,market,approval_key,max_calls,consumed_calls,active,note,created_at,expires_at)
      values (gen_random_uuid(),'KALODATA',u,'SG',md5(gen_random_uuid()::text),3,0,false,'lean08-fx-sg-estopped',now(),now()+interval '1 hour');

    -- (item 3) max_calls enforced; (item 4) atomic refuse so approved N never becomes N+1
    r := public.fn_provider_budget_try_consume('KALODATA', u, 'GB');
    v := v || jsonb_build_object('case','consume_1_allowed','pass',(r->>'allowed')='true' and (r->>'remaining')='1');
    r := public.fn_provider_budget_try_consume('KALODATA', u, 'GB');
    v := v || jsonb_build_object('case','consume_2_allowed_last','pass',(r->>'allowed')='true' and (r->>'remaining')='0');
    r := public.fn_provider_budget_try_consume('KALODATA', u, 'GB');
    v := v || jsonb_build_object('case','consume_3_denied_max_calls','pass',(r->>'allowed')='false' and r->>'reason'='budget_exceeded');

    -- (item 7) country isolation: budget is GB, request US
    r := public.fn_provider_budget_try_consume('KALODATA', u, 'US');
    v := v || jsonb_build_object('case','country_isolation_wrong_market','pass',(r->>'allowed')='false' and r->>'reason'='wrong_market_no_budget');
    -- (item 7) tenant isolation: no budget for tenant B
    r := public.fn_provider_budget_try_consume('KALODATA', u2, 'GB');
    v := v || jsonb_build_object('case','tenant_isolation_fail_closed','pass',(r->>'allowed')='false' and r->>'reason'='no_budget_fail_closed');
    -- (item 6) expired budget cannot authorize
    r := public.fn_provider_budget_try_consume('KALODATA', u, 'DE');
    v := v || jsonb_build_object('case','expired_budget_denied','pass',(r->>'allowed')='false');
    -- (item 7) emergency stop: inactive budget cannot authorize
    r := public.fn_provider_budget_try_consume('KALODATA', u, 'SG');
    v := v || jsonb_build_object('case','emergency_stop_inactive_denied','pass',(r->>'allowed')='false');

    -- (item 5) consistency without double-count: GB consumed_calls = max (2); exactly one ledger consume per success
    v := v || jsonb_build_object('case','budget_consumed_equals_max','pass',
      (select consumed_calls from public.provider_call_budget where provider='KALODATA' and user_id=u and market='GB')=2);
    v := v || jsonb_build_object('case','one_ledger_entry_per_consume_no_double','pass',
      (select count(*) from public.provider_call_ledger where provider='KALODATA' and user_id=u and market='GB' and detail->>'origin'='budget_consume')=2);

    -- (item 2/3) op path now enforces the cap via the shared primitive
    v := v || jsonb_build_object('case','op_reserve_routes_through_try_consume','pass',
      (select pg_get_functiondef(oid) from pg_proc where proname='fn_kalodata_op_reserve') ~* 'fn_provider_budget_try_consume');

    raise exception 'LEAN08_SELFTEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'LEAN08_SELFTEST_ROLLBACK' then v := v || jsonb_build_object('case','UNEXPECTED_ERROR','pass',false,'err',sqlerrm); end if;
  end;
  return jsonb_build_object('suite','lean08_provider_cost_governance','total',jsonb_array_length(v),
    'passed',(select count(*) from jsonb_array_elements(v) x where (x->>'pass')::boolean),
    'failed',(select count(*) from jsonb_array_elements(v) x where not (x->>'pass')::boolean),
    'all_pass', not exists (select 1 from jsonb_array_elements(v) x where not (x->>'pass')::boolean),'results',v);
end; $function$;

grant execute on function public.fn_lean08_provider_cost_governance_selftest() to authenticated, service_role;
