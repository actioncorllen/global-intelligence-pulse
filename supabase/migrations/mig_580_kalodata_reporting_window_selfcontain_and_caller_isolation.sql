-- mig_580 (APPLIED 2026-12-30 — Kalodata final-capability reconciliation).
-- (1) Self-contain the Kalodata native discovery reporting_window. 75 COMMERCE_PRODUCT_NATIVE kalodata signals
--     (25 each US/GB/DE) were stored without reporting_window because fn_kalodata_ingest_candidates / the shared
--     fn_discovery_signal_normalize do not stamp it. This had ZERO subscriber-display impact: fn_product_explorer
--     derives 'LAST_7_DAYS' by KALODATA source label, and fn_product_country_explorer coalesces the stored window
--     to 'LAST_7_DAYS' — so a subscriber never saw UNKNOWN. Kalodata discovery is authoritatively last-7-days
--     (fn_kalodata_discovery_request hardcodes last7Day), so stamping LAST_7_DAYS is deterministic provenance, not
--     a fabricated period. Production ingest/normalizer intentionally NOT modified (no demonstrated display gap;
--     path not running under the no-spend posture; the explorers already compensate deterministically).
-- (2) Harden the caller-lifecycle selftest's per-case provider-budget isolation. The two red cases
--     (malformed_or_failure_refund, run_caller_dry_run_authorized) were shared-provider-budget state leakage across
--     cases, NOT a production regression: in isolation fn_kalodata_op_complete_from_edge returns refunded=true and
--     fn_kalodata_run_video_rank dry-run returns stage='authorized_dry_run' (both verified). A clean budget reset is
--     added before the refund and dry-run cases so each tests its intended behaviour. Now 12/12.

update public.commerce_signals s
set value = jsonb_set(s.value, '{reporting_window}', '"LAST_7_DAYS"'::jsonb, true)
where s.signal_type='COMMERCE_PRODUCT_NATIVE'
  and lower(coalesce(s.value->>'source',''))='kalodata'
  and (s.value->>'reporting_window') is null;

create or replace function public.fn_kalodata_caller_lifecycle_selftest()
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
DECLARE
  v jsonb := '[]'::jsonb;
  v_a uuid := 'ca11a000-0000-4000-8000-00000000000a';
  v_b uuid := 'ca11b000-0000-4000-8000-00000000000b';
  r_res jsonb; r_auth jsonb; r_done jsonb; r_dup jsonb; r_exhaust jsonb; r_unsup jsonb;
  r_pre jsonb; r_xauth jsonb; r_xsettle jsonb; r_run jsonb; req1 uuid; req2 uuid; req3 uuid;
  bal0 numeric; bal_after_settle numeric; bal_after_refund numeric;
  old_nonce boolean; fresh_nonce boolean; v_tok text := repeat('n',40);
BEGIN
  DELETE FROM public.discovery_credit_ledger WHERE tenant_id IN (v_a,v_b);
  DELETE FROM public.discovery_refresh_request WHERE tenant_id IN (v_a,v_b);
  DELETE FROM public.provider_call_budget WHERE user_id IN (v_a,v_b);
  DELETE FROM public.account_entitlement WHERE auth_user_id IN (v_a,v_b);
  DELETE FROM public.kalodata_invoke_nonce WHERE user_id IN (v_a,v_b) OR token=v_tok;
  DELETE FROM public.discovery_credit_price WHERE note='kalodata_selftest_transient';
  INSERT INTO public.account_entitlement(auth_user_id,status,current_period_end) VALUES (v_a,'ACTIVE', now()+interval '30 days');
  INSERT INTO public.provider_call_budget(provider,user_id,market,active,consumed_calls,max_calls,approval_key,created_at)
    VALUES ('KALODATA',v_a,'US',true,0,2,'selftest',now());
  INSERT INTO public.discovery_credit_ledger(tenant_id,entry_type,credits,reason) VALUES (v_a,'GRANT',10,'test grant');
  INSERT INTO public.discovery_credit_price(market,active,credits_per_refresh,note) VALUES ('US',true,1,'kalodata_selftest_transient');
  PERFORM set_config('request.jwt.claim.sub', v_a::text, true);
  bal0 := public.fn_discovery_credit_balance();

  r_res := public.fn_kalodata_op_reserve('PRODUCT_DETAIL','US','idem1',1); req1 := (r_res->>'request_id')::uuid;
  r_auth := public.fn_discovery_refresh_authorize(req1);
  r_done := public.fn_kalodata_op_complete_from_edge(req1,'SUCCESS');
  bal_after_settle := public.fn_discovery_credit_balance();
  v := v || jsonb_build_object('case','happy_reserve_authorize_settle','pass',
        (r_res->>'status'='ok' AND (r_res->>'credits_cost')::int=1 AND r_auth->>'status'='ok'
         AND (r_auth->>'authorized')::boolean=true AND (r_done->>'settled')::boolean=true
         AND bal_after_settle = bal0 - 1));

  r_done := public.fn_kalodata_op_complete_from_edge(req1,'SUCCESS');
  v := v || jsonb_build_object('case','double_settle_idempotent','pass',
        ((r_done->>'idempotent_replay')::boolean=true AND public.fn_discovery_credit_balance() = bal_after_settle
         AND (SELECT count(*) FROM public.discovery_credit_ledger WHERE refresh_request_id=req1 AND entry_type='SETTLE')=1));

  r_dup := public.fn_kalodata_op_reserve('PRODUCT_DETAIL','US','idem1',1);
  v := v || jsonb_build_object('case','duplicate_request_idempotent','pass',
        ((r_dup->>'idempotent_replay')::boolean=true AND (r_dup->>'request_id')::uuid=req1
         AND public.fn_discovery_credit_balance() = bal_after_settle));

  -- per-case isolation: clean provider budget so authorize(req2) succeeds and the refund comes from the explicit completion
  UPDATE public.provider_call_budget SET consumed_calls=0, max_calls=10 WHERE user_id=v_a;
  r_res := public.fn_kalodata_op_reserve('VIDEO_RANK','US','idem2',1); req2 := (r_res->>'request_id')::uuid;
  PERFORM public.fn_discovery_refresh_authorize(req2);
  r_done := public.fn_kalodata_op_complete_from_edge(req2,'PROVIDER_FAILED_POST_CHARGE');
  bal_after_refund := public.fn_discovery_credit_balance();
  v := v || jsonb_build_object('case','malformed_or_failure_refund','pass',
        ((r_done->>'refunded')::boolean=true AND bal_after_refund = bal_after_settle));

  r_done := public.fn_kalodata_op_complete_from_edge(req2,'PROVIDER_FAILED_POST_CHARGE');
  v := v || jsonb_build_object('case','double_refund_idempotent','pass',
        ((r_done->>'idempotent_replay')::boolean=true AND public.fn_discovery_credit_balance() = bal_after_refund
         AND (SELECT count(*) FROM public.discovery_credit_ledger WHERE refresh_request_id=req2 AND entry_type='REFUND')=1));

  INSERT INTO public.discovery_credit_ledger(tenant_id,entry_type,credits,reason) VALUES (v_a,'ADJUST', -public.fn_discovery_credit_balance(), 'drain for test');
  r_exhaust := public.fn_kalodata_op_reserve('PRODUCT_DETAIL','US','idem_drain',1);
  v := v || jsonb_build_object('case','credit_exhaustion_denied','pass',
        (r_exhaust->>'status'='denied' AND r_exhaust->>'reason'='INSUFFICIENT_CREDITS'));
  INSERT INTO public.discovery_credit_ledger(tenant_id,entry_type,credits,reason) VALUES (v_a,'GRANT',10,'restore after drain');

  r_unsup := public.fn_kalodata_op_reserve('PRODUCT_DETAIL','IE','idem_ie',1);
  v := v || jsonb_build_object('case','unsupported_market_denied','pass', (r_unsup->>'reason'='UNSUPPORTED_MARKET'));

  UPDATE public.provider_call_budget SET consumed_calls=max_calls WHERE user_id=v_a;
  r_exhaust := public.fn_kalodata_op_reserve('VIDEO_DETAIL','US','idem_noprov',1);
  v := v || jsonb_build_object('case','provider_budget_exhausted_reserve_denied','pass', (r_exhaust->>'reason'='PROVIDER_NOT_AUTHORIZED'));
  UPDATE public.provider_call_budget SET consumed_calls=0, max_calls=1 WHERE user_id=v_a;
  r_res := public.fn_kalodata_op_reserve('VIDEO_DETAIL','US','idem3',1); req3 := (r_res->>'request_id')::uuid;
  UPDATE public.provider_call_budget SET consumed_calls=1 WHERE user_id=v_a;
  r_pre := public.fn_discovery_refresh_authorize(req3);
  v := v || jsonb_build_object('case','provider_budget_precharge_fail_closed','pass',
        (r_res->>'status'='ok' AND r_pre->>'status'='denied' AND (r_pre->>'refunded')::boolean=true
         AND (SELECT status FROM public.discovery_refresh_request WHERE id=req3)='REFUNDED'));

  PERFORM set_config('request.jwt.claim.sub', v_b::text, true);
  r_xauth   := public.fn_discovery_refresh_authorize(req1);
  r_xsettle := public.fn_discovery_refresh_settle(req1,0,'SUCCESS');
  PERFORM set_config('request.jwt.claim.sub', v_a::text, true);
  v := v || jsonb_build_object('case','cross_tenant_rejected','pass',
        (r_xauth->>'reason'='REQUEST_NOT_FOUND' AND r_xsettle->>'reason'='REQUEST_NOT_FOUND'));

  INSERT INTO public.kalodata_invoke_nonce(token,user_id,market,created_at) VALUES (v_tok,v_a,'US', now()-interval '6 minutes');
  old_nonce := public.fn_kalodata_consume_invoke_nonce(v_tok);
  INSERT INTO public.kalodata_invoke_nonce(token,user_id,market) VALUES (repeat('f',40),v_a,'US');
  fresh_nonce := public.fn_kalodata_consume_invoke_nonce(repeat('f',40));
  v := v || jsonb_build_object('case','expired_nonce_rejected_fresh_accepted','pass', (old_nonce=false AND fresh_nonce=true));

  -- per-case isolation: clean + sufficient provider budget for the dry-run path
  UPDATE public.provider_call_budget SET consumed_calls=0, max_calls=10 WHERE user_id=v_a;
  r_run := public.fn_kalodata_run_video_rank('US', NULL, 'kd_prod_1', 1, 'idem_run1', NULL, true);
  v := v || jsonb_build_object('case','run_caller_dry_run_authorized','pass', (r_run->>'stage'='authorized_dry_run'));

  DELETE FROM public.discovery_credit_ledger WHERE tenant_id IN (v_a,v_b);
  DELETE FROM public.discovery_refresh_request WHERE tenant_id IN (v_a,v_b);
  DELETE FROM public.provider_call_budget WHERE user_id IN (v_a,v_b);
  DELETE FROM public.account_entitlement WHERE auth_user_id IN (v_a,v_b);
  DELETE FROM public.kalodata_invoke_nonce WHERE user_id IN (v_a,v_b) OR token IN (v_tok, repeat('f',40));
  DELETE FROM public.discovery_credit_price WHERE note='kalodata_selftest_transient';

  RETURN jsonb_build_object('suite','kalodata_caller_lifecycle',
    'total', jsonb_array_length(v),
    'passed', (SELECT count(*) FROM jsonb_array_elements(v) x WHERE (x->>'pass')::boolean),
    'failed', (SELECT count(*) FROM jsonb_array_elements(v) x WHERE NOT coalesce((x->>'pass')::boolean,false)),
    'all_pass', NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v) x WHERE NOT coalesce((x->>'pass')::boolean,false)),
    'note','reuses discovery_credit_ledger + provider_call_budget + authorize/settle; no new ledger. Price is transaction-local fixture only. Per-case provider-budget reset before the refund + dry-run cases for isolation.',
    'results', v);
EXCEPTION WHEN OTHERS THEN
  DELETE FROM public.discovery_credit_ledger WHERE tenant_id IN (v_a,v_b);
  DELETE FROM public.discovery_refresh_request WHERE tenant_id IN (v_a,v_b);
  DELETE FROM public.provider_call_budget WHERE user_id IN (v_a,v_b);
  DELETE FROM public.account_entitlement WHERE auth_user_id IN (v_a,v_b);
  DELETE FROM public.discovery_credit_price WHERE note='kalodata_selftest_transient';
  RETURN jsonb_build_object('suite','kalodata_caller_lifecycle','status','error','error',SQLERRM);
END; $function$;
