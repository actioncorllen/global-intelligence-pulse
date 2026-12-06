-- STRATELOQ — BE388 (Unified Supplier Architecture completion). B.1 supplier-first economics unification.
-- Applied to production via authenticated apply_migration. No provider call here; $0.
--
-- GAP (BE388-USA): the canonical economics engine fn_resolve_supplier_economics reads the confirmed SKU from
-- commerce_concrete_supplier_resolution (the MARKET-FIRST pathway: opportunity concept -> concrete product from
-- marketplace evidence -> supplier). A genuinely EXACT_VARIANT_VERIFIED SUPPLIER-FIRST binding lives in
-- commerce_cross_supplier_identity (+ a research variant designation) and never populated concrete_resolution,
-- so for supplier-first products the engine saw no confirmed SKU and fell back to a CANDIDATE_LISTING basis —
-- unable to supply authoritative variant/cost/stock/delivery evidence.
--
-- FIX (reuse-first, no separate CJ calculator, no 17.7k rewrite of the customer-facing engine): make a genuinely
-- verified supplier-first binding populate the SAME canonical commerce_concrete_supplier_resolution the engine
-- already reads. fn_materialize_supplier_first_resolution projects an EXACT_VARIANT_VERIFIED cross-identity
-- binding (+ its research variant designation) into a CONCRETE_RESOLVED row with the confirmed SKU, so BOTH
-- fn_resolve_supplier_economics (variant/cost/stock/delivery, via sp.vev per-variant evidence) AND
-- fn_product_supplier_state read it through one unified canonical table. Both pathways now converge on the same
-- canonical product/opportunity architecture (the directive's requirement), and the economics engine is unchanged.
--
-- STRICT IDENTITY PRESERVED: materialization is fail-closed — it requires (a) the product to belong to the tenant,
-- (b) a bound cross_identity with identity_tier = EXACT_VARIANT_VERIFIED AND variant_verified = true, (c) a research
-- variant designation (a specific SKU) that EXISTS in the supplier variant catalogue, AND (d) a fresh re-confirmation
-- from the authoritative strict engine fn_cross_supplier_exact_variant_check (exact = true, 30-day window). Weaker
-- tiers (SAME_PRODUCT_IDENTITY, SIMILAR_ONLY, UNVERIFIED) are refused. Country isolation preserved (per-market).
-- Nothing is weakened: the official-URL + exact gates in fn_product_supplier_state are untouched.

CREATE OR REPLACE FUNCTION public.fn_materialize_supplier_first_resolution(
  p_tenant uuid, p_product uuid, p_market text, p_persist boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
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

  -- (b) genuinely EXACT_VARIANT_VERIFIED, variant-verified, bound supplier-first binding
  SELECT * INTO v_ci FROM public.commerce_cross_supplier_identity
    WHERE tenant_id=p_tenant AND opportunity_product_id=p_product AND market=v_mkt
      AND coalesce(bound,false)=true
      AND upper(coalesce(identity_tier,''))='EXACT_VARIANT_VERIFIED'
      AND coalesce(variant_verified,false)=true
    ORDER BY updated_at DESC NULLS LAST, created_at DESC NULLS LAST LIMIT 1;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok',false,'reason','no_exact_variant_verified_binding'); END IF;
  v_src := lower(coalesce(v_ci.source,'cjdropshipping')); v_spid := v_ci.supplier_product_id;

  -- (c) research variant designation (a specific SKU) present and in the supplier catalogue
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

  -- (d) fresh authoritative re-confirmation via the strict engine (no weakening)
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

  RETURN jsonb_build_object('ok',true,'persisted',true,'market',v_mkt,'selected_sku',v_sku,
    'selected_supplier_product_id',v_spid,'variant_key',v_variant_key,'identity_result','EXACT_VARIANT_VERIFIED',
    'note','Supplier-first EXACT binding projected into the canonical concrete-resolution table; the economics engine now reads the confirmed variant/cost/stock/delivery evidence for supplier-first products.',
    'contract','pulse_materialize_supplier_first_resolution_v1');
END; $function$;

-- Fail-closed selftest (zero-fixture, real-data gating): refuses an unknown product and refuses a non-EXACT
-- binding (the ski-mask is SAME_PRODUCT_IDENTITY, not EXACT_VARIANT_VERIFIED, so it must NOT be materialized).
CREATE OR REPLACE FUNCTION public.fn_supplier_first_resolution_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE c jsonb := '[]'::jsonb; r jsonb; v_pass int:=0; v_fail int:=0;
  v_founder uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61';
BEGIN
  -- unknown product for a tenant -> product_not_found_for_tenant
  r := public.fn_materialize_supplier_first_resolution(v_founder, gen_random_uuid(), 'ZZ', false);
  c := c || jsonb_build_object('check','UNKNOWN_PRODUCT_REFUSED','ok',(r->>'ok')='false' AND (r->>'reason')='product_not_found_for_tenant');
  -- ski-mask (founder tenant, GB) is SAME_PRODUCT_IDENTITY (bound, variant NOT verified) -> must be refused (non-persisting dry run)
  r := public.fn_materialize_supplier_first_resolution(v_founder, '56a6af36-68f7-4138-9d29-941245f266b2'::uuid, 'GB', false);
  c := c || jsonb_build_object('check','NON_EXACT_BINDING_REFUSED','ok',(r->>'ok')='false' AND (r->>'reason')='no_exact_variant_verified_binding','detail',r->>'reason');
  SELECT count(*) FILTER (WHERE (x->>'ok')::boolean), count(*) FILTER (WHERE NOT (x->>'ok')::boolean)
    INTO v_pass, v_fail FROM jsonb_array_elements(c) x;
  RETURN jsonb_build_object('ok', v_fail=0, 'passed', v_pass, 'failed', v_fail, 'checks', c,
    'note','Fail-closed: supplier-first resolution materialized ONLY from a genuinely EXACT_VARIANT_VERIFIED + variant-verified binding with a catalogued designated SKU and a fresh authoritative exact-check.',
    'contract','pulse_supplier_first_resolution_selftest_v1');
END; $function$;