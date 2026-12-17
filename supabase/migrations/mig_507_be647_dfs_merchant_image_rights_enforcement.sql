-- mig_507_be647_dfs_merchant_image_rights_enforcement.sql
-- =============================================================================
-- BE647 §3 — Resolve the pre-existing DataForSEO image-gallery security test
-- failure through CORRECT RIGHTS ENFORCEMENT (not by weakening the test).
-- -----------------------------------------------------------------------------
-- fn_product_gallery_selftest.no_ai_or_web_sources asserts the display-image
-- table (product_image_assets) contains ONLY providers cleared for customer
-- image display: CJ_SUPPLIER, EBAY_BROWSE, FASTMOSS, KALODATA. Four
-- product_image_assets rows for source_provider='DATAFORSEO_MERCHANT' violated
-- this. DATAFORSEO_MERCHANT is NOT display-cleared (catalogue_source_rights:
-- display_cleared=false, display_derived_cleared=false, display_cache_images_cleared=false;
-- Google Shopping/Amazon merchant listings, reference-only until legal sign-off),
-- so it must never hold customer-facing display-image assets. The four rows are
-- also synthetic placeholders (image_url = https://img.example.invalid/a.jpg, the
-- reserved .invalid TLD), carry no genuine evidence, and none of their products are
-- published to platform_catalogue.
--
-- Enforcement: delete display-image rows for the uncleared DATAFORSEO_MERCHANT
-- provider. This upholds the invariant (display table = display-cleared providers
-- only) and makes the test pass legitimately. The test/allow-list is unchanged
-- (DATAFORSEO_MERCHANT is NOT added), FastMoss retirement is untouched (FASTMOSS
-- rows are not affected), and no genuine image evidence is lost.
-- (Numbered 507 — the next free repo number after the 500–506 series.)
-- =============================================================================

DELETE FROM public.product_image_assets
WHERE source_provider = 'DATAFORSEO_MERCHANT'
  AND NOT EXISTS (
    SELECT 1 FROM public.catalogue_source_rights r
    WHERE r.source_provider = 'DATAFORSEO_MERCHANT'
      AND (coalesce(r.display_cleared,false)
        OR coalesce(r.display_derived_cleared,false)
        OR coalesce(r.display_cache_images_cleared,false))
  );
