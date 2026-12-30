-- mig_586 (APPLIED + verified 2026-12-30): founder-only storefront preview render-contract. Reads the LIVE
-- commerce_product_pages row and composes the exact contract the premium renderer consumes (identity, copy,
-- brand/theme, design options + recommended, assets WITH per-item display authorization, genuine variants only,
-- checkout state, claim-safety). This is the backend that ties the preview UI to the real implementation (not a
-- standalone mockup). Read-only; SECURITY DEFINER with founder gate + explicit owner isolation (no RLS reliance).
-- Asset display_authorized is TRUE only on documented explicit permission (FIRST_PARTY_OWNED / SUPPLIER_AUTHORIZED,
-- or an un-revoked ALLOW* record in commerce_supplier_image_rights) — supplier-provided-without-licence resolves
-- FALSE so the renderer shows a placeholder instead of an unlicensed image.
-- Verified: dash-cam page ae458526 -> status ok, 8 assets, assets_display_authorized 0, variants 0, recommended tech.
CREATE OR REPLACE FUNCTION public.fn_storefront_preview_contract(p_page_id uuid)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  r public.commerce_product_pages%rowtype;
  v_uid uuid; v_assets jsonb; v_variants jsonb; v_rec text; v_sp text;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  v_uid := auth.uid();
  SELECT * INTO r FROM public.commerce_product_pages WHERE id = p_page_id AND user_id = v_uid;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','not_found_or_not_owned'); END IF;
  v_sp := r.supplier_asset_refs->>'supplier_product_id';

  SELECT coalesce(jsonb_agg(jsonb_build_object(
      'source_url', a->>'source_url',
      'origin_kind', a->>'origin_kind',
      'rights_state', a->>'rights_state',
      'is_primary', coalesce((a->>'is_primary')::boolean,false),
      'display_authorized',
        (upper(coalesce(a->>'rights_state','')) IN ('FIRST_PARTY_OWNED','SUPPLIER_AUTHORIZED'))
        OR EXISTS (SELECT 1 FROM public.commerce_supplier_image_rights ir
                   WHERE ir.supplier_product_id = v_sp
                     AND ir.image_ref = a->>'source_url'
                     AND upper(coalesce(ir.decision,'')) IN ('ALLOW','ALLOW_PREVIEW','AUTHORIZED','ALLOWED')
                     AND ir.revoked_at IS NULL)
    ) ORDER BY coalesce((a->>'is_primary')::boolean,false) DESC), '[]'::jsonb)
  INTO v_assets
  FROM jsonb_array_elements(coalesce(r.page_model->'assets_runtime'->'gallery','[]'::jsonb)) a;

  SELECT coalesce(jsonb_agg(jsonb_build_object('sku',variant_sku,'attrs',variant_attributes,'selected',is_selected)
          ORDER BY variant_sku), '[]'::jsonb)
  INTO v_variants
  FROM public.commerce_product_variants v
  WHERE v.product_id = r.product_id AND v.is_fixture = false AND v.bound = true;

  v_rec := CASE r.template_family WHEN 'FEATURE_TECHNOLOGY' THEN 'tech'
                                  WHEN 'PROBLEM_SOLUTION' THEN 'convert'
                                  ELSE 'minimal' END;

  RETURN jsonb_build_object(
    'status','ok','preview_only',true,'not_published',true,
    'provenance', jsonb_build_object('page_id',r.id,'product_id',r.product_id,
        'source','fn_storefront_preview_contract','generated_at',now(),
        'page_updated_at',r.updated_at,'source_kind',r.source_kind,'review_state',r.review_state,
        'publication_state',r.publication_state),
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

REVOKE ALL ON FUNCTION public.fn_storefront_preview_contract(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_storefront_preview_contract(uuid) TO authenticated;
