-- mig_597 (APPLIED + verified 2026-12-30, P0.2): correctly-isolated selftest for the storefront runtime OWNER-ISOLATED
-- STATE cases the legacy fn_storefront_runtime_selftest reported as DENIED_CROSS_TENANT (fixtures under a random tenant
-- it never impersonated). Verifies transitions, publish, ad-addressable no-spend, cross-tenant denial, country-context,
-- invalid transition, Shopify-blocked, generic-URL-blocked, claim-safety-on-approve under proper ownership (fixtures
-- owned by auth.uid()), with a rolled-back storefront clearance for the P0.1 image gate, all DML rolled back via a
-- sentinel (zero residue). Legacy runtime selftest's pure-logic + asset/generation cases continue to pass as-is; this
-- supersedes its owner-isolated state coverage. Verified: 10/10, 0 residue.
CREATE OR REPLACE FUNCTION public.fn_storefront_runtime_state_selftest()
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v jsonb := '[]'::jsonb; r jsonb; a jsonb;
  v_me uuid := auth.uid(); v_other uuid := '00000000-0000-4000-8000-00000000000c';
  v_prod uuid; pid uuid; pid_other uuid; pid2 uuid;
  v_sp text := 'RUNTIME_STATE_SELFTEST_SP'; v_img text := 'https://selftest.local/runtime.jpg';
  sar jsonb; rc jsonb; pm jsonb; pm_min jsonb;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  SELECT id INTO v_prod FROM public.commerce_products WHERE user_id=v_me LIMIT 1;
  IF v_prod IS NULL THEN RETURN jsonb_build_object('status','no_owned_product'); END IF;
  sar := jsonb_build_object('state','ASSETS_AVAILABLE','usable_count',1,'rejected_count',0,'fulfilment_supplier','cjdropshipping','supplier_product_id',v_sp,
     'primary_image', jsonb_build_object('source_url',v_img),
     'gallery', jsonb_build_array(jsonb_build_object('source_url',v_img,'rights_state','SUPPLIER_PROVIDED','origin_kind','SOURCE_SUPPLIER','original_source','cjdropshipping','is_primary',true)));
  rc := jsonb_build_object('generation_state','GENERATED','assets_state','ASSETS_AVAILABLE','claim_safety', jsonb_build_object('claim_scan_clean', true),'supplier_asset_refs', sar);
  pm := jsonb_build_object('product_title','Runtime State Cam','hero', jsonb_build_object('headline','Runtime State Cam'),'benefits', jsonb_build_array('a'),'trust', jsonb_build_object('copy','New.'),'shipping', jsonb_build_object('copy','Estimate'),'seo', jsonb_build_object('title','Runtime'),
     'assets_runtime', jsonb_build_object('state','ASSETS_AVAILABLE','gallery', jsonb_build_array(jsonb_build_object('source_url',v_img,'rights_state','SUPPLIER_PROVIDED','origin_kind','SOURCE_SUPPLIER','original_source','cjdropshipping','is_primary',true))));
  pm_min := jsonb_build_object('product_title','Min Cam');
  BEGIN
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,runtime_contract,supplier_asset_refs)
     VALUES (v_me,v_prod,'US','US','PULSE_STORE','TEST',pm,'DRAFT','REAL','DRAFT','UNPUBLISHED',91.79,'USD','USD',rc,sar) RETURNING id INTO pid;
    INSERT INTO public.commerce_store_projects(user_id,product_page_id,project_state,slug,source_kind) VALUES (v_me,pid,'DRAFT','runtimestate-'||left(replace(pid::text,'-',''),8),'REAL');
    INSERT INTO public.commerce_supplier_image_rights(source,supplier_product_id,image_ref,decision,permission_scope,licence_evidence,provenance,verified_at,is_synthetic,created_at,tenant_id)
     VALUES ('CJ',v_sp,v_img,'DISPLAY_AUTHORISED', jsonb_build_object('storefront',true,'research_display',false,'advertising',false,'derivative',false),jsonb_build_object('basis','runtime-state-selftest'),jsonb_build_object('selftest',true),now(),true,now(),v_me);
    r := public.fn_storefront_transition_state(pid,'IN_REVIEW');
    v := v || jsonb_build_object('case','transition_draft_to_in_review','pass',r->>'status'='ok' AND r->>'review_state'='IN_REVIEW','got',r->>'status');
    r := public.fn_storefront_transition_state(pid,'APPROVED');
    v := v || jsonb_build_object('case','transition_in_review_to_approved','pass',r->>'status'='ok','got',r->>'status');
    r := public.fn_storefront_transition_state(pid,'PUBLISHED');
    v := v || jsonb_build_object('case','transition_approved_to_published_pulse','pass',r->>'status'='ok' AND r->>'publication_state'='PUBLISHED','got',r->>'status');
    a := public.fn_storefront_ad_addressable(pid);
    v := v || jsonb_build_object('case','ad_addressable_no_campaign_no_spend','pass',(a->>'campaign_created')::boolean=false AND (a->>'ad_spend_authorized')::int=0 AND (a->>'meta_activated')::boolean=false AND (a->>'addressable')::boolean=true,'got',a->>'status');
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,runtime_contract,supplier_asset_refs)
     VALUES (v_other,v_prod,'US','US','PULSE_STORE','TEST',pm,'READY_FOR_REVIEW','REAL','APPROVED','PUBLISHED',91.79,'USD','USD',rc,sar) RETURNING id INTO pid_other;
    r := public.fn_storefront_transition_state(pid_other,'ARCHIVED');
    v := v || jsonb_build_object('case','cross_tenant_denied','pass',r->>'status'='DENIED_CROSS_TENANT','got',r->>'status');
    r := public.fn_storefront_change_country(pid,'DE');
    v := v || jsonb_build_object('case','country_switch_resolves_context','pass',r->>'status'='COUNTRY_CONTEXT_RESOLUTION_REQUIRED' AND (r->>'currency_only_conversion_permitted')::boolean=false,'got',r->>'status');
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,runtime_contract)
     VALUES (v_me,v_prod,'US','US','PULSE_STORE','TEST',pm_min,'DRAFT','REAL','DRAFT','UNPUBLISHED','{"claim_safety":{"claim_scan_clean":true}}'::jsonb) RETURNING id INTO pid2;
    r := public.fn_storefront_transition_state(pid2,'PUBLISHED');
    v := v || jsonb_build_object('case','invalid_transition_draft_to_published','pass',r->>'status'='INVALID_TRANSITION','got',r->>'status');
    r := public.fn_storefront_set_destination(pid2,'SHOPIFY',NULL,NULL);
    v := v || jsonb_build_object('case','shopify_blocked_without_connection','pass',r->>'status'='BLOCKED_EXTERNAL_SHOPIFY_CONNECTION','got',r->>'status');
    r := public.fn_storefront_set_destination(pid2,'GENERIC_EXTERNAL_URL',NULL,'not a url');
    v := v || jsonb_build_object('case','generic_url_invalid_blocked','pass',r->>'status' LIKE 'BLOCKED%','got',r->>'status');
    UPDATE public.commerce_product_pages SET runtime_contract='{"claim_safety":{"claim_scan_clean":false}}'::jsonb, review_state='IN_REVIEW' WHERE id=pid2;
    r := public.fn_storefront_transition_state(pid2,'APPROVED');
    v := v || jsonb_build_object('case','claim_safety_not_bypassed_on_approve','pass',r->>'status'='BLOCKED_CLAIM_SAFETY','got',r->>'status');
    RAISE EXCEPTION 'RUNTIME_STATE_SELFTEST_ROLLBACK';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'RUNTIME_STATE_SELFTEST_ROLLBACK' THEN
      RETURN jsonb_build_object('suite','storefront_runtime_state','status','error','detail',SQLERRM,'partial', v); END IF;
  END;
  RETURN jsonb_build_object('suite','storefront_runtime_state','total', jsonb_array_length(v),
    'passed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE (x->>'pass')::boolean),
    'failed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'all_pass', NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'residue_rolled_back', true, 'results', v);
END; $function$;
REVOKE ALL ON FUNCTION public.fn_storefront_runtime_state_selftest() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_storefront_runtime_state_selftest() TO authenticated;
