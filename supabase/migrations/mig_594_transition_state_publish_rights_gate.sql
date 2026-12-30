-- mig_594 (APPLIED + verified 2026-12-30): close the publish-rights bypass in fn_storefront_transition_state.
-- Transitioning APPROVED -> PUBLISHED now requires >=1 merchant-authorized display image (canonical storefront_display),
-- identical to fn_storefront_publish, for every destination. Fail-closed. All other lifecycle logic unchanged.
-- Verified: fn_storefront_transition_state(dash cam,'PUBLISHED') -> BLOCKED_IMAGE_RIGHTS_NOT_AUTHORIZED, page stays
-- UNPUBLISHED/APPROVED (no mutation).
CREATE OR REPLACE FUNCTION public.fn_storefront_transition_state(p_page_id uuid, p_target_state text, p_actor uuid DEFAULT NULL::uuid)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_pg public.commerce_product_pages%rowtype;
  v_actor uuid := coalesce(auth.uid(), p_actor);
  v_cur text; v_tgt text := upper(coalesce(p_target_state,''));
  v_allowed boolean := false; v_clean boolean; v_dest text; v_pubstate text; v_puburl text;
  v_conn public.commerce_store_connections%rowtype; v_auth int;
BEGIN
  IF NOT public.fn_is_founder() THEN
    RETURN jsonb_build_object('status','FORBIDDEN_FOUNDER_ONLY','error','founder_only',
      'message','Creating, editing, publishing or selling a store is limited to the Strateloq founder account. Your plan includes product research, comparison and saving.');
  END IF;
  SELECT * INTO v_pg FROM public.commerce_product_pages WHERE id = p_page_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','PAGE_NOT_FOUND'); END IF;
  IF v_actor IS NOT NULL AND v_pg.user_id IS NOT NULL AND v_actor <> v_pg.user_id THEN
    RETURN jsonb_build_object('status','DENIED_CROSS_TENANT');
  END IF;
  v_cur := upper(coalesce(v_pg.review_state,'DRAFT'));
  v_allowed := (v_cur='DRAFT'     AND v_tgt IN ('IN_REVIEW','ARCHIVED'))
            OR (v_cur='IN_REVIEW' AND v_tgt IN ('APPROVED','DRAFT','ARCHIVED'))
            OR (v_cur='APPROVED'  AND v_tgt IN ('PUBLISHED','IN_REVIEW','ARCHIVED'))
            OR (v_cur='PUBLISHED' AND v_tgt IN ('APPROVED','ARCHIVED'))
            OR (v_cur='ARCHIVED'  AND v_tgt IN ('DRAFT'));
  IF NOT v_allowed THEN
    RETURN jsonb_build_object('status','INVALID_TRANSITION','from',v_cur,'to',v_tgt,'note','transition not permitted by the storefront lifecycle');
  END IF;
  IF v_tgt IN ('APPROVED','PUBLISHED') THEN
    v_clean := coalesce((v_pg.runtime_contract->'claim_safety'->>'claim_scan_clean')::boolean, true);
    IF NOT v_clean THEN
      RETURN jsonb_build_object('status','BLOCKED_CLAIM_SAFETY','from',v_cur,'to',v_tgt,
        'note','unsafe claims present; resolve editable placeholders before approval/publish');
    END IF;
  END IF;
  v_pubstate := v_pg.publication_state; v_puburl := v_pg.published_url;
  IF v_tgt = 'PUBLISHED' THEN
    SELECT count(*) FILTER (WHERE (public.fn_asset_use_eligibility(
               v_pg.product_id, coalesce(v_pg.country_code, v_pg.market), g->>'rights_state',
               coalesce(g->>'original_source', v_pg.supplier_asset_refs->>'fulfilment_supplier','cjdropshipping'),
               v_pg.supplier_asset_refs->>'supplier_product_id', g->>'source_url')
               ->'uses'->'storefront_display'->>'allowed')::boolean)
    INTO v_auth
    FROM jsonb_array_elements(coalesce(v_pg.page_model->'assets_runtime'->'gallery','[]'::jsonb)) g;
    IF coalesce(v_auth,0) = 0 THEN
      RETURN jsonb_build_object('status','BLOCKED_IMAGE_RIGHTS_NOT_AUTHORIZED','from',v_cur,'to',v_tgt,
        'authorized_display_images',0,
        'note','commercial publication requires at least one merchant-authorized display image (canonical storefront_display). Record a per-image own-store clearance (fn_record_verified_product_image_clearance) or use owned/licensed imagery. CJ general own-store permission is not individual authorisation.');
    END IF;
    v_dest := upper(coalesce(v_pg.runtime_contract->>'destination_kind',
                CASE WHEN upper(coalesce(v_pg.destination,'PULSE_STORE'))='EXISTING_STORE' THEN 'SHOPIFY' ELSE 'PULSE_HOSTED' END));
    IF v_dest = 'SHOPIFY' THEN
      SELECT * INTO v_conn FROM public.commerce_store_connections WHERE id = v_pg.store_connection_id AND provider='SHOPIFY';
      IF NOT FOUND OR coalesce(v_conn.connection_state,'') <> 'CONNECTED' THEN
        RETURN jsonb_build_object('status','BLOCKED_EXTERNAL_SHOPIFY_CONNECTION','from',v_cur,'to',v_tgt,
          'note','Shopify publishing requires a CONNECTED store connection; adapter boundary present, not faked');
      END IF;
      v_puburl := coalesce(v_conn.store_domain,'');
    ELSIF v_dest = 'GENERIC_EXTERNAL_URL' THEN
      v_puburl := v_pg.runtime_contract->>'external_url';
      IF v_puburl IS NULL OR public.fn_cb_validate_destination(v_puburl) <> 'VALID' THEN
        RETURN jsonb_build_object('status','BLOCKED_INVALID_EXTERNAL_URL','from',v_cur,'to',v_tgt);
      END IF;
    ELSE
      SELECT coalesce('pulse-store/'||slug||'/preview', public_route) INTO v_puburl
        FROM public.commerce_store_projects WHERE product_page_id = p_page_id LIMIT 1;
    END IF;
    v_pubstate := 'PUBLISHED';
  ELSIF v_tgt = 'ARCHIVED' THEN
    v_pubstate := 'ARCHIVED';
  ELSIF v_tgt = 'APPROVED' AND v_cur = 'PUBLISHED' THEN
    v_pubstate := 'UNPUBLISHED'; v_puburl := NULL;
  ELSIF v_tgt IN ('DRAFT','IN_REVIEW','APPROVED') THEN
    v_pubstate := 'UNPUBLISHED';
  END IF;
  UPDATE public.commerce_product_pages SET
    review_state = v_tgt, publication_state = v_pubstate, published_url = v_puburl,
    runtime_contract = coalesce(runtime_contract,'{}'::jsonb) || jsonb_build_object('review_state',v_tgt,'publication_state',v_pubstate),
    updated_at = now()
  WHERE id = p_page_id;
  RETURN jsonb_build_object('status','ok','page_id',p_page_id,'from',v_cur,'to',v_tgt,
    'review_state',v_tgt,'publication_state',v_pubstate,'published_url',v_puburl);
END; $function$;
