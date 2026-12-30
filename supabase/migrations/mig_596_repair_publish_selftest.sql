-- mig_596 (APPLIED + verified 2026-12-30, P0.2): repair fn_storefront_publish_selftest (same fixture-ownership/
-- auth-context defect + P0.1 image-rights gate). Positive fixtures owned by auth.uid(); cross-tenant via a v_other-owned
-- fixture; rolled-back storefront clearance so publish_ok passes the image gate; product_id set to a caller-owned
-- product; all DML rolled back (zero residue). Preserves original security/secret-leak assertions. Verified: 9/9, 0 residue.
CREATE OR REPLACE FUNCTION public.fn_storefront_publish_selftest()
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v jsonb := '[]'::jsonb; r jsonb; render jsonb;
  v_me uuid := auth.uid(); v_other uuid := '00000000-0000-4000-8000-00000000000b';
  v_prod uuid; pid uuid; pid_other uuid; slug text;
  v_sp text := 'SELFTEST_PUB_SP'; v_img text := 'https://selftest.local/pub.jpg';
  ok_gate jsonb := '{"recommendation":"TEST","decision_tier":"STRONG_TEST","supplier_identity_state":"SUPPLIER_EXACT","market_supplier_match":"EXACT_CONFIRMED","subtype_price_valid":true,"stock_state":"IN_STOCK","economics_state":"VIABLE","product_confidence":"ACCEPTABLE","fulfilment_evidence":true,"no_critical_risk":true}'::jsonb;
  sar jsonb; rc jsonb; pm jsonb;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  SELECT id INTO v_prod FROM public.commerce_products WHERE user_id=v_me LIMIT 1;
  IF v_prod IS NULL THEN RETURN jsonb_build_object('status','no_owned_product'); END IF;
  sar := jsonb_build_object('state','ASSETS_AVAILABLE','usable_count',1,'rejected_count',0,'fulfilment_supplier','cjdropshipping','supplier_product_id',v_sp,
     'primary_image', jsonb_build_object('source_url',v_img),
     'gallery', jsonb_build_array(jsonb_build_object('source_url',v_img,'rights_state','SUPPLIER_PROVIDED','origin_kind','SOURCE_SUPPLIER','original_source','cjdropshipping','is_primary',true)));
  rc := jsonb_build_object('hero_variant','HERO_FEATURE_SPOTLIGHT','generation_state','GENERATED','assets_state','ASSETS_AVAILABLE','cta_structure','{}'::jsonb,'sections','[]'::jsonb,'claim_safety', jsonb_build_object('claim_scan_clean', true),'supplier_asset_refs', sar);
  pm := jsonb_build_object('product_title','Selftest Cam','hero', jsonb_build_object('headline','Selftest Cam'),'benefits', jsonb_build_array('a'),'trust', jsonb_build_object('copy','New.'),'shipping', jsonb_build_object('copy','Estimate'),'seo', jsonb_build_object('title','Selftest'),
     'assets_runtime', jsonb_build_object('state','ASSETS_AVAILABLE','gallery', jsonb_build_array(jsonb_build_object('source_url',v_img,'rights_state','SUPPLIER_PROVIDED','origin_kind','SOURCE_SUPPLIER','original_source','cjdropshipping','is_primary',true))));
  BEGIN
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,runtime_contract,supplier_asset_refs)
     VALUES (v_me,v_prod,'US','US','PULSE_STORE','QUALIFIED_TEST_NOT_HIGH_CONFIDENCE',pm,'READY_FOR_REVIEW','REAL','DRAFT','UNPUBLISHED',91.79,'USD','USD',rc,sar) RETURNING id INTO pid;
    INSERT INTO public.commerce_store_projects(user_id,product_page_id,project_state,slug,source_kind) VALUES (v_me,pid,'DRAFT','selftestpub-'||left(replace(pid::text,'-',''),8),'REAL');
    INSERT INTO public.commerce_supplier_image_rights(source,supplier_product_id,image_ref,decision,permission_scope,licence_evidence,provenance,verified_at,is_synthetic,created_at,tenant_id)
     VALUES ('CJ',v_sp,v_img,'DISPLAY_AUTHORISED', jsonb_build_object('storefront',true,'research_display',false,'advertising',false,'derivative',false),jsonb_build_object('basis','publish-selftest'),jsonb_build_object('selftest',true),now(),true,now(),v_me);
    r := public.fn_storefront_publish(pid, ok_gate, v_me);
    v := v || jsonb_build_object('case','publish_requires_approved','pass', r->>'status'='NOT_APPROVED','got',r->>'status');
    render := public.fn_public_storefront_render((SELECT csp.slug FROM public.commerce_store_projects csp WHERE csp.product_page_id=pid));
    v := v || jsonb_build_object('case','renderer_notfound_for_draft','pass', render->>'status'='NOT_FOUND','got',render->>'status');
    PERFORM public.fn_storefront_transition_state(pid,'IN_REVIEW');
    PERFORM public.fn_storefront_transition_state(pid,'APPROVED');
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,runtime_contract,supplier_asset_refs)
     VALUES (v_other,v_prod,'US','US','PULSE_STORE','QUALIFIED_TEST_NOT_HIGH_CONFIDENCE',pm,'READY_FOR_REVIEW','REAL','APPROVED','UNPUBLISHED',91.79,'USD','USD',rc,sar) RETURNING id INTO pid_other;
    r := public.fn_storefront_publish(pid_other, ok_gate, v_me);
    v := v || jsonb_build_object('case','publish_cross_tenant_denied','pass', r->>'status'='DENIED_CROSS_TENANT','got',r->>'status');
    r := public.fn_storefront_publish(pid, ok_gate || '{"recommendation":"WATCH"}'::jsonb, v_me);
    v := v || jsonb_build_object('case','publish_failclosed_bad_gate','pass', r->>'status'='BLOCKED_TEST_ELIGIBILITY','got',r->>'status');
    r := public.fn_storefront_publish(pid, ok_gate, v_me); slug := r->>'slug';
    v := v || jsonb_build_object('case','publish_ok','pass', r->>'status'='ok' AND r->>'publication_state'='PUBLISHED' AND r->>'destination_url' IS NOT NULL,'got',r->>'status');
    v := v || jsonb_build_object('case','publish_checkout_not_configured','pass', r->>'checkout_state'='CHECKOUT_NOT_CONFIGURED','got',r->>'checkout_state');
    render := public.fn_public_storefront_render(slug);
    v := v || jsonb_build_object('case','renderer_ok_for_published','pass', render->>'status'='OK' AND (render->'storefront'->'checkout'->>'state')='CHECKOUT_NOT_CONFIGURED','got',render->>'status');
    v := v || jsonb_build_object('case','renderer_no_secrets','pass',
          NOT (render::text ILIKE '%landed%' OR render::text ILIKE '%supplier_cost%' OR render::text ILIKE '%accessToken%' OR render::text ILIKE '%"wps"%' OR render::text ILIKE '%decision_classification%' OR render::text ILIKE '%user_id%'),'got','checked');
    render := public.fn_public_storefront_render('does-not-exist-'||left(replace(gen_random_uuid()::text,'-',''),8));
    v := v || jsonb_build_object('case','renderer_notfound_unknown','pass', render->>'status'='NOT_FOUND','got',render->>'status');
    RAISE EXCEPTION 'PUBLISH_SELFTEST_ROLLBACK';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'PUBLISH_SELFTEST_ROLLBACK' THEN
      RETURN jsonb_build_object('suite','pulse_hosted_publish','status','error','detail',SQLERRM,'partial', v); END IF;
  END;
  RETURN jsonb_build_object('suite','pulse_hosted_publish','total', jsonb_array_length(v),
    'passed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE (x->>'pass')::boolean),
    'failed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'all_pass', NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'residue_rolled_back', true, 'results', v);
END; $function$;
