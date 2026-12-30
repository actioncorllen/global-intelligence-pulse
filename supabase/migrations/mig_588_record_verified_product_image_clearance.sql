-- mig_588 (APPLIED + verified 2026-12-30): operationalize the product-specific own-store image clearance pathway
-- that CJ's 22 Nov 2026 email requires. CJ issues NO licence letters and own-store use demands per-image copyright +
-- brand verification by the merchant. This founder-only recorder writes a PRODUCT-SPECIFIC, PER-IMAGE,
-- own-merchant-scoped ALLOW record into commerce_supplier_image_rights ONLY when genuine verification evidence is
-- supplied. It STRENGTHENS controls (founder gate + owner isolation; own-merchant scopes only, never SaaS/blanket;
-- no wildcard/blank refs; each ref must belong to the product's own supplier gallery; evidence must assert
-- copyright_verified + brand_verified + basis + verified_by + verified_on). The existing fn_storefront_preview_contract
-- (mig_586) already flips display_authorized=true for an un-revoked ALLOW record, so a recorded clearance surfaces
-- automatically -- no contract change; mig_586/mig_587 preserved (selftest still 10/10). Verified: all reject paths
-- hold; non-gallery URL records 0; non-founder forbidden; registry still 0 rows (nothing recorded without evidence).
CREATE OR REPLACE FUNCTION public.fn_record_verified_product_image_clearance(
  p_page_id uuid, p_image_refs text[], p_scope text, p_evidence jsonb)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  r public.commerce_product_pages%rowtype;
  v_uid uuid; v_sp text; v_supplier text; v_gallery text[]; v_ref text;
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

  SELECT array_agg(a->>'source_url') INTO v_gallery
  FROM jsonb_array_elements(coalesce(r.page_model->'assets_runtime'->'gallery','[]'::jsonb)) a;

  FOREACH v_ref IN ARRAY p_image_refs LOOP
    IF v_gallery IS NULL OR NOT (v_ref = ANY(v_gallery)) THEN
      v_bad := v_bad || v_ref; CONTINUE;
    END IF;
    IF EXISTS (SELECT 1 FROM public.commerce_supplier_image_rights ir
               WHERE ir.supplier_product_id=v_sp AND ir.image_ref=v_ref
                 AND upper(coalesce(ir.decision,''))='ALLOW' AND ir.revoked_at IS NULL) THEN
      v_skipped := v_skipped + 1; CONTINUE;
    END IF;
    INSERT INTO public.commerce_supplier_image_rights
      (source, supplier_id, supplier_product_id, image_ref, decision, permission_scope, licence_evidence, provenance, verified_at, is_synthetic, created_at)
    VALUES ('CJ', v_supplier, v_sp, v_ref, 'ALLOW', upper(p_scope),
            p_evidence || jsonb_build_object('note','per-image copyright+brand verification by founder; CJ issues no licence letters; own-merchant context only (not SaaS)'),
            jsonb_build_object('recorded_by','fn_record_verified_product_image_clearance','page_id',p_page_id,'product_id',r.product_id,'recorded_at',now()),
            now(), false, now());
    v_recorded := v_recorded + 1;
  END LOOP;

  RETURN jsonb_build_object('status','ok','recorded',v_recorded,'skipped_existing',v_skipped,
    'rejected_not_in_gallery', to_jsonb(v_bad), 'scope', upper(p_scope),
    'supplier_product_id', v_sp, 'product_id', r.product_id);
END; $function$;

REVOKE ALL ON FUNCTION public.fn_record_verified_product_image_clearance(uuid, text[], text, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_record_verified_product_image_clearance(uuid, text[], text, jsonb) TO authenticated;
