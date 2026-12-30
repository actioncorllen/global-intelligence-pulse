-- mig_607 (APPLIED + verified 2026-12-30, final regression): reconcile fn_storefront_public_parity_selftest(page,uid)
-- with the post-P0.1 contract. Two changes, both idempotent, both leaving the registry unchanged (whole publish path is
-- inside the existing SELFTEST_ROLLBACK block, so nothing persists):
--   1) Inject a rolled-back synthetic storefront clearance for the target page's gallery before the publish, so the full
--      publish->render parity path can run on any page without the real rights registry (otherwise the correct P0.1
--      image-rights gate blocks publish and the publish-dependent checks cannot run — a misleading red).
--   2) Update the stale image provenance_class expectation: the renderer now returns the accurate canonical label
--      'MERCHANT_AUTHORIZED_STOREFRONT_DISPLAY' (post-P0.1), so accept it alongside the legacy
--      'SOURCE_SUPPLIER_RIGHTS_CLEARED'. Not a weakening — the product output is correct; the expected string was stale.
-- Verified: 10/10 on the real dash-cam page, zero residue, registry still 0.
DO $do$
DECLARE src text; newsrc text; anchor text; inject text; prov_old text; prov_new text;
BEGIN
  src := pg_get_functiondef('public.fn_storefront_public_parity_selftest(uuid,uuid)'::regprocedure);
  newsrc := src;
  -- (1) clearance injection — only if not already present
  IF position('''selftest'',''public_parity''' in newsrc) = 0 THEN
    anchor := 'v_pub := public.fn_storefront_publish(p_page_id, ''{}''::jsonb, p_uid);';
    inject := '-- mig_607: rolled-back synthetic storefront clearance for this page gallery so the parity path can publish on any'||chr(10)
      ||'    -- page without fabricating persistent rights (whole block rolls back via SELFTEST_ROLLBACK).'||chr(10)
      ||'    INSERT INTO public.commerce_supplier_image_rights(source,supplier_product_id,image_ref,decision,permission_scope,provenance,verified_at,is_synthetic,created_at,tenant_id)'||chr(10)
      ||'    SELECT v_supplier, v_supplier_pid, g->>''source_url'', ''DISPLAY_AUTHORISED'', jsonb_build_object(''storefront'',true),'||chr(10)
      ||'           jsonb_build_object(''selftest'',''public_parity''), now(), true, now(), p_uid'||chr(10)
      ||'    FROM jsonb_array_elements(coalesce((SELECT page_model->''assets_runtime''->''gallery'' FROM public.commerce_product_pages WHERE id=p_page_id),''[]''::jsonb)) g'||chr(10)
      ||'    WHERE g->>''source_url'' IS NOT NULL;'||chr(10)
      ||'    '||anchor;
    newsrc := replace(newsrc, anchor, inject);
  END IF;
  -- (2) provenance_class expectation — accept the canonical post-P0.1 label
  prov_old := 'v_sf->''assets''->>''provenance_class'' = ''SOURCE_SUPPLIER_RIGHTS_CLEARED''';
  prov_new := 'v_sf->''assets''->>''provenance_class'' IN (''MERCHANT_AUTHORIZED_STOREFRONT_DISPLAY'',''SOURCE_SUPPLIER_RIGHTS_CLEARED'')';
  IF position(prov_old in newsrc) > 0 THEN newsrc := replace(newsrc, prov_old, prov_new); END IF;
  IF newsrc <> src THEN EXECUTE newsrc; RAISE NOTICE 'public_parity selftest reconciled'; ELSE RAISE NOTICE 'public_parity already reconciled'; END IF;
END $do$;
