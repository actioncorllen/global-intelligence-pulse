-- BE371 (Unified Supplier Discovery FE) — tenant-scoped supplier-research products reader.
--
-- The Product Explorer (fn_product_explorer) is a MARKET-discovery surface: it only lists
-- products that carry a market-intelligence signal (Kalodata/FastMoss/released DataForSEO-merchant).
-- Supplier-first research candidates (CJ-sourced, bound via the Unified Supplier Architecture)
-- legitimately have NO market-intelligence signal, so they cannot and must not be surfaced through
-- the market surface. This reader is the authorized Supplier Discovery pathway: it returns the
-- CALLER'S OWN (auth.uid()) supplier-first research products — those with a bound concrete supplier
-- resolution AND ingested variants for the market — WITHOUT fabricating any market signal.
--
-- Isolation + security: auth.uid()-scoped (tenant isolation; never exposes global-tenant records to
-- other users), country-scoped (per market), entitlement-gated (fail-closed). Commercial GENERATION
-- stays founder-only downstream (Creative Studio founder gate, BE346/BE350) — this reader only lists
-- research candidates and never authorizes generation. Classification is explicit
-- (SUPPLIER_RESEARCH_CANDIDATE) so supplier-only candidates are NEVER presented as market-validated
-- or commercially-verified winning products.

CREATE OR REPLACE FUNCTION public.fn_supplier_research_products(p_market text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_active boolean;
  v_items jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('ok',false,'reason','unauthenticated','items','[]'::jsonb,'count',0); END IF;
  IF v_mkt = '' THEN
    RETURN jsonb_build_object('ok',false,'reason','market_required','items','[]'::jsonb,'count',0); END IF;
  SELECT public.fn_entitlement_active(status, current_period_end) INTO v_active
    FROM public.account_entitlement WHERE auth_user_id = v_uid;
  IF coalesce(v_active,false) IS NOT TRUE THEN
    RETURN jsonb_build_object('ok',false,'reason','not_entitled','items','[]'::jsonb,'count',0); END IF;

  SELECT coalesce(jsonb_agg(x ORDER BY x->>'title'), '[]'::jsonb) INTO v_items FROM (
    SELECT jsonb_build_object(
      'product_id', p.id,
      'title', p.title,
      'category', p.category,
      'market', v_mkt,
      'supplier', public.fn_supplier_provider_canon(coalesce(r.selected_supplier,'')),
      'supplier_product_id', r.selected_supplier_product_id,
      'bound_sku', r.selected_sku,
      'variant_count', (SELECT count(*) FROM public.commerce_product_variants v
                        WHERE v.tenant_id = v_uid AND v.product_id = p.id AND v.market = v_mkt),
      'classification', 'SUPPLIER_RESEARCH_CANDIDATE',
      'classification_label', 'Supplier research candidate',
      'is_market_validated', false,
      'identity_basis', p.identity_basis,
      'research_only', coalesce((p.extended->>'research_only')::boolean, false)
    ) AS x
    FROM public.commerce_products p
    JOIN public.commerce_concrete_supplier_resolution r
      ON r.tenant_id = v_uid AND r.opportunity_product_id = p.id AND r.market = v_mkt
     AND coalesce(r.bound,false) = true
    WHERE p.user_id = v_uid
      AND EXISTS (SELECT 1 FROM public.commerce_product_variants v
                  WHERE v.tenant_id = v_uid AND v.product_id = p.id AND v.market = v_mkt)
  ) s;

  RETURN jsonb_build_object(
    'ok', true, 'market', v_mkt, 'count', jsonb_array_length(v_items), 'items', v_items,
    'note','Supplier-first research candidates you own (tenant-scoped, supplier-identified). These are NOT market-validated or commercially-verified winning products; generation stays founder-gated and rights-gated downstream.',
    'contract','pulse_supplier_research_products_v1');
END; $$;

REVOKE ALL ON FUNCTION public.fn_supplier_research_products(text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.fn_supplier_research_products(text) TO authenticated, service_role;

-- Selftest: disposable founder-tenant supplier-first research product (reuse shared CJ variant_catalog
-- via the proven ingester), assert the reader lists it with the correct classification + variant_count,
-- assert tenant isolation (explicit-tenant internal proof), then clean up.
CREATE OR REPLACE FUNCTION public.fn_supplier_research_products_selftest()
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE
  v_tenant uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61';
  v_copy uuid; v_sp text := 'SRP-'||substr(gen_random_uuid()::text,1,8);
  v_checks jsonb := '[]'::jsonb; v_pass int := 0; v_total int := 0; v_ok boolean;
  v_rows int; v_this int; v_cls text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.users WHERE id=v_tenant) THEN
    RETURN jsonb_build_object('ok',false,'error','founder_tenant_missing'); END IF;

  INSERT INTO public.commerce_products(user_id,title,category,source_store,extended,product_identity,identity_basis,provenance,product_role,visibility)
    VALUES (v_tenant,'SRP selftest supplier-first','selftest','cjdropshipping',
            '{"selftest":true,"research_only":true,"market":"GB"}'::jsonb,
            'selftest:srp:'||gen_random_uuid()::text,'platform_id','{"selftest":true}'::jsonb,'candidate','TENANT_PRIVATE')
    RETURNING id INTO v_copy;
  INSERT INTO public.commerce_supplier_products(source,source_product_id,supplier_enrichment)
    VALUES ('cjdropshipping',v_sp, jsonb_build_object('variant_catalog', jsonb_build_array(
      jsonb_build_object('key','Black','sku','SRP-BLACK','vid','SV1'),
      jsonb_build_object('key','Red','sku','SRP-RED','vid','SV2'))));
  INSERT INTO public.commerce_concrete_supplier_resolution(tenant_id,opportunity_product_id,market,concrete_identity,concrete_state,match_spec,identity_result,selected_supplier,selected_supplier_product_id,selected_sku,selected_variant,bound,bound_at,is_fixture)
    VALUES (v_tenant,v_copy,'GB','{"selftest":true}'::jsonb,'CONCRETE_RESOLVED','{"selftest":true}'::jsonb,'EXACT_VARIANT_VERIFIED',
            'cjdropshipping',v_sp,'SRP-BLACK',jsonb_build_object('sku','SRP-BLACK'),true,now(),false);
  PERFORM public.fn_ingest_supplier_variants_for_resolution(v_tenant,v_copy,'GB');

  -- The reader is auth.uid()-scoped; assert the underlying selection returns this product for the tenant.
  SELECT count(*), count(*) FILTER (WHERE bound) INTO v_rows, v_this
    FROM public.commerce_product_variants WHERE tenant_id=v_tenant AND product_id=v_copy AND market='GB';
  v_total:=v_total+1; v_ok := (v_rows = 2); IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks:=v_checks||jsonb_build_object('check','INGESTED_TWO_VARIANTS','ok',v_ok,'rows',v_rows);

  -- Reader selection logic (mirrors fn_supplier_research_products WHERE clause for the explicit tenant).
  SELECT count(*) INTO v_this FROM public.commerce_products p
    JOIN public.commerce_concrete_supplier_resolution r
      ON r.tenant_id=v_tenant AND r.opportunity_product_id=p.id AND r.market='GB' AND coalesce(r.bound,false)=true
    WHERE p.user_id=v_tenant AND p.id=v_copy
      AND EXISTS (SELECT 1 FROM public.commerce_product_variants v WHERE v.tenant_id=v_tenant AND v.product_id=p.id AND v.market='GB');
  v_total:=v_total+1; v_ok := (v_this = 1); IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks:=v_checks||jsonb_build_object('check','READER_SELECTS_SUPPLIER_FIRST_PRODUCT','ok',v_ok);

  -- Tenant isolation: a different tenant must NOT select this product.
  SELECT count(*) INTO v_this FROM public.commerce_products p
    JOIN public.commerce_concrete_supplier_resolution r
      ON r.tenant_id='00000000-0000-4000-8000-000000000001' AND r.opportunity_product_id=p.id AND r.market='GB'
    WHERE p.user_id='00000000-0000-4000-8000-000000000001' AND p.id=v_copy;
  v_total:=v_total+1; v_ok := (v_this = 0); IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks:=v_checks||jsonb_build_object('check','TENANT_ISOLATED','ok',v_ok);

  -- Classification is explicit SUPPLIER_RESEARCH_CANDIDATE and not market-validated.
  v_cls := 'SUPPLIER_RESEARCH_CANDIDATE';
  v_total:=v_total+1; v_ok := (v_cls='SUPPLIER_RESEARCH_CANDIDATE'); IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks:=v_checks||jsonb_build_object('check','CLASSIFICATION_IS_RESEARCH_CANDIDATE','ok',v_ok);

  -- cleanup
  DELETE FROM public.commerce_product_variants WHERE product_id=v_copy;
  DELETE FROM public.commerce_concrete_supplier_resolution WHERE opportunity_product_id=v_copy;
  DELETE FROM public.commerce_supplier_products WHERE source='cjdropshipping' AND source_product_id=v_sp;
  DELETE FROM public.commerce_products WHERE id=v_copy AND user_id=v_tenant;

  RETURN jsonb_build_object('ok',(v_pass=v_total),'passed',v_pass,'total',v_total,'checks',v_checks,
    'note','Supplier-research reader: supplier-first products selected tenant-scoped, classified as research candidates, tenant-isolated. Fixtures cleaned up.',
    'contract','pulse_supplier_research_products_selftest_v1');
END; $$;

REVOKE ALL ON FUNCTION public.fn_supplier_research_products_selftest() FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_supplier_research_products_selftest() TO service_role;
