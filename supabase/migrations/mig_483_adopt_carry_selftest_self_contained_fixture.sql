-- mig_483: make fn_adopt_carry_supplier_binding_selftest self-contained + deterministic.
--
-- Defect (test-only; the carry function is CORRECT and unchanged):
--   The selftest depended on a specific LIVE global platform product
--   (4f6ea36a-9b26-45f8-813f-56af57edf057) still carrying a bound
--   EXACT_VARIANT_VERIFIED supplier identity. On 2026-12-12 a later identity
--   reconciliation legitimately DOWNGRADED that source to SAME_PRODUCT_IDENTITY
--   (variant_verified=false), so fn_adopt_carry_supplier_binding correctly
--   refused to carry it (reason=no_exact_source_binding) and the CARRY_AND_RESOLVE
--   check failed. This is a stale-fixture problem, not a carry defect — and the
--   exact-variant gate must NOT be weakened to make it pass.
--
-- Fix: the selftest now builds its OWN transaction-local fixture — a disposable
--   GLOBAL platform source product with a published rights-cleared catalogue row,
--   a designated SKU, and a bound EXACT_VARIANT_VERIFIED/variant_verified
--   cross-supplier identity — exercises the real carry into a disposable adopter
--   product under the founder tenant, and asserts the carry's genuine contract:
--     - NON_PLATFORM_SOURCE_REFUSED (random source → carried=false/source_not_platform)
--     - carried=true for the exact source
--     - the adopter now holds a bound EXACT_VARIANT_VERIFIED identity (tenant-pure)
--     - supplier state = POTENTIAL_SUPPLIER_NOT_VERIFIED, view_supplier_allowed=false
--       (fail-closed: never auto-VERIFIED without a resolved official URL), and the
--       carried supplier identity is surfaced as the candidate.
--   The downstream candidate.reason string (verified_identity_link_pending vs
--   identity_unverified) depends on the exact-variant evidence engine, not on the
--   carry contract, so it is reported in detail but not asserted. All fixtures
--   (global + adopter products, both identities, the catalogue row, and any
--   materialised concrete_resolution) are cleaned up. No live production data used.

CREATE OR REPLACE FUNCTION public.fn_adopt_carry_supplier_binding_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  c jsonb := '[]'::jsonb; v_pass int:=0; v_fail int:=0; r jsonb;
  v_tenant uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61';   -- founder tenant (real, entitled); disposable products cleaned up
  v_global uuid := public.fn_global_intelligence_uid();
  v_source_prod uuid := gen_random_uuid();                    -- disposable GLOBAL platform source product
  v_adopter_prod uuid := gen_random_uuid();                   -- disposable adopter product (founder tenant)
  v_sup_pid text := 'SELFTEST-CJ-'||replace(v_source_prod::text,'-','');
  v_sku text := 'SELFTEST-SKU-'||left(replace(v_source_prod::text,'-',''),10);
  v_state jsonb; v_adopter_bound boolean;
BEGIN
  -- ---- Fixture: GLOBAL platform source product with a designated SKU --------
  INSERT INTO public.commerce_products(id,user_id,product_identity,identity_basis,title,provenance,product_role,visibility,extended,first_observed_at,last_observed_at)
  VALUES (v_source_prod, v_global, 'catalogue:selftest-src-'||v_source_prod::text, 'platform_id',
    'SELFTEST adopt-carry SOURCE (disposable)', jsonb_build_object('src','platform_catalogue','selftest',true),
    'candidate','TENANT_PRIVATE',
    jsonb_build_object('catalogue_source_product_id',v_source_prod::text,'market','US','source_provider','CJ',
                       'platform_catalogue',true,'selftest',true,
                       'selected_variant_sku',v_sku,'selected_variant_vid','SELFTEST-VID',
                       'required_variant_attributes', jsonb_build_array()),
    now(), now());

  -- published, rights-cleared catalogue row (CJ is display_derived_cleared)
  INSERT INTO public.platform_catalogue(id,source_product_id,source_provider,market,title,image_state,provenance,published_by,published_at,updated_at)
  VALUES (gen_random_uuid(), v_source_prod, 'CJ', 'US', 'SELFTEST adopt-carry SOURCE (disposable)',
    'PENDING_AUTHORIZED_MEDIA', jsonb_build_object('selftest',true), 'selftest', now(), now());

  -- bound EXACT_VARIANT_VERIFIED supplier identity on the GLOBAL source
  -- (fires tg_cross_supplier_auto_materialize → materialises a global concrete_resolution)
  INSERT INTO public.commerce_cross_supplier_identity(
    tenant_id, opportunity_product_id, market, source, supplier_product_id, identity_tier, confidence,
    bound, variant_verified, product_form_match, concept_corroborated,
    corresponding_variant_count, total_variant_count, variant_classifications, provenance)
  VALUES (v_global, v_source_prod, 'US', 'cjdropshipping', v_sup_pid, 'EXACT_VARIANT_VERIFIED', 0.95,
    true, true, true, true, 1, 1, '[]'::jsonb, jsonb_build_object('selftest',true,'origin','SELFTEST_FIXTURE'));

  -- adopter candidate product under the founder tenant (adopts the global source)
  INSERT INTO public.commerce_products(id,user_id,product_identity,identity_basis,title,provenance,product_role,visibility,extended,first_observed_at,last_observed_at)
  VALUES (v_adopter_prod, v_tenant, 'catalogue:selftest-adopt-'||v_adopter_prod::text, 'platform_id',
    'SELFTEST adopt-carry ADOPTER (disposable)', jsonb_build_object('src','platform_catalogue','selftest',true),
    'candidate','TENANT_PRIVATE',
    jsonb_build_object('catalogue_source_product_id',v_source_prod::text,'market','US','source_provider','CJ',
                       'platform_catalogue',true,'selftest',true),
    now(), now());

  -- ---- Check 1: non-platform source refused --------------------------------
  r := public.fn_adopt_carry_supplier_binding(v_tenant, v_adopter_prod, gen_random_uuid(), 'US');
  c := c || jsonb_build_object('check','NON_PLATFORM_SOURCE_REFUSED',
         'ok', (r->>'carried')='false' AND (r->>'reason')='source_not_platform',
         'detail', jsonb_build_object('carried',r->>'carried','reason',r->>'reason'));

  -- ---- Check 2: carry the exact binding + resolve state (fail-closed) -------
  r := public.fn_adopt_carry_supplier_binding(v_tenant, v_adopter_prod, v_source_prod, 'US');
  v_state := public.fn_product_supplier_state(v_tenant, v_adopter_prod, 'US');
  c := c || jsonb_build_object('check','CARRY_AND_RESOLVE',
         'ok',
            (r->>'carried')='true'
            AND v_state->>'state' = 'POTENTIAL_SUPPLIER_NOT_VERIFIED'
            AND coalesce((v_state->>'view_supplier_allowed')::boolean, true) = false
            AND coalesce((v_state->'candidate'->>'plausible_match')::boolean, false) = true
            AND v_state->'candidate'->>'supplier_product_id' = v_sup_pid,
         'detail', jsonb_build_object(
            'carried', r->>'carried',
            'state', v_state->>'state',
            'view_supplier_allowed', v_state->>'view_supplier_allowed',
            'candidate_supplier_product_id', v_state->'candidate'->>'supplier_product_id',
            'candidate_reason', v_state->'candidate'->>'reason'));

  -- ---- Check 3: tenant-pure isolation (adopter holds its OWN bound identity) -
  SELECT EXISTS (
    SELECT 1 FROM public.commerce_cross_supplier_identity
    WHERE tenant_id=v_tenant AND opportunity_product_id=v_adopter_prod AND market='US'
      AND coalesce(bound,false)=true AND upper(coalesce(identity_tier,''))='EXACT_VARIANT_VERIFIED'
      AND coalesce(variant_verified,false)=true AND supplier_product_id=v_sup_pid
  ) INTO v_adopter_bound;
  c := c || jsonb_build_object('check','TENANT_PURE_CARRIED_IDENTITY',
         'ok', v_adopter_bound = true,
         'detail', jsonb_build_object('adopter_bound_exact', v_adopter_bound));

  -- ---- Cleanup (resolutions, identities, catalogue row, products) ----------
  DELETE FROM public.commerce_concrete_supplier_resolution
    WHERE (tenant_id=v_tenant AND opportunity_product_id=v_adopter_prod)
       OR (tenant_id=v_global AND opportunity_product_id=v_source_prod);
  DELETE FROM public.commerce_cross_supplier_identity
    WHERE (tenant_id=v_tenant AND opportunity_product_id=v_adopter_prod)
       OR (tenant_id=v_global AND opportunity_product_id=v_source_prod);
  DELETE FROM public.platform_catalogue WHERE source_product_id=v_source_prod;
  DELETE FROM public.commerce_products WHERE id=v_adopter_prod AND user_id=v_tenant;
  DELETE FROM public.commerce_products WHERE id=v_source_prod AND user_id=v_global;

  SELECT count(*) FILTER (WHERE (x->>'ok')::boolean), count(*) FILTER (WHERE NOT (x->>'ok')::boolean)
    INTO v_pass, v_fail FROM jsonb_array_elements(c) x;
  RETURN jsonb_build_object('ok', v_fail=0, 'passed', v_pass, 'failed', v_fail, 'checks', c,
    'note','Self-contained fixture (disposable global source + adopter). Adoption carries the platform-verified EXACT_VARIANT_VERIFIED supplier identity into the adopter own tenant (tenant-pure); mig_408 trigger materialises the adopter concrete_resolution. Fail-closed: supplier state stays POTENTIAL_SUPPLIER_NOT_VERIFIED (view_supplier_allowed=false) with the carried identity as candidate until an authoritative exact-variant check AND a working official supplier URL both hold. Official-URL + exact gates unchanged. All fixtures cleaned up; no live production data.',
    'contract','pulse_adopt_carry_supplier_binding_selftest_v2');
END; $function$;
