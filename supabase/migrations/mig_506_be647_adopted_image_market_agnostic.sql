-- mig_506_be647_adopted_image_market_agnostic.sql
-- =============================================================================
-- BE647 cross-market acceptance (image continuity, extends BE645/mig_504).
-- -----------------------------------------------------------------------------
-- A product's authorized research-reference image is a property of the PRODUCT,
-- not of a single market: the same catalogue image should display wherever the
-- product is shown (My research in any market, and the market-comparison page).
-- BE645 carried the adopted image with market = the catalogue row's market (FR),
-- which made fn_product_explorer.has_display_image resolve it ONLY in the FR
-- view ((i.market IS NULL OR i.market=v_mkt)). On a GB/DE/US comparison/research
-- view the market-scoped lookup misses -> broken/absent image.
--
-- Fix (zero-cost, backend, rights-safe): carry the adopted research-reference
-- image as MARKET-AGNOSTIC (market = NULL) so the single authorized asset resolves
-- for the product in every market context, and backfill the already-adopted rows.
-- Rights unchanged (PROVIDER_DISCOVERY_REFERENCE / REFERENCE_ONLY, tenant-private,
-- KALODATA attribution); the signed delivery (fn_product_image_signed_ref ->
-- kalodata-research-image-url) is market-agnostic already. The product still only
-- APPEARS in a market where it has its own decision/signals; NULL market just means
-- the image is not market-restricted when it does appear.
-- =============================================================================

CREATE OR REPLACE FUNCTION public.fn_adopt_carry_research_image(
  p_tenant uuid, p_new_product uuid, p_catalogue_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE
  c public.platform_catalogue%rowtype;
  v_cleared boolean;
  v_owner uuid;
  v_src record;
  v_id uuid;
BEGIN
  IF p_tenant IS NULL OR p_new_product IS NULL OR p_catalogue_id IS NULL THEN
    RETURN jsonb_build_object('carried',false,'reason','missing_args'); END IF;

  SELECT user_id INTO v_owner FROM public.commerce_products WHERE id=p_new_product;
  IF v_owner IS NULL THEN RETURN jsonb_build_object('carried',false,'reason','product_not_found'); END IF;
  IF v_owner <> p_tenant THEN RETURN jsonb_build_object('carried',false,'reason','cross_tenant_rejected'); END IF;

  SELECT * INTO c FROM public.platform_catalogue WHERE id=p_catalogue_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('carried',false,'reason','catalogue_not_found'); END IF;

  SELECT display_cache_images_cleared INTO v_cleared
  FROM public.catalogue_source_rights WHERE source_provider=c.source_provider;
  IF coalesce(v_cleared,false) IS NOT TRUE THEN
    RETURN jsonb_build_object('carried',false,'reason','image_rights_not_cleared','source',c.source_provider); END IF;

  IF c.image_state NOT IN ('AUTHORIZED','AUTHORIZED_RESEARCH_REFERENCE') OR coalesce(c.image_ref,'')='' THEN
    RETURN jsonb_build_object('carried',false,'reason','no_authorized_catalogue_image','image_state',c.image_state); END IF;

  IF EXISTS (SELECT 1 FROM public.product_image_assets
             WHERE tenant_id=p_tenant AND product_id=p_new_product AND storage_ref=c.image_ref) THEN
    RETURN jsonb_build_object('carried',true,'reason','already_present','storage_ref',c.image_ref); END IF;

  SELECT storage_ref, content_hash, source_url, source_entity_id, observed_at, source_url_expires_at
    INTO v_src
  FROM public.product_image_assets
  WHERE product_id=c.source_product_id AND storage_ref=c.image_ref AND cache_state='CACHED'
    AND coalesce(is_fixture,false)=false
  ORDER BY is_primary DESC NULLS LAST, observed_at DESC NULLS LAST
  LIMIT 1;

  INSERT INTO public.product_image_assets
    (tenant_id, product_id, market, image_url, source_provider, source_url, source_entity_id,
     rights_state, availability, is_primary, observed_at, provenance,
     storage_ref, source_url_expires_at, cache_state, content_hash)
  VALUES (
     p_tenant, p_new_product, NULL,  -- BE647: market-agnostic so the product image resolves in any market context
     c.image_ref, c.source_provider, v_src.source_url,
     coalesce(v_src.source_entity_id, c.source_product_id::text),
     'PROVIDER_DISCOVERY_REFERENCE', 'AVAILABLE', true, coalesce(v_src.observed_at, now()),
     jsonb_build_object(
       'authority','REFERENCE_ONLY','lane','DISCOVERY','provider',c.source_provider,
       'captured_from','catalogue_adopt','catalogue_id',p_catalogue_id::text,
       'catalogue_source_product_id', c.source_product_id::text,'image_state',c.image_state,
       'market_scope','PRODUCT_LEVEL_ALL_MARKETS',
       'delivery','SELF_HOSTED_SIGNED','delivery_endpoint','kalodata-research-image-url',
       'rights_basis','AUTHORIZED_RESEARCH_REFERENCE; display_cache_images_cleared',
       'note','authorized shared-catalogue research-reference image carried into the adopting tenant private research copy; market-agnostic (product-level) so it displays in My research and market comparison across markets; REFERENCE_ONLY; never ads/storefront/commercial creative; exact catalogue product image (no substitution/generation)'),
     c.image_ref, v_src.source_url_expires_at, 'CACHED', v_src.content_hash)
  ON CONFLICT DO NOTHING
  RETURNING id INTO v_id;

  IF v_id IS NULL THEN
    RETURN jsonb_build_object('carried',true,'reason','conflict_noop','storage_ref',c.image_ref); END IF;

  RETURN jsonb_build_object('carried',true,'asset_id',v_id,'storage_ref',c.image_ref,'market_scope','ALL_MARKETS',
    'rights_state','PROVIDER_DISCOVERY_REFERENCE','authority','REFERENCE_ONLY',
    'commercial_use','NOT_CLEARED_REFERENCE_ONLY','delivery','SELF_HOSTED_SIGNED');
END; $fn$;

-- Backfill: make already-carried adopted research-reference images market-agnostic.
UPDATE public.product_image_assets
SET market = NULL
WHERE provenance->>'captured_from' = 'catalogue_adopt'
  AND rights_state = 'PROVIDER_DISCOVERY_REFERENCE'
  AND market IS NOT NULL;
