-- =====================================================================
-- P0 RES-3 — COMPLETE effective-authorization sweep of authenticated
-- SECURITY DEFINER functions (PROD nxaunmyihhjixxxljcqt)
-- Date: 2027-01-02
--
-- Complements migration_crosstenant_guards_2027-01-02.sql (the initial 46
-- UUID-keyed compute helpers, RES-4). This script records the remainder of
-- the systematic RES-3 sweep, so the FULL guard set is reproducible:
--
--   (A) auto-derive guard for EVERY authenticated public SECDEF function
--       that accepts a caller-supplied tenant/owner/user uuid param
--       (p_tenant / p_tenant_id / p_user_id / p_owner), excluding those
--       already guarded or already service_role/founder-gated;
--   (B) object-keyed stragglers found by the completeness sweep;
--   (C) two SECURITY INVOKER PIA helpers that read product / verified-
--       identity rows by p_product_id with no owner filter (defense-in-depth
--       guard keyed on the product owner);
--   (D) RES-5: founder/service gate on the supplier-asset commercial-reuse
--       recorder (global catalogue write, no caller binding);
--   (E) scope a platform-wide aggregate count to the caller
--       (fn_creative_production_capabilities.brand_dna_rows);
--   (F) revoke a diagnostic probe from anon/authenticated.
--
-- SAFE-BY-DESIGN (NOT changed, verified during the sweep):
--   * ~97 functions derive v_uid := auth.uid() server-side and scope every
--     read/write to it (the documented wrapper / *_own_* / get_own_* / PIA
--     founder-gated pattern) — they NEVER trust a caller-supplied tenant.
--   * fn_public_store_home / fn_public_storefront_render / fn_public_store_render
--     are intentionally public storefront renderers (MUST NOT be guarded).
--   * fn_is_founder_uid is a boolean predicate; fn_ad_render_pipeline_readiness,
--     fn_brightdata_integration_readiness, fn_cj_image_display_classification
--     read only global config / static contracts (no per-tenant rows).
--   * *_core helpers guarded in the RES-4 migration; p_actor functions use
--     coalesce(auth.uid(), p_actor) so a raw p_actor is ignored when a JWT
--     is present.
--
-- The reusable guard helper public.fn_reject_cross_tenant(uuid) is created
-- by the RES-4 migration; it is re-asserted here (CREATE OR REPLACE) so this
-- file is self-sufficient. The guard rejects ONLY a JWT caller whose
-- auth.uid() differs from the claimed/owning uuid; auth.uid()-null
-- (service_role / edge / internal) callers pass through.
--
-- IDEMPOTENT: every function is skipped if it already contains the guard.
-- Safe to re-run. Verified live 2027-01-02: 133 guard sites, 0 remaining
-- unguarded authenticated functions that expose per-tenant rows.
-- =====================================================================

-- ---------- Reusable guard helper (re-assert; owned by RES-4 migration) ----------
CREATE OR REPLACE FUNCTION public.fn_reject_cross_tenant(p_claimed uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' STABLE AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND p_claimed IS NOT NULL AND p_claimed <> auth.uid() THEN
    RAISE EXCEPTION 'cross_tenant_denied' USING errcode = '42501';
  END IF;
END;
$$;
REVOKE EXECUTE ON FUNCTION public.fn_reject_cross_tenant(uuid) FROM anon, PUBLIC;
GRANT  EXECUTE ON FUNCTION public.fn_reject_cross_tenant(uuid) TO authenticated, service_role;

-- =====================================================================
-- (A) Auto-derive: guard every authenticated public SECDEF function that
--     takes a caller-supplied tenant/owner/user uuid parameter.
--     Deterministic: re-derives the same set from pg_proc signatures.
-- =====================================================================
DO $stepA$
DECLARE
  r record; v_def text; v_new text; v_param text; v_lang name;
BEGIN
  FOR r IN
    SELECT p.oid, p.proname, l.lanname,
           (regexp_match(pg_get_function_identity_arguments(p.oid),
             '(p_tenant_id|p_tenant|p_user_id|p_owner)\s+uuid'))[1] AS param
      FROM pg_proc p
      JOIN pg_namespace n ON n.oid = p.pronamespace
      JOIN pg_language  l ON l.oid = p.prolang
     WHERE n.nspname = 'public'
       AND p.prokind = 'f'
       AND p.prosecdef
       AND has_function_privilege('authenticated', p.oid, 'EXECUTE')
       AND pg_get_function_identity_arguments(p.oid) ~ '(p_tenant_id|p_tenant|p_user_id|p_owner)\s+uuid'
  LOOP
    v_param := r.param;
    IF v_param IS NULL THEN CONTINUE; END IF;
    v_def := pg_get_functiondef(r.oid);
    IF v_def ~ 'fn_reject_cross_tenant' THEN CONTINUE; END IF;               -- already guarded
    IF v_def ~* 'v_is_service' OR v_def ~* '''service_role''' THEN CONTINUE; END IF;  -- already service-gated
    IF r.lanname = 'sql' THEN
      v_new := regexp_replace(v_def, '\$function\$',
                 '$function$'||chr(10)||'  SELECT public.fn_reject_cross_tenant('||v_param||');', 1, 1);
    ELSE
      v_new := regexp_replace(v_def, '\mbegin\M',
                 'begin'||chr(10)||'  PERFORM public.fn_reject_cross_tenant('||v_param||');', 1, 1, 'i');
    END IF;
    IF v_new = v_def THEN CONTINUE; END IF;
    EXECUTE v_new;
  END LOOP;
END $stepA$;

-- =====================================================================
-- (B) Object-keyed stragglers (no tenant param; guard on the object owner).
-- =====================================================================
DO $stepB$
DECLARE
  m jsonb := jsonb_build_object(
    'fn_assemble_real_product_market','(SELECT user_id FROM public.commerce_products WHERE id=p_candidate)',
    'fn_ci_concept_asset_integrity','(SELECT tenant_id FROM public.creative_concepts WHERE id=p_concept_id)',
    'fn_ci_design_family_gate','(SELECT tenant_id FROM public.creative_concepts WHERE id=p_concept_id)',
    'fn_dispatch_suppressed','p_tenant_id',
    'fn_media_launch_eligibility','(SELECT tenant_id FROM public.media_assets WHERE id=p_asset_id)',
    'fn_marketing_strategy_to_request','((p_strategy->>''tenant_id'')::uuid)'
  );
  k text; v_expr text; v_def text; v_new text; v_oids oid[]; v_lang name;
BEGIN
  FOR k IN SELECT jsonb_object_keys(m) LOOP
    v_expr := m->>k;
    SELECT array_agg(p.oid) INTO v_oids FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
      WHERE n.nspname='public' AND p.proname=k;
    IF v_oids IS NULL OR array_length(v_oids,1) <> 1 THEN CONTINUE; END IF;
    SELECT l.lanname INTO v_lang FROM pg_proc p JOIN pg_language l ON l.oid=p.prolang WHERE p.oid=v_oids[1];
    v_def := pg_get_functiondef(v_oids[1]);
    IF v_def ~ 'fn_reject_cross_tenant' THEN CONTINUE; END IF;
    IF v_lang = 'sql' THEN
      v_new := regexp_replace(v_def, '\$function\$', '$function$'||chr(10)||'  SELECT public.fn_reject_cross_tenant('||v_expr||');', 1, 1);
    ELSE
      v_new := regexp_replace(v_def, '\mbegin\M', 'begin'||chr(10)||'  PERFORM public.fn_reject_cross_tenant('||v_expr||');', 1, 1, 'i');
    END IF;
    IF v_new = v_def THEN CONTINUE; END IF;
    EXECUTE v_new;
  END LOOP;
END $stepB$;

-- =====================================================================
-- (C) SECURITY INVOKER PIA helpers that read product / verified-identity
--     rows by p_product_id with no owner filter. RLS applies (INVOKER),
--     but add the explicit owner guard as defense-in-depth. Null
--     p_product_id -> null claim -> passes (category-only path preserved).
-- =====================================================================
DO $stepC$
DECLARE
  r record; v_def text; v_new text;
  v_expr text := '(SELECT user_id FROM public.commerce_products WHERE id = p_product_id)';
BEGIN
  FOR r IN SELECT p.oid, p.proname FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
           WHERE n.nspname='public' AND p.proname IN ('fn_pia_geometry_sufficiency','fn_pia_identity_spec')
  LOOP
    v_def := pg_get_functiondef(r.oid);
    IF v_def ~ 'fn_reject_cross_tenant' THEN CONTINUE; END IF;
    v_new := regexp_replace(v_def, '\mbegin\M',
               'begin'||chr(10)||'  PERFORM public.fn_reject_cross_tenant('||v_expr||');', 1, 1, 'i');
    IF v_new = v_def THEN CONTINUE; END IF;
    EXECUTE v_new;
  END LOOP;
END $stepC$;

-- =====================================================================
-- (D) RES-5: founder/service gate on the supplier-asset commercial-reuse
--     recorder. supplier_product_assets is a GLOBAL catalogue (no tenant
--     column); recording commercial-reuse authorization is a privileged
--     policy write. fn_is_founder() returns true for founders AND for
--     service_role (auth.uid() null, role<>anon), false for anon and for
--     non-founder authenticated subscribers.
-- =====================================================================
DO $stepD$
DECLARE v_def text; v_new text; v_oid oid;
BEGIN
  SELECT p.oid INTO v_oid FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='fn_record_supplier_asset_commercial_reuse';
  IF v_oid IS NOT NULL THEN
    v_def := pg_get_functiondef(v_oid);
    IF v_def !~ 'fn_is_founder' THEN
      v_new := regexp_replace(v_def, '\mBEGIN\M',
        'BEGIN'||chr(10)||'  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object(''ok'',false,''error'',''forbidden_founder_or_service_only''); END IF;',
        1, 1);
      EXECUTE v_new;
    END IF;
  END IF;
END $stepD$;

-- =====================================================================
-- (E) Scope a platform-wide aggregate count to the caller.
--     fn_creative_production_capabilities.brand_dna_rows disclosed the
--     global member_business_dna row count to any subscriber.
-- =====================================================================
DO $stepE$
DECLARE v_def text; v_new text; v_oid oid;
BEGIN
  SELECT p.oid INTO v_oid FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='fn_creative_production_capabilities';
  IF v_oid IS NOT NULL THEN
    v_def := pg_get_functiondef(v_oid);
    IF v_def ~ 'member_business_dna;' THEN
      v_new := replace(v_def,
        'SELECT count(*) INTO v_brand FROM public.member_business_dna;',
        'SELECT count(*) INTO v_brand FROM public.member_business_dna WHERE user_id = auth.uid();');
      EXECUTE v_new;
    END IF;
  END IF;
END $stepE$;

-- =====================================================================
-- (F) Restrict a diagnostic probe to service_role / postgres.
-- =====================================================================
REVOKE EXECUTE ON FUNCTION public.fn_be253_delisted_probe_check() FROM anon, authenticated;

-- =====================================================================
-- Verification (run manually):
--   SELECT count(*) FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
--   WHERE n.nspname='public' AND p.prosrc ~ 'fn_reject_cross_tenant';   -- expect 131 SECDEF
-- Behavioural (per affected function): JWT caller whose auth.uid() <> the
-- object/tenant is rejected (42501); founder (owner) and service_role pass.
-- RES-5: non-founder authenticated -> forbidden_founder_or_service_only;
-- founder -> ok. PIA INVOKER pair: attacker BLOCKED, owner OK, service OK.
-- All verified live 2027-01-02.
-- =====================================================================
