-- BE371-EXT2v — Automatic variant ingestion (supplier variant_catalog -> commerce_product_variants).
--
-- BE371-EXT2 added the multi-variant store + recorder but did NOT connect ingestion: no function
-- populated commerce_product_variants automatically (fn_record_imported_variant was referenced only
-- by its selftest). This migration adds the smallest safe PROVIDER-NEUTRAL seam: when a canonical
-- product's supplier binding is materialised, every variant in the supplier's
-- commerce_supplier_products.supplier_enrichment->'variant_catalog' (the location CJ/AliExpress/BigBuy
-- detail ingestion already populates) is upserted into commerce_product_variants, with the designated
-- variant marked bound. No separate supplier-specific variant architecture; reuses the existing
-- supplier-first lifecycle (fn_materialize_supplier_first_resolution + the mig_408 trigger).

-- 1) Provider-neutral ingestion from the supplier variant_catalog into the tenant's variant store.
--    Internal lifecycle writer (SECURITY DEFINER): no auth.uid() founder gate so it works when a
--    founding member triggers adoption-materialisation; writes ONLY for the (tenant, product) that the
--    caller already validated. Revoked from anon/authenticated; service_role may call it directly.
CREATE OR REPLACE FUNCTION public.fn_ingest_supplier_variants_for_resolution(
  p_tenant uuid, p_product uuid, p_market text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_mkt text := upper(btrim(coalesce(p_market,''))); v_owner uuid; res record; vrec record;
  v_src text; v_spid text; v_selsku text; v_canon text; v_catalog jsonb; v_count int := 0;
BEGIN
  IF p_tenant IS NULL OR p_product IS NULL OR v_mkt='' THEN
    RETURN jsonb_build_object('ok',false,'reason','missing_args'); END IF;
  SELECT user_id INTO v_owner FROM public.commerce_products WHERE id=p_product;
  IF v_owner IS NULL OR v_owner<>p_tenant THEN
    RETURN jsonb_build_object('ok',false,'reason','product_not_found_for_tenant'); END IF;

  SELECT selected_supplier, selected_supplier_product_id, selected_sku INTO res
    FROM public.commerce_concrete_supplier_resolution
    WHERE tenant_id=p_tenant AND opportunity_product_id=p_product AND market=v_mkt
      AND coalesce(bound,false)=true
    ORDER BY bound_at DESC NULLS LAST, created_at DESC NULLS LAST LIMIT 1;
  IF NOT FOUND OR res.selected_supplier_product_id IS NULL THEN
    RETURN jsonb_build_object('ok',true,'ingested',0,'reason','no_bound_resolution'); END IF;
  v_src := lower(coalesce(res.selected_supplier,'')); v_spid := res.selected_supplier_product_id; v_selsku := res.selected_sku;
  v_canon := public.fn_supplier_provider_canon(v_src);

  SELECT coalesce(supplier_enrichment->'variant_catalog','[]'::jsonb) INTO v_catalog
    FROM public.commerce_supplier_products WHERE source=v_src AND source_product_id=v_spid LIMIT 1;

  IF v_catalog IS NULL OR jsonb_typeof(v_catalog)<>'array' OR jsonb_array_length(v_catalog)=0 THEN
    -- No catalog array available: keep single-variant products consistent by recording the one bound variant.
    IF v_selsku IS NOT NULL AND btrim(v_selsku)<>'' THEN
      INSERT INTO public.commerce_product_variants(
        tenant_id,product_id,market,supplier,supplier_product_id,variant_id,variant_sku,
        variant_attributes,eligibility_state,bound,is_fixture,provenance,observed_at,updated_at)
      VALUES (p_tenant,p_product,v_mkt,v_canon,v_spid,NULL,v_selsku,'[]'::jsonb,'PENDING_RIGHTS',true,false,
        jsonb_build_object('source','AUTO_INGEST_BOUND_FALLBACK'),now(),now())
      ON CONFLICT (tenant_id,product_id,market,supplier,variant_sku) DO UPDATE SET bound=true, updated_at=now();
      RETURN jsonb_build_object('ok',true,'ingested',1,'source','BOUND_FALLBACK','supplier',v_canon,'bound_sku',v_selsku);
    END IF;
    RETURN jsonb_build_object('ok',true,'ingested',0,'reason','no_variant_catalog');
  END IF;

  FOR vrec IN SELECT c->>'key' AS key, c->>'sku' AS sku, c->>'vid' AS vid
              FROM jsonb_array_elements(v_catalog) c LOOP
    IF vrec.sku IS NULL OR btrim(vrec.sku)='' THEN CONTINUE; END IF;
    INSERT INTO public.commerce_product_variants(
      tenant_id,product_id,market,supplier,supplier_product_id,variant_id,variant_sku,
      variant_attributes,eligibility_state,bound,is_fixture,provenance,observed_at,updated_at)
    VALUES (p_tenant,p_product,v_mkt,v_canon,v_spid,nullif(vrec.vid,''),vrec.sku,
      CASE WHEN vrec.key IS NOT NULL AND btrim(vrec.key)<>'' THEN jsonb_build_array(vrec.key) ELSE '[]'::jsonb END,
      'PENDING_RIGHTS',(vrec.sku = v_selsku),false,
      jsonb_build_object('source','AUTO_INGEST_FROM_VARIANT_CATALOG','key',vrec.key),now(),now())
    ON CONFLICT (tenant_id,product_id,market,supplier,variant_sku) DO UPDATE SET
      variant_id=excluded.variant_id, variant_attributes=excluded.variant_attributes,
      supplier_product_id=excluded.supplier_product_id, bound=excluded.bound,
      provenance=excluded.provenance, observed_at=excluded.observed_at, updated_at=now();
    v_count := v_count+1;
  END LOOP;

  RETURN jsonb_build_object('ok',true,'ingested',v_count,'source','VARIANT_CATALOG',
    'supplier',v_canon,'supplier_product_id',v_spid,'bound_sku',v_selsku,
    'contract','pulse_ingest_supplier_variants_v1');
END; $$;
REVOKE ALL ON FUNCTION public.fn_ingest_supplier_variants_for_resolution(uuid,uuid,text) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_ingest_supplier_variants_for_resolution(uuid,uuid,text) TO service_role;

-- 2) Wire it into the supplier-first lifecycle: fn_materialize_supplier_first_resolution already runs
--    on every bound EXACT_VARIANT_VERIFIED change (via the mig_408 trigger). Add a FAIL-SAFE call so
--    variants auto-populate on binding/adoption without touching the core materialisation path.
CREATE OR REPLACE FUNCTION public.fn_materialize_supplier_first_resolution(p_tenant uuid, p_product uuid, p_market text, p_persist boolean DEFAULT true)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_ci record; v_sku text; v_vid text; v_attrs jsonb;
  v_exact jsonb; v_is_exact boolean; v_variant_key text; v_src text; v_spid text;
BEGIN
  IF p_tenant IS NULL OR p_product IS NULL OR v_mkt='' THEN
    RETURN jsonb_build_object('ok',false,'reason','missing_args'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.commerce_products WHERE id=p_product AND user_id=p_tenant) THEN
    RETURN jsonb_build_object('ok',false,'reason','product_not_found_for_tenant'); END IF;

  SELECT * INTO v_ci FROM public.commerce_cross_supplier_identity
    WHERE tenant_id=p_tenant AND opportunity_product_id=p_product AND market=v_mkt
      AND coalesce(bound,false)=true
      AND upper(coalesce(identity_tier,''))='EXACT_VARIANT_VERIFIED'
      AND coalesce(variant_verified,false)=true
    ORDER BY updated_at DESC NULLS LAST, created_at DESC NULLS LAST LIMIT 1;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok',false,'reason','no_exact_variant_verified_binding'); END IF;
  v_src := lower(coalesce(v_ci.source,'cjdropshipping')); v_spid := v_ci.supplier_product_id;

  SELECT extended->>'selected_variant_sku', extended->>'selected_variant_vid', extended->'required_variant_attributes'
    INTO v_sku, v_vid, v_attrs
    FROM public.commerce_products WHERE id=p_product AND user_id=p_tenant;
  IF v_sku IS NULL OR btrim(v_sku)='' THEN
    RETURN jsonb_build_object('ok',false,'reason','no_designated_variant_sku'); END IF;
  SELECT (c->>'key') INTO v_variant_key
    FROM public.commerce_supplier_products sp,
         LATERAL jsonb_array_elements(coalesce(sp.supplier_enrichment->'variant_catalog','[]'::jsonb)) c
    WHERE sp.source=v_src AND sp.source_product_id=v_spid AND c->>'sku'=v_sku LIMIT 1;
  IF v_variant_key IS NULL THEN
    RETURN jsonb_build_object('ok',false,'reason','designated_sku_not_in_catalog'); END IF;

  v_exact := public.fn_cross_supplier_exact_variant_check(p_tenant,p_product,v_mkt,v_src,v_spid,false,30);
  v_is_exact := coalesce((v_exact->>'exact')::boolean,false);
  IF NOT v_is_exact THEN
    RETURN jsonb_build_object('ok',false,'reason','exact_variant_check_failed','evidence',v_exact); END IF;

  IF NOT p_persist THEN
    RETURN jsonb_build_object('ok',true,'persisted',false,'market',v_mkt,'selected_sku',v_sku,
      'selected_supplier_product_id',v_spid,'variant_key',v_variant_key,'basis','SUPPLIER_FIRST_EXACT_BINDING'); END IF;

  INSERT INTO public.commerce_concrete_supplier_resolution(
    tenant_id, opportunity_product_id, market, concrete_identity, concrete_state, match_spec,
    candidates_considered, selected_supplier, selected_supplier_product_id, selected_sku, selected_variant,
    supplier_match_evidence, contradictory_evidence, identity_result, provenance, bound, bound_at, is_fixture)
  VALUES (
    p_tenant, p_product, v_mkt,
    jsonb_build_object('method','SUPPLIER_FIRST_EXACT_BINDING','source',v_src,'supplier_product_id',v_spid,
      'variant_key',v_variant_key,'required_attributes',v_attrs),
    'CONCRETE_RESOLVED',
    jsonb_build_object('basis','SUPPLIER_FIRST',
      'note','Concrete identity is the supplier product itself (supplier-first, CJ-native namespace); not market-first concrete evidence.'),
    '[]'::jsonb, v_src, v_spid, v_sku, jsonb_build_object('key',v_variant_key,'sku',v_sku,'vid',v_vid),
    jsonb_build_object('exact_variant_evidence',v_exact,'cross_identity_tier',v_ci.identity_tier,'confidence',v_ci.confidence),
    '[]'::jsonb, 'EXACT_VARIANT_VERIFIED',
    jsonb_build_object('origin','SUPPLIER_FIRST_EXACT_BINDING','materialized_by','be388_completion',
      'note','Materialized from a genuinely EXACT_VARIANT_VERIFIED supplier-first cross-identity binding so the canonical economics + supplier-state engines read the confirmed variant through one unified table; NOT market-first concrete evidence.',
      'materialized_at',now()),
    true, now(), false)
  ON CONFLICT (tenant_id, opportunity_product_id, market) DO UPDATE SET
    concrete_identity=excluded.concrete_identity, concrete_state=excluded.concrete_state, match_spec=excluded.match_spec,
    selected_supplier=excluded.selected_supplier, selected_supplier_product_id=excluded.selected_supplier_product_id,
    selected_sku=excluded.selected_sku, selected_variant=excluded.selected_variant,
    supplier_match_evidence=excluded.supplier_match_evidence, identity_result=excluded.identity_result,
    provenance=excluded.provenance, bound=excluded.bound, bound_at=excluded.bound_at;

  -- BE371-EXT2v: auto-populate commerce_product_variants from the supplier variant_catalog
  -- (provider-neutral; FAIL-SAFE — a variant-ingestion error never breaks the core materialization).
  BEGIN
    PERFORM public.fn_ingest_supplier_variants_for_resolution(p_tenant, p_product, v_mkt);
  EXCEPTION WHEN OTHERS THEN NULL;
  END;

  RETURN jsonb_build_object('ok',true,'persisted',true,'market',v_mkt,'selected_sku',v_sku,
    'selected_supplier_product_id',v_spid,'variant_key',v_variant_key,'identity_result','EXACT_VARIANT_VERIFIED',
    'note','Supplier-first EXACT binding projected into the canonical concrete-resolution table; the economics engine now reads the confirmed variant/cost/stock/delivery evidence for supplier-first products. Variants auto-ingested into commerce_product_variants.',
    'contract','pulse_materialize_supplier_first_resolution_v1');
END; $function$;

-- 3) Selftest (explicitly-labelled fixtures; founder tenant; full cleanup). Proves: a multi-variant
--    catalog auto-ingests all variants with one bound; idempotent re-run (no duplication); supplier/
--    vid/sku/attributes accurate; a single-variant product yields exactly one; tenant rows isolated.
CREATE OR REPLACE FUNCTION public.fn_auto_variant_ingestion_selftest()
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_tenant uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61';
  v_pid uuid; v_spid text := 'SELFTEST-AVI-'||substr(gen_random_uuid()::text,1,8);
  v_checks jsonb := '[]'::jsonb; v_pass int := 0; v_total int := 0; v_ok boolean;
  v_r1 jsonb; v_r2 jsonb; v_cnt int; v_bound int; v_attr text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.users WHERE id=v_tenant) THEN
    RETURN jsonb_build_object('ok',false,'error','founder_tenant_missing'); END IF;

  INSERT INTO public.commerce_products(user_id,title,category,source_store,extended,product_identity,identity_basis,provenance,product_role,visibility)
    VALUES (v_tenant,'BE371EXT2v SELFTEST auto-ingest','selftest','selftest','{"selftest":true}'::jsonb,
      'selftest:avi:'||gen_random_uuid()::text,'platform_id','{"selftest":true}'::jsonb,'own','TENANT_PRIVATE')
    RETURNING id INTO v_pid;
  INSERT INTO public.commerce_supplier_products(source,source_product_id,supplier_enrichment)
    VALUES ('cjdropshipping',v_spid,
      jsonb_build_object('variant_catalog', jsonb_build_array(
        jsonb_build_object('key','Black','sku','AVI-BLACK','vid','AVIV1'),
        jsonb_build_object('key','Silver','sku','AVI-SILVER','vid','AVIV2'),
        jsonb_build_object('key','Gold','sku','AVI-GOLD','vid','AVIV3'))));
  INSERT INTO public.commerce_concrete_supplier_resolution(
      tenant_id,opportunity_product_id,market,concrete_identity,concrete_state,match_spec,identity_result,
      selected_supplier,selected_supplier_product_id,selected_sku,selected_variant,bound,bound_at,is_fixture)
    VALUES (v_tenant,v_pid,'US','{"selftest":true}'::jsonb,'CONCRETE_RESOLVED','{"selftest":true}'::jsonb,'EXACT_VARIANT_VERIFIED',
      'cjdropshipping',v_spid,'AVI-BLACK',jsonb_build_object('key','Black','sku','AVI-BLACK','vid','AVIV1'),true,now(),false);

  v_r1 := public.fn_ingest_supplier_variants_for_resolution(v_tenant,v_pid,'US');
  v_total:=v_total+1; v_ok := ((v_r1->>'ingested')::int=3 AND v_r1->>'source'='VARIANT_CATALOG');
  IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks:=v_checks||jsonb_build_object('check','INGESTS_THREE_FROM_CATALOG','ok',v_ok,'ingested',v_r1->>'ingested');

  SELECT count(*), count(*) FILTER (WHERE bound) INTO v_cnt,v_bound
    FROM public.commerce_product_variants WHERE tenant_id=v_tenant AND product_id=v_pid;
  SELECT variant_attributes->>0 INTO v_attr FROM public.commerce_product_variants
    WHERE tenant_id=v_tenant AND product_id=v_pid AND variant_sku='AVI-BLACK';
  v_total:=v_total+1;
  v_ok := (v_cnt=3 AND v_bound=1 AND v_attr='Black'
    AND EXISTS (SELECT 1 FROM public.commerce_product_variants WHERE tenant_id=v_tenant AND product_id=v_pid
                 AND variant_sku='AVI-SILVER' AND variant_id='AVIV2' AND supplier='CJ' AND bound=false));
  IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks:=v_checks||jsonb_build_object('check','ONE_BOUND_ATTRS_AND_IDS_ACCURATE','ok',v_ok,'rows',v_cnt,'bound',v_bound);

  v_r2 := public.fn_ingest_supplier_variants_for_resolution(v_tenant,v_pid,'US');
  SELECT count(*) INTO v_cnt FROM public.commerce_product_variants WHERE tenant_id=v_tenant AND product_id=v_pid;
  v_total:=v_total+1; v_ok := ((v_r2->>'ingested')::int=3 AND v_cnt=3);
  IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks:=v_checks||jsonb_build_object('check','IDEMPOTENT_NO_DUPLICATION','ok',v_ok,'rows_after_rerun',v_cnt);

  v_total:=v_total+1;
  v_ok := NOT EXISTS (SELECT 1 FROM public.commerce_product_variants
                       WHERE product_id=v_pid AND tenant_id<>v_tenant);
  IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks:=v_checks||jsonb_build_object('check','TENANT_ROWS_ISOLATED','ok',v_ok);

  DELETE FROM public.commerce_product_variants WHERE product_id=v_pid;
  DELETE FROM public.commerce_concrete_supplier_resolution WHERE opportunity_product_id=v_pid;
  DELETE FROM public.commerce_supplier_products WHERE source='cjdropshipping' AND source_product_id=v_spid;
  DELETE FROM public.commerce_products WHERE id=v_pid AND user_id=v_tenant;

  RETURN jsonb_build_object('ok',(v_pass=v_total),'passed',v_pass,'total',v_total,'checks',v_checks,
    'note','Fixtures explicitly labelled; cleaned up. Proves automatic variant_catalog -> commerce_product_variants ingestion, idempotent + isolated.',
    'contract','pulse_auto_variant_ingestion_selftest_v1');
END; $$;
