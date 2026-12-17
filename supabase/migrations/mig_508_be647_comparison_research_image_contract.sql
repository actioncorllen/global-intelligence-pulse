-- mig_508_be647_comparison_research_image_contract.sql
-- =============================================================================
-- BE647-FINAL §1 — Comparison-image backend dependency (zero-cost).
-- -----------------------------------------------------------------------------
-- The market-comparison / country-explorer readers returned no image, so the
-- comparison header could not use the BE645 signed-image hook (useResearchImage
-- -> fetchSignedResearchImageUrl -> kalodata-research-image-url edge ->
-- fn_product_image_signed_ref), which needs a product_image_assets ASSET ID.
--
-- This exposes a product-level REFERENCE_ONLY research image on both
-- fn_market_comparison and fn_product_country_explorer, resolved with the SAME
-- predicate + output shape fn_product_explorer already uses (so the id exposed
-- is exactly what the signed-ref edge will authorise). No new provider, no
-- substitute image; fail-closed to TEXT_FALLBACK when no eligible asset.
--
-- Preserved: tenant ownership (i.tenant_id = p_tenant); rights enforcement
-- (rights_state IN SUPPLIER_PROVIDED/PROVIDER_DISCOVERY_REFERENCE; display_cleared
-- true / commercial_cleared false); Product Asset Lock (reference-only; the edge
-- re-authorises tenant+product at mint); attribution (source_provider+rights_state);
-- country-specific COMMERCIAL EVIDENCE isolation (the image is product-level /
-- market-agnostic per mig_506 and is NOT evidence; per-country decision/score/
-- price/stock rows are untouched and still each that country's own evaluation).
-- (Numbered 508 — next free repo number after 507.)
-- =============================================================================

-- ---------------------------------------------------------------------------
-- fn_market_comparison — add product-level REFERENCE_ONLY research image.
-- ---------------------------------------------------------------------------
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
  SELECT jsonb_build_object('contract','pulse_market_comparison_v2_image','product_id',p_product_id,'countries',to_jsonb(p_countries),
    -- product-level REFERENCE_ONLY research image (market-agnostic; not country evidence)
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
        'contribution_after_reserve', ev.economics->'contribution_after_reserve','break_even_cpa', ev.economics->'break_even_cpa')
        ORDER BY c) FROM unnest(p_countries) c LEFT JOIN ev ON ev.country_code=c),'[]'::jsonb),
    'note','same product, independent per-country evaluations; evidence never transferred across markets; the product image is a market-agnostic REFERENCE_ONLY research reference (not commercial evidence)')
  INTO result
  FROM (SELECT 1) base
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

-- ---------------------------------------------------------------------------
-- fn_product_country_explorer (3-arg) — add the same product-level image block.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_product_country_explorer(p_tenant uuid, p_product_id uuid, p_selling_markets text[] DEFAULT NULL::text[])
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE result jsonb;
BEGIN
  WITH ev AS (
    SELECT DISTINCT ON (e.country_code) e.country_code, e.market_currency, e.market_opportunity_score,
      e.evidence_confidence, e.market_decision, e.component_scores, e.economics, e.gate_state,
      e.stock_state, e.compliance_risk, e.evidence, e.risk_flags, e.evaluation_ts
    FROM public.product_market_evaluations e
    WHERE e.product_id=p_product_id AND e.tenant_id=p_tenant
    ORDER BY e.country_code, e.evaluation_ts DESC
  ),
  plat AS (
    SELECT DISTINCT ON (country_code) country_code, platform, platform_fit_score, recommendation
    FROM public.product_market_platform_evaluations
    WHERE product_id=p_product_id AND tenant_id=p_tenant
    ORDER BY country_code, platform_fit_score DESC NULLS LAST
  ),
  cards AS (
    SELECT u.country_code, u.country_name, u.region, u.default_currency, u.status AS universe_status,
      ev.country_code IS NOT NULL AS evaluated,
      ev.market_decision, ev.market_opportunity_score, ev.evidence_confidence, ev.market_currency,
      ev.component_scores, ev.economics, ev.gate_state, ev.stock_state, ev.compliance_risk, ev.evidence, ev.risk_flags,
      plat.platform AS primary_platform, plat.platform_fit_score,
      (p_selling_markets IS NULL OR u.country_code = ANY(p_selling_markets)) AS within_selling,
      CASE ev.market_decision WHEN 'TEST' THEN 3 WHEN 'WATCH' THEN 2 WHEN 'AVOID' THEN 1 ELSE 0 END AS drank,
      public.fn_eur_to_local(ev.market_currency) AS eur2loc
    FROM public.ecommerce_market_universe u
    LEFT JOIN ev ON ev.country_code=u.country_code
    LEFT JOIN plat ON plat.country_code=u.country_code
    WHERE u.status IN ('ELIGIBLE','LIMITED_EVIDENCE') OR ev.country_code IS NOT NULL
  ),
  best AS (
    SELECT country_code FROM cards WHERE evaluated AND universe_status='ELIGIBLE' AND market_decision IN ('TEST','WATCH')
    ORDER BY drank DESC, market_opportunity_score DESC NULLS LAST, country_code LIMIT 1
  ),
  best_sell AS (
    SELECT country_code FROM cards WHERE evaluated AND universe_status='ELIGIBLE' AND within_selling AND market_decision IN ('TEST','WATCH')
    ORDER BY drank DESC, market_opportunity_score DESC NULLS LAST, country_code LIMIT 1
  ),
  built AS (
    SELECT c.*, (c.country_code = (SELECT country_code FROM best)) AS is_recommended,
      CASE WHEN c.evaluated THEN 'EVALUATED' WHEN c.universe_status='ELIGIBLE' THEN 'ANALYSIS_REQUIRED'
        WHEN c.universe_status='LIMITED_EVIDENCE' THEN 'LIMITED_EVIDENCE' ELSE 'UNSUPPORTED' END AS evaluation_state
    FROM cards c
  )
  SELECT jsonb_build_object('contract','pulse_country_opportunity_explorer_v2_image','product_id', p_product_id,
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
    'recommended_best_market', (SELECT to_jsonb(x) FROM (
        SELECT country_code AS country, country_name AS name, region, market_decision AS decision,
          market_opportunity_score AS score, evidence_confidence AS confidence, primary_platform,
          'strongest legitimate evaluated market: highest decision tier then market opportunity score; not biased by country size' AS why
        FROM built WHERE country_code=(SELECT country_code FROM best)) x),
    'global_opportunity', (SELECT country_code FROM best),
    'best_available_within_selling_markets', (SELECT country_code FROM best_sell),
    'selling_market_constraint', to_jsonb(p_selling_markets),
    'markets', coalesce((SELECT jsonb_agg(jsonb_build_object(
        'country', country_code,'name',country_name,'region',region,'currency',default_currency,
        'evaluation_state', evaluation_state,'is_recommended', is_recommended,'universe_status', universe_status,'within_selling_markets', within_selling,
        'decision', market_decision,'score', market_opportunity_score,'confidence', evidence_confidence,
        'buyer_intent', component_scores->'buyer_search_intent'->'subscore','demand_momentum', component_scores->'demand_momentum'->'subscore',
        'marketplace_validation', component_scores->'marketplace_validation'->'subscore','advertising_activity', component_scores->'advertising_activity'->'subscore',
        'competition_saturation_gap', component_scores->'competition_saturation_gap'->'subscore',
        'local_price', evidence->'observed_market_price','stock_state', stock_state,'compliance_risk', compliance_risk,'gate_state', gate_state,
        'economics', CASE WHEN economics IS NULL THEN NULL ELSE jsonb_build_object(
            'currency', economics->'money'->>'display_currency','selling_price', economics->'selling_price','landed_cost', economics->'landed_cost_display',
            'break_even_cpa', economics->'break_even_cpa','contribution_before_ads', economics->'contribution_before_ads',
            'contribution_after_reserve', economics->'contribution_after_reserve','economics_state', economics->>'economics_state') END,
        'cpa_scenarios_local', CASE WHEN economics->'contribution_before_ads' IS NULL THEN NULL ELSE jsonb_build_object(
            'currency', market_currency,'eur_reserve_equiv', true,
            'cpa_eur10', round((economics->>'contribution_before_ads')::numeric - 10*eur2loc, 2),
            'cpa_eur15', round((economics->>'contribution_before_ads')::numeric - 15*eur2loc, 2),
            'cpa_eur20', round((economics->>'contribution_before_ads')::numeric - 20*eur2loc, 2)) END,
        'primary_platform', coalesce(primary_platform, CASE WHEN evaluated THEN 'ANALYSIS_REQUIRED' ELSE NULL END),
        'risks', coalesce(risk_flags,'[]'::jsonb))
        ORDER BY is_recommended DESC, drank DESC, market_opportunity_score DESC NULLS LAST, universe_status, country_code)
      FROM built),'[]'::jsonb),
    'evaluated_count', (SELECT count(*) FROM built WHERE evaluated),
    'analysis_required_count', (SELECT count(*) FROM built WHERE evaluation_state='ANALYSIS_REQUIRED'),
    'safety', jsonb_build_object('campaign_target_market','UNCHANGED','spend_authorized', false,
      'note','selecting a country in the explorer never sets campaign target and never authorizes campaign creation, activation or spend'),
    'country_isolation','each market card is that country''s own evaluation; USA evidence cannot satisfy Germany; UNKNOWN/unevaluated is never treated as favorable; the product image is a market-agnostic REFERENCE_ONLY research reference, not country evidence',
    'policy','Product x Country canonical; local price stays in local currency; supplier/saturation/economics/platform are country-specific')
  INTO result
  FROM (SELECT 1) base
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
