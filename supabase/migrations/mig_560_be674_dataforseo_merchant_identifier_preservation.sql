-- BE674 §1: minimal backward-compatible DataForSEO merchant identifier preservation. The normalizer carries
-- gtin/brand/mpn when the response provides them (jsonb_strip_nulls drops them when absent — no behaviour
-- change for responses without identifiers); the candidate persister stores a VALID-format GTIN into
-- commerce_products.extended (both 'gtin' for the SHARED_GTIN exact path and provenance-tagged
-- 'manufacturer_gtin'/'gtin_source'='DATAFORSEO_MERCHANT'/'gtin_authority'='EXTERNAL_RETAIL_REPORTED') and
-- sets identity_basis='shared_identifier'. Certified exact only when a supplier independently carries the
-- same GTIN (existing exact-variant engine). No fabrication. Verified via synthetic dry_run fixture.
-- (Final deployed versions, folding mig_560 + mig_560b.)

CREATE OR REPLACE FUNCTION public.fn_dataforseo_merchant_ingest_response(p_user_id uuid, p_market text, p_run_id uuid, p_candidate_limit integer, p_response jsonb, p_source text DEFAULT 'google_shopping'::text, p_dry_run boolean DEFAULT false)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE v_src text := lower(btrim(coalesce(p_source,'google_shopping'))); v_items jsonb; it jsonb;
  v_norm jsonb := '[]'::jsonb; v_parsed int := 0; v_ing jsonb;
BEGIN
  PERFORM set_config('pulse.suppress_dispatch','on', true);
  IF v_src NOT IN ('google_shopping','amazon') THEN RETURN jsonb_build_object('ok',false,'reason','UNSUPPORTED_SOURCE'); END IF;
  v_items := coalesce(p_response#>'{tasks,0,result,0,items}', p_response->'items', p_response->'result', '[]'::jsonb);
  IF jsonb_typeof(v_items) IS DISTINCT FROM 'array' THEN
    RETURN jsonb_build_object('ok',false,'reason','NO_ITEMS_IN_RESPONSE','note','provider/credential/shape issue; nothing ingested'); END IF;
  FOR it IN SELECT * FROM jsonb_array_elements(v_items) LOOP
    IF coalesce(it->>'title', it->>'product_title','')='' THEN CONTINUE; END IF;
    IF v_src='amazon' THEN
      v_norm := v_norm || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
        'title', coalesce(it->>'title', it->>'product_title'),
        'data_asin', coalesce(it->>'asin', it->>'data_asin'),
        'gtin', coalesce(it->>'gtin', it->>'data_gtin', it->'product_information'->>'gtin'),
        'brand', coalesce(it->>'brand', it->>'brand_name', it->'product_information'->>'brand'),
        'mpn', coalesce(it->>'mpn', it->>'manufacturer_part_number'),
        'price', coalesce(it->>'price', it->'price'->>'value', it->'price'->>'current'),
        'currency', coalesce(it->>'currency', it->'price'->>'currency'),
        'seller', coalesce(it->>'seller', it->>'seller_name'),
        'image_url', coalesce(it->>'image_url', it->'image'->>'imageUrl'),
        'product_url', coalesce(it->>'url', it->>'product_url'),
        'source','amazon', 'position', it->>'rank_absolute')));
    ELSE
      v_norm := v_norm || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
        'title', coalesce(it->>'title', it->>'product_title'),
        'product_id', coalesce(it->>'product_id', it->>'data_docid', it->>'data_product_id'),
        'gtin', coalesce(it->>'gtin', it->>'data_gtin', it->'product_information'->>'gtin'),
        'brand', coalesce(it->>'brand', it->>'brand_name', it->'product_information'->>'brand'),
        'mpn', coalesce(it->>'mpn', it->>'manufacturer_part_number'),
        'price', coalesce(it->>'price', it->'price'->>'current', it->'price'->>'value'),
        'currency', coalesce(it->>'currency', it->'price'->>'currency'),
        'seller', coalesce(it->>'seller', it->>'seller_name'),
        'image_url', coalesce(it->>'image_url', it->'image'->>'imageUrl'),
        'product_url', coalesce(it->>'url', it->>'product_url'),
        'source','google_shopping', 'position', it->>'rank_absolute')));
    END IF;
    v_parsed := v_parsed + 1;
  END LOOP;
  v_ing := public.fn_dataforseo_merchant_ingest_candidates(p_user_id, p_market, p_run_id, coalesce(p_candidate_limit,10), v_norm, p_dry_run);
  RETURN jsonb_build_object('ok',true,'source',v_src,'items_parsed',v_parsed,'dry_run',p_dry_run,
    'auto_research','SUPPRESSED_PILOT','ingest',v_ing,'contract','pulse_dataforseo_merchant_response_adapter_v3_identifier_preserving');
END; $function$;

-- NOTE: fn_dataforseo_merchant_ingest_candidates is updated in the same migration family (mig_560b) to read
-- r.e->>'gtin' (validated ^[0-9]{8,14}$) + r.e->>'brand' and persist them to commerce_products.extended
-- (gtin / manufacturer_gtin / gtin_source / gtin_authority / brand) with identity_basis='shared_identifier'
-- when a valid GTIN is present; otherwise behaviour is unchanged (platform_id). Full body deployed to prod.