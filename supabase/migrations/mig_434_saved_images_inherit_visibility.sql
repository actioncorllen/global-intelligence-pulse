-- mig_434 — BE389 image reader visibility parity: get_own_saved_product_images must expose images
-- ONLY for saved products that the accepted, hidden-gated get_own_saved_products reader exposes.
--
-- mig_433 joined saved_products directly, so a product that is saved but later hidden/suppressed could
-- still yield an image. Fix (smallest safe): source the product set from get_own_saved_products(p_market)
-- itself, so the image reader INHERITS that reader's exact visibility (BE222 hidden-product gate, market
-- scoping, tenant scoping) by construction — it can never expose an image for a product the accepted
-- reader withholds. Images are still resolved by the verified, non-chargeable fn_product_card_display_image
-- (which applies rights/authorization classification). No provider calls; no change to get_own_saved_products.

CREATE OR REPLACE FUNCTION public.get_own_saved_product_images(p_market text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_saved jsonb;
  v_items jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('status','unauthenticated','contract','pulse_saved_images_v1','items','[]'::jsonb);
  END IF;
  -- Inherit the accepted reader's visibility exactly (hidden gate, market + tenant scope).
  v_saved := public.get_own_saved_products(p_market);
  IF coalesce(v_saved->>'status','') <> 'ok' THEN
    RETURN jsonb_build_object('status', coalesce(nullif(v_saved->>'status',''),'error'),
                              'contract','pulse_saved_images_v1','items','[]'::jsonb);
  END IF;
  SELECT coalesce(jsonb_agg(jsonb_build_object(
           'product_id', (it->>'product_id'),
           'market', (it->>'market'),
           'has_image', coalesce((r.img->>'has_image')::boolean, false),
           'image_url', CASE WHEN coalesce((r.img->>'has_image')::boolean, false) THEN r.img->>'url' ELSE NULL END,
           'rights_state', r.img->>'rights_state',
           'display_classification', r.img->>'display_classification',
           'source_provider', r.img->>'source_provider'
         )), '[]'::jsonb)
    INTO v_items
    FROM jsonb_array_elements(v_saved->'items') it
    LEFT JOIN LATERAL (
      SELECT public.fn_product_card_display_image(v_uid, (it->>'product_id')::uuid, (it->>'market')) AS img
    ) r ON true;
  RETURN jsonb_build_object('status','ok','contract','pulse_saved_images_v1','items', v_items);
END;
$function$;

REVOKE ALL ON FUNCTION public.get_own_saved_product_images(text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.get_own_saved_product_images(text) TO authenticated, service_role;