-- STRATELOQ — BE388 FINAL (Unified Supplier Architecture acceptance). §3 adoption: carry verified supplier evidence.
-- Applied to production via authenticated apply_migration. No provider call here; $0.
--
-- DEMONSTRATED GAP (BE388-FINAL §3): fn_catalogue_adopt creates a TENANT_PRIVATE copy of a shared catalogue product
--   in the adopting customer's tenant, referencing the platform source product via extended->>'catalogue_source_product_id'.
--   But the genuinely EXACT_VARIANT_VERIFIED supplier binding + canonical economics live on the GLOBAL/platform source
--   product (commerce_cross_supplier_identity + commerce_concrete_supplier_resolution keyed tenant_id=global,
--   opportunity_product_id=source). fn_product_supplier_state and fn_resolve_supplier_economics are strictly tenant-scoped
--   (tenant_id = p_tenant, opportunity_product_id = p_product_id), and a customer correctly CANNOT read the global source
--   cross-tenant (verified: fn_product_supplier_state(member, 4f6ea36a) = PRODUCT_NOT_FOUND). So the adopted product
--   surfaced SUPPLIER_NOT_YET_VERIFIED — the customer lost the verified supplier evidence on adoption (a GPD.19 defect:
--   "retain canonical identity and verified supplier evidence").
--
-- FIX (reuse-first, tenant-pure, isolation-safe): on a genuine adoption, carry the platform-verified supplier identity
--   into the ADOPTER's OWN tenant by creating a tenant-scoped commerce_cross_supplier_identity row for the new product;
--   the existing mig_408 trigger (tg_cross_supplier_auto_materialize) then populates the adopter's own
--   commerce_concrete_supplier_resolution via fn_materialize_supplier_first_resolution. Both fn_product_supplier_state
--   and fn_resolve_supplier_economics then resolve tenant-pure (no cross-tenant read; each tenant owns its binding).
--   The official supplier URL (fn_resolve_cj_product_url, tenant-agnostic) resolves for the adopter once the founder
--   records it, so VERIFIED_SUPPLIER + the official link appear when (and only when) all gates pass.
--
-- STRICT ISOLATION + FAIL-CLOSED: the carry runs ONLY when (a) the source product is owned by the GLOBAL/platform
--   tenant (fn_global_intelligence_uid) — NEVER another customer's private product; (b) a currently-published,
--   non-withdrawn platform_catalogue row exists for (source, market) with display_derived_cleared source rights;
--   (c) the new product belongs to the adopting tenant; AND (d) the source carries a genuinely bound
--   EXACT_VARIANT_VERIFIED + variant_verified binding with a catalogued designated SKU. Any failure => nothing carried
--   (the product simply shows SUPPLIER_NOT_YET_VERIFIED, as before). No gate is weakened; the exact-check + recorded-URL
--   gates in fn_product_supplier_state are untouched; no GLOBAL_SAFE grant; no private seed record is exposed.

CREATE OR REPLACE FUNCTION public.fn_adopt_carry_supplier_binding(
  p_tenant uuid, p_new_product uuid, p_source_product uuid, p_market text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_global uuid := public.fn_global_intelligence_uid();
  v_ci record; v_sku text; v_vid text; v_attrs jsonb;
BEGIN
  IF p_tenant IS NULL OR p_new_product IS NULL OR p_source_product IS NULL OR v_mkt='' THEN
    RETURN jsonb_build_object('carried',false,'reason','missing_args'); END IF;
  -- (c) the new product must belong to the adopting tenant
  IF NOT EXISTS (SELECT 1 FROM public.commerce_products WHERE id=p_new_product AND user_id=p_tenant) THEN
    RETURN jsonb_build_object('carried',false,'reason','new_product_not_tenant'); END IF;
  -- (a) isolation: the source must be a PLATFORM/global-tenant product (never another customer's private product)
  IF NOT EXISTS (SELECT 1 FROM public.commerce_products WHERE id=p_source_product AND user_id=v_global) THEN
    RETURN jsonb_build_object('carried',false,'reason','source_not_platform'); END IF;
  -- (b) rights: a currently-published, non-withdrawn catalogue row with display-derived-cleared source rights
  IF NOT EXISTS (
    SELECT 1 FROM public.platform_catalogue pc
    JOIN public.catalogue_source_rights r ON r.source_provider=pc.source_provider
    WHERE pc.source_product_id=p_source_product AND pc.market=v_mkt AND pc.withdrawn_at IS NULL
      AND coalesce(r.display_derived_cleared,false)=true) THEN
    RETURN jsonb_build_object('carried',false,'reason','not_published_or_rights_not_cleared'); END IF;
  -- (d) a genuinely bound EXACT_VARIANT_VERIFIED + variant-verified binding on the GLOBAL source
  SELECT * INTO v_ci FROM public.commerce_cross_supplier_identity
    WHERE tenant_id=v_global AND opportunity_product_id=p_source_product AND market=v_mkt
      AND coalesce(bound,false)=true AND upper(coalesce(identity_tier,''))='EXACT_VARIANT_VERIFIED'
      AND coalesce(variant_verified,false)=true
    ORDER BY updated_at DESC NULLS LAST, created_at DESC NULLS LAST LIMIT 1;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('carried',false,'reason','no_exact_source_binding'); END IF;
  -- designated variant on the source product (needed by the materializer)
  SELECT extended->>'selected_variant_sku', extended->>'selected_variant_vid', extended->'required_variant_attributes'
    INTO v_sku, v_vid, v_attrs
    FROM public.commerce_products WHERE id=p_source_product AND user_id=v_global;
  IF v_sku IS NULL OR btrim(v_sku)='' THEN
    RETURN jsonb_build_object('carried',false,'reason','source_has_no_designated_sku'); END IF;

  -- carry the designated variant + the authoritative supplier reference onto the adopter's new product.
  -- The supplier_ref (match_method='authoritative') lets fn_cross_supplier_exact_variant_check resolve STEP-1
  -- authoritative product identity via AUTHORITATIVE_SUPPLIER_REF (the adopted copy's product_identity is
  -- 'catalogue:<id>', not the CJ-native identity). This is a faithful record of the platform's genuine
  -- EXACT_VARIANT_VERIFIED finding; the exact-check STILL re-verifies the fresh variant catalogue, the designated
  -- variant and the required attributes, and the official-URL gate still applies for VERIFIED_SUPPLIER.
  UPDATE public.commerce_products
     SET extended = coalesce(extended,'{}'::jsonb)
                    || jsonb_build_object('selected_variant_sku', v_sku,
                                          'selected_variant_vid', v_vid,
                                          'required_variant_attributes', coalesce(v_attrs,'[]'::jsonb),
                                          'supplier_refs', jsonb_build_array(jsonb_build_object(
                                            'source', v_ci.source,
                                            'source_product_id', v_ci.supplier_product_id,
                                            'match_method', 'authoritative',
                                            'basis', 'platform_catalogue_adoption_carry')))
   WHERE id=p_new_product AND user_id=p_tenant;

  -- carry the supplier identity into the ADOPTER's own tenant (rights-safe supplier identity only; the trigger
  -- mig_408 then materialises the adopter's own concrete_resolution). Idempotent on the unique key.
  INSERT INTO public.commerce_cross_supplier_identity(
    tenant_id, opportunity_product_id, market, source, supplier_product_id, identity_tier, confidence,
    bound, variant_verified, product_form_match, concept_corroborated,
    corresponding_variant_count, total_variant_count, variant_classifications, provenance)
  VALUES (
    p_tenant, p_new_product, v_mkt, v_ci.source, v_ci.supplier_product_id, 'EXACT_VARIANT_VERIFIED', v_ci.confidence,
    true, true, v_ci.product_form_match, v_ci.concept_corroborated,
    v_ci.corresponding_variant_count, v_ci.total_variant_count, v_ci.variant_classifications,
    jsonb_build_object('origin','CATALOGUE_ADOPTION_CARRY','carried_from_source',p_source_product,
      'note','Platform-verified EXACT_VARIANT_VERIFIED supplier identity carried into the adopting tenant on catalogue adoption; strict exact-check + founder-recorded-URL gates still apply downstream.',
      'carried_at',now()))
  ON CONFLICT (tenant_id, opportunity_product_id, market, source, supplier_product_id) DO UPDATE SET
    identity_tier=excluded.identity_tier, confidence=excluded.confidence, bound=true, variant_verified=true,
    provenance=excluded.provenance, updated_at=now();

  RETURN jsonb_build_object('carried',true,'market',v_mkt,'source',v_ci.source,
    'supplier_product_id',v_ci.supplier_product_id,'selected_sku',v_sku,
    'note','Supplier identity carried into the adopting tenant; the mig_408 trigger materialises the adopter''s concrete_resolution so supplier-state + economics resolve tenant-pure.',
    'contract','pulse_adopt_carry_supplier_binding_v1');
END; $function$;

-- Wire the carry into fn_catalogue_adopt (reuse; only on a fresh adopt). Everything else is unchanged.
CREATE OR REPLACE FUNCTION public.fn_catalogue_adopt(p_catalogue_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_uid uuid := auth.uid(); v_active boolean; c public.platform_catalogue%rowtype; v_existing uuid; v_pid uuid; v_cleared boolean; v_carry jsonb;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  SELECT public.fn_entitlement_active(status,current_period_end) INTO v_active FROM public.account_entitlement WHERE auth_user_id=v_uid;
  IF coalesce(v_active,false) IS NOT TRUE THEN RETURN jsonb_build_object('status','not_entitled'); END IF;
  SELECT * INTO c FROM public.platform_catalogue WHERE id=p_catalogue_id AND withdrawn_at IS NULL;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','not_found_or_withdrawn'); END IF;
  -- read-time rights gate: cannot adopt a product whose source display rights are no longer cleared
  SELECT display_derived_cleared INTO v_cleared FROM public.catalogue_source_rights WHERE source_provider=c.source_provider;
  IF coalesce(v_cleared,false) IS NOT TRUE THEN RETURN jsonb_build_object('status','rights_revoked','note','source display rights no longer cleared; cannot adopt'); END IF;
  SELECT id INTO v_existing FROM public.commerce_products
    WHERE user_id=v_uid AND extended->>'catalogue_source_id'=p_catalogue_id::text LIMIT 1;
  IF v_existing IS NOT NULL THEN
    RETURN jsonb_build_object('status','ok','product_id',v_existing,'market',c.market,'adopted',false,'contract','platform_catalogue_adopt_v1'); END IF;
  INSERT INTO public.commerce_products(id,user_id,product_identity,identity_basis,title,provenance,product_role,visibility,extended,price_currency,first_observed_at,last_observed_at)
  VALUES (gen_random_uuid(), v_uid, 'catalogue:'||p_catalogue_id::text, 'platform_id', c.title,
    jsonb_build_object('src','platform_catalogue','catalogue_id',p_catalogue_id,'source_provider',c.source_provider),
    'candidate','TENANT_PRIVATE',
    jsonb_build_object('catalogue_source_id',p_catalogue_id::text,'catalogue_source_product_id',c.source_product_id::text,'market',c.market,'source_provider',c.source_provider,'platform_catalogue',true,'category',c.category),
    c.currency, now(), now())
  RETURNING id INTO v_pid;
  -- BE388 FINAL: carry the platform-verified supplier binding into the adopter's own tenant (tenant-pure; isolation-safe).
  -- Fail-safe: if nothing can be carried (not platform-owned, not published, or no exact binding), the product simply
  -- shows SUPPLIER_NOT_YET_VERIFIED. Never raises; a carry failure must not fail the adoption.
  BEGIN
    v_carry := public.fn_adopt_carry_supplier_binding(v_uid, v_pid, c.source_product_id, c.market);
  EXCEPTION WHEN OTHERS THEN v_carry := jsonb_build_object('carried',false,'reason','carry_exception'); END;
  RETURN jsonb_build_object('status','ok','product_id',v_pid,'market',c.market,'adopted',true,
    'supplier_binding_carried', coalesce((v_carry->>'carried')::boolean,false), 'supplier_carry', v_carry,
    'note','account-specific private working copy of a shared catalogue product; approved fields only; source identity preserved; verified supplier evidence carried tenant-pure when available; usable by Save and optional customer research',
    'contract','platform_catalogue_adopt_v2');
END; $function$;

-- Self-contained selftest (no impersonation; creates + cleans up a disposable test tenant/product).
-- Proves: (1) fail-closed for a non-platform source; (2) the positive path carries the lens-clip binding so the adopted
-- product resolves POTENTIAL_SUPPLIER_NOT_VERIFIED (exact verified; official URL pending) tenant-pure.
CREATE OR REPLACE FUNCTION public.fn_adopt_carry_supplier_binding_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  c jsonb := '[]'::jsonb; r jsonb; v_pass int:=0; v_fail int:=0;
  v_test_tenant uuid := '00000000-0000-4000-8000-0000000009ad';  -- disposable test tenant (not a real auth user)
  v_test_prod uuid := gen_random_uuid();
  v_src uuid := '4f6ea36a-9b26-45f8-813f-56af57edf057';  -- platform lens-clip source
  v_state text; v_reason text;
BEGIN
  -- fixture: a disposable adopted-shape product in the test tenant
  INSERT INTO public.commerce_products(id,user_id,product_identity,identity_basis,title,provenance,product_role,visibility,extended,first_observed_at,last_observed_at)
  VALUES (v_test_prod, v_test_tenant, 'catalogue:selftest-'||v_test_prod::text, 'platform_id', 'SELFTEST adopt carry',
    jsonb_build_object('src','platform_catalogue'),'candidate','TENANT_PRIVATE',
    jsonb_build_object('catalogue_source_product_id',v_src::text,'market','US','source_provider','CJ','platform_catalogue',true),
    now(), now());

  -- (1) fail-closed: a non-platform source id must NOT carry
  r := public.fn_adopt_carry_supplier_binding(v_test_tenant, v_test_prod, gen_random_uuid(), 'US');
  c := c || jsonb_build_object('check','NON_PLATFORM_SOURCE_REFUSED','ok',(r->>'carried')='false' AND (r->>'reason')='source_not_platform');

  -- (2) positive: carry the real platform binding, then the adopted product resolves tenant-pure
  r := public.fn_adopt_carry_supplier_binding(v_test_tenant, v_test_prod, v_src, 'US');
  v_state := public.fn_product_supplier_state(v_test_tenant, v_test_prod, 'US')->>'state';
  v_reason := public.fn_product_supplier_state(v_test_tenant, v_test_prod, 'US')->'candidate'->>'reason';
  c := c || jsonb_build_object('check','CARRY_AND_RESOLVE','ok',
        (r->>'carried')='true'
        AND v_state='POTENTIAL_SUPPLIER_NOT_VERIFIED'
        AND v_reason='verified_identity_link_pending',
        'detail', jsonb_build_object('carried',r->>'carried','state',v_state,'reason',v_reason));

  -- cleanup (order: concrete_resolution -> cross_identity -> product)
  DELETE FROM public.commerce_concrete_supplier_resolution WHERE tenant_id=v_test_tenant AND opportunity_product_id=v_test_prod;
  DELETE FROM public.commerce_cross_supplier_identity WHERE tenant_id=v_test_tenant AND opportunity_product_id=v_test_prod;
  DELETE FROM public.commerce_products WHERE id=v_test_prod AND user_id=v_test_tenant;

  SELECT count(*) FILTER (WHERE (x->>'ok')::boolean), count(*) FILTER (WHERE NOT (x->>'ok')::boolean)
    INTO v_pass, v_fail FROM jsonb_array_elements(c) x;
  RETURN jsonb_build_object('ok', v_fail=0, 'passed', v_pass, 'failed', v_fail, 'checks', c,
    'note','Adoption carries the platform-verified EXACT_VARIANT_VERIFIED supplier identity into the adopter''s own tenant (tenant-pure; isolation-safe); the mig_408 trigger materialises their concrete_resolution so supplier-state + economics resolve for the adopted product. Official-URL + exact gates unchanged.',
    'contract','pulse_adopt_carry_supplier_binding_selftest_v1');
END; $function$;
