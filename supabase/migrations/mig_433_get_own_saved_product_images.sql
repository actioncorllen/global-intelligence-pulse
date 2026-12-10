-- mig_433 — BE389 image fix groundwork: authorized image reader for the Saved Products collection.
--
-- Defect (founder production screenshot): a saved product that HAS an authorized Kalodata research
-- image (e.g. Shark BlastBoss DE) shows the no-image placeholder on its Saved Products card. Root cause:
-- get_own_saved_products returns no image field, so the FE SavedProduct has no imageUrl and the card
-- renders the placeholder. The authorized image IS available via the existing, verified resolver
-- fn_product_card_display_image (STABLE, reads product_image_assets, NO net.http/pg_net — NON-CHARGEABLE;
-- already applies rights/authorization classification, used by the Discovery/detail cards).
--
-- Smallest SAFE correction: a NEW read-only reader that supplies the authorized image per saved product,
-- REUSING fn_product_card_display_image. It deliberately does NOT modify get_own_saved_products — that
-- reader carries the BE222 hidden-product exclusion gate whose body is not reproducible here, and it was
-- just founder-accepted; a sibling reader (like get_own_saved_product_monitoring) avoids any risk to the
-- accepted save journey. Tenant-scoped to auth.uid(), scoped to CURRENTLY-saved products, fail-closed.
-- (The VISIBLE card still requires the FE to consume image_url; that minimal FE change is specified
-- separately and needs authorization — no Lovable spend here.)

CREATE OR REPLACE FUNCTION public.get_own_saved_product_images(p_market text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_items jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('status','unauthenticated','contract','pulse_saved_images_v1','items','[]'::jsonb);
  END IF;
  SELECT coalesce(jsonb_agg(jsonb_build_object(
           'product_id', sp.product_id,
           'market', sp.market,
           'has_image', coalesce((r.img->>'has_image')::boolean, false),
           'image_url', CASE WHEN coalesce((r.img->>'has_image')::boolean, false) THEN r.img->>'url' ELSE NULL END,
           'rights_state', r.img->>'rights_state',
           'display_classification', r.img->>'display_classification',
           'source_provider', r.img->>'source_provider'
         )), '[]'::jsonb)
    INTO v_items
    FROM public.saved_products sp
    LEFT JOIN LATERAL (
      SELECT public.fn_product_card_display_image(v_uid, sp.product_id, sp.market) AS img
    ) r ON true
   WHERE sp.user_id = v_uid
     AND (p_market IS NULL OR sp.market = p_market);
  RETURN jsonb_build_object('status','ok','contract','pulse_saved_images_v1','items', v_items);
END;
$function$;

REVOKE ALL ON FUNCTION public.get_own_saved_product_images(text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.get_own_saved_product_images(text) TO authenticated, service_role;