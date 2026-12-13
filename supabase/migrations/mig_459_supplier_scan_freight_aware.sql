-- mig_459: Freight-aware, identity-corrected supplier-backed scan (Assignment C §1 continuation + §2).
--
-- Builds on mig_458 (resolver generic-attribute fix). Two corrections + one enhancement:
--
-- §1 (identity correctness, scan level):
--   * The scan previously fed the SUPPLIER CATEGORY into the identity resolver
--     (p_sup_category = p.category). Supplier categories are broad buckets
--     ("Camera & Photo Accessories", "Blender") whose tokens contaminate identity
--     matching: an extendable selfie stick in "Camera & Photo Accessories" matched the
--     demand query "thermal imaging camera for phone" purely because the CATEGORY (not the
--     title) contributed the word "camera". Demand queries are specific product phrases, so
--     identity is matched against the specific supplier TITLE only (p_sup_category => NULL).
--     Verified: that same selfie stick -> "thermal imaging camera for phone" becomes UNRELATED.
--   * The resolver is now called ONCE per (product, demand-query) pair via a nested LATERAL
--     (previously 4x), and the per-match evidence (nongeneric_shared_tokens, token_overlap) is
--     surfaced for transparency.
--
-- §2 (freight-aware prioritisation):
--   * Surfaces weight_grams, supplier_cost/currency and is_free_shipping, and derives a
--     freight_risk tier from available weight:
--        NULL weight       -> 'UNKNOWN'        (stays UNKNOWN; never treated as freight-friendly)
--        weight <= 300 g    -> 'LIGHT'          (freight-FRIENDLINESS INDICATOR, not verified freight)
--        301..1000 g        -> 'MODERATE'
--        > 1000 g           -> 'HEAVY_REVIEW'   (flagged for freight review, NOT excluded)
--   * Lightweight candidates are PRIORITISED in the ordering, but no weight band is excluded,
--     and unknown weight is ranked after known-light/known-moderate (not assumed light).
--   * A low weight is explicitly an INDICATOR only; a verified landed freight cost still requires
--     a CJ freight.calculate call (fn_cj_execute_dispatch). This is stated in the policy block.
--
-- Advisory accessory flag (addresses the residual "projector screen" <-> "projector" class):
--   A generic single-noun demand query (e.g. "mini projector portable") lexically matches both
--   genuine projectors AND projector SCREENS / mounts, because the accessory titles legitimately
--   contain the queried noun. This cannot be separated by bag-of-tokens identity alone without a
--   product-type taxonomy. Rather than over-suppress genuine products, the scan sets an advisory
--   accessory_suspected flag when the supplier title contains an accessory head-word
--   (screen/mount/bracket/tripod/cable/adapter/pouch/lanyard/sleeve) that the demand query did
--   NOT ask for. Flagged candidates are surfaced for founder review, never auto-dropped. Combined
--   with the founder-review publication gate, no mis-paired item can auto-publish.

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
        -- identity matched against supplier TITLE only (category omitted to avoid bucket contamination)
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
      )) AS accessory_suspected
    FROM matched
  )
  SELECT jsonb_build_object(
    'cj_products_scanned', (SELECT count(*) FROM enriched),
    'pre_filtered_survivors', (SELECT count(*) FROM enriched WHERE keep),
    'rejected_prefilter', (SELECT count(*) FROM enriched WHERE NOT keep),
    'market_validated', (SELECT count(*) FROM enriched WHERE mc IS NOT NULL),
    'rejected_no_exact_demand_match', (SELECT count(*) FROM enriched WHERE keep AND mc IS NULL),
    'freight_profile', jsonb_build_object(
      'light', (SELECT count(*) FROM enriched WHERE mc IS NOT NULL AND freight_risk='LIGHT'),
      'moderate', (SELECT count(*) FROM enriched WHERE mc IS NOT NULL AND freight_risk='MODERATE'),
      'unknown_weight', (SELECT count(*) FROM enriched WHERE mc IS NOT NULL AND freight_risk='UNKNOWN'),
      'heavy_review', (SELECT count(*) FROM enriched WHERE mc IS NOT NULL AND freight_risk='HEAVY_REVIEW')),
    'accessory_suspected_count', (SELECT count(*) FROM enriched WHERE mc IS NOT NULL AND accessory_suspected),
    'validated_candidates', coalesce((SELECT jsonb_agg(jsonb_build_object(
        'cj_pid',cj_pid,'title',left(title,60),'category',category,
        'demand_query',product_query,'market',market,'local_price',price_median,'currency',currency,
        'listings',total_listings,'demand_match_class',mc,
        'nongeneric_shared_tokens',ngshared,'token_overlap',overlap,
        'supplier_cost',supplier_cost,'cost_currency',cost_currency,
        'weight_grams',weight_grams,'is_free_shipping',is_free_shipping,
        'freight_risk',freight_risk,'accessory_suspected',accessory_suspected)
        ORDER BY CASE mc WHEN 'EXACT_PRODUCT' THEN 0 ELSE 1 END, accessory_suspected, freight_rank, total_listings DESC)
      FROM enriched WHERE mc IS NOT NULL),'[]'::jsonb),
    'policy', jsonb_build_object('supply_source','CJDROPSHIPPING (SUPPLY_ONLY)',
      'prefilter','usable primary image + supplier cost + active sale status',
      'identity_validation','canonical identity resolver EXACT_PRODUCT/CLOSE_COMPARABLE vs real demand queries, matched against supplier TITLE only (category buckets excluded); generic category/material/attribute overlap never validates (mig_458/mig_459)',
      'freight_prioritisation','lightweight prioritised but no weight band excluded; weight is a freight-FRIENDLINESS indicator only, NOT a verified freight cost; a verified landed freight cost requires a CJ freight.calculate call; UNKNOWN weight stays UNKNOWN and is never treated as freight-friendly',
      'accessory_flag','advisory only; supplier title contains an accessory head-word absent from the demand query (e.g. projector SCREEN vs projector); flagged for founder review, never auto-excluded',
      'note','supplier availability alone never creates an opportunity; missing demand stays UNKNOWN'),
    'contract','pulse_supplier_backed_scan_v2')
  INTO result FROM (SELECT 1) _;
  RETURN result;
END; $function$;
