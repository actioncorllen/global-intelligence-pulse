-- mig_592 (APPLIED + verified 2026-12-30, P0): close the storefront publication rights gap. Publication and
-- customer-facing delivery enforce the canonical per-image merchant-specific storefront_display permission
-- (fn_asset_use_eligibility, mig_589/591), not bare SUPPLIER_PROVIDED. Content readiness is separated from COMMERCIAL
-- PUBLICATION readiness (>=1 merchant-authorized display image). The published spec's gallery/primary are filtered to
-- authorized images only. Fail-closed. Verified: publishing the dash cam -> BLOCKED_IMAGE_RIGHTS_NOT_AUTHORIZED
-- (0 authorized), page stays UNPUBLISHED.
CREATE OR REPLACE FUNCTION public.fn_storefront_publish(p_page_id uuid, p_gate_inputs jsonb DEFAULT '{}'::jsonb, p_actor uuid DEFAULT NULL::uuid)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  p public.commerce_product_pages%rowtype;
  v_actor uuid := coalesce(auth.uid(), p_actor);
  v_gate jsonb; v_assets jsonb; v_clean boolean; v_slug text; v_url text;
  v_base text := 'https://nxaunmyihhjixxxljcqt.supabase.co';
  v_derived boolean := false; v_pimg jsonb;
  v_page_reasons jsonb;
  v_strategy jsonb; v_spec jsonb; v_rev text; v_title text; v_benefits jsonb;
  v_auth_gallery jsonb; v_authorized int;
BEGIN
  IF NOT public.fn_is_founder() THEN
    RETURN jsonb_build_object('status','FORBIDDEN_FOUNDER_ONLY','error','founder_only',
      'message','Creating, editing, publishing or selling a store is limited to the Strateloq founder account. Your plan includes product research, comparison and saving.');
  END IF;
  SELECT * INTO p FROM public.commerce_product_pages WHERE id = p_page_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','PAGE_NOT_FOUND'); END IF;
  IF v_actor IS NOT NULL AND p.user_id IS NOT NULL AND v_actor <> p.user_id THEN
    RETURN jsonb_build_object('status','DENIED_CROSS_TENANT');
  END IF;
  IF upper(coalesce(p.review_state,'')) <> 'APPROVED' THEN
    RETURN jsonb_build_object('status','NOT_APPROVED','review_state',p.review_state,
      'note','publish requires the page to be APPROVED first (DRAFT -> IN_REVIEW -> APPROVED)');
  END IF;

  IF p_gate_inputs IS NOT NULL AND (p_gate_inputs ? 'recommendation') THEN
    v_gate := public.fn_storefront_test_eligibility(p_gate_inputs);
    SELECT coalesce(jsonb_agg(rc), '[]'::jsonb) INTO v_page_reasons
    FROM jsonb_array_elements_text(coalesce(v_gate->'reason_codes','[]'::jsonb)) rc
    WHERE upper(rc) NOT IN ('REJECT_ECONOMICS_UNVIABLE','REJECT_ECONOMICS_UNKNOWN',
                            'REJECT_ECONOMICS_NOT_VIABLE','ECONOMICS_THIN','OK_TEST_ELIGIBLE');
    IF jsonb_array_length(v_page_reasons) > 0 THEN
      RETURN jsonb_build_object('status','BLOCKED_TEST_ELIGIBILITY','reason_codes',v_page_reasons,'gate',v_gate,
        'note','page-publish blocked by non-economics eligibility reasons; opportunity economics is not a page-publish gate');
    END IF;
  ELSE
    v_derived := true;
    IF coalesce(p.runtime_contract->>'generation_state','') <> 'GENERATED' THEN
      RETURN jsonb_build_object('status','BLOCKED_TEST_ELIGIBILITY',
        'reason_codes', jsonb_build_array('REJECT_NOT_GENERATED'),
        'note','server-derived: page was not produced by the gated storefront generator');
    END IF;
  END IF;

  v_clean := coalesce((p.runtime_contract->'claim_safety'->>'claim_scan_clean')::boolean, false);
  IF NOT v_clean THEN
    RETURN jsonb_build_object('status','BLOCKED_CLAIM_SAFETY','note','claim scan not clean; resolve before publish');
  END IF;
  v_assets := public.fn_resolve_storefront_assets(
      coalesce(p.runtime_contract->'supplier_asset_refs'->>'fulfilment_supplier','cjdropshipping'),
      p.runtime_contract->'supplier_asset_refs'->>'supplier_product_id', p.country_code);
  IF (v_assets->>'rejected_count')::int > 0 AND (v_assets->>'usable_count')::int = 0 THEN
    RETURN jsonb_build_object('status','BLOCKED_ASSET_SAFETY','assets',v_assets,
      'note','no usable rights-clear supplier assets; only rejected/reference-only present');
  END IF;

  -- P0 PUBLICATION RIGHTS GATE: commercial publication requires >=1 image storefront_display-authorized for THIS
  -- merchant via the canonical PAL engine. Fail-closed.
  SELECT coalesce(jsonb_agg(g->>'source_url') FILTER (WHERE (public.fn_asset_use_eligibility(
             p.product_id, p.country_code, g->>'rights_state',
             coalesce(g->>'original_source', p.supplier_asset_refs->>'fulfilment_supplier','cjdropshipping'),
             p.supplier_asset_refs->>'supplier_product_id', g->>'source_url')
             ->'uses'->'storefront_display'->>'allowed')::boolean), '[]'::jsonb)
  INTO v_auth_gallery
  FROM jsonb_array_elements(coalesce(p.page_model->'assets_runtime'->'gallery','[]'::jsonb)) g;
  v_authorized := jsonb_array_length(coalesce(v_auth_gallery,'[]'::jsonb));
  IF v_authorized = 0 THEN
    RETURN jsonb_build_object('status','BLOCKED_IMAGE_RIGHTS_NOT_AUTHORIZED',
      'content_ready', true, 'authorized_display_images', 0,
      'note','content is ready but no storefront-authorized product image exists for this merchant. Record a per-image own-store clearance (fn_record_verified_product_image_clearance) or use owned/licensed imagery before commercial publication. CJ general own-store permission is not individual authorisation.');
  END IF;

  IF upper(coalesce(p.destination,'')) NOT IN ('PULSE_STORE') THEN
    RETURN jsonb_build_object('status','BLOCKED_DESTINATION','destination',p.destination,
      'note','this runtime publishes PULSE_STORE (Pulse-hosted) only');
  END IF;

  v_slug := 'p'||left(replace(p_page_id::text,'-',''),12);
  v_url := v_base||'/functions/v1/storefront/'||v_slug;

  SELECT title INTO v_title FROM public.commerce_products WHERE id = p.product_id;
  v_title := coalesce(p.page_model->>'product_title', v_title, 'Product');
  v_strategy := public.fn_product_page_strategy(p.product_id, p.country_code);
  v_benefits := (SELECT coalesce(jsonb_agg(b->>'text'),'[]'::jsonb)
                 FROM jsonb_array_elements(coalesce(v_strategy->'key_benefits','[]'::jsonb)) b);

  v_spec := jsonb_build_object(
    'slug', v_slug,
    'template_family', coalesce(v_strategy->>'template_family', p.template_family),
    'template_version', p.template_version,
    'market', p.market, 'country_code', p.country_code,
    'market_label', coalesce(v_strategy->>'market_label', p.market),
    'currency', jsonb_build_object('display', p.display_currency, 'source', p.source_currency),
    'offer', jsonb_build_object('price', p.selling_price, 'currency', p.display_currency,'note','no fabricated discount or crossed-out price'),
    'hero', jsonb_build_object('variant', v_strategy->>'hero_variant','headline', coalesce(v_strategy->'page_copy'->>'headline', v_title),'subheadline', v_strategy->'page_copy'->>'subheadline'),
    'copy', jsonb_build_object(
       'product_title', v_title,'short_description', v_strategy->'page_copy'->>'short_description','benefits', v_benefits,
       'how_it_works', coalesce(v_strategy->'page_copy'->'how_it_works','[]'::jsonb),
       'problem_solution', jsonb_build_object('problem', v_strategy->'page_copy'->>'problem','solution', v_strategy->'page_copy'->>'solution'),
       'details', coalesce(v_strategy->'page_copy'->'details','[]'::jsonb),
       'shipping', jsonb_build_object('copy', v_strategy->'page_copy'->>'shipping_note'),
       'trust', jsonb_build_object('copy', v_strategy->'page_copy'->>'trust_note','disclaimers', jsonb_build_array('No reviews, ratings, or testimonials are shown (none verified).')),
       'faq', coalesce(v_strategy->'page_copy'->'faq','[]'::jsonb),
       'seo', jsonb_build_object('title', v_title,'meta_description', v_strategy->'page_copy'->>'short_description')),
    'assets', jsonb_build_object('primary_image', v_auth_gallery->>0,'gallery', v_auth_gallery,'authorized_display_images', v_authorized,
       'state', 'MERCHANT_AUTHORIZED_DISPLAY','provenance_class', 'MERCHANT_AUTHORIZED_STOREFRONT_DISPLAY'),
    'video', jsonb_build_object('state', coalesce(v_assets->>'video_state','VIDEO_ASSET_NOT_AVAILABLE'), 'url', NULL),
    'claim_safety', coalesce(v_strategy->'claim_safety','{}'::jsonb) || jsonb_build_object('claim_scan_clean', v_clean),
    'checkout', jsonb_build_object('state','CHECKOUT_NOT_CONFIGURED','functional', false,'dependency','BLOCKED_EXTERNAL_CHECKOUT_PROVIDER'),
    'publication', jsonb_build_object('state','PUBLISHED','noindex', true),
    'strategy_state', v_strategy->>'strategy_state','spec_source','fn_product_page_strategy_v3');
  v_rev := md5(v_spec::text);
  v_spec := v_spec || jsonb_build_object('published_revision_id', v_rev);

  UPDATE public.commerce_product_pages SET
    review_state = 'PUBLISHED', publication_state = 'PUBLISHED', published_url = v_url,
    runtime_contract = coalesce(runtime_contract,'{}'::jsonb) || jsonb_build_object(
      'review_state','PUBLISHED','publication_state','PUBLISHED','published_spec', v_spec,'published_revision_id', v_rev,
      'publication', jsonb_build_object('destination','PULSE_HOSTED','slug',v_slug,'destination_url',v_url,'noindex',true,
        'public_endpoint_state','PENDING_FOUNDER_APPROVAL_PUBLIC_ENDPOINT','renderer','fn_public_storefront_render','published_revision_id', v_rev,
        'eligibility_source', CASE WHEN v_derived THEN 'SERVER_DERIVED_PERSISTED' ELSE 'EXPLICIT_GATE' END,'published_at', now(),
        'gates', jsonb_build_object('test_eligible',true,'claim_scan_clean',true,'assets_state','MERCHANT_AUTHORIZED_DISPLAY',
           'authorized_display_images', v_authorized,'destination','PULSE_STORE',
           'product_image_state', CASE WHEN p.product_id IS NOT NULL THEN 'AUTHORIZED' ELSE 'N/A' END),
        'checkout', jsonb_build_object('state','CHECKOUT_NOT_CONFIGURED','dependency','BLOCKED_EXTERNAL_CHECKOUT_PROVIDER'))),
    supplier_asset_refs = v_assets, updated_at = now()
  WHERE id = p_page_id;

  UPDATE public.commerce_store_projects SET
    project_state = 'PUBLISHED', public_route = v_slug,
    settings = coalesce(settings,'{}'::jsonb) || jsonb_build_object('publication_state','PUBLISHED','destination_url',v_url,'noindex',true,
      'public_endpoint_state','PENDING_FOUNDER_APPROVAL_PUBLIC_ENDPOINT'),
    updated_at = now()
  WHERE product_page_id = p_page_id;

  RETURN jsonb_build_object('status','ok','publication_state','PUBLISHED','page_id',p_page_id,'slug',v_slug,'destination_url',v_url,
    'published_revision_id', v_rev,'authorized_display_images', v_authorized,
    'eligibility_source', CASE WHEN v_derived THEN 'SERVER_DERIVED_PERSISTED' ELSE 'EXPLICIT_GATE' END,
    'checkout_state','CHECKOUT_NOT_CONFIGURED','checkout_dependency','BLOCKED_EXTERNAL_CHECKOUT_PROVIDER',
    'public_endpoint_state','PENDING_FOUNDER_APPROVAL_PUBLIC_ENDPOINT','renderer','fn_public_storefront_render',
    'note','publication runtime complete; only merchant-authorized images are in the published spec; anonymous public HTTP endpoint deploy is founder-gated');
END; $function$;
