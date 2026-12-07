-- BE371-EXT2 — Unified multi-variant architecture (additive, backward-compatible).
--
-- Goal: let ONE canonical product (commerce_products) carry MULTIPLE genuinely-imported
-- authoritative variants (provider, supplier product id, variant id, variant SKU,
-- attributes, variant-specific specs, stock + pricing evidence, authorized asset refs),
-- so Creative Studio can view/identify/select one or many eligible variants and the
-- generation pipeline can validate + associate the selected variant — WITHOUT duplicating
-- canonical products for colour/size and WITHOUT breaking existing single-variant products.
--
-- Reuse-first: variants that have no multi-variant records fall back to the single bound
-- variant already held in commerce_concrete_supplier_resolution. Per-variant authorized
-- IMAGE assets reuse the existing supplier_product_assets.supplier_variant_id; the authorized
-- generative reference reuses fn_resolve_authorised_ai_reference (fail-closed). No new asset
-- table, no supplier-specific pipeline, no change to rights/PAL/founder gating.

-- 1) Multi-variant store: one canonical product -> many distinct variants + supplier offers.
CREATE TABLE IF NOT EXISTS public.commerce_product_variants (
  id                    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id             uuid NOT NULL,
  product_id            uuid NOT NULL REFERENCES public.commerce_products(id) ON DELETE CASCADE,
  market                text NOT NULL,
  supplier              text NOT NULL,              -- canonical provider (CJ, ALIEXPRESS, ...)
  supplier_product_id   text,                       -- the supplier product (parent) id
  variant_id            text,                       -- supplier variant id (e.g. CJ vid)
  variant_sku           text NOT NULL,              -- authoritative variant SKU
  variant_attributes    jsonb NOT NULL DEFAULT '[]'::jsonb,  -- e.g. ["Black","52mm"]
  variant_specs         jsonb NOT NULL DEFAULT '{}'::jsonb,  -- variant-specific specifications
  stock_evidence        jsonb NOT NULL DEFAULT '{}'::jsonb,  -- observed stock evidence
  pricing_evidence      jsonb NOT NULL DEFAULT '{}'::jsonb,  -- observed supplier pricing evidence
  authorized_asset_ref  jsonb NOT NULL DEFAULT '{}'::jsonb,  -- pointer/metadata; real assets live in supplier_product_assets / product_image_assets
  eligibility_state     text NOT NULL DEFAULT 'PENDING_RIGHTS'
                          CHECK (eligibility_state IN ('ELIGIBLE','PENDING_RIGHTS','INELIGIBLE')),
  rights_state          text,
  is_selected           boolean NOT NULL DEFAULT false,
  bound                 boolean NOT NULL DEFAULT false,  -- the platform-verified EXACT bound variant, if among these
  is_fixture            boolean NOT NULL DEFAULT false,  -- explicitly-labelled test fixtures; never commercial evidence
  provenance            jsonb NOT NULL DEFAULT '{}'::jsonb,
  observed_at           timestamptz,
  created_at            timestamptz NOT NULL DEFAULT now(),
  updated_at            timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, product_id, market, supplier, variant_sku)
);
CREATE INDEX IF NOT EXISTS idx_cpv_tenant_product_market
  ON public.commerce_product_variants (tenant_id, product_id, market);

ALTER TABLE public.commerce_product_variants ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policy WHERE polname='cpv_tenant_read'
                 AND polrelid='public.commerce_product_variants'::regclass) THEN
    CREATE POLICY cpv_tenant_read ON public.commerce_product_variants
      FOR SELECT TO authenticated USING (tenant_id = auth.uid());
  END IF;
END $$;

-- 2) Asset -> variant association (additive, nullable; existing rows unaffected).
ALTER TABLE public.commerce_generated_assets ADD COLUMN IF NOT EXISTS variant_sku text;
ALTER TABLE public.commerce_generated_assets ADD COLUMN IF NOT EXISTS variant_id  text;

-- 3) Authoritative recorder (service-role / privileged / in-session founder only).
--    Future supplier-detail ingestion calls this to persist each imported variant.
CREATE OR REPLACE FUNCTION public.fn_record_imported_variant(
  p_tenant uuid, p_product_id uuid, p_market text, p_supplier text, p_variant_sku text,
  p_supplier_product_id text DEFAULT NULL, p_variant_id text DEFAULT NULL,
  p_attributes jsonb DEFAULT '[]'::jsonb, p_specs jsonb DEFAULT '{}'::jsonb,
  p_stock jsonb DEFAULT '{}'::jsonb, p_pricing jsonb DEFAULT '{}'::jsonb,
  p_authorized_asset_ref jsonb DEFAULT '{}'::jsonb, p_rights_state text DEFAULT NULL,
  p_eligibility text DEFAULT 'PENDING_RIGHTS', p_bound boolean DEFAULT false,
  p_is_fixture boolean DEFAULT false, p_provenance jsonb DEFAULT '{}'::jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_owner uuid; v_id uuid; v_canon text; v_elig text;
BEGIN
  -- Signed-in non-founders may NOT write variants; only the server (service role / privileged
  -- ingestion, auth.uid() IS NULL) or an in-session founder.
  IF auth.uid() IS NOT NULL AND NOT public.fn_is_founder() THEN
    RETURN jsonb_build_object('ok',false,'error','forbidden'); END IF;
  IF p_tenant IS NULL OR p_product_id IS NULL OR nullif(btrim(coalesce(p_variant_sku,'')),'') IS NULL
     OR nullif(btrim(coalesce(p_supplier,'')),'') IS NULL OR nullif(btrim(coalesce(p_market,'')),'') IS NULL THEN
    RETURN jsonb_build_object('ok',false,'error','invalid_args'); END IF;
  SELECT user_id INTO v_owner FROM public.commerce_products WHERE id=p_product_id;
  IF v_owner IS NULL THEN RETURN jsonb_build_object('ok',false,'error','product_not_found'); END IF;
  IF v_owner <> p_tenant THEN RETURN jsonb_build_object('ok',false,'error','cross_tenant_rejected'); END IF;
  v_canon := public.fn_supplier_provider_canon(p_supplier);
  v_elig := CASE WHEN upper(coalesce(p_eligibility,'')) IN ('ELIGIBLE','PENDING_RIGHTS','INELIGIBLE')
                 THEN upper(p_eligibility) ELSE 'PENDING_RIGHTS' END;
  INSERT INTO public.commerce_product_variants(
    tenant_id, product_id, market, supplier, supplier_product_id, variant_id, variant_sku,
    variant_attributes, variant_specs, stock_evidence, pricing_evidence, authorized_asset_ref,
    eligibility_state, rights_state, bound, is_fixture, provenance, observed_at, updated_at)
  VALUES (
    p_tenant, p_product_id, upper(btrim(p_market)), v_canon, nullif(p_supplier_product_id,''),
    nullif(p_variant_id,''), p_variant_sku,
    coalesce(p_attributes,'[]'::jsonb), coalesce(p_specs,'{}'::jsonb),
    coalesce(p_stock,'{}'::jsonb), coalesce(p_pricing,'{}'::jsonb), coalesce(p_authorized_asset_ref,'{}'::jsonb),
    v_elig, p_rights_state, coalesce(p_bound,false), coalesce(p_is_fixture,false),
    coalesce(p_provenance,'{}'::jsonb), now(), now())
  ON CONFLICT (tenant_id, product_id, market, supplier, variant_sku) DO UPDATE SET
    supplier_product_id=excluded.supplier_product_id, variant_id=excluded.variant_id,
    variant_attributes=excluded.variant_attributes, variant_specs=excluded.variant_specs,
    stock_evidence=excluded.stock_evidence, pricing_evidence=excluded.pricing_evidence,
    authorized_asset_ref=excluded.authorized_asset_ref, eligibility_state=excluded.eligibility_state,
    rights_state=excluded.rights_state, bound=excluded.bound, provenance=excluded.provenance,
    observed_at=excluded.observed_at, updated_at=now()
  RETURNING id INTO v_id;
  RETURN jsonb_build_object('ok',true,'variant_id_row',v_id,'supplier',v_canon,'eligibility_state',v_elig);
END; $$;
REVOKE ALL ON FUNCTION public.fn_record_imported_variant(uuid,uuid,text,text,text,text,text,jsonb,jsonb,jsonb,jsonb,jsonb,text,text,boolean,boolean,jsonb) FROM public, anon, authenticated;

-- 4) Variant lister (internal explicit-tenant + auth.uid() wrapper). Imported-first; falls
--    back to the single bound variant for existing products (backward compatible).
CREATE OR REPLACE FUNCTION public.fn_product_variants_for(p_tenant uuid, p_product_id uuid, p_market text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_owner uuid; v_mkt text := upper(btrim(coalesce(p_market,''))); v_variants jsonb;
  v_src text; v_has_ref boolean; v_ref jsonb; cp record; v_res record;
BEGIN
  IF p_tenant IS NULL THEN RETURN jsonb_build_object('ok',false,'reason','unauthenticated'); END IF;
  IF v_mkt='' THEN v_mkt:='US'; END IF;
  SELECT * INTO cp FROM public.commerce_products WHERE id=p_product_id AND user_id=p_tenant;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok',false,'reason','product_not_found'); END IF;

  -- Does the product have a rights-cleared authorised generative reference at all?
  v_ref := public.fn_resolve_authorised_ai_reference(p_tenant, p_product_id, v_mkt);
  v_has_ref := (v_ref->>'status') = 'AUTHORISED_REFERENCE_AVAILABLE';

  SELECT jsonb_agg(jsonb_build_object(
           'supplier', v.supplier, 'supplier_product_id', v.supplier_product_id,
           'variant_id', v.variant_id, 'variant_sku', v.variant_sku,
           'attributes', v.variant_attributes, 'specs', v.variant_specs,
           'stock', v.stock_evidence, 'pricing', v.pricing_evidence,
           'authorized_asset', v.authorized_asset_ref, 'eligibility_state', v.eligibility_state,
           'rights_state', v.rights_state, 'selected', v.is_selected, 'bound', v.bound,
           'is_fixture', v.is_fixture,
           -- generation is possible only when the variant is marked ELIGIBLE AND the product
           -- has a rights-cleared authorised reference (fail-closed; recomputed live).
           'generation_eligible', (v.eligibility_state='ELIGIBLE' AND v_has_ref))
         ORDER BY v.bound DESC, v.variant_sku)
    INTO v_variants
    FROM public.commerce_product_variants v
    WHERE v.tenant_id=p_tenant AND v.product_id=p_product_id AND v.market=v_mkt;

  IF v_variants IS NOT NULL THEN
    v_src := 'IMPORTED_MULTI_VARIANT';
  ELSE
    -- Backward-compatible fallback: the single bound variant from the concrete resolution.
    SELECT selected_supplier, selected_supplier_product_id, selected_sku, selected_variant, bound, identity_result
      INTO v_res FROM public.commerce_concrete_supplier_resolution
      WHERE tenant_id=p_tenant AND opportunity_product_id=p_product_id AND market=v_mkt
      ORDER BY bound DESC NULLS LAST, bound_at DESC NULLS LAST, created_at DESC NULLS LAST LIMIT 1;
    IF FOUND AND v_res.selected_sku IS NOT NULL THEN
      v_src := 'BOUND_SINGLE_VARIANT';
      v_variants := jsonb_build_array(jsonb_build_object(
        'supplier', public.fn_supplier_provider_canon(coalesce(v_res.selected_supplier,'cjdropshipping')),
        'supplier_product_id', v_res.selected_supplier_product_id,
        'variant_id', coalesce(v_res.selected_variant->>'vid', cp.extended->>'selected_variant_vid'),
        'variant_sku', v_res.selected_sku,
        'attributes', coalesce(CASE WHEN jsonb_typeof(cp.extended->'required_variant_attributes')='array'
                                    THEN cp.extended->'required_variant_attributes' ELSE NULL END,
                               CASE WHEN v_res.selected_variant ? 'key'
                                    THEN jsonb_build_array(v_res.selected_variant->>'key') ELSE '[]'::jsonb END),
        'specs', '{}'::jsonb, 'stock', '{}'::jsonb, 'pricing', '{}'::jsonb, 'authorized_asset', '{}'::jsonb,
        'eligibility_state', CASE WHEN v_has_ref THEN 'ELIGIBLE' ELSE 'PENDING_RIGHTS' END,
        'rights_state', NULL, 'selected', true, 'bound', coalesce(v_res.bound,false), 'is_fixture', false,
        'generation_eligible', (coalesce(v_res.bound,false) AND v_has_ref)));
    ELSE
      v_src := 'NONE'; v_variants := '[]'::jsonb;
    END IF;
  END IF;

  RETURN jsonb_build_object('ok',true,'product_id',p_product_id,'market',v_mkt,
    'source',v_src,'has_authorised_reference',v_has_ref,
    'variant_count', jsonb_array_length(v_variants), 'variants', v_variants,
    'note','One canonical product may carry many authoritative imported variants; existing single-variant products fall back to their one bound variant. Variants are never invented. generation_eligible is fail-closed (needs ELIGIBLE + a rights-cleared authorised reference).',
    'contract','pulse_product_variants_v1');
END; $$;

CREATE OR REPLACE FUNCTION public.fn_product_variants(p_product_id uuid, p_market text DEFAULT NULL)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $$
  SELECT public.fn_product_variants_for(auth.uid(), p_product_id, p_market);
$$;
REVOKE ALL ON FUNCTION public.fn_product_variants_for(uuid,uuid,text) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_product_variants(uuid,text) TO authenticated;

-- 5) Variant generation-eligibility validator (what the edge calls to validate a SELECTED
--    variant identity server-side). Fail-closed. Never eligible without a cleared reference.
CREATE OR REPLACE FUNCTION public.fn_variant_generation_eligibility_for(
  p_tenant uuid, p_product_id uuid, p_market text, p_supplier text, p_variant_sku text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_owner uuid; v_mkt text := upper(btrim(coalesce(p_market,''))); v_canon text;
  v_found boolean := false; v_variant_elig text := NULL; v_has_ref boolean; v_ref jsonb; v_res record; cp record;
BEGIN
  IF p_tenant IS NULL THEN RETURN jsonb_build_object('ok',false,'eligible',false,'reason','unauthenticated'); END IF;
  IF v_mkt='' THEN v_mkt:='US'; END IF;
  IF nullif(btrim(coalesce(p_variant_sku,'')),'') IS NULL THEN
    RETURN jsonb_build_object('ok',false,'eligible',false,'reason','variant_sku_required'); END IF;
  SELECT user_id INTO v_owner FROM public.commerce_products WHERE id=p_product_id;
  IF v_owner IS NULL THEN RETURN jsonb_build_object('ok',false,'eligible',false,'reason','product_not_found'); END IF;
  IF v_owner <> p_tenant THEN RETURN jsonb_build_object('ok',false,'eligible',false,'reason','cross_tenant_rejected'); END IF;
  v_canon := public.fn_supplier_provider_canon(coalesce(p_supplier,''));

  -- Is this a genuine variant of THIS product? (imported multi-variant first, then the bound variant.)
  SELECT eligibility_state INTO v_variant_elig FROM public.commerce_product_variants
    WHERE tenant_id=p_tenant AND product_id=p_product_id AND market=v_mkt AND variant_sku=p_variant_sku
      AND (p_supplier IS NULL OR supplier=v_canon) LIMIT 1;
  IF FOUND THEN v_found := true; END IF;
  IF NOT v_found THEN
    SELECT * INTO v_res FROM public.commerce_concrete_supplier_resolution
      WHERE tenant_id=p_tenant AND opportunity_product_id=p_product_id AND market=v_mkt
        AND selected_sku=p_variant_sku ORDER BY bound DESC NULLS LAST LIMIT 1;
    IF FOUND THEN v_found := true; v_variant_elig := 'BOUND'; END IF;
  END IF;

  v_ref := public.fn_resolve_authorised_ai_reference(p_tenant, p_product_id, v_mkt);
  v_has_ref := (v_ref->>'status') = 'AUTHORISED_REFERENCE_AVAILABLE';

  RETURN jsonb_build_object(
    'ok', true,
    'variant_found', v_found,
    'variant_eligibility', v_variant_elig,
    'has_authorised_reference', v_has_ref,
    -- fail-closed: must be a genuine variant AND (imported ELIGIBLE or the bound variant) AND a cleared reference.
    'eligible', (v_found AND v_has_ref AND coalesce(v_variant_elig,'') IN ('ELIGIBLE','BOUND')),
    'reason', CASE
      WHEN NOT v_found THEN 'variant_not_found_for_product'
      WHEN NOT v_has_ref THEN 'no_authorised_reference'
      WHEN coalesce(v_variant_elig,'') NOT IN ('ELIGIBLE','BOUND') THEN 'variant_rights_pending'
      ELSE 'eligible' END,
    'contract','pulse_variant_generation_eligibility_v1');
END; $$;

CREATE OR REPLACE FUNCTION public.fn_variant_generation_eligibility(
  p_product_id uuid, p_market text, p_supplier text, p_variant_sku text)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $$
  SELECT public.fn_variant_generation_eligibility_for(auth.uid(), p_product_id, p_market, p_supplier, p_variant_sku);
$$;
REVOKE ALL ON FUNCTION public.fn_variant_generation_eligibility_for(uuid,uuid,text,text,text) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_variant_generation_eligibility(uuid,text,text,text) TO authenticated;

-- 6) Selftest with explicitly-labelled fixtures (never commercial evidence). Founder tenant,
--    disposable product, full cleanup.
CREATE OR REPLACE FUNCTION public.fn_product_variants_selftest()
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_tenant uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61';  -- founder tenant (real, entitled)
  v_pid uuid; v_checks jsonb := '[]'::jsonb; v_pass int := 0; v_total int := 0;
  v_list jsonb; v_elig jsonb;
  v_ok boolean;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.users WHERE id=v_tenant) THEN
    RETURN jsonb_build_object('ok',false,'error','founder_tenant_missing'); END IF;

  INSERT INTO public.commerce_products(user_id, title, category, source_store, extended,
      product_identity, identity_basis, provenance, product_role, visibility)
    VALUES (v_tenant, 'BE371EXT2 SELFTEST multi-variant', 'selftest', 'selftest',
            '{"selftest":true}'::jsonb,
            'selftest:be371ext2:'||gen_random_uuid()::text, 'platform_id',
            '{"selftest":true}'::jsonb, 'own', 'TENANT_PRIVATE') RETURNING id INTO v_pid;

  -- record 3 fixture variants
  PERFORM public.fn_record_imported_variant(v_tenant, v_pid, 'US', 'cjdropshipping', 'SKU-BLACK',
    'PID-SELFTEST','VID-1', '["Black"]'::jsonb, '{"lens":"52mm"}'::jsonb, '{"qty":10}'::jsonb,
    '{"cost":7}'::jsonb, '{}'::jsonb, 'SUPPLIER_PROVIDED', 'PENDING_RIGHTS', true, true);
  PERFORM public.fn_record_imported_variant(v_tenant, v_pid, 'US', 'cjdropshipping', 'SKU-SILVER',
    'PID-SELFTEST','VID-2', '["Silver"]'::jsonb, '{"lens":"52mm"}'::jsonb, '{"qty":5}'::jsonb,
    '{"cost":7}'::jsonb, '{}'::jsonb, 'SUPPLIER_PROVIDED', 'PENDING_RIGHTS', false, true);
  PERFORM public.fn_record_imported_variant(v_tenant, v_pid, 'US', 'cjdropshipping', 'SKU-GOLD',
    'PID-SELFTEST','VID-3', '["Gold"]'::jsonb, '{"lens":"52mm"}'::jsonb, '{"qty":0}'::jsonb,
    '{"cost":7}'::jsonb, '{}'::jsonb, 'SUPPLIER_PROVIDED', 'PENDING_RIGHTS', false, true);

  v_list := public.fn_product_variants_for(v_tenant, v_pid, 'US');
  v_total := v_total+1;
  v_ok := (v_list->>'source'='IMPORTED_MULTI_VARIANT' AND (v_list->>'variant_count')::int=3);
  IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks := v_checks || jsonb_build_object('check','LISTS_THREE_IMPORTED_VARIANTS','ok',v_ok,'count',v_list->>'variant_count');

  -- each variant identified by supplier + SKU; one bound; none generation_eligible (no authorised reference)
  v_total := v_total+1;
  v_ok := (
    (SELECT bool_and((e->>'variant_sku') IS NOT NULL AND (e->>'supplier') IS NOT NULL
                     AND (e->>'generation_eligible')='false')
       FROM jsonb_array_elements(v_list->'variants') e)
    AND (SELECT count(*) FILTER (WHERE (e->>'bound')='true')=1 FROM jsonb_array_elements(v_list->'variants') e)
    AND (v_list->>'has_authorised_reference')='false');
  IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks := v_checks || jsonb_build_object('check','IDENTIFIED_ONE_BOUND_NONE_GEN_ELIGIBLE','ok',v_ok);

  -- eligibility validator: a genuine variant fail-closes (no authorised reference)
  v_elig := public.fn_variant_generation_eligibility_for(v_tenant, v_pid, 'US', 'cjdropshipping', 'SKU-BLACK');
  v_total := v_total+1;
  v_ok := ((v_elig->>'variant_found')='true' AND (v_elig->>'eligible')='false'
                   AND (v_elig->>'reason')='no_authorised_reference');
  IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks := v_checks || jsonb_build_object('check','ELIGIBILITY_FAILS_CLOSED_NO_REFERENCE','ok',v_ok,'detail',v_elig->>'reason');

  -- unknown variant -> not found
  v_elig := public.fn_variant_generation_eligibility_for(v_tenant, v_pid, 'US', 'cjdropshipping', 'SKU-DOES-NOT-EXIST');
  v_total := v_total+1;
  v_ok := ((v_elig->>'variant_found')='false' AND (v_elig->>'eligible')='false');
  IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks := v_checks || jsonb_build_object('check','UNKNOWN_VARIANT_REJECTED','ok',v_ok);

  -- backward compatibility: a product with NO imported variants falls back to the bound single variant
  v_total := v_total+1;
  DECLARE v_lens jsonb; BEGIN
    v_lens := public.fn_product_variants_for('00000000-0000-4000-8000-000000000001',
                '4f6ea36a-9b26-45f8-813f-56af57edf057', 'US');  -- lens clip, global tenant, bound single variant
    v_ok := (v_lens->>'ok'='true' AND v_lens->>'source'='BOUND_SINGLE_VARIANT'
                     AND (v_lens->>'variant_count')::int=1
                     AND (v_lens->'variants'->0->>'variant_sku')='CJSY287601001AZ');
  EXCEPTION WHEN OTHERS THEN v_ok := false; END;
  IF v_ok THEN v_pass:=v_pass+1; END IF;
  v_checks := v_checks || jsonb_build_object('check','BACKWARD_COMPAT_BOUND_SINGLE_VARIANT','ok',v_ok);

  -- cleanup (fixtures + disposable product)
  DELETE FROM public.commerce_product_variants WHERE product_id=v_pid;
  DELETE FROM public.commerce_products WHERE id=v_pid AND user_id=v_tenant;

  RETURN jsonb_build_object('ok',(v_pass=v_total),'passed',v_pass,'total',v_total,'checks',v_checks,
    'note','Fixtures are explicitly labelled (is_fixture=true) and never count as genuine commercial acceptance evidence.',
    'contract','pulse_product_variants_selftest_v1');
END; $$;

-- 7) Asset registrar: variant-aware (additive, backward-compatible). The optional p_variant
--    stamps the SELECTED variant onto the generated asset so it associates with the correct
--    canonical product AND variant. Omitted (default '{}') -> unchanged behaviour (product-level
--    supplier identity). Nothing else changed; founder gate + PAL preserved.
-- Drop the prior 6-arg signature first so a 6-arg call resolves unambiguously to the new
-- 7-arg function (the added p_variant defaults to '{}'); avoids a "function is not unique" error.
DROP FUNCTION IF EXISTS public.fn_register_generated_commercial_asset(uuid,uuid,text,jsonb,jsonb,jsonb);
CREATE OR REPLACE FUNCTION public.fn_register_generated_commercial_asset(
  p_tenant uuid, p_product_id uuid, p_storage_ref text, p_reference jsonb, p_generation jsonb,
  p_identity jsonb, p_variant jsonb DEFAULT '{}'::jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_owner uuid; v_id uuid; v_verdict text; v_idstate text; v_status text; v_sup jsonb;
  v_variant_sku text; v_variant_id text; v_supplier_pid text;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('ok',false,'error','forbidden_founder_only'); END IF;
  SELECT user_id INTO v_owner FROM public.commerce_products WHERE id = p_product_id;
  IF v_owner IS NULL THEN RETURN jsonb_build_object('ok',false,'error','product_not_found'); END IF;
  IF v_owner <> p_tenant THEN RETURN jsonb_build_object('ok',false,'error','cross_tenant_rejected'); END IF;
  v_verdict := upper(coalesce(p_identity->>'verdict',''));
  v_idstate := CASE
    WHEN v_verdict = 'IDENTITY_VALIDATED' THEN 'IDENTITY_VALIDATED'
    WHEN v_verdict = 'REJECT_GENERATED_ASSET' THEN 'REJECT_GENERATED_ASSET'
    WHEN v_verdict = '' THEN 'PENDING_IDENTITY_VALIDATION'
    ELSE 'VALIDATION_ERROR' END;
  v_status := CASE
    WHEN v_idstate = 'IDENTITY_VALIDATED' THEN 'GENERATED_VALIDATED'
    WHEN v_idstate = 'REJECT_GENERATED_ASSET' THEN 'REJECTED'
    ELSE 'GENERATED_REVIEW_REQUIRED' END;
  v_sup := public.fn_product_supplier_identity(p_product_id);
  v_variant_sku := nullif(p_variant->>'variant_sku','');
  v_variant_id  := nullif(p_variant->>'variant_id','');
  -- associate to the selected variant's supplier product id when present, else the product-level id.
  v_supplier_pid := coalesce(nullif(p_variant->>'supplier_product_id',''), v_sup->>'supplier_product_id');
  INSERT INTO public.commerce_generated_assets(
    tenant_id, product_id, supplier_product_id, variant_sku, variant_id,
    reference_asset_id, reference_asset_url, reference_provider, reference_rights_state,
    generation_provider, generation_model, generation_workflow, generation_job_id,
    storage_bucket, storage_ref, mime_type, width, height,
    identity_validation_status, identity_validation, commercial_asset_status, provenance)
  VALUES (
    p_tenant, p_product_id, v_supplier_pid, v_variant_sku, v_variant_id,
    nullif(p_reference->>'asset_id','')::uuid, p_reference->>'url',
    p_reference->>'provider', p_reference->>'rights_state',
    coalesce(p_generation->>'provider','GOOGLE_GEMINI'), p_generation->>'model',
    p_generation->>'workflow', p_generation->>'job_id',
    coalesce(p_generation->>'bucket','pulse-generated-media'), p_storage_ref,
    coalesce(p_generation->>'mime','image/png'),
    coalesce((p_generation->>'width')::int,1024), coalesce((p_generation->>'height')::int,1024),
    v_idstate, coalesce(p_identity,'{}'::jsonb), v_status,
    jsonb_build_object(
      'generation_provider', coalesce(p_generation->>'provider','GOOGLE_GEMINI'),
      'generation_model', p_generation->>'model',
      'generation_workflow', p_generation->>'workflow',
      'generation_job_id', p_generation->>'job_id',
      'reference', p_reference,
      'variant', coalesce(p_variant,'{}'::jsonb),
      'identity_validation', coalesce(p_identity,'{}'::jsonb),
      'product_asset_lock','enforced: generated output validated against the authorized reference SKU',
      'rights_note','generated derivative from an authorized reference; NOT customer-owned and NOT the supplier source asset',
      'registered_at', now()))
  RETURNING id INTO v_id;
  RETURN jsonb_build_object('ok',true,'generated_asset_id',v_id,
    'identity_validation_status', v_idstate, 'commercial_asset_status', v_status,
    'variant_sku', v_variant_sku,
    'publishable_candidate', (v_idstate='IDENTITY_VALIDATED'),
    'note','Registered as a generated commercial asset, associated with the canonical product and (when provided) the selected variant. Publishing still requires the normal review/publish gates; nothing is auto-published.');
END; $$;

-- 8) The edge runs as service_role (never auth.uid()); grant EXECUTE on the explicit-tenant
--    internals + recorder so the server can validate/associate a selected variant and so future
--    supplier-detail ingestion can persist variants. Signed-in users still only reach the
--    auth.uid() wrappers (public reader) and never the recorder.
GRANT EXECUTE ON FUNCTION public.fn_product_variants_for(uuid,uuid,text) TO service_role;
GRANT EXECUTE ON FUNCTION public.fn_variant_generation_eligibility_for(uuid,uuid,text,text,text) TO service_role;
GRANT EXECUTE ON FUNCTION public.fn_record_imported_variant(uuid,uuid,text,text,text,text,text,jsonb,jsonb,jsonb,jsonb,jsonb,text,text,boolean,boolean,jsonb) TO service_role;
