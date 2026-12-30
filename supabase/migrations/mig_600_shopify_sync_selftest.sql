-- mig_600 (APPLIED 2026-12-30, P1 Shopify sync): fixture + mocked-response selftest. Verifies authorized-media-only
-- payload, apply-with-mock, idempotency, dedup (single map per page/connection), inventory + price ops, media-rights
-- fail-closed, retry/recovery after a rights fix, live PENDING (no network/OAuth), cross-tenant denial, and revocation
-- staling maps. Shopify-bound pages use destination='EXISTING_STORE' (Shopify specifics live in the connection). All
-- DML rolled back via a sentinel (zero residue). Verified: 11/11 pass, 0 residue. No live OAuth, no network, no publish.
CREATE OR REPLACE FUNCTION public.fn_shopify_sync_selftest()
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE
  v jsonb := '[]'::jsonb; r jsonb;
  v_me uuid := auth.uid(); v_other uuid := '00000000-0000-4000-8000-00000000000d';
  v_prod uuid; conn_me uuid; page1 uuid; page2 uuid; page_other uuid; v_mapcount int;
  v_sp text := 'SHOP_SELFTEST_SP1'; v_sp2 text := 'SHOP_SELFTEST_SP2';
  img_auth text := 'https://selftest.local/shop-auth.jpg'; img_noauth text := 'https://selftest.local/shop-noauth.jpg'; img2 text := 'https://selftest.local/shop-p2.jpg';
  mock jsonb := '{"shopify_product_gid":"gid://shopify/Product/111"}'::jsonb;
  pm1 jsonb; pm2 jsonb; sar1 jsonb; sar2 jsonb;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  SELECT id INTO v_prod FROM public.commerce_products WHERE user_id=v_me LIMIT 1;
  IF v_prod IS NULL THEN RETURN jsonb_build_object('status','no_owned_product'); END IF;
  sar1 := jsonb_build_object('state','ASSETS_AVAILABLE','fulfilment_supplier','cjdropshipping','supplier_product_id',v_sp);
  sar2 := jsonb_build_object('state','ASSETS_AVAILABLE','fulfilment_supplier','cjdropshipping','supplier_product_id',v_sp2);
  pm1 := jsonb_build_object('product_title','Shop Sync Cam','brand','Strateloq','category','electronics','assets_runtime',
     jsonb_build_object('gallery', jsonb_build_array(
        jsonb_build_object('source_url',img_auth,'rights_state','SUPPLIER_PROVIDED','original_source','cjdropshipping'),
        jsonb_build_object('source_url',img_noauth,'rights_state','SUPPLIER_PROVIDED','original_source','cjdropshipping'))));
  pm2 := jsonb_build_object('product_title','Shop Sync Cam 2','assets_runtime',
     jsonb_build_object('gallery', jsonb_build_array(jsonb_build_object('source_url',img2,'rights_state','SUPPLIER_PROVIDED','original_source','cjdropshipping'))));
  BEGIN
    INSERT INTO public.commerce_store_connections(user_id,provider,store_domain,connection_state) VALUES (v_me,'SHOPIFY','selftest.myshopify.com','CONNECTED') RETURNING id INTO conn_me;
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,supplier_asset_refs)
      VALUES (v_me,v_prod,'US','US','EXISTING_STORE','TEST',pm1,'READY_FOR_REVIEW','REAL','APPROVED','UNPUBLISHED',91.79,'USD','USD',sar1) RETURNING id INTO page1;
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,supplier_asset_refs)
      VALUES (v_me,v_prod,'US','US','EXISTING_STORE','TEST',pm2,'READY_FOR_REVIEW','REAL','APPROVED','UNPUBLISHED',49.00,'USD','USD',sar2) RETURNING id INTO page2;
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,supplier_asset_refs)
      VALUES (v_other,v_prod,'US','US','EXISTING_STORE','TEST',pm1,'READY_FOR_REVIEW','REAL','APPROVED','UNPUBLISHED',91.79,'USD','USD',sar1) RETURNING id INTO page_other;
    INSERT INTO public.commerce_supplier_image_rights(source,supplier_product_id,image_ref,decision,permission_scope,provenance,verified_at,is_synthetic,tenant_id)
      VALUES ('CJ',v_sp,img_auth,'DISPLAY_AUTHORISED', jsonb_build_object('storefront',true),jsonb_build_object('selftest',true),now(),true,v_me);

    r := public.fn_shopify_build_sync_payload(page1, conn_me);
    v := v || jsonb_build_object('case','build_payload_authorized_media_only','pass', r->>'status'='ok' AND (r->>'authorized_image_count')::int=1,'got',r->>'authorized_image_count');
    r := public.fn_shopify_sync_apply(page1, conn_me,'FULL','key-full-000001', mock);
    v := v || jsonb_build_object('case','apply_full_with_mock','pass', r->>'status'='APPLIED' AND r->>'shopify_product_gid'='gid://shopify/Product/111','got',r->>'status');
    r := public.fn_shopify_sync_apply(page1, conn_me,'FULL','key-full-000001', mock);
    v := v || jsonb_build_object('case','idempotent_rerun_same_key','pass', r->>'status'='SKIPPED_IDEMPOTENT','got',r->>'status');
    r := public.fn_shopify_sync_apply(page1, conn_me,'FULL','key-full-000002', mock);
    SELECT count(*) INTO v_mapcount FROM public.commerce_shopify_product_map WHERE connection_id=conn_me AND product_page_id=page1;
    v := v || jsonb_build_object('case','dedup_single_map_per_page','pass', r->>'status'='APPLIED' AND v_mapcount=1,'got',v_mapcount);
    r := public.fn_shopify_sync_apply(page1, conn_me,'INVENTORY','key-inv-0000001', mock);
    v := v || jsonb_build_object('case','inventory_op_applied','pass', r->>'status'='APPLIED','got',r->>'status');
    r := public.fn_shopify_sync_apply(page1, conn_me,'PRICE','key-price-000001', mock);
    v := v || jsonb_build_object('case','price_op_applied','pass', r->>'status'='APPLIED','got',r->>'status');
    r := public.fn_shopify_sync_apply(page2, conn_me,'FULL','key-p2-0000001', mock);
    v := v || jsonb_build_object('case','media_rights_blocked_no_clearance','pass', r->>'status'='BLOCKED_IMAGE_RIGHTS_NOT_AUTHORIZED','got',r->>'status');
    INSERT INTO public.commerce_supplier_image_rights(source,supplier_product_id,image_ref,decision,permission_scope,provenance,verified_at,is_synthetic,tenant_id)
      VALUES ('CJ',v_sp2,img2,'DISPLAY_AUTHORISED', jsonb_build_object('storefront',true),jsonb_build_object('selftest',true),now(),true,v_me);
    r := public.fn_shopify_sync_apply(page2, conn_me,'FULL','key-p2-0000002', mock);
    v := v || jsonb_build_object('case','retry_after_rights_fix_applied','pass', r->>'status'='APPLIED','got',r->>'status');
    r := public.fn_shopify_sync_apply(page1, conn_me,'FULL','key-live-000001', NULL);
    v := v || jsonb_build_object('case','live_pending_no_network','pass', r->>'status'='PENDING_LIVE_CALL','got',r->>'status');
    r := public.fn_shopify_sync_apply(page_other, conn_me,'FULL','key-x-00000001', mock);
    v := v || jsonb_build_object('case','cross_tenant_denied','pass', r->>'status'='DENIED_CROSS_TENANT','got',r->>'status');
    r := public.fn_shopify_revoke_connection(conn_me);
    v := v || jsonb_build_object('case','revoke_stales_maps','pass', r->>'status'='REVOKED' AND (r->>'staled_maps')::int>=1
        AND NOT EXISTS (SELECT 1 FROM public.commerce_shopify_product_map WHERE connection_id=conn_me AND sync_state<>'STALE_REVOKED'),'got',r->>'staled_maps');

    RAISE EXCEPTION 'SHOPIFY_SYNC_SELFTEST_ROLLBACK';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'SHOPIFY_SYNC_SELFTEST_ROLLBACK' THEN
      RETURN jsonb_build_object('suite','shopify_sync','status','error','detail',SQLERRM,'partial', v); END IF;
  END;
  RETURN jsonb_build_object('suite','shopify_sync','total', jsonb_array_length(v),
    'passed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE (x->>'pass')::boolean),
    'failed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'all_pass', NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'residue_rolled_back', true, 'results', v);
END; $fn$;
REVOKE ALL ON FUNCTION public.fn_shopify_sync_selftest() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_shopify_sync_selftest() TO authenticated;
