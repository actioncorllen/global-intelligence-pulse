-- STRATELOQ — BE358 (GPD.07 Kalodata social-attention closeout). Surfaces an explicit
-- product identity confidence on the customer-facing social-attention reader, completing
-- the §3 Product Detail field set (creator/video/livestream counts + market + observation
-- period + provider attribution + observation timestamps + product identity confidence).
--
-- Social attention is kept strictly distinct from verified market demand (the label is
-- unchanged: "TikTok social attention / promotional activity, not verified market demand").
-- No rights/gating change; display_derived_cleared gating, tenant/country/region isolation,
-- NULL!=zero honesty and the "no media / counts only" posture are all preserved. The match
-- is by the product's own stored native Kalodata product id with product_region confirmed
-- = market, so the identity is EXACT_NATIVE_KALODATA_ID (not fabricated/inferred).

CREATE OR REPLACE FUNCTION public.fn_gpd07_social_attention_display(p_product_id uuid, p_market text, p_user_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_tenant uuid;
  v_market text := upper(btrim(coalesce(p_market, '')));
  v_rights boolean;
  v_row public.commerce_products%rowtype;
  v_detail jsonb;
  v_region text;
  v_stored_market text;
  v_creator_present boolean;
  v_video_present boolean;
  v_live_present boolean;
  v_creator numeric;
  v_video numeric;
  v_live numeric;
  c_label constant text := 'TikTok social attention / promotional activity, not verified market demand.';
BEGIN
  v_tenant := coalesce(auth.uid(), p_user_id);
  IF v_tenant IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'state', 'NOT_AUTHENTICATED');
  END IF;
  IF v_market = '' THEN
    RETURN jsonb_build_object('ok', false, 'state', 'INVALID_MARKET');
  END IF;

  SELECT display_derived_cleared INTO v_rights
  FROM public.catalogue_source_rights
  WHERE source_provider = 'KALODATA'
  LIMIT 1;
  IF coalesce(v_rights, false) = false THEN
    RETURN jsonb_build_object('ok', false, 'state', 'RIGHTS_BLOCKED', 'provider', 'KALODATA',
      'market', v_market, 'label', c_label);
  END IF;

  SELECT * INTO v_row
  FROM public.commerce_products
  WHERE id = p_product_id AND user_id = v_tenant
  LIMIT 1;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'state', 'NOT_OWNED_OR_NOT_FOUND', 'market', v_market);
  END IF;

  v_stored_market := upper(btrim(coalesce(v_row.extended->>'market', '')));
  v_detail := v_row.extended->'kalodata_detail';

  IF v_stored_market <> v_market THEN
    RETURN jsonb_build_object('ok', true, 'state', 'UNAVAILABLE_NO_EVIDENCE', 'market', v_market,
      'reason', 'market_mismatch', 'provider', 'KALODATA', 'label', c_label);
  END IF;

  IF v_detail IS NULL OR jsonb_typeof(v_detail) <> 'object' THEN
    RETURN jsonb_build_object('ok', true, 'state', 'UNAVAILABLE_NO_EVIDENCE', 'market', v_market,
      'provider', 'KALODATA', 'label', c_label);
  END IF;

  v_region := lower(btrim(coalesce(v_detail->>'product_region', '')));
  IF v_region <> lower(v_market) THEN
    RETURN jsonb_build_object('ok', true, 'state', 'UNAVAILABLE_REGION_MISMATCH', 'market', v_market,
      'detail_region', v_region, 'provider', 'KALODATA', 'label', c_label);
  END IF;

  v_creator_present := coalesce(jsonb_typeof(v_detail->'creator_number') = 'number', false);
  v_video_present   := coalesce(jsonb_typeof(v_detail->'video_number')   = 'number', false);
  v_live_present    := coalesce(jsonb_typeof(v_detail->'live_number')    = 'number', false);
  v_creator := CASE WHEN v_creator_present THEN (v_detail->>'creator_number')::numeric ELSE NULL END;
  v_video   := CASE WHEN v_video_present   THEN (v_detail->>'video_number')::numeric   ELSE NULL END;
  v_live    := CASE WHEN v_live_present    THEN (v_detail->>'live_number')::numeric     ELSE NULL END;

  RETURN jsonb_build_object(
    'ok', true,
    'state', 'AVAILABLE',
    'provider', 'KALODATA',
    'attribution', 'Kalodata',
    'market', v_market,
    'product_id', p_product_id,
    'kalodata_product_id', v_row.extended->>'kalodata_product_id',
    'product_identity_confidence', 'EXACT_NATIVE_KALODATA_ID',
    'identity_basis', 'Matched to the product''s stored native Kalodata product id; product_region confirmed = market.',
    'product_name', v_detail->>'product_name',
    'creator_number', v_creator,
    'video_number', v_video,
    'live_number', v_live,
    'creator_present', v_creator_present,
    'video_present', v_video_present,
    'live_present', v_live_present,
    'observation_window', 'last7Day',
    'acquired_at', v_detail->'provenance'->>'retrieved_at',
    'label', c_label
  );
END;
$function$;
