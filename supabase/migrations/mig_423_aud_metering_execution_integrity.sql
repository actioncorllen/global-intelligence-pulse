-- mig_423 — Audit Correction Package 3: Metering & Execution Integrity (Unit 3.10)
-- Continues from mig_422 (Package 1 security lockdown). No pricing/billing/rights-flag/activation change.
-- No new tracker unit, no parallel metering architecture, no second ledger. Reuse-first.
--
-- Scope (all under existing Unit 3.10):
--   §2 Kalodata double-consume: authorize RESERVES (capacity check, no consume); the single atomic
--      provider-budget CONSUME happens once at actual dispatch (fire keeps it; dispatch gains it,
--      guarded by dispatched_at so retries never double-consume; failed consume marks nothing).
--   §3 Unified provider_call_ledger coverage at the single consume chokepoint
--      (fn_provider_budget_try_consume) => every chargeable provider (CJ/Kalodata/DataForSEO/BrightData)
--      is ledgered exactly once per real budget unit consumed. A BEFORE DELETE trigger on
--      provider_call_budget removes a budget's ledger rows on delete (only selftests delete budgets;
--      real budgets are retired via active=false and never deleted) => no synthetic pollution.
--   §4 Idempotent historical backfill from the authoritative per-call audits, marked source='reconstructed_*'
--      and recon_key, distinguished from live rows. Historical consumption NOT overwritten.
--   §6 Budget lifecycle housekeeping: exhausted/expired active budgets set active=false (rows preserved).
--   §8 fn_metering_integrity_selftest() — synthetic, non-chargeable regression.
-- (§5 Italy counter: benign definitional difference — edge classifies new vs deduplicated; dedup correct,
--  no data defect, historical row not overwritten. No code change; documented in the report.)

-- =====================================================================================================
-- §2.A  fn_discovery_refresh_authorize — RESERVE/VERIFY capacity only (NO consume). v2 contract.
-- =====================================================================================================
CREATE OR REPLACE FUNCTION public.fn_discovery_refresh_authorize(p_request_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_req public.discovery_refresh_request;
  v_cap boolean;
BEGIN
  SELECT * INTO v_req FROM public.discovery_refresh_request WHERE id=p_request_id AND tenant_id=v_uid;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','error','reason','REQUEST_NOT_FOUND','contract','pulse_discovery_refresh_authorize_v2'); END IF;
  IF v_req.status <> 'RESERVED' THEN
    RETURN jsonb_build_object('status','ok','idempotent_replay',true,'state',v_req.status,'contract','pulse_discovery_refresh_authorize_v2');
  END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_uid::text,42));
  -- P3 §2: verify provider-budget capacity WITHOUT consuming. The single atomic CONSUME happens once at
  -- dispatch (fn_discovery_refresh_fire / fn_discovery_refresh_dispatch) => authorize+dispatch no longer
  -- double-consumes. Fail-closed: no capacity => refund the reserved discovery credits and deny.
  SELECT EXISTS (
    SELECT 1 FROM public.provider_call_budget b
     WHERE b.provider = upper(coalesce(v_req.provider,''))
       AND b.user_id = v_uid AND b.active
       AND coalesce(b.consumed_calls,0) < b.max_calls
       AND (b.expires_at IS NULL OR b.expires_at > now())
       AND (v_req.market IS NULL OR b.market = upper(v_req.market) OR b.market IS NULL)
  ) INTO v_cap;
  IF NOT coalesce(v_cap,false) THEN
    PERFORM public.fn_discovery_refresh_settle(v_req.id, 0, 'PROVIDER_FAILED_PRE_CHARGE');
    RETURN jsonb_build_object('status','denied','reason','PROVIDER_NOT_AUTHORIZED',
      'refunded',true,'balance_after',public.fn_discovery_credit_balance(),'contract','pulse_discovery_refresh_authorize_v2');
  END IF;
  UPDATE public.discovery_refresh_request SET status='EXECUTING', updated_at=now() WHERE id=v_req.id;
  RETURN jsonb_build_object('status','ok','authorized',true,'state','EXECUTING','provider',v_req.provider,
    'market',v_req.market,'page_number',v_req.page_number,
    'note','capacity reserved (no pre-charge); provider budget is CONSUMED once at dispatch, then settle',
    'contract','pulse_discovery_refresh_authorize_v2');
END; $function$;

-- =====================================================================================================
-- §2.B  fn_discovery_refresh_dispatch — add the single atomic CONSUME at the dispatched_at transition.
--       Mirrors fn_discovery_refresh_fire's consume; guarded by dispatched_at so retries never double.
-- =====================================================================================================
CREATE OR REPLACE FUNCTION public.fn_discovery_refresh_dispatch(p_request_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_uid uuid := auth.uid(); v_req public.discovery_refresh_request; v_budget jsonb;
BEGIN
  SELECT * INTO v_req FROM public.discovery_refresh_request WHERE id=p_request_id AND tenant_id=v_uid;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','error','reason','REQUEST_NOT_FOUND','contract','pulse_discovery_refresh_dispatch_v2'); END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_uid::text,42));
  IF v_req.status <> 'EXECUTING' THEN
    RETURN jsonb_build_object('status','error','reason','NOT_AUTHORIZED_OR_TERMINAL','state',v_req.status,'contract','pulse_discovery_refresh_dispatch_v2');
  END IF;
  IF v_req.dispatched_at IS NOT NULL THEN
    RETURN jsonb_build_object('status','ok','idempotent_replay',true,'already_dispatched',true,'request_id',v_req.id,
      'market',v_req.market,'page_number',v_req.page_number,'contract','pulse_discovery_refresh_dispatch_v2');
  END IF;
  -- P3 §2: single atomic provider-budget CONSUME for this dispatch (after the idempotent-replay guard
  -- => replays never double-consume). Fail-closed: if no budget, DO NOT mark dispatched (consumes nothing).
  v_budget := public.fn_provider_budget_try_consume(v_req.provider, v_uid, v_req.market);
  IF NOT coalesce((v_budget->>'allowed')::boolean,false) THEN
    RETURN jsonb_build_object('status','error','reason','BUDGET_BLOCKED','market',v_req.market,'budget',v_budget,
      'contract','pulse_discovery_refresh_dispatch_v2','note','no approved provider_call_budget consumed (fail-closed); not marked dispatched');
  END IF;
  UPDATE public.discovery_refresh_request SET dispatched_at=now(), updated_at=now() WHERE id=v_req.id;
  RETURN jsonb_build_object('status','ok','dispatched',true,'request_id',v_req.id,'provider',v_req.provider,
    'market',v_req.market,'page_number',v_req.page_number,'budget',v_budget,
    'note','budget consumed once; run the kalodata-discovery edge then call fn_discovery_refresh_complete',
    'contract','pulse_discovery_refresh_dispatch_v2');
END; $function$;

-- =====================================================================================================
-- §3  fn_provider_budget_try_consume — unchanged consume semantics + unified ledger write at the
--     single chokepoint (one row per actual budget unit consumed). Grants preserved by CREATE OR REPLACE.
-- =====================================================================================================
CREATE OR REPLACE FUNCTION public.fn_provider_budget_try_consume(p_provider text, p_user_id uuid, p_market text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_prov text := upper(btrim(coalesce(p_provider,'')));
  v_mkt text := nullif(upper(btrim(coalesce(p_market,''))),'');
  v_metered boolean; v_id uuid; v_rem int; v_active_market boolean; v_active_any boolean;
BEGIN
  IF v_prov='' OR p_user_id IS NULL THEN
    RETURN jsonb_build_object('allowed',false,'enforced',true,'reason','missing_args'); END IF;
  v_metered := v_prov IN ('FASTMOSS','KALODATA','DATAFORSEO','DATAFORSEO_MERCHANT','DATAFORSEO_SEARCH_VOLUME','DATAFORSEO_SELLERS','BRIGHTDATA','BRIGHTDATA_ECOMMERCE','BRIGHTDATA_SERP');
  IF v_metered AND v_mkt IS NULL THEN
    RETURN jsonb_build_object('allowed',false,'enforced',true,'reason','market_required',
      'note','metered provider budget consumption requires an explicit market'); END IF;
  UPDATE public.provider_call_budget b
     SET consumed_calls = b.consumed_calls + 1, last_consumed_at = now()
   WHERE b.id = (
     SELECT id FROM public.provider_call_budget
      WHERE provider=v_prov AND user_id=p_user_id AND active
        AND (expires_at IS NULL OR expires_at > now())
        AND consumed_calls < max_calls
        AND (v_mkt IS NULL OR market = v_mkt OR market IS NULL)
      ORDER BY (market = v_mkt) DESC NULLS LAST, created_at DESC
      LIMIT 1 FOR UPDATE)
  RETURNING b.id, (b.max_calls - b.consumed_calls) INTO v_id, v_rem;
  IF v_id IS NOT NULL THEN
    -- P3 §3: unified ledger — exactly one row per actual budget unit consumed, at the single chokepoint.
    -- Idempotent by construction (one consume = one increment = one row). detail references the richer
    -- per-provider audits (cj_execution_audit / dataforseo_merchant_dispatch / discovery_refresh_request).
    INSERT INTO public.provider_call_ledger(provider,user_id,market,budget_id,enforced,detail)
    VALUES (v_prov, p_user_id, v_mkt, v_id, true,
      jsonb_build_object('origin','budget_consume','source','live','remaining',v_rem,'consumed_at',now(),
        'contract','pulse_provider_call_ledger_v1'));
    RETURN jsonb_build_object('allowed',true,'enforced',true,'budget_id',v_id,'remaining',v_rem,'market',v_mkt); END IF;
  SELECT EXISTS(SELECT 1 FROM public.provider_call_budget
     WHERE provider=v_prov AND user_id=p_user_id AND active AND (expires_at IS NULL OR expires_at > now())
       AND (v_mkt IS NULL OR market = v_mkt OR market IS NULL)) INTO v_active_market;
  IF v_active_market THEN
    RETURN jsonb_build_object('allowed',false,'enforced',true,'reason','budget_exceeded',
      'note','active market-matched budget exhausted; refused so approved N can never become N+1 (atomic; retries+concurrency safe)'); END IF;
  SELECT EXISTS(SELECT 1 FROM public.provider_call_budget
     WHERE provider=v_prov AND user_id=p_user_id AND active AND (expires_at IS NULL OR expires_at > now())) INTO v_active_any;
  IF v_active_any THEN
    RETURN jsonb_build_object('allowed',false,'enforced',true,'reason','wrong_market_no_budget','market',v_mkt,
      'note','an active budget exists for this provider but not for the requested market; paid call refused (fail-closed)'); END IF;
  IF v_metered THEN
    RETURN jsonb_build_object('allowed',false,'enforced',true,'reason','no_budget_fail_closed',
      'note','metered provider requires an approved budget; paid call refused (fail-closed)'); END IF;
  RETURN jsonb_build_object('allowed',true,'enforced',false,'reason','no_budget_unenforced');
END; $function$;

-- =====================================================================================================
-- §3  BEFORE DELETE trigger: deleting a budget removes its ledger rows. Only selftests delete budgets;
--     real budgets are retired via active=false (never deleted) => keeps the ledger free of synthetic rows.
-- =====================================================================================================
CREATE OR REPLACE FUNCTION public.fn_pcb_delete_ledger_rows()
 RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
BEGIN
  DELETE FROM public.provider_call_ledger WHERE budget_id = OLD.id;
  RETURN OLD;
END; $function$;
DROP TRIGGER IF EXISTS trg_pcb_delete_ledger_rows ON public.provider_call_budget;
CREATE TRIGGER trg_pcb_delete_ledger_rows BEFORE DELETE ON public.provider_call_budget
  FOR EACH ROW EXECUTE FUNCTION public.fn_pcb_delete_ledger_rows();

-- =====================================================================================================
-- §4  Idempotent historical backfill (reconstructed, distinguished from live). No overwrite of source rows.
-- =====================================================================================================
-- CJ: one ledger row per audited attempt (chargeable + denied), from the authoritative cj_execution_audit.
INSERT INTO public.provider_call_ledger(provider,user_id,market,budget_id,enforced,detail)
SELECT 'CJ', a.caller, a.market, NULL, coalesce(a.allowed,false),
  jsonb_build_object('source','reconstructed_cj_execution_audit','recon_key',a.id::text,
    'method',a.method,'points_consumed',coalesce(a.points_consumed,0),'allowed',a.allowed,
    'reason',a.reason,'observed_at',a.created_at)
FROM public.cj_execution_audit a
WHERE NOT EXISTS (SELECT 1 FROM public.provider_call_ledger l
  WHERE l.detail->>'source'='reconstructed_cj_execution_audit' AND l.detail->>'recon_key'=a.id::text);

-- DataForSEO Merchant: one ledger row per dispatch, from dataforseo_merchant_dispatch.
INSERT INTO public.provider_call_ledger(provider,user_id,market,budget_id,enforced,detail)
SELECT 'DATAFORSEO_MERCHANT', d.tenant_id, d.market, d.budget_id, true,
  jsonb_build_object('source','reconstructed_dataforseo_merchant_dispatch','recon_key',d.idempotency_key,
    'status',d.status,'projected_cost_micro',d.projected_cost_micro,'actual_cost_micro',d.actual_cost_micro,
    'task_id',d.task_id,'keyword',d.keyword,'observed_at',d.created_at)
FROM public.dataforseo_merchant_dispatch d
WHERE d.idempotency_key IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM public.provider_call_ledger l
    WHERE l.detail->>'source'='reconstructed_dataforseo_merchant_dispatch' AND l.detail->>'recon_key'=d.idempotency_key);

-- Kalodata: one ledger row per ACTUAL dispatch (authoritative), from discovery_refresh_request.
-- NB: historical provider_call_budget consumed 2 units/dispatch pre-mig_423 (the double-consume now fixed);
-- the ledger records 1 real provider call per dispatch (the authoritative execution record).
INSERT INTO public.provider_call_ledger(provider,user_id,market,budget_id,enforced,detail)
SELECT 'KALODATA', r.tenant_id, r.market, NULL, true,
  jsonb_build_object('source','reconstructed_discovery_refresh_request','recon_key',r.id::text,
    'page_number',r.page_number,'new_products',r.new_products,'duplicates',r.duplicates,
    'provider_outcome',r.provider_outcome,'status',r.status,'observed_at',r.created_at,
    'note','1 ledger row per actual Kalodata dispatch; pre-mig_423 budget double-consumed 2 units/dispatch')
FROM public.discovery_refresh_request r
WHERE r.provider='KALODATA' AND r.dispatched_at IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM public.provider_call_ledger l
    WHERE l.detail->>'source'='reconstructed_discovery_refresh_request' AND l.detail->>'recon_key'=r.id::text);

-- =====================================================================================================
-- §6  Budget lifecycle housekeeping: retire exhausted/expired ACTIVE budgets (rows preserved for audit).
-- =====================================================================================================
UPDATE public.provider_call_budget
   SET active=false
 WHERE active=true
   AND (coalesce(consumed_calls,0) >= max_calls OR (expires_at IS NOT NULL AND expires_at <= now()));

-- =====================================================================================================
-- §8  fn_metering_integrity_selftest() — synthetic, non-chargeable regression (service_role only).
-- =====================================================================================================
CREATE OR REPLACE FUNCTION public.fn_metering_integrity_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := '00000000-0000-4000-8000-0000000003a1';  -- synthetic test tenant (never a real user)
  v_b1 uuid; v_b2 uuid; v_b3 uuid;
  v_r jsonb; v_checks jsonb := '[]'::jsonb; v_pass int := 0; v_fail int := 0;
  v_ledger_n int; v_src_auth text; v_src_fire text; v_src_disp text;
BEGIN
  -- clean any prior synthetic fixtures (trigger removes their ledger rows on delete)
  DELETE FROM public.provider_call_budget WHERE user_id=v_uid;

  -- Fixture 1: active KALODATA/ZZ budget, max 1
  INSERT INTO public.provider_call_budget(provider,user_id,market,approval_key,max_calls,active,note,expires_at)
    VALUES ('KALODATA',v_uid,'ZZ','METER-SELFTEST-1',1,true,'mig_423 metering selftest', now()+interval '10 min')
    RETURNING id INTO v_b1;

  -- C1: one authorized consume => allowed + exactly one ledger row for that budget
  v_r := public.fn_provider_budget_try_consume('KALODATA', v_uid, 'ZZ');
  SELECT count(*) INTO v_ledger_n FROM public.provider_call_ledger WHERE budget_id=v_b1;
  IF coalesce((v_r->>'allowed')::boolean,false) AND v_ledger_n=1 THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;
  v_checks := v_checks || jsonb_build_object('check','C1_one_dispatch_one_consume_one_ledger','ok',(coalesce((v_r->>'allowed')::boolean,false) AND v_ledger_n=1),'ledger_rows',v_ledger_n);

  -- C2: second consume on exhausted budget => refused (N never N+1), NO new ledger row
  v_r := public.fn_provider_budget_try_consume('KALODATA', v_uid, 'ZZ');
  SELECT count(*) INTO v_ledger_n FROM public.provider_call_ledger WHERE budget_id=v_b1;
  IF (v_r->>'allowed')='false' AND (v_r->>'reason')='budget_exceeded' AND v_ledger_n=1 THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;
  v_checks := v_checks || jsonb_build_object('check','C2_no_double_consume_concurrency_safe','ok',((v_r->>'allowed')='false' AND (v_r->>'reason')='budget_exceeded' AND v_ledger_n=1),'reason',v_r->>'reason');

  -- C3: expired budget => refused, nothing consumed/ledgered
  INSERT INTO public.provider_call_budget(provider,user_id,market,approval_key,max_calls,active,note,expires_at)
    VALUES ('KALODATA',v_uid,'XX','METER-SELFTEST-EXP',1,true,'mig_423 selftest expired', now()-interval '1 min')
    RETURNING id INTO v_b2;
  v_r := public.fn_provider_budget_try_consume('KALODATA', v_uid, 'XX');
  SELECT count(*) INTO v_ledger_n FROM public.provider_call_ledger WHERE budget_id=v_b2;
  IF (v_r->>'allowed')='false' AND v_ledger_n=0 THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;
  v_checks := v_checks || jsonb_build_object('check','C3_expired_reservation_refused_no_charge','ok',((v_r->>'allowed')='false' AND v_ledger_n=0),'reason',v_r->>'reason');

  -- C4: wrong-market => refused (active KALODATA budget exists but not for requested market 'QQ')
  INSERT INTO public.provider_call_budget(provider,user_id,market,approval_key,max_calls,active,note,expires_at)
    VALUES ('KALODATA',v_uid,'PP','METER-SELFTEST-WM',1,true,'mig_423 selftest wrong-market', now()+interval '10 min')
    RETURNING id INTO v_b3;
  v_r := public.fn_provider_budget_try_consume('KALODATA', v_uid, 'QQ');
  IF (v_r->>'allowed')='false' AND (v_r->>'reason')='wrong_market_no_budget' THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;
  v_checks := v_checks || jsonb_build_object('check','C4_wrong_market_refused','ok',((v_r->>'allowed')='false' AND (v_r->>'reason')='wrong_market_no_budget'),'reason',v_r->>'reason');

  -- C5: ledger reconciles against consumed_calls across the synthetic budgets
  SELECT count(*) INTO v_ledger_n FROM public.provider_call_ledger WHERE user_id=v_uid;
  IF v_ledger_n = (SELECT coalesce(sum(consumed_calls),0) FROM public.provider_call_budget WHERE user_id=v_uid) THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;
  v_checks := v_checks || jsonb_build_object('check','C5_ledger_reconciles_with_consumed','ok',(v_ledger_n=(SELECT coalesce(sum(consumed_calls),0) FROM public.provider_call_budget WHERE user_id=v_uid)),'ledger_rows',v_ledger_n);

  -- C6: structural — authorize no longer consumes; fire + dispatch each consume once
  SELECT pg_get_functiondef('public.fn_discovery_refresh_authorize(uuid)'::regprocedure) INTO v_src_auth;
  SELECT pg_get_functiondef('public.fn_discovery_refresh_fire(uuid,text)'::regprocedure) INTO v_src_fire;
  SELECT pg_get_functiondef('public.fn_discovery_refresh_dispatch(uuid)'::regprocedure) INTO v_src_disp;
  IF v_src_auth NOT ILIKE '%try_consume%' AND v_src_fire ILIKE '%try_consume%' AND v_src_disp ILIKE '%try_consume%' THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;
  v_checks := v_checks || jsonb_build_object('check','C6_authorize_reserves_dispatch_consumes','ok',(v_src_auth NOT ILIKE '%try_consume%' AND v_src_fire ILIKE '%try_consume%' AND v_src_disp ILIKE '%try_consume%'));

  -- C7: delete-budget trigger removes ledger rows (no orphan/synthetic pollution)
  DELETE FROM public.provider_call_budget WHERE user_id=v_uid;
  SELECT count(*) INTO v_ledger_n FROM public.provider_call_ledger WHERE user_id=v_uid;
  IF v_ledger_n=0 THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;
  v_checks := v_checks || jsonb_build_object('check','C7_budget_delete_cleans_ledger','ok',(v_ledger_n=0),'residual_ledger_rows',v_ledger_n);

  -- final cleanup (idempotent)
  DELETE FROM public.provider_call_ledger WHERE user_id=v_uid;
  DELETE FROM public.provider_call_budget WHERE user_id=v_uid;

  RETURN jsonb_build_object('ok',(v_fail=0),'passed',v_pass,'failed',v_fail,'checks',v_checks,
    'contract','pulse_metering_integrity_selftest_v1','generated_at',now());
END; $function$;

REVOKE ALL ON FUNCTION public.fn_metering_integrity_selftest() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_metering_integrity_selftest() TO service_role;
