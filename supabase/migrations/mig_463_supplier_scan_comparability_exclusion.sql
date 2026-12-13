-- mig_463: fn_supplier_backed_scan v3 — apply the comparability guard (mig_462) so that
-- RELATED_UNVERIFIED matches are EXCLUDED from the demand-validated commercial candidate count
-- (Assignment D §2). Builds on mig_459 (v2). Only the classification/counts change; identity
-- matching, freight tiers, accessory flag and ordering are unchanged.
--   * market_validated         = genuine commercial comparables only (EXACT or guarded CLOSE)
--   * related_unverified        = CLOSE-by-tokens but accessory/functional-class mismatch (surfaced
--                                 separately, NOT counted as validated)
-- Each candidate carries comparable_class + comparable_reason; validated_candidates lists only
-- commercial comparables; related_unverified_candidates lists the excluded set for transparency.

CREATE OR REPLACE FUNCTION public.fn_supplier_backed_scan(p_pool_limit integer DEFAULT 60)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE result jsonb;
BEGIN
  WITH pool AS (
    SELECT * FROM public.commerce_supplier_products WHERE source='cjdropshipping' ORDER BY id LIMIT p_pool_limit
  ),
  pf AS (
    SELECT *, (image_url IS NOT NULL AND image_url<>'' AND supplier_cost IS NOT NULL AND sale_status='3') AS keep FROM pool
  ),
  matched AS (
    SELECT p.id, p.keep, p.source_product_id cj_pid, p.title, p.category,
           p.supplier_cost, p.cost_currency, p.weight_grams, p.is_free_shipping,
           dm.product_query, dm.market, dm.currency, dm.price_median, dm.total_listings,
           dm.mc, dm.ngshared, dm.overlap
    FROM pf p
    LEFT JOIN LATERAL (
      SELECT q.product_query, q.market, q.currency, q.price_median, q.total_listings,
        r.res->>'match_class' mc,
        (r.res->'matching_evidence'->>'nongeneric_shared_tokens')::int ngshared,
        (r.res->'matching_evidence'->>'token_overlap')::numeric overlap
      FROM (SELECT DISTINCT product_query, market, currency, price_median, total_listings FROM public.market_price_observations) q
      CROSS JOIN LATERAL (
        SELECT public.fn_resolve_supplier_identity(q.product_query, q.product_query, NULL, p.title, NULL, p.source_product_id, false) res
      ) r
      WHERE p.keep AND r.res->>'match_class' IN ('EXACT_PRODUCT','CLOSE_COMPARABLE')
      ORDER BY CASE r.res->>'match_class' WHEN 'EXACT_PRODUCT' THEN 0 ELSE 1 END, q.total_listings DESC
      LIMIT 1
    ) dm ON true
  ),
  enriched AS (
    SELECT *,
      CASE WHEN weight_grams IS NULL THEN 'UNKNOWN'
           WHEN weight_grams <= 300 THEN 'LIGHT'
           WHEN weight_grams <= 1000 THEN 'MODERATE'
           ELSE 'HEAVY_REVIEW' END AS freight_risk,
      CASE WHEN weight_grams IS NULL THEN 2
           WHEN weight_grams <= 300 THEN 0
           WHEN weight_grams <= 1000 THEN 1
           ELSE 3 END AS freight_rank,
      (mc IS NOT NULL AND EXISTS (
         SELECT 1 FROM unnest(public.fn_text_tokens(title)) t(tok)
         WHERE tok = ANY (ARRAY['screen','mount','bracket','tripod','cable','adapter','pouch','lanyard','sleeve'])
           AND tok <> ALL (public.fn_text_tokens(product_query))
      )) AS accessory_suspected,
      CASE WHEN mc IS NULL THEN NULL ELSE public.fn_supplier_comparable_class(product_query, title, mc) END AS cc
    FROM matched
  ),
  classified AS (
    SELECT *,
      coalesce((cc->>'commercial_comparable')::boolean, false) AS commercial_comparable,
      coalesce(cc->>'class', 'UNRELATED') AS comparable_class,
      cc->>'reason' AS comparable_reason
    FROM enriched
  )
  SELECT jsonb_build_object(
    'cj_products_scanned', (SELECT count(*) FROM classified),
    'pre_filtered_survivors', (SELECT count(*) FROM classified WHERE keep),
    'rejected_prefilter', (SELECT count(*) FROM classified WHERE NOT keep),
    'market_validated', (SELECT count(*) FROM classified WHERE mc IS NOT NULL AND commercial_comparable),
    'related_unverified_excluded', (SELECT count(*) FROM classified WHERE mc IS NOT NULL AND NOT commercial_comparable),
    'rejected_no_exact_demand_match', (SELECT count(*) FROM classified WHERE keep AND mc IS NULL),
    'freight_profile', jsonb_build_object(
      'light', (SELECT count(*) FROM classified WHERE commercial_comparable AND freight_risk='LIGHT'),
      'moderate', (SELECT count(*) FROM classified WHERE commercial_comparable AND freight_risk='MODERATE'),
      'unknown_weight', (SELECT count(*) FROM classified WHERE commercial_comparable AND freight_risk='UNKNOWN'),
      'heavy_review', (SELECT count(*) FROM classified WHERE commercial_comparable AND freight_risk='HEAVY_REVIEW')),
    'validated_candidates', coalesce((SELECT jsonb_agg(jsonb_build_object(
        'cj_pid',cj_pid,'title',left(title,60),'category',category,
        'demand_query',product_query,'market',market,'local_price',price_median,'currency',currency,
        'listings',total_listings,'demand_match_class',mc,'comparable_class',comparable_class,
        'nongeneric_shared_tokens',ngshared,'token_overlap',overlap,
        'supplier_cost',supplier_cost,'cost_currency',cost_currency,
        'weight_grams',weight_grams,'is_free_shipping',is_free_shipping,'freight_risk',freight_risk)
        ORDER BY CASE mc WHEN 'EXACT_PRODUCT' THEN 0 ELSE 1 END, freight_rank, total_listings DESC)
      FROM classified WHERE mc IS NOT NULL AND commercial_comparable),'[]'::jsonb),
    'related_unverified_candidates', coalesce((SELECT jsonb_agg(jsonb_build_object(
        'cj_pid',cj_pid,'title',left(title,60),'demand_query',product_query,'market',market,
        'comparable_class',comparable_class,'reason',comparable_reason)
        ORDER BY total_listings DESC)
      FROM classified WHERE mc IS NOT NULL AND NOT commercial_comparable),'[]'::jsonb),
    'policy', jsonb_build_object('supply_source','CJDROPSHIPPING (SUPPLY_ONLY)',
      'prefilter','usable primary image + supplier cost + active sale status',
      'identity_validation','canonical identity resolver matched against supplier TITLE only (mig_458/459); generic category/material/attribute overlap never validates',
      'commercial_comparability','mig_462 guard: a token-level CLOSE match is EXCLUDED from market_validated (-> RELATED_UNVERIFIED) when the supplier is accessory/complement-dominated or the demand carries a functional/class discriminator the supplier lacks; demand-validated count reflects genuine commercial comparables only',
      'freight_prioritisation','lightweight prioritised, no band excluded; weight is a freight-friendliness indicator, not a verified freight cost; UNKNOWN stays UNKNOWN',
      'note','supplier availability alone never creates an opportunity; listings are marketplace supply counts, not verified sales/sellers/buyer demand; missing demand stays UNKNOWN'),
    'contract','pulse_supplier_backed_scan_v3')
  INTO result FROM (SELECT 1) _;
  RETURN result;
END; $function$;
