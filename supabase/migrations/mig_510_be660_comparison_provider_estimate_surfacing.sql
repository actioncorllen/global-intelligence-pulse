-- BE660 §1: surface the ALREADY-STORED Kalodata provider ESTIMATES in the cross-market comparison reader.
-- Reuse-first: fn_catalogue_browse + fn_product_explorer already surface these estimates (labelled); fn_market_comparison did not.
-- This is a READ-SIDE, additive, country-matched surfacing. It does NOT write product_market_evaluations, does NOT
-- feed any subscore/score/confidence/decision, and does NOT create a parallel scoring engine. The estimates stay
-- classified as PROVIDER_ESTIMATE / PLATFORM_REPORTED (marketplace estimate, NOT independent search demand).
-- Country isolation preserved: a market's estimate appears ONLY on its own country row (km_market = c).
-- Tenant isolation preserved: estimates read only from the caller-owned product row (cp.user_id = p_tenant).
CREATE OR REPLACE FUNCTION public.fn_market_comparison(p_tenant uuid, p_product_id uuid, p_countries text[])
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE result jsonb;
BEGIN
  WITH ev AS (
    SELECT DISTINCT ON (e.country_code) e.country_code, e.market_currency, e.market_opportunity_score,
      e.evidence_confidence, e.market_decision, e.component_scores, e.economics, e.evidence, e.stock_state
    FROM public.product_market_evaluations e
    WHERE e.product_id=p_product_id AND e.country_code = ANY(p_countries) AND e.tenant_id=p_tenant
    ORDER BY e.country_code, e.evaluation_ts DESC
  )
  SELECT jsonb_build_object('contract','pulse_market_comparison_v3_estimates','product_id',p_product_id,'countries',to_jsonb(p_countries),
    'image_status', CASE WHEN img.asset_id IS NULL AND img.cover_url IS NULL THEN 'TEXT_FALLBACK' ELSE 'DISPLAY' END,
    'cover', img.cover_url,
    'image', CASE WHEN img.asset_id IS NULL THEN NULL ELSE jsonb_strip_nulls(jsonb_build_object(
        'delivery_mode', img.delivery_mode,
        'asset_id', CASE WHEN img.delivery_mode='SELF_HOSTED_SIGNED' THEN img.asset_id::text ELSE NULL END,
        'resolve_endpoint', CASE WHEN img.delivery_mode='SELF_HOSTED_SIGNED' THEN 'kalodata-research-image-url' ELSE NULL END,
        'url', img.cover_url, 'source_provider', img.img_source, 'rights_state', img.img_rights,
        'source_url', CASE WHEN img.delivery_mode='SELF_HOSTED_SIGNED' THEN NULL ELSE img.img_source_url END,
        'observed_at', img.img_observed_at, 'display_cleared', true, 'commercial_cleared', false,
        'authority','REFERENCE_ONLY')) END,
    'rows', coalesce((SELECT jsonb_agg(jsonb_build_object('country', c,
        'evaluation_state', CASE WHEN ev.country_code IS NOT NULL THEN 'EVALUATED'
             WHEN EXISTS(SELECT 1 FROM public.ecommerce_market_universe u WHERE u.country_code=c AND u.status='ELIGIBLE') THEN 'ANALYSIS_REQUIRED'
             WHEN EXISTS(SELECT 1 FROM public.ecommerce_market_universe u WHERE u.country_code=c AND u.status='LIMITED_EVIDENCE') THEN 'LIMITED_EVIDENCE' ELSE 'UNSUPPORTED' END,
        'decision', ev.market_decision,'score', ev.market_opportunity_score,'confidence', ev.evidence_confidence,
        'score_verified', (ev.market_opportunity_score IS NOT NULL AND coalesce(ev.evidence_confidence,'NONE') IN ('MEDIUM','HIGH')),
        'research_evidence_state', CASE WHEN ev.country_code IS NULL THEN NULL
             WHEN ev.market_opportunity_score IS NULL OR coalesce(ev.evidence_confidence,'NONE') NOT IN ('MEDIUM','HIGH') THEN 'INSUFFICIENT_EVIDENCE'
             ELSE 'EVALUATED' END,
        'buyer_intent', ev.component_scores->'buyer_search_intent'->'subscore',
        'competition_saturation_gap', ev.component_scores->'competition_saturation_gap'->'subscore',
        'local_price', ev.evidence->'observed_market_price','currency', ev.market_currency,'stock_state', ev.stock_state,
        'contribution_after_reserve', ev.economics->'contribution_after_reserve','break_even_cpa', ev.economics->'break_even_cpa',
        -- BE660: provider ESTIMATE context block (NON-SCORING; shown only on the matching market row)
        'provider_estimates', CASE
           WHEN km.km_obj IS NOT NULL AND jsonb_typeof(km.km_obj)='object' AND km.km_market = c
           THEN km.km_obj || jsonb_build_object(
                  'kind','MARKETPLACE_PROVIDER_ESTIMATE',
                  'is_verified', false,
                  'feeds_opportunity_score', false,
                  'feeds_evidence_confidence', false,
                  'note','TikTok Shop marketplace ESTIMATES via Kalodata (already-stored discovery metrics); provider ESTIMATE, not verified transactions and NOT independent search demand; shown for context only and does not raise evidence confidence or promote the opportunity verdict')
           ELSE NULL END)
        ORDER BY c) FROM unnest(p_countries) c LEFT JOIN ev ON ev.country_code=c),'[]'::jsonb),
    'note','same product, independent per-country evaluations; evidence never transferred across markets; the product image is a market-agnostic REFERENCE_ONLY research reference (not commercial evidence); provider_estimates are PROVIDER_ESTIMATE marketplace references shown for context and are excluded from the scored opportunity + evidence confidence')
  INTO result
  FROM (SELECT 1) base
  LEFT JOIN LATERAL (
    SELECT (cp.extended->'kalodata_metrics') AS km_obj,
           upper(btrim(coalesce(cp.extended->'kalodata_metrics'->>'market', cp.extended->>'market',''))) AS km_market
    FROM public.commerce_products cp
    WHERE cp.id=p_product_id AND cp.user_id=p_tenant
    LIMIT 1) km ON true
  LEFT JOIN LATERAL (
    SELECT i.id AS asset_id,
           CASE WHEN i.cache_state='CACHED' AND i.storage_ref IS NOT NULL AND i.storage_ref !~* '^https?://'
                THEN 'SELF_HOSTED_SIGNED' ELSE 'DIRECT_URL' END AS delivery_mode,
           CASE WHEN i.image_url ILIKE 'http%' THEN i.image_url ELSE NULL END AS cover_url,
           i.source_provider AS img_source, i.rights_state AS img_rights,
           i.source_url AS img_source_url, i.observed_at AS img_observed_at
    FROM public.product_image_assets i
    WHERE i.product_id=p_product_id AND i.tenant_id=p_tenant
      AND i.rights_state IN ('SUPPLIER_PROVIDED','PROVIDER_DISCOVERY_REFERENCE')
      AND coalesce(upper(i.availability),'AVAILABLE') <> 'UNAVAILABLE'
      AND (i.image_url ILIKE 'http%'
           OR (i.cache_state='CACHED' AND i.storage_ref IS NOT NULL AND i.storage_ref !~* '^https?://'))
    ORDER BY (i.cache_state='CACHED') DESC, (i.market IS NULL) DESC,
             CASE i.rights_state WHEN 'SUPPLIER_PROVIDED' THEN 0 WHEN 'PROVIDER_DISCOVERY_REFERENCE' THEN 1 ELSE 2 END,
             i.is_primary DESC NULLS LAST, i.observed_at DESC NULLS LAST
    LIMIT 1) img ON true;
  RETURN result;
END; $function$;
