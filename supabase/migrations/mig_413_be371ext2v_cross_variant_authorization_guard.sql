-- BE371-EXT2v — Cross-variant authorization guard (hardening of fn_variant_generation_eligibility).
--
-- Requirement: "an authorized reference for one variant cannot authorize another variant incorrectly."
-- The authorised generative reference (fn_resolve_authorised_ai_reference) is resolved at the PRODUCT
-- level. For a MULTI-variant product that reference is ambiguous (which variant does the owned image
-- depict?), so it must NOT auto-authorize any specific variant. Only:
--   * a single-variant product's bound variant (the product-level reference unambiguously = that one
--     variant), or
--   * a variant explicitly cleared per-variant (eligibility_state='ELIGIBLE', e.g. a per-variant owned
--     asset recorded via fn_record_imported_variant)
-- is generation-eligible. Everything else fails closed. Non-bound variants were already protected;
-- this additionally blocks the bound variant of a multi-variant product from an ambiguous product ref.

CREATE OR REPLACE FUNCTION public.fn_variant_generation_eligibility_for(
  p_tenant uuid, p_product_id uuid, p_market text, p_supplier text, p_variant_sku text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_owner uuid; v_mkt text := upper(btrim(coalesce(p_market,''))); v_canon text;
  v_found boolean := false; v_variant_elig text := NULL; v_is_bound boolean := false;
  v_is_multi boolean := false; v_has_ref boolean; v_ref jsonb; v_res record; v_eligible boolean;
BEGIN
  IF p_tenant IS NULL THEN RETURN jsonb_build_object('ok',false,'eligible',false,'reason','unauthenticated'); END IF;
  IF v_mkt='' THEN v_mkt:='US'; END IF;
  IF nullif(btrim(coalesce(p_variant_sku,'')),'') IS NULL THEN
    RETURN jsonb_build_object('ok',false,'eligible',false,'reason','variant_sku_required'); END IF;
  SELECT user_id INTO v_owner FROM public.commerce_products WHERE id=p_product_id;
  IF v_owner IS NULL THEN RETURN jsonb_build_object('ok',false,'eligible',false,'reason','product_not_found'); END IF;
  IF v_owner <> p_tenant THEN RETURN jsonb_build_object('ok',false,'eligible',false,'reason','cross_tenant_rejected'); END IF;
  v_canon := public.fn_supplier_provider_canon(coalesce(p_supplier,''));

  -- How many variants does this product carry (this market/tenant)? >1 => a product-level reference is ambiguous.
  SELECT count(*) > 1 INTO v_is_multi FROM public.commerce_product_variants
    WHERE tenant_id=p_tenant AND product_id=p_product_id AND market=v_mkt;

  -- Is this a genuine variant of THIS product? Imported store first, then the bound concrete resolution.
  SELECT eligibility_state, coalesce(bound,false) INTO v_variant_elig, v_is_bound
    FROM public.commerce_product_variants
    WHERE tenant_id=p_tenant AND product_id=p_product_id AND market=v_mkt AND variant_sku=p_variant_sku
      AND (p_supplier IS NULL OR supplier=v_canon) LIMIT 1;
  IF FOUND THEN v_found := true; END IF;
  IF NOT v_found THEN
    SELECT * INTO v_res FROM public.commerce_concrete_supplier_resolution
      WHERE tenant_id=p_tenant AND opportunity_product_id=p_product_id AND market=v_mkt
        AND selected_sku=p_variant_sku ORDER BY bound DESC NULLS LAST LIMIT 1;
    IF FOUND THEN v_found := true; v_variant_elig := 'BOUND'; v_is_bound := true; END IF;
  END IF;

  v_ref := public.fn_resolve_authorised_ai_reference(p_tenant, p_product_id, v_mkt);
  v_has_ref := (v_ref->>'status') = 'AUTHORISED_REFERENCE_AVAILABLE';

  -- Fail-closed eligibility. A product-level reference authorizes a specific variant ONLY when the
  -- product is single-variant (unambiguous) for its bound variant, OR the variant is explicitly cleared.
  v_eligible := v_found AND v_has_ref AND (
       upper(coalesce(v_variant_elig,'')) = 'ELIGIBLE'
    OR (v_is_bound AND NOT v_is_multi));

  RETURN jsonb_build_object(
    'ok', true, 'variant_found', v_found, 'variant_eligibility', v_variant_elig,
    'is_bound', v_is_bound, 'is_multi_variant', v_is_multi, 'has_authorised_reference', v_has_ref,
    'eligible', v_eligible,
    'reason', CASE
      WHEN NOT v_found THEN 'variant_not_found_for_product'
      WHEN NOT v_has_ref THEN 'no_authorised_reference'
      WHEN v_is_multi AND upper(coalesce(v_variant_elig,'')) <> 'ELIGIBLE'
        THEN 'multi_variant_requires_per_variant_rights'
      WHEN NOT (upper(coalesce(v_variant_elig,''))='ELIGIBLE' OR v_is_bound)
        THEN 'variant_rights_pending'
      ELSE 'eligible' END,
    'note','A product-level authorised reference cannot authorize a specific variant of a multi-variant product; per-variant clearance (eligibility_state=ELIGIBLE) or a single-variant product is required.',
    'contract','pulse_variant_generation_eligibility_v2');
END; $$;

-- Cross-authorization selftest (explicitly-labelled fixtures; founder tenant; full cleanup).
CREATE OR REPLACE FUNCTION public.fn_variant_cross_authorization_selftest()
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_tenant uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61';
  v_single uuid; v_multi uuid; v_sp1 text := 'XVAR-S-'||substr(gen_random_uuid()::text,1,8);
  v_sp2 text := 'XVAR-M-'||substr(gen_random_uuid()::text,1,8);
  v_checks jsonb := '[]'::jsonb; v_pass int := 0; v_total int := 0; v_ok boolean; v_e jsonb;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.users WHERE id=v_tenant) THEN
    RETURN jsonb_build_object('ok',false,'error','founder_tenant_missing'); END IF;

  -- ---- single-variant product with an owned reference ----
  INSERT INTO public.commerce_products(user_id,title,category,source_store,extended,product_identity,identity_basis,provenance,product_role,visibility)
    VALUES (v_tenant,'XVAR single','selftest','selftest','{"selftest":true}'::jsonb,'selftest:xvar-s:'||gen_random_uuid()::text,'platform_id','{"selftest":true}'::jsonb,'own','TENANT_PRIVATE') RETURNING id INTO v_single;
  INSERT INTO public.commerce_supplier_products(source,source_product_id,supplier_enrichment)
    VALUES ('cjdropshipping',v_sp1, jsonb_build_object('variant_catalog', jsonb_build_array(jsonb_build_object('key','Black','sku','XS-BLACK','vid','XSV1'))));
  INSERT INTO public.commerce_concrete_supplier_resolution(tenant_id,opportunity_product_id,market,concrete_identity,concrete_state,match_spec,identity_result,selected_supplier,selected_supplier_product_id,selected_sku,selected_variant,bound,bound_at,is_fixture)
    VALUES (v_tenant,v_single,'US','{"selftest":true}'::jsonb,'CONCRETE_RESOLVED','{"selftest":true}'::jsonb,'EXACT_VARIANT_VERIFIED','cjdropshipping',v_sp1,'XS-BLACK',jsonb_build_object('key','Black','sku','XS-BLACK','vid','XSV1'),true,now(),false);
  INSERT INTO public.product_image_assets(product_id,image_url,source_provider,rights_state,provenance,is_fixture)
    VALUES (v_single,'https://example.invalid/owned.png','CUSTOMER_UPLOAD','CUSTOMER_OWNED','{"rights_confirmed":"true"}'::jsonb,false);
  PERFORM public.fn_ingest_supplier_variants_for_resolution(v_tenant,v_single,'US');
  v_e := public.fn_variant_generation_eligibility_for(v_tenant,v_single,'US','cjdropshipping','XS-BLACK');
  v_total:=v_total+1; v_ok := ((v_e->>'eligible')='true' AND (v_e->>'has_authorised_reference')='true' AND (v_e->>'is_multi_variant')='false');
  IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks:=v_checks||jsonb_build_object('check','SINGLE_VARIANT_BOUND_ELIGIBLE_WITH_REF','ok',v_ok,'reason',v_e->>'reason');

  -- ---- multi-variant product with an owned (ambiguous) reference ----
  INSERT INTO public.commerce_products(user_id,title,category,source_store,extended,product_identity,identity_basis,provenance,product_role,visibility)
    VALUES (v_tenant,'XVAR multi','selftest','selftest','{"selftest":true}'::jsonb,'selftest:xvar-m:'||gen_random_uuid()::text,'platform_id','{"selftest":true}'::jsonb,'own','TENANT_PRIVATE') RETURNING id INTO v_multi;
  INSERT INTO public.commerce_supplier_products(source,source_product_id,supplier_enrichment)
    VALUES ('cjdropshipping',v_sp2, jsonb_build_object('variant_catalog', jsonb_build_array(
      jsonb_build_object('key','Black','sku','XM-BLACK','vid','XMV1'),
      jsonb_build_object('key','Red','sku','XM-RED','vid','XMV2'),
      jsonb_build_object('key','Gold','sku','XM-GOLD','vid','XMV3'))));
  INSERT INTO public.commerce_concrete_supplier_resolution(tenant_id,opportunity_product_id,market,concrete_identity,concrete_state,match_spec,identity_result,selected_supplier,selected_supplier_product_id,selected_sku,selected_variant,bound,bound_at,is_fixture)
    VALUES (v_tenant,v_multi,'US','{"selftest":true}'::jsonb,'CONCRETE_RESOLVED','{"selftest":true}'::jsonb,'EXACT_VARIANT_VERIFIED','cjdropshipping',v_sp2,'XM-BLACK',jsonb_build_object('key','Black','sku','XM-BLACK','vid','XMV1'),true,now(),false);
  INSERT INTO public.product_image_assets(product_id,image_url,source_provider,rights_state,provenance,is_fixture)
    VALUES (v_multi,'https://example.invalid/owned.png','CUSTOMER_UPLOAD','CUSTOMER_OWNED','{"rights_confirmed":"true"}'::jsonb,false);
  PERFORM public.fn_ingest_supplier_variants_for_resolution(v_tenant,v_multi,'US');

  -- bound variant of a MULTI-variant product must NOT be authorized by the ambiguous product ref
  v_e := public.fn_variant_generation_eligibility_for(v_tenant,v_multi,'US','cjdropshipping','XM-BLACK');
  v_total:=v_total+1; v_ok := ((v_e->>'eligible')='false' AND (v_e->>'reason')='multi_variant_requires_per_variant_rights' AND (v_e->>'has_authorised_reference')='true');
  IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks:=v_checks||jsonb_build_object('check','MULTI_VARIANT_BOUND_NOT_AUTHORIZED_BY_PRODUCT_REF','ok',v_ok,'reason',v_e->>'reason');

  -- a different (non-bound) variant also not authorized
  v_e := public.fn_variant_generation_eligibility_for(v_tenant,v_multi,'US','cjdropshipping','XM-GOLD');
  v_total:=v_total+1; v_ok := ((v_e->>'eligible')='false');
  IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks:=v_checks||jsonb_build_object('check','MULTI_VARIANT_OTHER_NOT_AUTHORIZED','ok',v_ok,'reason',v_e->>'reason');

  -- grant per-variant clearance to RED only; RED becomes eligible, GOLD stays blocked (no cross-authorization)
  UPDATE public.commerce_product_variants SET eligibility_state='ELIGIBLE'
    WHERE tenant_id=v_tenant AND product_id=v_multi AND variant_sku='XM-RED';
  v_e := public.fn_variant_generation_eligibility_for(v_tenant,v_multi,'US','cjdropshipping','XM-RED');
  v_total:=v_total+1; v_ok := ((v_e->>'eligible')='true' AND (v_e->>'reason')='eligible');
  IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks:=v_checks||jsonb_build_object('check','PER_VARIANT_CLEARED_RED_ELIGIBLE','ok',v_ok,'reason',v_e->>'reason');
  v_e := public.fn_variant_generation_eligibility_for(v_tenant,v_multi,'US','cjdropshipping','XM-GOLD');
  v_total:=v_total+1; v_ok := ((v_e->>'eligible')='false');
  IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks:=v_checks||jsonb_build_object('check','RED_CLEARANCE_DOES_NOT_AUTHORIZE_GOLD','ok',v_ok,'reason',v_e->>'reason');

  -- cleanup
  DELETE FROM public.commerce_product_variants WHERE product_id IN (v_single,v_multi);
  DELETE FROM public.commerce_concrete_supplier_resolution WHERE opportunity_product_id IN (v_single,v_multi);
  DELETE FROM public.product_image_assets WHERE product_id IN (v_single,v_multi);
  DELETE FROM public.commerce_supplier_products WHERE source='cjdropshipping' AND source_product_id IN (v_sp1,v_sp2);
  DELETE FROM public.commerce_products WHERE id IN (v_single,v_multi) AND user_id=v_tenant;

  RETURN jsonb_build_object('ok',(v_pass=v_total),'passed',v_pass,'total',v_total,'checks',v_checks,
    'note','Demonstrates: single-variant bound eligible with an owned reference; a product-level reference never authorizes a specific variant of a multi-variant product; per-variant clearance authorizes only that variant (no cross-variant authorization). Fixtures cleaned up.',
    'contract','pulse_variant_cross_authorization_selftest_v1');
END; $$;
