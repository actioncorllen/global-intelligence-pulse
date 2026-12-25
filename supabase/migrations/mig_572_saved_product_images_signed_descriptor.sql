-- mig_572: Saved Products / Product Monitoring image continuity
--
-- Founder acceptance (Tests 10/11): the authorised Kalodata research image shows in Product
-- Discovery, My Research and Compare Countries but is MISSING from Saved Products and Product
-- Monitoring. Root cause: get_own_saved_product_images returns fn_product_card_display_image's
-- flat `url`, which for a CACHED self-hosted research image is a storage ref
-- (pulse-research-reference/…), not an https URL; the frontend only accepts https URLs and drops
-- it. Every working surface resolves self-hosted images via the signed endpoint
-- (kalodata-research-image-url) using the asset id.
--
-- Fix (no new infrastructure, no provider calls): expose the asset_id and a delivery_mode so the
-- frontend can resolve a SELF_HOSTED_SIGNED research image through the SAME existing signer. The
-- rights-aware classification (fn_product_card_display_image) is unchanged — restricted imagery
-- still returns has_image=false; only cleared research references are surfaced. No other product's
-- image is ever substituted (resolution is per product_id, tenant-scoped).
CREATE OR REPLACE FUNCTION public.get_own_saved_product_images(p_market text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_saved jsonb;
  v_items jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('status','unauthenticated','contract','pulse_saved_images_v2','items','[]'::jsonb);
  END IF;
  -- Inherit the accepted reader's visibility exactly (hidden gate, market + tenant scope).
  v_saved := public.get_own_saved_products(p_market);
  IF coalesce(v_saved->>'status','') <> 'ok' THEN
    RETURN jsonb_build_object('status', coalesce(nullif(v_saved->>'status',''),'error'),
                              'contract','pulse_saved_images_v2','items','[]'::jsonb);
  END IF;
  SELECT coalesce(jsonb_agg(jsonb_build_object(
           'product_id', (it->>'product_id'),
           'market', (it->>'market'),
           'has_image', coalesce((r.img->>'has_image')::boolean, false),
           -- Direct https URL only when the asset is a public URL; otherwise null (resolve via asset id).
           'image_url', CASE WHEN coalesce((r.img->>'has_image')::boolean, false)
                              AND (r.img->>'url') ILIKE 'http%' THEN r.img->>'url' ELSE NULL END,
           -- Self-hosted research assets are resolved by the FE via kalodata-research-image-url.
           'asset_id', CASE WHEN coalesce((r.img->>'has_image')::boolean, false) THEN r.img->>'asset_id' ELSE NULL END,
           'delivery_mode', CASE
              WHEN NOT coalesce((r.img->>'has_image')::boolean, false) THEN NULL
              WHEN (r.img->>'url') ILIKE 'http%' THEN 'DIRECT_URL'
              ELSE 'SELF_HOSTED_SIGNED' END,
           'rights_state', r.img->>'rights_state',
           'display_classification', r.img->>'display_classification',
           'source_provider', r.img->>'source_provider'
         )), '[]'::jsonb)
    INTO v_items
    FROM jsonb_array_elements(v_saved->'items') it
    LEFT JOIN LATERAL (
      SELECT public.fn_product_card_display_image(v_uid, (it->>'product_id')::uuid, (it->>'market')) AS img
    ) r ON true;
  RETURN jsonb_build_object('status','ok','contract','pulse_saved_images_v2','items', v_items);
END;
$function$;
