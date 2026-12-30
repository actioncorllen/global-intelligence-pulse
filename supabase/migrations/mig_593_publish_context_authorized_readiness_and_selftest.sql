-- mig_593 (APPLIED + verified 2026-12-30, P0): publish-readiness reflects the canonical authorized-image requirement
-- and separates CONTENT readiness (page generated + assets resolved) from COMMERCIAL PUBLICATION readiness
-- (>=1 merchant-authorized display image via fn_asset_use_eligibility.storefront_display). Adds a publish-rights
-- selftest proving the gate condition positive/negative on the real product gallery with a synthetic clearance rolled
-- back. Verified: dash cam -> content_ready=true, publish_ready=false, authorized_display_images=0; selftest pass.
CREATE OR REPLACE FUNCTION public.fn_storefront_publish_context(p_page_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid(); v_rows jsonb := '[]'::jsonb; r record;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  FOR r IN
    SELECT p.id, p.review_state, p.publication_state, p.destination, p.template_family,
           p.published_url, sp.public_route, p.product_id,
           coalesce(p.country_code, p.market) AS cc,
           p.supplier_asset_refs->>'supplier_product_id' AS spid,
           coalesce(p.supplier_asset_refs->>'fulfilment_supplier','cjdropshipping') AS supplier,
           p.page_model->'assets_runtime'->'gallery' AS gallery,
           coalesce(p.page_model->>'product_title', p.runtime_contract->'selection'->>'product_title') AS product_title,
           upper(coalesce(p.review_state,'')) AS rs,
           coalesce(p.runtime_contract->>'generation_state','') AS gen_state,
           upper(coalesce(p.runtime_contract->>'economics_state','UNKNOWN')) AS econ_state,
           coalesce((p.runtime_contract->'claim_safety'->>'claim_scan_clean')::boolean, false) AS claim_clean,
           coalesce(p.runtime_contract->>'assets_state','') AS assets_state,
           upper(coalesce(p.destination,'')) AS dest
    FROM public.commerce_product_pages p
    LEFT JOIN public.commerce_store_projects sp ON sp.product_page_id = p.id
    WHERE p.user_id = v_uid AND (p_page_id IS NULL OR p.id = p_page_id)
    ORDER BY p.updated_at DESC NULLS LAST
  LOOP
    DECLARE
      v_blockers text[] := ARRAY[]::text[];
      v_content_ready boolean; v_publication_ready boolean;
      v_published boolean := (upper(coalesce(r.publication_state,'')) = 'PUBLISHED');
      v_details jsonb; v_primary jsonb; v_matrix jsonb; v_auth int;
      v_gen_ok boolean := (r.gen_state = 'GENERATED');
      v_assets_resolved boolean := (r.assets_state = 'ASSETS_AVAILABLE');
      v_dest_ok boolean := (r.dest = 'PULSE_STORE');
      v_review_ok boolean := (r.rs IN ('APPROVED','PUBLISHED'));
      v_assets_authorized boolean;
    BEGIN
      SELECT count(*) FILTER (WHERE (public.fn_asset_use_eligibility(
                 r.product_id, r.cc, g->>'rights_state',
                 coalesce(g->>'original_source', r.supplier), r.spid, g->>'source_url')
                 ->'uses'->'storefront_display'->>'allowed')::boolean)
      INTO v_auth
      FROM jsonb_array_elements(coalesce(r.gallery,'[]'::jsonb)) g;
      v_auth := coalesce(v_auth,0);
      v_assets_authorized := v_auth > 0;

      IF NOT v_review_ok   THEN v_blockers := array_append(v_blockers, 'NOT_APPROVED'); END IF;
      IF NOT v_gen_ok      THEN v_blockers := array_append(v_blockers, 'NOT_GENERATED'); END IF;
      IF NOT r.claim_clean THEN v_blockers := array_append(v_blockers, 'CLAIMS_NOT_CLEAN'); END IF;
      IF NOT v_assets_resolved THEN v_blockers := array_append(v_blockers, 'ASSETS_UNAVAILABLE'); END IF;
      IF NOT v_dest_ok     THEN v_blockers := array_append(v_blockers, 'DESTINATION_NOT_PULSE_HOSTED'); END IF;

      v_content_ready := (array_length(v_blockers,1) IS NULL);
      v_publication_ready := v_content_ready AND v_assets_authorized;
      IF NOT v_assets_authorized THEN v_blockers := array_append(v_blockers, 'IMAGE_RIGHTS_NOT_AUTHORIZED'); END IF;

      v_details := coalesce((
        SELECT jsonb_agg(CASE WHEN b='IMAGE_RIGHTS_NOT_AUTHORIZED'
                  THEN jsonb_build_object('code','IMAGE_RIGHTS_NOT_AUTHORIZED','priority',15,
                        'title','No merchant-authorized display image',
                        'detail','Content is ready, but commercial publication requires at least one product image cleared for this merchant own-store display (per-image copyright/brand verification, or owned/licensed imagery). CJ general own-store permission is not individual authorisation.',
                        'action','Record a per-image own-store clearance (fn_record_verified_product_image_clearance) or upload owned imagery.')
                  ELSE public.fn_storefront_publish_blocker_detail(b) END ORDER BY b)
        FROM unnest(v_blockers) AS b), '[]'::jsonb);
      v_primary := CASE WHEN jsonb_array_length(v_details) > 0 THEN v_details->0 ELSE NULL END;

      v_matrix := jsonb_build_array(
        jsonb_build_object('dimension','MERCHANT_REVIEW_APPROVAL','contract','PAGE_PUBLISH','requirement','REQUIRED','status', CASE WHEN v_review_ok THEN 'PASS' ELSE 'ACTION_REQUIRED' END,'observed', r.review_state),
        jsonb_build_object('dimension','PAGE_CONTENT_GENERATED','contract','PAGE_PUBLISH','requirement','REQUIRED','status', CASE WHEN v_gen_ok THEN 'PASS' ELSE 'ACTION_REQUIRED' END,'observed', r.gen_state),
        jsonb_build_object('dimension','CLAIM_SAFETY','contract','PAGE_PUBLISH','requirement','REQUIRED','status', CASE WHEN r.claim_clean THEN 'PASS' ELSE 'ACTION_REQUIRED' END,'observed', r.claim_clean),
        jsonb_build_object('dimension','CONTENT_ASSET_RESOLVED','contract','PAGE_CONTENT','requirement','REQUIRED_CONTENT','status', CASE WHEN v_assets_resolved THEN 'PASS' ELSE 'ACTION_REQUIRED' END,'observed', r.assets_state),
        jsonb_build_object('dimension','PUBLISHABLE_COMMERCIAL_ASSET','contract','COMMERCIAL_PUBLICATION','requirement','REQUIRED','status', CASE WHEN v_assets_authorized THEN 'PASS' ELSE 'ACTION_REQUIRED' END,'observed', jsonb_build_object('authorized_display_images', v_auth)),
        jsonb_build_object('dimension','PUBLISH_DESTINATION','contract','PAGE_PUBLISH','requirement','REQUIRED','status', CASE WHEN v_dest_ok THEN 'PASS' ELSE 'ACTION_REQUIRED' END,'observed', r.destination),
        jsonb_build_object('dimension','CAC_EVIDENCE','contract','OPPORTUNITY_INTELLIGENCE','requirement','NOT_REQUIRED_FOR_PAGE_PUBLISH','status','INFO','observed', r.econ_state),
        jsonb_build_object('dimension','MARGIN_TARGET','contract','OPPORTUNITY_INTELLIGENCE','requirement','NOT_REQUIRED_FOR_PAGE_PUBLISH','status','INFO','observed', r.econ_state),
        jsonb_build_object('dimension','ESTIMATED_PROFIT_THRESHOLD','contract','OPPORTUNITY_INTELLIGENCE','requirement','NOT_REQUIRED_FOR_PAGE_PUBLISH','status','INFO','observed', r.econ_state),
        jsonb_build_object('dimension','OPPORTUNITY_ECONOMICS_CONFIDENCE','contract','OPPORTUNITY_INTELLIGENCE','requirement','NOT_REQUIRED_FOR_PAGE_PUBLISH','status','INFO','observed', r.econ_state));

      v_rows := v_rows || jsonb_build_object(
        'page_id', r.id, 'product_title', r.product_title, 'template_family', r.template_family,
        'review_state', r.review_state, 'publication_state', r.publication_state, 'destination', r.destination,
        'destination_kind', CASE WHEN r.dest='PULSE_STORE' THEN 'PULSE_HOSTED' ELSE r.destination END,
        'content_ready', v_content_ready, 'publication_ready', v_publication_ready, 'publish_ready', v_publication_ready,
        'authorized_display_images', v_auth,
        'publish_blockers', to_jsonb(v_blockers), 'publish_blocker_details', v_details, 'primary_blocker', v_primary,
        'page_publish_readiness', v_matrix,
        'opportunity_economics_state', r.econ_state,
        'opportunity_economics_note','Opportunity economics (CAC / margin / profit / confidence) is Product Opportunity Intelligence and does not gate page publishing.',
        'slug', r.public_route,
        'destination_url', CASE WHEN v_published THEN r.published_url ELSE NULL END,
        'checkout_state', 'CHECKOUT_NOT_CONFIGURED',
        'publish_call', jsonb_build_object('rpc','fn_storefront_publish','args', jsonb_build_object('p_page_id', r.id)),
        'unpublish_call', jsonb_build_object('rpc','fn_storefront_transition_state','args', jsonb_build_object('p_page_id', r.id, 'p_target_state','APPROVED')));
    END;
  END LOOP;
  RETURN jsonb_build_object('status','ok','count', jsonb_array_length(v_rows), 'storefronts', v_rows,
    'contract','PAGE_PUBLISHABILITY_V2_CONTENT_VS_PUBLICATION',
    'note','publish_ready now requires >=1 merchant-authorized display image (canonical storefront_display); content_ready is separate.');
END; $function$;

CREATE OR REPLACE FUNCTION public.fn_storefront_publish_rights_selftest(p_page_id uuid)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  r public.commerce_product_pages%rowtype; v_me uuid := auth.uid(); v_sp text; v_supplier text;
  v_img text; v_neg int; v_pos int; fails text[] := '{}';
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  SELECT * INTO r FROM public.commerce_product_pages WHERE id=p_page_id AND user_id=v_me;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','not_found_or_not_owned'); END IF;
  v_sp := r.supplier_asset_refs->>'supplier_product_id';
  v_supplier := coalesce(r.supplier_asset_refs->>'fulfilment_supplier','cjdropshipping');
  v_img := r.page_model->'assets_runtime'->'gallery'->0->>'source_url';

  SELECT count(*) FILTER (WHERE (public.fn_asset_use_eligibility(r.product_id, coalesce(r.country_code,r.market),
            g->>'rights_state', coalesce(g->>'original_source', v_supplier), v_sp, g->>'source_url')
            ->'uses'->'storefront_display'->>'allowed')::boolean)
  INTO v_neg FROM jsonb_array_elements(coalesce(r.page_model->'assets_runtime'->'gallery','[]'::jsonb)) g;
  IF coalesce(v_neg,0) <> 0 THEN fails := fails||'negative_expected_zero_authorized'; END IF;

  BEGIN
    INSERT INTO public.commerce_supplier_image_rights(source,supplier_product_id,image_ref,decision,permission_scope,licence_evidence,provenance,verified_at,is_synthetic,created_at,tenant_id)
    VALUES ('CJ',v_sp,v_img,'DISPLAY_AUTHORISED', jsonb_build_object('storefront',true,'research_display',false,'advertising',false,'derivative',false),
      jsonb_build_object('basis','publish-rights-selftest'),jsonb_build_object('selftest',true),now(),true,now(),v_me);
    SELECT count(*) FILTER (WHERE (public.fn_asset_use_eligibility(r.product_id, coalesce(r.country_code,r.market),
              g->>'rights_state', coalesce(g->>'original_source', v_supplier), v_sp, g->>'source_url')
              ->'uses'->'storefront_display'->>'allowed')::boolean)
    INTO v_pos FROM jsonb_array_elements(coalesce(r.page_model->'assets_runtime'->'gallery','[]'::jsonb)) g;
    IF coalesce(v_pos,0) < 1 THEN fails := fails||'positive_expected_at_least_one_authorized'; END IF;
    RAISE EXCEPTION 'PUBRIGHTS_SELFTEST_ROLLBACK';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'PUBRIGHTS_SELFTEST_ROLLBACK' THEN
      RETURN jsonb_build_object('status','error','detail',SQLERRM,'partial_fails',to_jsonb(fails)); END IF;
  END;

  RETURN jsonb_build_object('status', CASE WHEN array_length(fails,1) IS NULL THEN 'pass' ELSE 'fail' END,
    'failures', to_jsonb(fails), 'checks', 2, 'negative_authorized', coalesce(v_neg,0), 'positive_authorized', coalesce(v_pos,0),
    'note','synthetic clearance rolled back; registry unchanged');
END; $function$;
REVOKE ALL ON FUNCTION public.fn_storefront_publish_rights_selftest(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_storefront_publish_rights_selftest(uuid) TO authenticated;
