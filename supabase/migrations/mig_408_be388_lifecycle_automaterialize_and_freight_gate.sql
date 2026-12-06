-- STRATELOQ — BE388 (Live Acceptance Execution). §6 lifecycle integration + §1 gate allowlist.
-- Applied to production via authenticated apply_migration. No provider call here; $0.
--
-- (1) LIFECYCLE INTEGRATION (§6): mig_407's fn_materialize_supplier_first_resolution must run as part of the
--     NORMAL supplier-first resolution lifecycle, not a manual DB op per product. Add an AFTER INSERT/UPDATE
--     trigger on commerce_cross_supplier_identity: whenever a row is bound EXACT_VARIANT_VERIFIED + variant_verified,
--     auto-materialize the canonical commerce_concrete_supplier_resolution (fail-closed inside the fn; strict
--     identity + fresh exact-check preserved). The trigger is exception-safe so a bind never fails on materialize.
--
-- (2) GATE ALLOWLIST (§1): add 'freight.calculate' to fn_cj_execute_gate so the destination-shipping call is
--     ACTIVELY gated+budgeted+audited at the DB level before execution (not relying on n8n structure). Everything
--     else in the gate is unchanged (BE387 mig_404 + BE388 mig_405 budget-key fix preserved verbatim).

-- (1) auto-materialize trigger
CREATE OR REPLACE FUNCTION public.fn_tg_cross_supplier_auto_materialize()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF coalesce(NEW.bound,false) = true
     AND upper(coalesce(NEW.identity_tier,'')) = 'EXACT_VARIANT_VERIFIED'
     AND coalesce(NEW.variant_verified,false) = true THEN
    BEGIN
      PERFORM public.fn_materialize_supplier_first_resolution(NEW.tenant_id, NEW.opportunity_product_id, NEW.market, true);
    EXCEPTION WHEN OTHERS THEN
      -- never fail the bind because of materialization; the canonical projection is best-effort and idempotent
      NULL;
    END;
  END IF;
  RETURN NEW;
END; $function$;

DROP TRIGGER IF EXISTS tg_cross_supplier_auto_materialize ON public.commerce_cross_supplier_identity;
CREATE TRIGGER tg_cross_supplier_auto_materialize
  AFTER INSERT OR UPDATE OF bound, identity_tier, variant_verified
  ON public.commerce_cross_supplier_identity
  FOR EACH ROW
  EXECUTE FUNCTION public.fn_tg_cross_supplier_auto_materialize();

-- (2) add freight.calculate to the fail-closed CJ execute gate allowlist (BE387/BE388 gate preserved otherwise)
CREATE OR REPLACE FUNCTION public.fn_cj_execute_gate(
  p_method text, p_caller uuid, p_market text DEFAULT NULL, p_source_id text DEFAULT NULL, p_external_url text DEFAULT NULL)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_method text := lower(btrim(coalesce(p_method,'')));
  v_allowed_methods text[] := ARRAY['setting.get','product.query','stock.query_by_vid','sourcing.create','sourcing.query_list','freight.calculate'];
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
    'claim_safety','image search NOT allowed; subscribers never execute CJ; no point-consuming call without an active founder budget + master switch; emergency-stop + dedup enforced; freight.calculate gated+budgeted+audited');
END; $function$;