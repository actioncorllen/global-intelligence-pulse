-- BE674.10 frontend acceptance: the premium reader now reads the autonomous monitoring status
-- (be674_premium_status, kept fresh by the existing sweep) instead of re-evaluating live, and returns a
-- per-market breakdown for ALL 5 approved markets (US/GB/DE/AU/SG) so the UI can always show every market,
-- selectable, and distinguish "evaluated — none qualified" (evaluated>0, qualified=0) from "no coverage yet"
-- (evaluated=0). Country isolation preserved (status is keyed by market). Fixtures excluded. No provider calls.
-- Fixes the GB-missing defect: GB had the most decisions but was collapsed out of the feed-derived filter.
CREATE OR REPLACE FUNCTION public.get_own_premium_recommendations(p_limit integer DEFAULT 10)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_limit int := greatest(1, least(coalesce(p_limit,10),50));
  v_markets text[] := ARRAY['US','GB','DE','AU','SG'];
  v_all_req jsonb := '{"cq01_exact_identity":true,"cq02_demand":true,"cq03_social_proof":true,"cq04_country_isolated":true,"cq05_competition_saturation":true,"cq06_supplier_stock_shipping":true,"cq07_local_price":true,"cq08_conservative_profit":true,"cq09_compliance_fulfilment_risk":true,"cq10_active_monitoring":true,"cq11_commercial_predictions":true,"cq12_commercial_rights":true,"cq13_early_opportunity_lifecycle":true}'::jsonb;
  v_prem jsonb; v_block jsonb; v_breakdown jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('status','unauthenticated','premium',jsonb_build_array(),'premium_count',0); END IF;

  SELECT coalesce(jsonb_agg(x ORDER BY passed_count DESC, product), '[]'::jsonb) INTO v_prem FROM (
    SELECT s.product_id, s.market, cp.title AS product, s.passed_count,
      jsonb_build_object('product_id', s.product_id, 'market', s.market, 'product', cp.title,
        'score', d.product_opportunity_score,
        'premium_qualification', jsonb_build_object('premium_qualified', true, 'passed_count', s.passed_count,
          'requirements', v_all_req, 'blockers', '[]'::jsonb,
          'evidence', jsonb_build_object('early_opportunity_state', s.early_opportunity_state,
            'commercial_lifecycle_state', s.commercial_lifecycle_state))) AS x
    FROM public.be674_premium_status s
    JOIN public.commerce_products cp ON cp.id = s.product_id
    LEFT JOIN LATERAL (SELECT product_opportunity_score FROM public.product_opportunity_decisions
       WHERE tenant_id=v_uid AND product_id=s.product_id AND country_code=s.market ORDER BY created_at DESC LIMIT 1) d ON true
    WHERE s.tenant_id=v_uid AND s.premium_qualified AND NOT s.is_fixture
      AND s.market = ANY(v_markets)
    ORDER BY s.passed_count DESC LIMIT v_limit
  ) q;

  SELECT coalesce(jsonb_agg(jsonb_build_object('product_id', s.product_id, 'market', s.market,
            'product', cp.title, 'passed', s.passed_count, 'premium_blockers', s.blockers)
          ORDER BY s.passed_count DESC), '[]'::jsonb) INTO v_block
  FROM (SELECT * FROM public.be674_premium_status
        WHERE tenant_id=v_uid AND NOT premium_qualified AND NOT is_fixture AND market = ANY(v_markets)
        ORDER BY passed_count DESC LIMIT 50) s
  JOIN public.commerce_products cp ON cp.id=s.product_id;

  SELECT jsonb_object_agg(mk, jsonb_build_object(
           'evaluated', coalesce(t.cnt,0), 'qualified', coalesce(t.qcnt,0),
           'not_qualified', coalesce(t.cnt,0)-coalesce(t.qcnt,0))) INTO v_breakdown
  FROM unnest(v_markets) AS mk
  LEFT JOIN (SELECT market, count(*) cnt, count(*) FILTER (WHERE premium_qualified) qcnt
             FROM public.be674_premium_status WHERE tenant_id=v_uid AND NOT is_fixture GROUP BY market) t
    ON t.market = mk;

  RETURN jsonb_build_object('status','ok',
    'premium_market_set', to_jsonb(v_markets),
    'premium', v_prem, 'premium_count', jsonb_array_length(v_prem),
    'premium_blocked', v_block, 'premium_blocked_count', jsonb_array_length(v_block),
    'market_breakdown', coalesce(v_breakdown,'{}'::jsonb),
    'note','PREMIUM = all 13 mandatory CQ requirements, evaluated per (product,country) by the autonomous sweep and read from be674_premium_status. All 5 approved markets are always represented in market_breakdown: evaluated>0 & qualified=0 means "evaluated, none qualified yet"; evaluated=0 means "no coverage yet". Country-isolated; fixtures excluded; no provider call.',
    'target','10 premium across US/GB/DE/AU/SG',
    'contract','pulse_be674_premium_recommendations_v3_market_breakdown');
END; $function$;
GRANT EXECUTE ON FUNCTION public.get_own_premium_recommendations(integer) TO authenticated;
