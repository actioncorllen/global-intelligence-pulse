-- mig_589 (APPLIED + verified 2026-12-30): add the STORE CREATION usage context (storefront_display) to the
-- canonical PAL engine fn_asset_use_eligibility, WITHOUT disturbing the research-display classifier
-- (fn_cj_image_display_classification) or any existing use. storefront_display = own-store retail display of the
-- product's image to sell it. CJ's 22 Nov 2026 email: own-store use is generally permitted BUT requires per-image
-- copyright+brand verification; so this use is allowed only when the asset is owned/licensed OR carries a per-image
-- own-store clearance (a DISPLAY_AUTHORISED commerce_supplier_image_rights row scoped {storefront:true}, image- or
-- product-specific, unrevoked, unexpired). Research (Discovery), advertising/derivative/ai/video (Creative),
-- download/export (owned-only), tenant isolation, provenance and the "never upgrade research/supplier/marketplace to
-- commercial/AI" rules are all preserved verbatim. Verified: fn_asset_use_eligibility_selftest 11/11 (now exercises
-- storefront_display across owned/marketplace/bare-supplier/evidence-scoped), fn_cj_image_rights_selftest 8/8.
CREATE OR REPLACE FUNCTION public.fn_asset_use_eligibility(p_product_id uuid, p_market text DEFAULT NULL::text, p_rights_state text DEFAULT NULL::text, p_source_provider text DEFAULT NULL::text, p_supplier_product_id text DEFAULT NULL::text, p_image_ref text DEFAULT NULL::text, p_provenance jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid(); v_owner uuid; v_class text;
  v_owned boolean; v_ai_ref boolean;
  v_cls jsonb; v_scope jsonb; v_expired boolean; v_evidence_ok boolean; v_research boolean;
  v_now timestamptz := now();
  f_adv boolean; f_deriv boolean; f_ai boolean; f_vid boolean;
  v_store_ev boolean := false; f_store boolean;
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

  -- STORE CREATION (own-store retail) per-image own-store clearance, checked directly against the rights registry
  -- (independent of the research-display classifier). Image-specific OR product-level, unrevoked, unexpired.
  IF NOT v_owned AND p_supplier_product_id IS NOT NULL THEN
    SELECT EXISTS (SELECT 1 FROM public.commerce_supplier_image_rights ir
       WHERE ir.supplier_product_id = p_supplier_product_id
         AND (ir.image_ref = p_image_ref OR ir.image_ref IS NULL)
         AND ir.decision = 'DISPLAY_AUTHORISED'
         AND coalesce((ir.permission_scope->>'storefront')::boolean,false)
         AND ir.revoked_at IS NULL
         AND ((ir.permission_scope->>'expires_at') IS NULL OR (ir.permission_scope->>'expires_at')::timestamptz > v_now))
    INTO v_store_ev;
  END IF;
  f_store := v_owned OR v_store_ev;

  RETURN jsonb_build_object(
    'status','ok','product_id',p_product_id::text,'market',upper(coalesce(p_market,'')),
    'origin_class', v_class,
    'owned_lane', v_owned,
    'evidence_level', coalesce(v_cls->>'evidence_level','none'),
    'evidence_classification', coalesce(v_cls->>'classification','NONE'),
    'evidence_expired', coalesce(v_expired,false),
    'attribution', jsonb_build_object(
       'source_provider', p_source_provider, 'supplier_product_id', p_supplier_product_id,
       'rights_state', p_rights_state,
       'ownership', CASE WHEN v_owned THEN 'TENANT_OWNED_OR_LICENSED' ELSE 'THIRD_PARTY' END),
    'uses', jsonb_build_object(
      'research_display',       jsonb_build_object('allowed', (v_owned OR v_research),
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED' WHEN v_research THEN 'PER_IMAGE_EVIDENCE' ELSE 'NO_AUTHORISATION' END),
      'storefront_display',     jsonb_build_object('allowed', f_store,
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED' WHEN v_store_ev THEN 'PER_IMAGE_OWN_STORE_EVIDENCE' ELSE 'NO_OWN_STORE_AUTHORISATION' END,
        'context','STORE_CREATION_OWN_STORE_RETAIL'),
      'customer_download',      jsonb_build_object('allowed', v_owned,
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED' ELSE 'NEVER_FOR_THIRD_PARTY' END),
      'commercial_advertising', jsonb_build_object('allowed', (v_owned OR f_adv),
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED' WHEN f_adv THEN 'PER_IMAGE_EVIDENCE' ELSE 'NO_AUTHORISATION' END),
      'derivative_creation',    jsonb_build_object('allowed', (v_owned OR f_deriv),
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED' WHEN f_deriv THEN 'PER_IMAGE_EVIDENCE' ELSE 'NO_AUTHORISATION' END),
      'ai_input',               jsonb_build_object('allowed', (v_owned OR v_ai_ref OR f_ai),
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED'
                      WHEN v_ai_ref THEN 'AUTHORISED_AI_REFERENCE'
                      WHEN f_ai THEN 'PER_IMAGE_AI_INPUT_EVIDENCE' ELSE 'NO_WRITTEN_AI_INPUT_PERMISSION' END),
      'video_production',       jsonb_build_object('allowed', (v_owned OR f_vid),
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED' WHEN f_vid THEN 'PER_IMAGE_EVIDENCE' ELSE 'NO_AUTHORISATION' END),
      'subscriber_export',      jsonb_build_object('allowed', v_owned,
        'basis', CASE WHEN v_owned THEN 'OWNED_OR_LICENSED' ELSE 'RESTRICTED_RESEARCH_NEVER_EXPORTABLE' END)
    ),
    'rules', jsonb_build_array(
      'Discovery(research_display), Store Creation(storefront_display) and Creative(advertising/derivative/ai/video) are INDEPENDENT contexts.',
      'Store Creation own-store display requires owned/licensed OR a per-image own-store clearance; CJ general permission alone is not individual authorisation.',
      'Image-analysis rights and generative-AI-input rights are INDEPENDENT; analyse-cleared never implies ai_input.',
      'A research/marketplace image, a bare supplier image, or a provider-global permission is NEVER upgraded to storefront, commercial or AI-input rights.',
      'Commercial/AI-input uses require per-image authoritative evidence (unrevoked, unexpired) OR an owned/licensed/authorised-upload asset OR an explicitly AI-reference-authorised asset.',
      'Customer download and subscriber export are permitted only for owned/licensed/uploaded assets; never third-party supplier/marketplace imagery.',
      'Revoked evidence is ignored; expired scope voids grants; tenant isolation enforced.'),
    'contract','pulse_asset_use_eligibility_v3_storefront_context');
END; $function$;
