-- mig_590 (APPLIED + verified 2026-12-30): reconcile mig_586/mig_588 to the CANONICAL PAL engine (no parallel
-- convention; no duplicate model).
--  (1) fn_record_verified_product_image_clearance writes CANONICAL rows: decision='DISPLAY_AUTHORISED' + jsonb
--      permission_scope ({storefront:true, research_display:false, advertising:.., derivative:..}); advertising/
--      derivative only when evidence asserts advertising_rights + modification_rights (Creative context 3).
--  (2) fn_storefront_preview_contract computes display_authorized via fn_asset_use_eligibility.storefront_display
--      (one source of truth; Store Creation context).
--  (3) fn_storefront_preview_contract_selftest conservatism updated to the storefront-clearance basis.
--  (4) fn_pal_usage_context_selftest: positive/negative/context-independence/owned/guard via rolled-back fixtures.
-- Verified: fn_pal_usage_context_selftest pass 11/11 (registry unchanged); fn_storefront_preview_contract_selftest
-- pass; dash cam assets_display_authorized=0; fn_asset_use_eligibility_selftest 11/11; fn_cj_image_rights_selftest 8/8.

CREATE OR REPLACE FUNCTION public.fn_record_verified_product_image_clearance(
  p_page_id uuid, p_image_refs text[], p_scope text, p_evidence jsonb)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  r public.commerce_product_pages%rowtype;
  v_uid uuid; v_sp text; v_supplier text; v_gallery text[]; v_ref text; v_scope jsonb;
  v_adv boolean; v_deriv boolean;
  v_recorded int := 0; v_skipped int := 0; v_bad text[] := '{}';
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  v_uid := auth.uid();
  SELECT * INTO r FROM public.commerce_product_pages WHERE id=p_page_id AND user_id=v_uid;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','not_found_or_not_owned'); END IF;

  IF upper(coalesce(p_scope,'')) NOT IN ('OWN_STORE_RETAIL_SELL_PRODUCT','OWN_CHANNEL_TIKTOK_SHOP') THEN
    RETURN jsonb_build_object('status','rejected_scope','detail','scope must be OWN_STORE_RETAIL_SELL_PRODUCT or OWN_CHANNEL_TIKTOK_SHOP (no SaaS/blanket scope)');
  END IF;
  IF p_image_refs IS NULL OR array_length(p_image_refs,1) IS NULL THEN
    RETURN jsonb_build_object('status','rejected_no_images');
  END IF;
  IF EXISTS (SELECT 1 FROM unnest(p_image_refs) x WHERE btrim(coalesce(x,''))='' OR x IN ('*','all','ALL','%','ALLOW_ALL')) THEN
    RETURN jsonb_build_object('status','rejected_blanket','detail','wildcard/blank image refs not allowed; list specific image URLs');
  END IF;
  IF coalesce(p_evidence->>'copyright_verified','') <> 'true'
     OR coalesce(p_evidence->>'brand_verified','') <> 'true'
     OR coalesce(btrim(p_evidence->>'basis'),'') = ''
     OR coalesce(btrim(p_evidence->>'verified_by'),'') = ''
     OR coalesce(btrim(p_evidence->>'verified_on'),'') = '' THEN
    RETURN jsonb_build_object('status','rejected_insufficient_evidence',
      'detail','evidence must include copyright_verified=true, brand_verified=true, basis, verified_by, verified_on');
  END IF;

  v_sp := r.supplier_asset_refs->>'supplier_product_id';
  v_supplier := coalesce(r.supplier_asset_refs->>'fulfilment_supplier','cjdropshipping');
  IF v_sp IS NULL THEN RETURN jsonb_build_object('status','no_supplier_product_id'); END IF;

  v_adv := coalesce(p_evidence->>'advertising_rights','')='true' AND coalesce(p_evidence->>'modification_rights','')='true';
  v_deriv := coalesce(p_evidence->>'modification_rights','')='true';
  v_scope := jsonb_build_object('storefront', true, 'research_display', false,
    'advertising', v_adv, 'derivative', v_deriv, 'ai_input', false, 'video', false, 'context', upper(p_scope));

  SELECT array_agg(a->>'source_url') INTO v_gallery
  FROM jsonb_array_elements(coalesce(r.page_model->'assets_runtime'->'gallery','[]'::jsonb)) a;

  FOREACH v_ref IN ARRAY p_image_refs LOOP
    IF v_gallery IS NULL OR NOT (v_ref = ANY(v_gallery)) THEN v_bad := v_bad || v_ref; CONTINUE; END IF;
    IF EXISTS (SELECT 1 FROM public.commerce_supplier_image_rights ir
               WHERE ir.supplier_product_id=v_sp AND ir.image_ref=v_ref
                 AND ir.decision='DISPLAY_AUTHORISED'
                 AND coalesce((ir.permission_scope->>'storefront')::boolean,false) AND ir.revoked_at IS NULL) THEN
      v_skipped := v_skipped + 1; CONTINUE;
    END IF;
    INSERT INTO public.commerce_supplier_image_rights
      (source, supplier_id, supplier_product_id, image_ref, decision, permission_scope, licence_evidence, provenance, verified_at, is_synthetic, created_at)
    VALUES ('CJ', v_supplier, v_sp, v_ref, 'DISPLAY_AUTHORISED', v_scope,
            p_evidence || jsonb_build_object('note','per-image copyright+brand verification by founder; CJ issues no licence letters; own-merchant context only (not SaaS)'),
            jsonb_build_object('recorded_by','fn_record_verified_product_image_clearance','page_id',p_page_id,'product_id',r.product_id,'tenant',v_uid,'recorded_at',now()),
            now(), false, now());
    v_recorded := v_recorded + 1;
  END LOOP;

  RETURN jsonb_build_object('status','ok','recorded',v_recorded,'skipped_existing',v_skipped,
    'rejected_not_in_gallery', to_jsonb(v_bad), 'scope', v_scope, 'supplier_product_id', v_sp, 'product_id', r.product_id);
END; $function$;

CREATE OR REPLACE FUNCTION public.fn_storefront_preview_contract(p_page_id uuid)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  r public.commerce_product_pages%rowtype;
  v_uid uuid; v_assets jsonb; v_variants jsonb; v_rec text; v_sp text; v_supplier text;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  v_uid := auth.uid();
  SELECT * INTO r FROM public.commerce_product_pages WHERE id = p_page_id AND user_id = v_uid;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','not_found_or_not_owned'); END IF;
  v_sp := r.supplier_asset_refs->>'supplier_product_id';
  v_supplier := coalesce(r.supplier_asset_refs->>'fulfilment_supplier','cjdropshipping');

  SELECT coalesce(jsonb_agg(jsonb_build_object(
      'source_url', a->>'source_url',
      'origin_kind', a->>'origin_kind',
      'rights_state', a->>'rights_state',
      'is_primary', coalesce((a->>'is_primary')::boolean,false),
      'display_authorized', coalesce((public.fn_asset_use_eligibility(
          r.product_id, r.market, a->>'rights_state',
          coalesce(a->>'original_source', v_supplier), v_sp, a->>'source_url')
          ->'uses'->'storefront_display'->>'allowed')::boolean, false)
    ) ORDER BY coalesce((a->>'is_primary')::boolean,false) DESC), '[]'::jsonb)
  INTO v_assets
  FROM jsonb_array_elements(coalesce(r.page_model->'assets_runtime'->'gallery','[]'::jsonb)) a;

  SELECT coalesce(jsonb_agg(jsonb_build_object('sku',variant_sku,'attrs',variant_attributes,'selected',is_selected)
          ORDER BY variant_sku), '[]'::jsonb)
  INTO v_variants
  FROM public.commerce_product_variants v
  WHERE v.product_id = r.product_id AND v.is_fixture = false AND v.bound = true;

  v_rec := CASE r.template_family WHEN 'FEATURE_TECHNOLOGY' THEN 'tech'
                                  WHEN 'PROBLEM_SOLUTION' THEN 'convert' ELSE 'minimal' END;

  RETURN jsonb_build_object(
    'status','ok','preview_only',true,'not_published',true,
    'provenance', jsonb_build_object('page_id',r.id,'product_id',r.product_id,
        'source','fn_storefront_preview_contract','generated_at',now(),
        'page_updated_at',r.updated_at,'source_kind',r.source_kind,'review_state',r.review_state,
        'publication_state',r.publication_state,'authorization_engine','fn_asset_use_eligibility.storefront_display'),
    'identity', jsonb_build_object('title', r.page_model->>'product_title','positioning', r.page_model->>'positioning',
        'market', r.market,'currency', r.display_currency,'selling_price', r.selling_price),
    'content', jsonb_build_object('hero', r.page_model->'hero','short_description', r.page_model->>'short_description',
        'benefits', r.page_model->'benefits','how_it_works', r.page_model->'how_it_works','faq', r.page_model->'faq',
        'shipping', r.page_model->'shipping','trust', r.page_model->'trust','details', r.page_model->'details',
        'problem_solution', r.page_model->'problem_solution'),
    'brand', r.page_model->'brand',
    'design_options', jsonb_build_array('minimal','convert','tech'),
    'recommended_design', v_rec,
    'assets', v_assets,
    'assets_total', jsonb_array_length(v_assets),
    'assets_display_authorized', (SELECT count(*) FROM jsonb_array_elements(v_assets) x WHERE (x->>'display_authorized')::boolean),
    'variants', v_variants,
    'variants_count', jsonb_array_length(v_variants),
    'checkout', jsonb_build_object('state', coalesce(r.runtime_contract->'publication'->'checkout'->>'state','CHECKOUT_NOT_CONFIGURED'),'functional',false),
    'claim_safety', r.page_model->'claim_safety'
  );
END; $function$;

CREATE OR REPLACE FUNCTION public.fn_storefront_preview_contract_selftest(p_page_id uuid)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE c jsonb; fails text[] := '{}'; v_sp text;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  SELECT supplier_asset_refs->>'supplier_product_id' INTO v_sp FROM public.commerce_product_pages WHERE id=p_page_id;
  c := public.fn_storefront_preview_contract(p_page_id);
  IF coalesce(c->>'status','') <> 'ok' THEN RETURN jsonb_build_object('status','contract_not_ok','detail',c->>'status'); END IF;
  IF coalesce(btrim(c->'identity'->>'title'),'')='' THEN fails := fails || 'empty_title'; END IF;
  IF coalesce(btrim(c->'content'->'hero'->>'headline'),'')='' THEN fails := fails || 'empty_hero_headline'; END IF;
  IF coalesce(btrim(c->'content'->>'short_description'),'')='' THEN fails := fails || 'empty_short_description'; END IF;
  IF jsonb_array_length(coalesce(c->'content'->'benefits','[]'::jsonb)) < 1 THEN fails := fails || 'no_benefits'; END IF;
  IF EXISTS (SELECT 1 FROM jsonb_array_elements_text(coalesce(c->'content'->'benefits','[]'::jsonb)) x WHERE btrim(x)='')
    THEN fails := fails || 'blank_benefit'; END IF;
  IF EXISTS (SELECT 1 FROM jsonb_array_elements(coalesce(c->'assets','[]'::jsonb)) a
             WHERE (a->>'display_authorized')::boolean
               AND upper(coalesce(a->>'rights_state','')) NOT IN ('FIRST_PARTY_OWNED','SUPPLIER_AUTHORIZED','CUSTOMER_OWNED','EXPLICITLY_LICENSED')
               AND NOT EXISTS (SELECT 1 FROM public.commerce_supplier_image_rights ir
                               WHERE ir.supplier_product_id = v_sp
                                 AND (ir.image_ref = a->>'source_url' OR ir.image_ref IS NULL)
                                 AND ir.decision='DISPLAY_AUTHORISED'
                                 AND coalesce((ir.permission_scope->>'storefront')::boolean,false)
                                 AND ir.revoked_at IS NULL))
    THEN fails := fails || 'unauthorized_asset_marked_authorized'; END IF;
  IF (c->>'assets_display_authorized')::int > (c->>'assets_total')::int THEN fails := fails || 'auth_gt_total'; END IF;
  IF coalesce(c->'claim_safety'->>'no_reviews_fabricated','') <> 'true' THEN fails := fails || 'claim_safety_missing'; END IF;
  IF coalesce(c->'checkout'->>'functional','') <> 'false' THEN fails := fails || 'checkout_functional'; END IF;
  IF coalesce(c->>'preview_only','') <> 'true' OR coalesce(c->>'not_published','') <> 'true' THEN fails := fails || 'not_preview_safe'; END IF;
  RETURN jsonb_build_object('status', CASE WHEN array_length(fails,1) IS NULL THEN 'pass' ELSE 'fail' END,
    'failures', to_jsonb(fails), 'checks', 10, 'page_id', p_page_id,
    'assets_total', c->'assets_total', 'assets_display_authorized', c->'assets_display_authorized',
    'variants_count', c->'variants_count');
END; $function$;

CREATE OR REPLACE FUNCTION public.fn_pal_usage_context_selftest()
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_prod uuid; v_sp text := 'PAL_SELFTEST_SP_0001';
  v_img text := 'https://pal.selftest/img1.jpg'; v_img2 text := 'https://pal.selftest/img2.jpg';
  neg jsonb; owned jsonb; notfound jsonb; pos_store jsonb; pos_adv jsonb; fails text[] := '{}';
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  SELECT id INTO v_prod FROM public.commerce_products WHERE user_id = auth.uid() LIMIT 1;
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
    INSERT INTO public.commerce_supplier_image_rights(source,supplier_product_id,image_ref,decision,permission_scope,licence_evidence,provenance,verified_at,is_synthetic,created_at)
    VALUES ('CJ',v_sp,v_img,'DISPLAY_AUTHORISED',
      jsonb_build_object('storefront',true,'research_display',false,'advertising',false,'derivative',false),
      jsonb_build_object('basis','pal-selftest'),jsonb_build_object('selftest',true),now(),true,now());
    INSERT INTO public.commerce_supplier_image_rights(source,supplier_product_id,image_ref,decision,permission_scope,licence_evidence,provenance,verified_at,is_synthetic,created_at)
    VALUES ('CJ',v_sp,v_img2,'DISPLAY_AUTHORISED',
      jsonb_build_object('storefront',true,'research_display',true,'advertising',true,'derivative',true),
      jsonb_build_object('basis','pal-selftest-adv'),jsonb_build_object('selftest',true),now(),true,now());

    pos_store := public.fn_asset_use_eligibility(v_prod,'US','SUPPLIER_PROVIDED','CJ',v_sp,v_img);
    IF NOT (pos_store->'uses'->'storefront_display'->>'allowed')::boolean THEN fails := fails||'pos_storefront_denied'; END IF;
    IF (pos_store->'uses'->'commercial_advertising'->>'allowed')::boolean THEN fails := fails||'storefront_leaked_to_adv'; END IF;

    pos_adv := public.fn_asset_use_eligibility(v_prod,'US','SUPPLIER_PROVIDED','CJ',v_sp,v_img2);
    IF NOT (pos_adv->'uses'->'storefront_display'->>'allowed')::boolean THEN fails := fails||'adv_row_storefront_denied'; END IF;
    IF NOT (pos_adv->'uses'->'commercial_advertising'->>'allowed')::boolean THEN fails := fails||'adv_clearance_not_granting_adv'; END IF;

    RAISE EXCEPTION 'PAL_SELFTEST_ROLLBACK';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'PAL_SELFTEST_ROLLBACK' THEN
      RETURN jsonb_build_object('status','error','detail',SQLERRM,'partial_fails',to_jsonb(fails));
    END IF;
  END;

  RETURN jsonb_build_object('status', CASE WHEN array_length(fails,1) IS NULL THEN 'pass' ELSE 'fail' END,
    'failures', to_jsonb(fails), 'checks', 11,
    'note','positive clearances were synthetic fixtures rolled back; commerce_supplier_image_rights unchanged');
END; $function$;

REVOKE ALL ON FUNCTION public.fn_pal_usage_context_selftest() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_pal_usage_context_selftest() TO authenticated;
