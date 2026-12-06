-- STRATELOQ — BE388 (Unified Supplier Architecture live acceptance). §4 catalogue pathway fix-to-completion.
-- Applied to production via authenticated apply_migration. No provider call here; $0.
--
-- DEFECT (demonstrated with the Phone Camera Macro Lens Clip, canonical product 4f6ea36a-9b26-45f8-813f-56af57edf057):
--   fn_catalogue_publish derived the rights-register key as upper(coalesce(provider_product_native, source_store)).
--   A real CJ supplier-first product carries extended->>'source_store' = 'cjdropshipping', so the key became
--   'CJDROPSHIPPING' — which does NOT match the catalogue_source_rights row keyed 'CJ'. The publish therefore
--   fail-closed with RIGHTS_NOT_CLEARED for every genuine CJ supplier-first product, so the shared catalogue could
--   never be populated from the supplier-first pathway. Every other function in the unified supplier architecture
--   (fn_product_supplier_state, fn_catalogue_browse, fn_catalogue_adopt, the economics engine) keys CJ as 'CJ' via
--   public.fn_supplier_provider_canon; only fn_catalogue_publish used a raw upper(), the outlier.
--
-- FIX (smallest, reuse-first, provider-neutral): resolve the source-rights key through the SAME canonicaliser the
--   rest of the architecture uses — public.fn_supplier_provider_canon — instead of a raw upper(). The canonicaliser
--   remaps supplier aliases (cjdropshipping -> CJ, aliexpress -> ALIEXPRESS) and passes any other source through as
--   its uppercase form (BRIGHTDATA -> BRIGHTDATA, DATAFORSEO_MERCHANT -> DATAFORSEO_MERCHANT), so non-supplier
--   cleared sources are unaffected and a genuinely unknown source still fails closed (no matching rights row ->
--   RIGHTS_NOT_CLEARED). Nothing else changes: the display_derived_cleared fail-closed gate, the image gate
--   (PENDING_AUTHORIZED_MEDIA unless display_cache_images_cleared + publishable_present), and the stored
--   rights_basis are all preserved. platform_catalogue.source_provider is now stored canonical ('CJ'), so the
--   read-time rights re-checks in fn_catalogue_browse / fn_catalogue_browse_markets / fn_catalogue_adopt (which
--   join catalogue_source_rights ON source_provider) resolve consistently. No founder-attestation guard is bypassed
--   (publication authorisation here is the source display-rights clearance, not supplier-URL recording).

CREATE OR REPLACE FUNCTION public.fn_catalogue_publish(p_source_product_id uuid, p_market text, p_published_by text DEFAULT 'platform'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_market,''))); v_prod public.commerce_products%rowtype;
  v_src text; v_ccy text; v_disp_cleared boolean; v_img_cleared boolean; v_img_rights jsonb; v_image text; v_img_state text;
  v_band text; v_decision text; v_score numeric; v_conf text; v_cov numeric;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.ecommerce_market_universe WHERE country_code=v_mkt AND coalesce(ecommerce_eligible,false)=true)
    THEN RETURN jsonb_build_object('status','UNSUPPORTED_MARKET','market',v_mkt); END IF;
  SELECT * INTO v_prod FROM public.commerce_products WHERE id=p_source_product_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','PRODUCT_NOT_FOUND'); END IF;
  -- BE388: resolve the source-rights key through the canonical supplier/provider mapping (reuse-first), so a real
  -- CJ supplier-first product (source_store='cjdropshipping') maps to the 'CJ' rights row rather than 'CJDROPSHIPPING'.
  v_src := public.fn_supplier_provider_canon(coalesce(v_prod.extended->>'provider_product_native', v_prod.extended->>'source_store', 'UNKNOWN'));
  SELECT display_derived_cleared, display_cache_images_cleared INTO v_disp_cleared, v_img_cleared
    FROM public.catalogue_source_rights WHERE source_provider=v_src;
  IF coalesce(v_disp_cleared,false) IS NOT TRUE THEN
    RETURN jsonb_build_object('status','RIGHTS_NOT_CLEARED','source_provider',v_src,'dimension','display_derived',
      'note','permission to display derived product intelligence to subscribers is not cleared for this source; fail-closed'); END IF;
  v_ccy := coalesce(v_prod.price_currency, (SELECT default_currency FROM public.ecommerce_market_universe WHERE country_code=v_mkt));
  SELECT opportunity_band, decision, product_opportunity_score, overall_evidence_confidence, coverage
    INTO v_band, v_decision, v_score, v_conf, v_cov
    FROM public.product_opportunity_decisions
    WHERE product_id=p_source_product_id AND country_code=v_mkt AND coalesce(is_fixture,false)=false
    ORDER BY created_at DESC LIMIT 1;
  v_img_rights := public.fn_product_commercial_rights(p_source_product_id);
  IF coalesce(v_img_cleared,false) IS TRUE AND coalesce((v_img_rights->>'publishable_present')::boolean,false) THEN
    SELECT storage_ref INTO v_image FROM public.product_image_assets
      WHERE product_id=p_source_product_id AND coalesce(is_fixture,false)=false AND storage_ref IS NOT NULL
      ORDER BY is_primary DESC, created_at DESC LIMIT 1;
    v_img_state := CASE WHEN v_image IS NOT NULL THEN 'AUTHORIZED' ELSE 'PENDING_AUTHORIZED_MEDIA' END;
  ELSE v_image := NULL; v_img_state := 'PENDING_AUTHORIZED_MEDIA'; END IF;
  INSERT INTO public.platform_catalogue
    (source_product_id, source_provider, market, currency, title, category, opportunity_band, decision, opportunity_score, evidence_confidence, coverage, freshness_as_of, is_stale, image_ref, image_state, provenance, rights_basis, published_by, published_at, updated_at, withdrawn_at)
  VALUES
    (p_source_product_id, v_src, v_mkt, v_ccy, v_prod.title, coalesce(v_prod.extended->>'fastmoss_category', v_prod.category),
     v_band, v_decision, v_score, v_conf, v_cov, v_prod.last_observed_at,
     (v_prod.last_observed_at IS NOT NULL AND v_prod.last_observed_at < now()-interval '336 hours'),
     v_image, v_img_state,
     jsonb_build_object('source_provider',v_src,'market',v_mkt,'first_observed_at',v_prod.first_observed_at,'rights_basis','display_derived_cleared'),
     'DISPLAY_DERIVED_CLEARED', coalesce(p_published_by,'platform'), now(), now(), NULL)
  ON CONFLICT (source_product_id, market) DO UPDATE SET
     currency=excluded.currency, title=excluded.title, category=excluded.category,
     opportunity_band=excluded.opportunity_band, decision=excluded.decision, opportunity_score=excluded.opportunity_score,
     evidence_confidence=excluded.evidence_confidence, coverage=excluded.coverage, freshness_as_of=excluded.freshness_as_of,
     is_stale=excluded.is_stale, image_ref=excluded.image_ref, image_state=excluded.image_state,
     provenance=excluded.provenance, updated_at=now(), withdrawn_at=NULL;
  RETURN jsonb_build_object('status','PUBLISHED','market',v_mkt,'source_provider',v_src,'image_state',v_img_state,
    'opportunity_band',v_band,'decision',v_decision,'contract','platform_catalogue_publish_v2');
END; $function$;
