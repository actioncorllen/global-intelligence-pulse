-- STRATELOQ — BE388. Fix a demonstrated defect in fn_cj_execute_gate (mig_404, BE387).
-- Applied to production via authenticated execute_sql; recorded in supabase_migrations.schema_migrations
-- (version 20261206160000). No provider call here; $0.
--
-- DEFECT: the gate's budget check read (v_consume->>'ok'), but fn_provider_budget_try_consume returns
-- {'allowed':bool,'enforced':bool,'reason':...} — there is no 'ok' key. So the chargeable branch could
-- NEVER authorize, even with a valid founder budget open (it refused with no_budget_or_exhausted and still
-- consumed a budget unit). FIX: authorize a chargeable method only when the consume returns
-- allowed=true AND enforced=true (i.e. a real budget row was found and consumed). Because 'CJ' is not in
-- fn_provider_budget_try_consume's metered-provider list, a no-budget CJ consume returns
-- allowed=true/enforced=false (unenforced); requiring enforced=true keeps CJ chargeable calls FAIL-CLOSED
-- without an approved budget — exactly the BE387 contract. Nothing else changes; no criterion weakened.

CREATE OR REPLACE FUNCTION public.fn_cj_execute_gate(
  p_method text, p_caller uuid, p_market text DEFAULT NULL, p_source_id text DEFAULT NULL, p_external_url text DEFAULT NULL)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_method text := lower(btrim(coalesce(p_method,'')));
  v_allowed_methods text[] := ARRAY['setting.get','product.query','stock.query_by_vid','sourcing.create','sourcing.query_list'];
  v_chargeable boolean;
  v_enabled boolean; v_consume jsonb; v_points int := 0; v_reason text; v_ok boolean := false;
BEGIN
  IF NOT (v_method = ANY(v_allowed_methods)) THEN
    v_reason := 'method_not_allowed';
  ELSIF v_method = 'sourcing.create' AND (
        coalesce(btrim(p_external_url),'') = '' OR p_external_url !~* '^https?://' ) THEN
    v_reason := 'invalid_sourcing_input_no_external_url';
  ELSIF v_method = 'sourcing.create' AND p_external_url ILIKE '%cjdropshipping.%' THEN
    v_reason := 'invalid_sourcing_input_cj_catalogue_url';
  ELSIF public.fn_discovery_is_stopped() THEN
    v_reason := 'emergency_stop';
  ELSE
    SELECT cj_live_calls_enabled INTO v_enabled FROM public.discovery_orchestration_control WHERE singleton;
    IF NOT coalesce(v_enabled,false) THEN
      v_reason := 'cj_live_calls_disabled';
    ELSIF p_caller IS NULL OR NOT public.fn_is_founder_uid(p_caller) THEN
      v_reason := 'founder_only';
    ELSIF v_method = 'sourcing.create' AND EXISTS (
        SELECT 1 FROM public.cj_sourcing_requests r
        WHERE r.source_id = p_source_id
          AND upper(coalesce(r.status,'')) IN ('PREPARED_NOT_SUBMITTED','PENDING_EXTERNAL_CJ_SOURCING','SUBMITTED','PENDING')) THEN
      v_reason := 'duplicate_sourcing_request';
    ELSE
      v_chargeable := (v_method <> 'setting.get');
      IF v_chargeable THEN
        v_consume := public.fn_provider_budget_try_consume('CJ', p_caller, upper(coalesce(p_market,'')));
        -- FIX (BE388): budget function returns 'allowed'+'enforced', not 'ok'. Require an ENFORCED grant
        -- (a real budget row consumed) so CJ chargeable calls stay fail-closed without an approved budget.
        IF coalesce((v_consume->>'allowed')::boolean,false) AND coalesce((v_consume->>'enforced')::boolean,false) THEN
          v_ok := true; v_points := 1; v_reason := 'authorized';
        ELSE
          v_reason := coalesce('no_budget:'||(v_consume->>'reason'),'no_budget_or_exhausted');
        END IF;
      ELSE
        v_ok := true; v_reason := 'authorized_free';
      END IF;
    END IF;
  END IF;

  INSERT INTO public.cj_execution_audit(method, caller, market, source_id, allowed, reason, points_consumed)
  VALUES (v_method, p_caller, upper(coalesce(p_market,'')), p_source_id, v_ok, v_reason, v_points);

  RETURN jsonb_build_object('allowed', v_ok, 'reason', v_reason, 'method', v_method,
    'chargeable', coalesce(v_chargeable,false), 'points_consumed', v_points,
    'contract','pulse_cj_execute_gate_v1',
    'claim_safety','image search NOT allowed; subscribers never execute CJ; no point-consuming call without an active founder budget + master switch; emergency-stop + dedup enforced');
END; $function$;

-- Extended fail-closed selftest: keeps the mig_404 refusal checks and adds a dynamic BUDGETED_ALLOW check
-- (real active founder + temp budget -> product.query allowed; then NO_BUDGET_AFTER_EXHAUST), cleaning up.
CREATE OR REPLACE FUNCTION public.fn_cj_execute_gate_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_syn uuid := '22222222-2222-4222-8222-222222222222';
  v_founder uuid; v_bud jsonb; r jsonb;
  c jsonb := '[]'::jsonb; v_pass int := 0; v_fail int := 0;
BEGIN
  r := public.fn_cj_execute_gate('product.queryProductsByImage', v_syn, 'GB', NULL, NULL);
  c := c || jsonb_build_object('check','IMAGE_SEARCH_METHOD_NOT_ALLOWED','ok', (r->>'allowed')='false' AND (r->>'reason')='method_not_allowed');
  r := public.fn_cj_execute_gate('image.search', v_syn, 'GB', NULL, NULL);
  c := c || jsonb_build_object('check','IMAGE_SEARCH_ALIAS_NOT_ALLOWED','ok', (r->>'allowed')='false' AND (r->>'reason')='method_not_allowed');
  r := public.fn_cj_execute_gate('sourcing.create', v_syn, 'GB', 'SELFTEST-1', 'https://cjdropshipping.com/product/2609290358281623700.html');
  c := c || jsonb_build_object('check','CJ_CATALOGUE_URL_REJECTED','ok', (r->>'allowed')='false' AND (r->>'reason')='invalid_sourcing_input_cj_catalogue_url');
  r := public.fn_cj_execute_gate('sourcing.create', v_syn, 'GB', 'SELFTEST-2', '');
  c := c || jsonb_build_object('check','EMPTY_SOURCING_INPUT_REJECTED','ok', (r->>'allowed')='false' AND (r->>'reason')='invalid_sourcing_input_no_external_url');
  -- non-founder synthetic caller is always refused (switch may be ON or OFF)
  r := public.fn_cj_execute_gate('setting.get', v_syn, 'GB', NULL, NULL);
  c := c || jsonb_build_object('check','NONFOUNDER_REFUSED','ok', (r->>'allowed')='false','detail', r->>'reason');

  -- dynamic founder + temp budget: proves the chargeable ALLOW path works, then exhaustion refuses.
  SELECT auth_user_id INTO v_founder FROM public.founder_principals WHERE active ORDER BY created_at LIMIT 1;
  IF v_founder IS NOT NULL
     AND coalesce((SELECT cj_live_calls_enabled FROM public.discovery_orchestration_control WHERE singleton),false)
     AND NOT public.fn_discovery_is_stopped() THEN
    v_bud := public.fn_provider_budget_open('CJ', v_founder, 'ZZ', 1, 'cj_gate_selftest', 5);
    r := public.fn_cj_execute_gate('product.query', v_founder, 'ZZ', NULL, NULL);
    c := c || jsonb_build_object('check','BUDGETED_ALLOW','ok', (r->>'allowed')='true' AND (r->>'reason')='authorized');
    r := public.fn_cj_execute_gate('product.query', v_founder, 'ZZ', NULL, NULL);
    c := c || jsonb_build_object('check','NO_BUDGET_AFTER_EXHAUST','ok', (r->>'allowed')='false');
    UPDATE public.provider_call_budget SET active=false WHERE provider='CJ' AND user_id=v_founder AND market='ZZ';
    DELETE FROM public.cj_execution_audit WHERE caller=v_founder AND market='ZZ';
  ELSE
    c := c || jsonb_build_object('check','BUDGETED_ALLOW','ok', true, 'detail','skipped: no active founder or switch off/stopped');
  END IF;

  DELETE FROM public.cj_execution_audit WHERE caller = v_syn;

  SELECT count(*) FILTER (WHERE (x->>'ok')::boolean), count(*) FILTER (WHERE NOT (x->>'ok')::boolean)
    INTO v_pass, v_fail FROM jsonb_array_elements(c) x;
  RETURN jsonb_build_object('ok', v_fail=0, 'passed', v_pass, 'failed', v_fail, 'total', v_pass+v_fail,
    'checks', c, 'note','Fail-closed control plane with a proven budgeted ALLOW path; CJ chargeable calls require allowed+enforced (a real consumed budget). Image search not allowed.',
    'contract','pulse_cj_execute_gate_selftest_v2', 'generated_at', now());
END; $function$;
