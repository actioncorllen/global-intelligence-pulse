-- mig_595 (APPLIED + verified 2026-12-30, P0.2): repair fn_storefront_publish_lifecycle_selftest. Fixture-ownership +
-- auth-context defect: it passed u1/u2 as p_actor, but v_actor := coalesce(auth.uid(), p_actor) lets the real caller's
-- uid override, so random-owner fixtures were cross-tenant to the caller. Repaired: positive fixtures owned by
-- auth.uid(); cross-tenant via a separate v_other-owned fixture; a rolled-back storefront clearance so the P0.1
-- image-rights gate passes; product_id set to a caller-owned product; ALL DML rolled back via a sentinel (zero
-- residue, no DELETE cleanup). Verified: 11/11 pass, 0 residue. Canonical source = deployed function.
CREATE OR REPLACE FUNCTION public.fn_storefront_publish_lifecycle_selftest()
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v jsonb := '[]'::jsonb; r jsonb; render jsonb;
  v_me uuid := auth.uid(); v_other uuid := '00000000-0000-4000-8000-00000000000a';
  v_prod uuid; pid uuid; pid_other uuid; pid_bad_dest uuid; pid_bad_claim uuid; slug text;
  v_review text; v_model_intact boolean;
  v_sp text := 'LIFECYCLE_SELFTEST_SP'; v_img text := 'https://selftest.local/lifecycle.jpg';
  ok_gate jsonb := '{"recommendation":"TEST","decision_tier":"STRONG_TEST","supplier_identity_state":"SUPPLIER_EXACT","market_supplier_match":"EXACT_CONFIRMED","subtype_price_valid":true,"stock_state":"IN_STOCK","economics_state":"VIABLE","product_confidence":"ACCEPTABLE","fulfilment_evidence":true,"no_critical_risk":true}'::jsonb;
  sar jsonb; rc jsonb; pm jsonb;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  SELECT id INTO v_prod FROM public.commerce_products WHERE user_id = v_me LIMIT 1;
  IF v_prod IS NULL THEN RETURN jsonb_build_object('status','no_owned_product'); END IF;
  sar := jsonb_build_object('state','ASSETS_AVAILABLE','usable_count',1,'rejected_count',0,'fulfilment_supplier','cjdropshipping','supplier_product_id',v_sp,
     'primary_image', jsonb_build_object('source_url',v_img),
     'gallery', jsonb_build_array(jsonb_build_object('source_url',v_img,'rights_state','SUPPLIER_PROVIDED','origin_kind','SOURCE_SUPPLIER','original_source','cjdropshipping','is_primary',true)));
  rc := jsonb_build_object('hero_variant','HERO_FEATURE_SPOTLIGHT','generation_state','GENERATED','assets_state','ASSETS_AVAILABLE','claim_safety', jsonb_build_object('claim_scan_clean', true),'supplier_asset_refs', sar);
  pm := jsonb_build_object('product_title','Lifecycle Cam','hero', jsonb_build_object('headline','Lifecycle Cam'),'benefits', jsonb_build_array('a'),'trust', jsonb_build_object('copy','New.'),'shipping', jsonb_build_object('copy','Estimate'),'seo', jsonb_build_object('title','Lifecycle'),
     'assets_runtime', jsonb_build_object('state','ASSETS_AVAILABLE','gallery', jsonb_build_array(jsonb_build_object('source_url',v_img,'rights_state','SUPPLIER_PROVIDED','origin_kind','SOURCE_SUPPLIER','original_source','cjdropshipping','is_primary',true))));
  BEGIN
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,runtime_contract,supplier_asset_refs)
     VALUES (v_me,v_prod,'US','US','PULSE_STORE','QUALIFIED_TEST_NOT_HIGH_CONFIDENCE',pm,'READY_FOR_REVIEW','REAL','APPROVED','UNPUBLISHED',91.79,'USD','USD',rc,sar) RETURNING id INTO pid;
    INSERT INTO public.commerce_store_projects(user_id,product_page_id,project_state,slug,source_kind) VALUES (v_me,pid,'DRAFT','lifecycle-'||left(replace(pid::text,'-',''),8),'REAL');
    r := public.fn_storefront_publish(pid, ok_gate, v_me);
    v := v || jsonb_build_object('case','publish_blocked_without_clearance','pass',(r->>'status'='BLOCKED_IMAGE_RIGHTS_NOT_AUTHORIZED'),'got',r->>'status');
    INSERT INTO public.commerce_supplier_image_rights(source,supplier_product_id,image_ref,decision,permission_scope,licence_evidence,provenance,verified_at,is_synthetic,created_at,tenant_id)
    VALUES ('CJ',v_sp,v_img,'DISPLAY_AUTHORISED', jsonb_build_object('storefront',true,'research_display',false,'advertising',false,'derivative',false),jsonb_build_object('basis','lifecycle-selftest'),jsonb_build_object('selftest',true),now(),true,now(),v_me);
    r := public.fn_storefront_publish(pid, ok_gate, v_me); slug := r->>'slug';
    v := v || jsonb_build_object('case','owner_publish_ok','pass',(r->>'status'='ok' AND r->>'publication_state'='PUBLISHED'),'got',r->>'status');
    v := v || jsonb_build_object('case','slug_shape_valid','pass',(slug ~ '^p[0-9a-f]{12}$'),'got',slug);
    render := public.fn_public_storefront_render(slug);
    v := v || jsonb_build_object('case','render_published_ok','pass',(render->>'status'='OK'),'got',render->>'status');
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,runtime_contract,supplier_asset_refs)
     VALUES (v_other,v_prod,'US','US','PULSE_STORE','QUALIFIED_TEST_NOT_HIGH_CONFIDENCE',pm,'READY_FOR_REVIEW','REAL','APPROVED','UNPUBLISHED',91.79,'USD','USD',rc,sar) RETURNING id INTO pid_other;
    r := public.fn_storefront_transition_state(pid_other,'PUBLISHED');
    v := v || jsonb_build_object('case','cross_tenant_denied','pass',(r->>'status'='DENIED_CROSS_TENANT'),'got',r->>'status');
    r := public.fn_storefront_transition_state(pid,'APPROVED');
    v := v || jsonb_build_object('case','owner_unpublish_ok','pass',(r->>'status'='ok' AND r->>'publication_state'='UNPUBLISHED'),'got',r->>'publication_state');
    render := public.fn_public_storefront_render(slug);
    v := v || jsonb_build_object('case','render_notfound_after_unpublish','pass',(render->>'status'='NOT_FOUND'),'got',render->>'status');
    SELECT review_state, (page_model->>'product_title'='Lifecycle Cam') INTO v_review, v_model_intact FROM public.commerce_product_pages WHERE id=pid;
    v := v || jsonb_build_object('case','draft_preserved_after_unpublish','pass',(v_review='APPROVED' AND v_model_intact),'got',v_review);
    r := public.fn_storefront_publish(pid, ok_gate, v_me);
    v := v || jsonb_build_object('case','republish_ok','pass',(r->>'status'='ok' AND r->>'publication_state'='PUBLISHED'),'got',r->>'status');
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,runtime_contract,supplier_asset_refs)
     VALUES (v_me,v_prod,'US','US','EXISTING_STORE','QUALIFIED_TEST_NOT_HIGH_CONFIDENCE',pm,'READY_FOR_REVIEW','REAL','APPROVED','UNPUBLISHED',91.79,'USD','USD',rc,sar) RETURNING id INTO pid_bad_dest;
    r := public.fn_storefront_publish(pid_bad_dest, ok_gate, v_me);
    v := v || jsonb_build_object('case','invalid_destination_blocked','pass',(r->>'status'='BLOCKED_DESTINATION'),'got',r->>'status');
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,runtime_contract,supplier_asset_refs)
     VALUES (v_me,v_prod,'US','US','PULSE_STORE','QUALIFIED_TEST_NOT_HIGH_CONFIDENCE',pm,'READY_FOR_REVIEW','REAL','APPROVED','UNPUBLISHED',91.79,'USD','USD', rc || jsonb_build_object('claim_safety', jsonb_build_object('claim_scan_clean', false)), sar) RETURNING id INTO pid_bad_claim;
    r := public.fn_storefront_publish(pid_bad_claim, ok_gate, v_me);
    v := v || jsonb_build_object('case','unsafe_claims_blocked','pass',(r->>'status'='BLOCKED_CLAIM_SAFETY'),'got',r->>'status');
    RAISE EXCEPTION 'LIFECYCLE_SELFTEST_ROLLBACK';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'LIFECYCLE_SELFTEST_ROLLBACK' THEN
      RETURN jsonb_build_object('suite','pulse_hosted_publish_lifecycle','status','error','detail',SQLERRM,'partial', v); END IF;
  END;
  RETURN jsonb_build_object('suite','pulse_hosted_publish_lifecycle','total', jsonb_array_length(v),
    'passed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE (x->>'pass')::boolean),
    'failed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'all_pass', NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'residue_rolled_back', true, 'results', v);
END; $function$;
