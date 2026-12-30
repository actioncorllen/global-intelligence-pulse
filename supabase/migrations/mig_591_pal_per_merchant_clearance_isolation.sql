-- mig_591 (APPLIED + verified 2026-12-30): enforce §2 merchant isolation of commercial asset clearances. An
-- own-store / advertising clearance recorded by one merchant (tenant) must NOT authorize another merchant using the
-- same product/image URL. Adds commerce_supplier_image_rights.tenant_id; the recorder stamps it; the merchant-
-- commercial checks in fn_asset_use_eligibility (storefront_display, commercial_advertising, derivative_creation)
-- are tenant-scoped to the caller. The research-display (Discovery / SaaS, provider-level — not merchant-specific)
-- path is unchanged. Storefront never grants derivative (independent scope booleans). Verified: fn_pal_usage_context_
-- selftest pass 14/14 (incl. cross-merchant isolation + storefront!=derivative independence), fixtures rolled back
-- (registry 0 rows); fn_asset_use_eligibility_selftest ok; fn_cj_image_rights_selftest ok; contract selftest pass.
ALTER TABLE public.commerce_supplier_image_rights ADD COLUMN IF NOT EXISTS tenant_id uuid;

CREATE OR REPLACE FUNCTION public.fn_record_verified_product_image_clearance(
  p_page_id uuid, p_image_refs text[], p_scope text, p_evidence jsonb)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  r public.commerce_product_pages%rowtype;
  v_uid uuid; v_sp text; v_supplier text; v_gallery text[]; v_ref text; v_scope jsonb;
  v_adv boolean; v_deriv boolean; v_recorded int := 0; v_skipped int := 0; v_bad text[] := '{}';
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  v_uid := auth.uid();
  SELECT * INTO r FROM public.commerce_product_pages WHERE id=p_page_id AND user_id=v_uid;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','not_found_or_not_owned'); END IF;
  IF upper(coalesce(p_scope,'')) NOT IN ('OWN_STORE_RETAIL_SELL_PRODUCT','OWN_CHANNEL_TIKTOK_SHOP') THEN
    RETURN jsonb_build_object('status','rejected_scope','detail','scope must be OWN_STORE_RETAIL_SELL_PRODUCT or OWN_CHANNEL_TIKTOK_SHOP (no SaaS/blanket scope)');
  END IF;
  IF p_image_refs IS NULL OR array_length(p_image_refs,1) IS NULL THEN RETURN jsonb_build_object('status','rejected_no_images'); END IF;
  IF EXISTS (SELECT 1 FROM unnest(p_image_refs) x WHERE btrim(coalesce(x,''))='' OR x IN ('*','all','ALL','%','ALLOW_ALL')) THEN
    RETURN jsonb_build_object('status','rejected_blanket','detail','wildcard/blank image refs not allowed; list specific image URLs');
  END IF;
  IF coalesce(p_evidence->>'copyright_verified','') <> 'true' OR coalesce(p_evidence->>'brand_verified','') <> 'true'
     OR coalesce(btrim(p_evidence->>'basis'),'') = '' OR coalesce(btrim(p_evidence->>'verified_by'),'') = ''
     OR coalesce(btrim(p_evidence->>'verified_on'),'') = '' THEN
    RETURN jsonb_build_object('status','rejected_insufficient_evidence','detail','evidence must include copyright_verified=true, brand_verified=true, basis, verified_by, verified_on');
  END IF;
  v_sp := r.supplier_asset_refs->>'supplier_product_id';
  v_supplier := coalesce(r.supplier_asset_refs->>'fulfilment_supplier','cjdropshipping');
  IF v_sp IS NULL THEN RETURN jsonb_build_object('status','no_supplier_product_id'); END IF;
  v_adv := coalesce(p_evidence->>'advertising_rights','')='true' AND coalesce(p_evidence->>'modification_rights','')='true';
  v_deriv := coalesce(p_evidence->>'modification_rights','')='true';
  v_scope := jsonb_build_object('storefront', true, 'research_display', false, 'advertising', v_adv,
    'derivative', v_deriv, 'ai_input', false, 'video', false, 'context', upper(p_scope));
  SELECT array_agg(a->>'source_url') INTO v_gallery
  FROM jsonb_array_elements(coalesce(r.page_model->'assets_runtime'->'gallery','[]'::jsonb)) a;
  FOREACH v_ref IN ARRAY p_image_refs LOOP
    IF v_gallery IS NULL OR NOT (v_ref = ANY(v_gallery)) THEN v_bad := v_bad || v_ref; CONTINUE; END IF;
    IF EXISTS (SELECT 1 FROM public.commerce_supplier_image_rights ir
               WHERE ir.supplier_product_id=v_sp AND ir.image_ref=v_ref AND ir.tenant_id=v_uid
                 AND ir.decision='DISPLAY_AUTHORISED'
                 AND coalesce((ir.permission_scope->>'storefront')::boolean,false) AND ir.revoked_at IS NULL) THEN
      v_skipped := v_skipped + 1; CONTINUE;
    END IF;
    INSERT INTO public.commerce_supplier_image_rights
      (source, supplier_id, supplier_product_id, image_ref, decision, permission_scope, licence_evidence, provenance, verified_at, is_synthetic, created_at, tenant_id)
    VALUES ('CJ', v_supplier, v_sp, v_ref, 'DISPLAY_AUTHORISED', v_scope,
            p_evidence || jsonb_build_object('note','per-image copyright+brand verification by founder; CJ issues no licence letters; own-merchant context only (not SaaS)'),
            jsonb_build_object('recorded_by','fn_record_verified_product_image_clearance','page_id',p_page_id,'product_id',r.product_id,'tenant',v_uid,'recorded_at',now()),
            now(), false, now(), v_uid);
    v_recorded := v_recorded + 1;
  END LOOP;
  RETURN jsonb_build_object('status','ok','recorded',v_recorded,'skipped_existing',v_skipped,
    'rejected_not_in_gallery', to_jsonb(v_bad), 'scope', v_scope, 'supplier_product_id', v_sp, 'product_id', r.product_id, 'tenant', v_uid);
END; $function$;

CREATE OR REPLACE FUNCTION public.fn_asset_use_eligibility(p_product_id uuid, p_market text DEFAULT NULL::text, p_rights_state text DEFAULT NULL::text, p_source_provider text DEFAULT NULL::text, p_supplier_product_id text DEFAULT NULL::text, p_image_ref text DEFAULT NULL::text, p_provenance jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid(); v_owner uuid; v_class text; v_owned boolean; v_ai_ref boolean;
  v_cls jsonb; v_scope jsonb; v_expired boolean; v_evidence_ok boolean; v_research boolean;
  v_now timestamptz := now(); f_adv boolean; f_deriv boolean; f_ai boolean; f_vid boolean;
  v_store_ev boolean := false; v_adv_ev boolean := false; v_deriv_ev boolean := false; f_store boolean;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF p_product_id IS NULL THEN RETURN jsonb_build_object('status','invalid_args'); END IF;
  SELECT user_id INTO v_owner FROM public.commerce_products WHERE id=p_product_id;
  IF v_owner IS NULL THEN RETURN jsonb_build_object('status','product_not_found'); END IF;
  IF v_owner <> v_uid THEN RETURN jsonb_build_object('status','cross_tenant_rejected'); END IF;

  v_class := public.fn_asset_rights_class(p_rights_state, p_source_provider, coalesce(p_provenance,'{}'::jsonb));
  v_owned := v_class IN ('CUSTOMER_OWNED','EXPLICITLY_LICENSED') OR upper(coalesce(p_rights_state,''))='FIRST_PARTY_OWNED';
  v_ai_ref := v_class = 'AUTHORIZED_FOR_AI_REFERENCE';

  IF NOT v_owned AND p_supplier_product_id IS NOT NULL AND p_source_provider IS NOT NULL THEN
    v_cls := public.fn_cj_image_display_classification(p_source_provider, p_supplier_product_id, p_image_ref);
  END IF;
  v_scope := coalesce(v_cls->'permission_scope','{}'::jsonb);
  v_expired := (v_scope->>'expires_at') IS NOT NULL AND (v_scope->>'expires_at')::timestamptz < v_now;
  v_evidence_ok := coalesce(v_cls->>'classification','') = 'DISPLAY_AUTHORISED' AND NOT v_expired;
  v_research := coalesce((v_cls->'rights'->>'research_display')::boolean,false) AND NOT v_expired;
  f_adv   := v_evidence_ok AND coalesce((v_scope->>'advertising')::boolean,false);
  f_deriv := v_evidence_ok AND coalesce((v_scope->>'derivative')::boolean,false);
  f_ai    := v_evidence_ok AND coalesce((v_scope->>'ai_input')::boolean,false);
  f_vid   := v_evidence_ok AND coalesce((v_scope->>'video')::boolean,false);

  IF NOT v_owned AND p_supplier_product_id IS NOT NULL THEN
    SELECT bool_or(coalesce((permission_scope->>'storefront')::boolean,false)),
           bool_or(coalesce((permission_scope->>'advertising')::boolean,false)),
           bool_or(coalesce((permission_scope->>'derivative')::boolean,false))
    INTO v_store_ev, v_adv_ev, v_deriv_ev
    FROM public.commerce_supplier_image_rights ir
    WHERE ir.supplier_product_id = p_supplier_product_id
      AND (ir.image_ref = p_image_ref OR ir.image_ref IS NULL)
      AND ir.decision = 'DISPLAY_AUTHORISED' AND ir.tenant_id = v_uid AND ir.revoked_at IS NULL
      AND ((ir.permission_scope->>'expires_at') IS NULL OR (ir.permission_scope->>'expires_at')::timestamptz > v_now);
  END IF;
  f_store := v_owned OR coalesce(v_store_ev,false);

  RETURN jsonb_build_object(
    'status','ok','product_id',p_product_id::text,'market',upper(coalesce(p_market,'')),
    'origin_class', v_class, 'owned_lane', v_owned,
    'evidence_level', coalesce(v_cls->>'evidence_level','none'),
    'evidence_classification', coalesce(v_cls->>'classification','NONE'),
    'evidence_expired', coalesce(v_expired,false),
    'attribution', jsonb_build_object('source_provider', p_source_provider, 'supplier_product_id', p_supplier_product_id,
       'rights_state', p_rights_state, 'tenant', v_uid,
       'ownership', CASE WHEN v_owned THEN 'TENANT_OWNED_OR_LICENSED' ELSE 'THIRD_PARTY' END),
    'uses', jsonb_build_object(
      'research_display',       jsonb_build_object('allowed', (v_owned OR v_research),
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED' WHEN v_research THEN 'PER_IMAGE_EVIDENCE' ELSE 'NO_AUTHORISATION' END),
      'storefront_display',     jsonb_build_object('allowed', f_store,
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED' WHEN v_store_ev THEN 'PER_IMAGE_MERCHANT_OWN_STORE_CLEARANCE' ELSE 'NO_OWN_STORE_AUTHORISATION' END,
        'context','STORE_CREATION_OWN_STORE_RETAIL','tenant_scoped',true),
      'customer_download',      jsonb_build_object('allowed', v_owned,
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED' ELSE 'NEVER_FOR_THIRD_PARTY' END),
      'commercial_advertising', jsonb_build_object('allowed', (v_owned OR f_adv OR coalesce(v_adv_ev,false)),
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED' WHEN f_adv THEN 'PER_IMAGE_EVIDENCE' WHEN v_adv_ev THEN 'PER_IMAGE_MERCHANT_CLEARANCE' ELSE 'NO_AUTHORISATION' END,
        'context','CREATIVE_ADVERTISING','tenant_scoped',true),
      'derivative_creation',    jsonb_build_object('allowed', (v_owned OR f_deriv OR coalesce(v_deriv_ev,false)),
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED' WHEN f_deriv THEN 'PER_IMAGE_EVIDENCE' WHEN v_deriv_ev THEN 'PER_IMAGE_MERCHANT_CLEARANCE' ELSE 'NO_AUTHORISATION' END,
        'context','CREATIVE_MODIFICATION','tenant_scoped',true),
      'ai_input',               jsonb_build_object('allowed', (v_owned OR v_ai_ref OR f_ai),
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED' WHEN v_ai_ref THEN 'AUTHORISED_AI_REFERENCE' WHEN f_ai THEN 'PER_IMAGE_AI_INPUT_EVIDENCE' ELSE 'NO_WRITTEN_AI_INPUT_PERMISSION' END),
      'video_production',       jsonb_build_object('allowed', (v_owned OR f_vid),
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED' WHEN f_vid THEN 'PER_IMAGE_EVIDENCE' ELSE 'NO_AUTHORISATION' END),
      'subscriber_export',      jsonb_build_object('allowed', v_owned,
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED' ELSE 'RESTRICTED_RESEARCH_NEVER_EXPORTABLE' END)
    ),
    'rules', jsonb_build_array(
      'Discovery(research_display), Store Creation(storefront_display) and Creative(advertising/derivative/ai/video) are INDEPENDENT contexts.',
      'Merchant-specific commercial clearances (storefront/advertising/derivative) are tenant-scoped: one merchant clearance never authorizes another for the same product/image.',
      'Store Creation own-store display requires owned/licensed OR a per-image own-store clearance for THIS merchant; CJ general permission alone is not individual authorisation.',
      'Storefront permission does not grant creative modification: advertising/derivative require their own scope.',
      'Image-analysis and generative-AI-input rights are INDEPENDENT; analyse-cleared never implies ai_input.',
      'Research/marketplace/bare-supplier/provider-global is NEVER upgraded to storefront, commercial or AI-input.',
      'Customer download and subscriber export only for owned/licensed/uploaded assets.',
      'Revoked evidence ignored; expired scope voids grants; tenant isolation enforced.'),
    'contract','pulse_asset_use_eligibility_v4_merchant_scoped_contexts');
END; $function$;

CREATE OR REPLACE FUNCTION public.fn_pal_usage_context_selftest()
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_prod uuid; v_me uuid := auth.uid(); v_other uuid := '00000000-0000-4000-8000-000000000009';
  v_sp text := 'PAL_SELFTEST_SP_0001';
  v_img text := 'https://pal.selftest/img1.jpg'; v_img2 text := 'https://pal.selftest/img2.jpg'; v_img3 text := 'https://pal.selftest/img3.jpg';
  neg jsonb; owned jsonb; notfound jsonb; pos_store jsonb; pos_adv jsonb; v_cross jsonb; fails text[] := '{}';
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  SELECT id INTO v_prod FROM public.commerce_products WHERE user_id = v_me LIMIT 1;
  IF v_prod IS NULL THEN RETURN jsonb_build_object('status','no_owned_product'); END IF;

  neg := public.fn_asset_use_eligibility(v_prod,'US','SUPPLIER_PROVIDED','CJ',v_sp,v_img);
  IF (neg->'uses'->'storefront_display'->>'allowed')::boolean THEN fails := fails||'neg_storefront_allowed'; END IF;
  IF (neg->'uses'->'commercial_advertising'->>'allowed')::boolean THEN fails := fails||'neg_adv_allowed'; END IF;
  IF (neg->'uses'->'research_display'->>'allowed')::boolean THEN fails := fails||'neg_research_allowed'; END IF;

  owned := public.fn_asset_use_eligibility(v_prod,'US','FIRST_PARTY_OWNED',NULL,NULL,NULL);
  IF NOT (owned->'uses'->'storefront_display'->>'allowed')::boolean THEN fails := fails||'owned_storefront_denied'; END IF;
  IF NOT (owned->'uses'->'commercial_advertising'->>'allowed')::boolean THEN fails := fails||'owned_adv_denied'; END IF;
  IF NOT (owned->'uses'->'research_display'->>'allowed')::boolean THEN fails := fails||'owned_research_denied'; END IF;

  notfound := public.fn_asset_use_eligibility('00000000-0000-0000-0000-0000000000aa'::uuid,'US','SUPPLIER_PROVIDED','CJ',v_sp,v_img);
  IF coalesce(notfound->>'status','') <> 'product_not_found' THEN fails := fails||'notfound_not_guarded'; END IF;

  BEGIN
    INSERT INTO public.commerce_supplier_image_rights(source,supplier_product_id,image_ref,decision,permission_scope,licence_evidence,provenance,verified_at,is_synthetic,created_at,tenant_id)
    VALUES ('CJ',v_sp,v_img,'DISPLAY_AUTHORISED', jsonb_build_object('storefront',true,'research_display',false,'advertising',false,'derivative',false),
      jsonb_build_object('basis','pal-selftest'),jsonb_build_object('selftest',true),now(),true,now(),v_me);
    INSERT INTO public.commerce_supplier_image_rights(source,supplier_product_id,image_ref,decision,permission_scope,licence_evidence,provenance,verified_at,is_synthetic,created_at,tenant_id)
    VALUES ('CJ',v_sp,v_img2,'DISPLAY_AUTHORISED', jsonb_build_object('storefront',true,'research_display',false,'advertising',true,'derivative',true),
      jsonb_build_object('basis','pal-selftest-adv'),jsonb_build_object('selftest',true),now(),true,now(),v_me);
    INSERT INTO public.commerce_supplier_image_rights(source,supplier_product_id,image_ref,decision,permission_scope,licence_evidence,provenance,verified_at,is_synthetic,created_at,tenant_id)
    VALUES ('CJ',v_sp,v_img3,'DISPLAY_AUTHORISED', jsonb_build_object('storefront',true,'research_display',false,'advertising',false,'derivative',false),
      jsonb_build_object('basis','pal-selftest-other-merchant'),jsonb_build_object('selftest',true),now(),true,now(),v_other);

    pos_store := public.fn_asset_use_eligibility(v_prod,'US','SUPPLIER_PROVIDED','CJ',v_sp,v_img);
    IF NOT (pos_store->'uses'->'storefront_display'->>'allowed')::boolean THEN fails := fails||'pos_storefront_denied'; END IF;
    IF (pos_store->'uses'->'commercial_advertising'->>'allowed')::boolean THEN fails := fails||'storefront_leaked_to_adv'; END IF;
    IF (pos_store->'uses'->'derivative_creation'->>'allowed')::boolean THEN fails := fails||'storefront_leaked_to_derivative'; END IF;

    pos_adv := public.fn_asset_use_eligibility(v_prod,'US','SUPPLIER_PROVIDED','CJ',v_sp,v_img2);
    IF NOT (pos_adv->'uses'->'storefront_display'->>'allowed')::boolean THEN fails := fails||'adv_row_storefront_denied'; END IF;
    IF NOT (pos_adv->'uses'->'commercial_advertising'->>'allowed')::boolean THEN fails := fails||'adv_clearance_not_granting_adv'; END IF;
    IF NOT (pos_adv->'uses'->'derivative_creation'->>'allowed')::boolean THEN fails := fails||'adv_clearance_not_granting_deriv'; END IF;

    v_cross := public.fn_asset_use_eligibility(v_prod,'US','SUPPLIER_PROVIDED','CJ',v_sp,v_img3);
    IF (v_cross->'uses'->'storefront_display'->>'allowed')::boolean THEN fails := fails||'cross_merchant_clearance_leaked'; END IF;

    RAISE EXCEPTION 'PAL_SELFTEST_ROLLBACK';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'PAL_SELFTEST_ROLLBACK' THEN
      RETURN jsonb_build_object('status','error','detail',SQLERRM,'partial_fails',to_jsonb(fails)); END IF;
  END;

  RETURN jsonb_build_object('status', CASE WHEN array_length(fails,1) IS NULL THEN 'pass' ELSE 'fail' END,
    'failures', to_jsonb(fails), 'checks', 14,
    'note','synthetic clearances (incl. a cross-merchant row) rolled back; commerce_supplier_image_rights unchanged');
END; $function$;
