-- mig_514_be661_w004_selftest_source_rights_fixture
-- BE661 §3 (continuation) — resolve the w004 regression failures. No chargeable calls. Idempotent.
--
-- Root cause (diagnosed, not assumed): fn_pod_evaluate derives competition/saturation from
-- fn_pmc_summary, which (correctly, for production) only surfaces product_market_competitors
-- rows whose `source` matches an analyse_cleared catalogue_source_rights provider:
--     AND EXISTS (SELECT 1 FROM catalogue_source_rights r
--                 WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%')
-- The fn_w004_opportunity_scenarios_selftest fixtures inserted SELLER and ADVERTISER rows
-- WITHOUT a `source`, so every synthetic competitor row was filtered out → sat_level='UNKNOWN'
-- (fail-closed WATCH) and advertiser_diversity=0. This broke:
--   * C_STRONG_DEMAND_LOW_COMPETITION (positive control): expected TEST, got WATCH
--   * F_COUNTRY_DIVERGENCE (US side): expected TEST, got WATCH
--   * INV_ADVERTISERS_NOT_SELLERS: expected advertiser_diversity 8, got 0
--
-- Determination: the ENGINE and the rights gate are production-correct (verified: 100% of the
-- 2014 real product_market_competitors rows carry a non-NULL, analyse_cleared `source`; the gate
-- does not over-filter live data). The FIXTURE is stale — it predates the rights gate and omits
-- `source`. Fix: give the synthetic competitor rows a cleared `source` (PRICESAPI for sellers,
-- DATAFORSEO for advertisers — both analyse_cleared), exactly as real rows carry one, so the
-- synthetic evidence flows through the rights-gated reader as intended.
--
-- This does NOT weaken any acceptance requirement:
--   * seller/advertiser distinction preserved (competitor_kind unchanged: SELLER vs ADVERTISER)
--   * country isolation preserved (country_code unchanged; F still diverges US vs DE)
--   * saturation thresholds unchanged (2 direct→MODERATE→gate PASS; 12 direct→VERY_HIGH→gate WATCH)
--   * all other scenarios (A/B/D/E/G/H/I/J) keep their assertions and outcomes
-- The decision/scoring/rights engines are unchanged. Only the selftest fixtures gain a `source`.
--
-- (The 4th reported failure — stage1_early_opportunity check 19 RESEARCH_BRIDGE — was a test
-- co-execution artifact from running ~10 founder-tenant selftests in a single SQL statement;
-- fn_stage1_early_opportunity_selftest() and fn_stage1_research_bridge_selftest() both return
-- all_pass=true when run in isolation. No code change required for it.)

CREATE OR REPLACE FUNCTION public.fn_w004_opportunity_scenarios_selftest(p_tenant uuid DEFAULT '7c8ddf9d-172c-4a89-a402-bb7066228b61'::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  t uuid := p_tenant; pids uuid[] := '{}'; results jsonb := '[]'::jsonb; failed int := 0;
  ev_strong jsonb; econ_pos jsonb; econ_neg jsonb; res jsonb; dUS jsonb; dDE jsonb; pmc jsonb; ok boolean;
  sA uuid; sB uuid; sC uuid; sD uuid; sE uuid; sF uuid; sG uuid; sH uuid; sI uuid; sJ uuid;
BEGIN
  PERFORM set_config('pulse.suppress_dispatch','on',true);
  ev_strong := jsonb_build_object('buyer_search_intent',jsonb_build_object('subscore',80),'demand_momentum',jsonb_build_object('subscore',72),'marketplace_validation',jsonb_build_object('subscore',78),'advertising_activity',jsonb_build_object('subscore',60),'supplier_availability_stock',jsonb_build_object('subscore',75),'observed_market_price',jsonb_build_object('source_class','OBSERVED'),'stock_state','IN_STOCK','compliance_risk','LOW','fulfilment_usable','true');
  econ_pos := jsonb_build_object('selling_price',40,'landed_cost',10,'landed_currency','USD','target_contribution',15,'ad_reserve',15,'fees','{}'::jsonb);
  econ_neg := jsonb_build_object('selling_price',25,'landed_cost',24,'landed_currency','USD','target_contribution',15,'ad_reserve',15,'fees','{}'::jsonb);
  sA:=gen_random_uuid();sB:=gen_random_uuid();sC:=gen_random_uuid();sD:=gen_random_uuid();sE:=gen_random_uuid();sF:=gen_random_uuid();sG:=gen_random_uuid();sH:=gen_random_uuid();sI:=gen_random_uuid();sJ:=gen_random_uuid();
  pids := ARRAY[sA,sB,sC,sD,sE,sF,sG,sH,sI,sJ];
  INSERT INTO public.commerce_products(id,user_id,product_identity,identity_basis,provenance,extended,title,product_role,visibility)
    SELECT u, t, 'w004self::'||u::text, 'normalized_name', '{}'::jsonb, CASE WHEN u=sJ THEN jsonb_build_object('identity_resolution','provisional_unresolved') ELSE '{}'::jsonb END, 'w004self', 'candidate','TENANT_PRIVATE'
    FROM unnest(pids) u;

  -- BE661 mig_514: synthetic competitor rows carry an analyse_cleared `source` (PRICESAPI sellers,
  -- DATAFORSEO advertisers) so fn_pmc_summary's production rights gate surfaces them, exactly as
  -- real rows (100% of which carry a cleared source) are surfaced.
  INSERT INTO public.product_market_competitors(tenant_id,product_id,country_code,competitor_kind,competitor_identity,match_class,match_confidence,price_original,price_currency,price_source_class,evidence_class,source,is_fixture)
    SELECT t,sB,'US','SELLER','b'||g,'EXACT_PRODUCT','HIGH',29+g,'USD','OBSERVED','OBSERVED','PRICESAPI',true FROM generate_series(1,12) g;
  INSERT INTO public.product_market_competitors(tenant_id,product_id,country_code,competitor_kind,competitor_identity,match_class,match_confidence,price_original,price_currency,price_source_class,evidence_class,source,is_fixture)
    SELECT t,sC,'US','SELLER','c'||g,'EXACT_PRODUCT','HIGH',29+g,'USD','OBSERVED','OBSERVED','PRICESAPI',true FROM generate_series(1,2) g;
  INSERT INTO public.product_market_competitors(tenant_id,product_id,country_code,competitor_kind,competitor_identity,match_class,match_confidence,price_original,price_currency,price_source_class,evidence_class,source,is_fixture)
    SELECT t,sD,'US','SELLER','d'||g,'EXACT_PRODUCT','HIGH',29+g,'USD','OBSERVED','OBSERVED','PRICESAPI',true FROM generate_series(1,2) g;
  INSERT INTO public.product_market_competitors(tenant_id,product_id,country_code,competitor_kind,competitor_identity,match_class,match_confidence,price_original,price_currency,price_source_class,evidence_class,source,is_fixture)
    SELECT t,sI,'US','SELLER','i'||g,'EXACT_PRODUCT','HIGH',29+g,'USD','OBSERVED','OBSERVED','PRICESAPI',true FROM generate_series(1,2) g;
  INSERT INTO public.product_market_competitors(tenant_id,product_id,country_code,competitor_kind,competitor_identity,match_class,match_confidence,price_original,price_currency,price_source_class,evidence_class,source,is_fixture)
    SELECT t,sF,'US','SELLER','fu'||g,'EXACT_PRODUCT','HIGH',29+g,'USD','OBSERVED','OBSERVED','PRICESAPI',true FROM generate_series(1,2) g;
  INSERT INTO public.product_market_competitors(tenant_id,product_id,country_code,competitor_kind,competitor_identity,match_class,match_confidence,price_original,price_currency,price_source_class,evidence_class,source,is_fixture)
    SELECT t,sF,'DE','SELLER','fd'||g,'EXACT_PRODUCT','HIGH',29+g,'EUR','OBSERVED','OBSERVED','PRICESAPI',true FROM generate_series(1,12) g;
  INSERT INTO public.product_market_competitors(tenant_id,product_id,country_code,competitor_kind,competitor_identity,match_class,match_confidence,observable_ad_count,ad_platform,evidence_class,source,is_fixture)
    SELECT t,sA,'US','ADVERTISER','adv'||g,'CLOSE_COMPARABLE','MEDIUM',5,'META','ADVERTISING_OBSERVED','DATAFORSEO',true FROM generate_series(1,8) g;

  PERFORM public.fn_evaluate_product_market(t,sA,'US','USD', jsonb_build_object('advertising_activity',jsonb_build_object('subscore',85),'stock_state','UNKNOWN','compliance_risk','LOW'), NULL,'{}'::jsonb,true,true);
  res := public.fn_pod_evaluate(t,sA,'US','pod_v1',false);
  ok := coalesce((res->>'decision')<>'TEST' AND (res->>'opportunity_band') NOT IN ('TRENDING_WATCH','STRONG_TEST','HIGH_CONFIDENCE_TEST','EXCEPTIONAL') AND (res->'hard_gates'->>'supplier')='WATCH',false);
  results := results || jsonb_build_array(jsonb_build_object('scenario','A_HIGH_AD_NO_DEMAND','invariant','advertising_alone_never_high_profit + UNKNOWN_not_zero','pass',ok,'decision',res->>'decision','band',res->>'opportunity_band','band_raw',res->>'opportunity_band_raw')); IF NOT ok THEN failed:=failed+1; END IF;
  PERFORM public.fn_evaluate_product_market(t,sB,'US','USD',ev_strong,econ_pos,'{}'::jsonb,true,true);
  res := public.fn_pod_evaluate(t,sB,'US','pod_v1',false);
  ok := coalesce((res->>'decision')='WATCH' AND (res->>'decision_blockers') LIKE '%SATURATION%',false);
  results := results || jsonb_build_array(jsonb_build_object('scenario','B_DEMAND_HIGH_SATURATION','invariant','saturation_gates_test','pass',ok,'decision',res->>'decision','blockers',res->>'decision_blockers')); IF NOT ok THEN failed:=failed+1; END IF;
  PERFORM public.fn_evaluate_product_market(t,sC,'US','USD',ev_strong,econ_pos,'{}'::jsonb,true,true);
  res := public.fn_pod_evaluate(t,sC,'US','pod_v1',false);
  ok := coalesce((res->>'decision')='TEST' AND (res->>'market_currency')='USD' AND jsonb_array_length(res->'decision_reasons')>0,false);
  results := results || jsonb_build_array(jsonb_build_object('scenario','C_STRONG_DEMAND_LOW_COMPETITION','invariant','positive_control + currency_attached + explainable','pass',ok,'decision',res->>'decision','band',res->>'opportunity_band')); IF NOT ok THEN failed:=failed+1; END IF;
  PERFORM public.fn_evaluate_product_market(t,sD,'US','USD',ev_strong,econ_neg,'{}'::jsonb,true,true);
  res := public.fn_pod_evaluate(t,sD,'US','pod_v1',false);
  ok := coalesce((res->>'decision')='AVOID' AND (res->'hard_gates'->>'economics')='FAIL',false);
  results := results || jsonb_build_array(jsonb_build_object('scenario','D_PRICE_OK_MARGIN_BAD','invariant','margin_requires_verified_economics','pass',ok,'decision',res->>'decision','econ_gate',res->'hard_gates'->>'economics')); IF NOT ok THEN failed:=failed+1; END IF;
  PERFORM public.fn_evaluate_product_market(t,sE,'US','USD', (ev_strong - 'supplier_availability_stock') || jsonb_build_object('stock_state','UNKNOWN'), NULL,'{}'::jsonb,true,true);
  res := public.fn_pod_evaluate(t,sE,'US','pod_v1',false);
  ok := coalesce((res->>'decision')='WATCH' AND (res->>'decision_blockers') LIKE '%SUPPLIER_STOCK_UNKNOWN%',false);
  results := results || jsonb_build_array(jsonb_build_object('scenario','E_PROFITABLE_NO_SUPPLIER','invariant','no_qualify_without_verified_supplier','pass',ok,'decision',res->>'decision','blockers',res->>'decision_blockers')); IF NOT ok THEN failed:=failed+1; END IF;
  PERFORM public.fn_evaluate_product_market(t,sF,'US','USD',ev_strong,econ_pos,'{}'::jsonb,true,true);
  PERFORM public.fn_evaluate_product_market(t,sF,'DE','EUR',ev_strong,econ_pos,'{}'::jsonb,true,true);
  dUS := public.fn_pod_evaluate(t,sF,'US','pod_v1',false); dDE := public.fn_pod_evaluate(t,sF,'DE','pod_v1',false);
  ok := coalesce((dUS->>'decision')='TEST' AND (dDE->>'decision')='WATCH',false);
  results := results || jsonb_build_array(jsonb_build_object('scenario','F_COUNTRY_DIVERGENCE','invariant','no_cross_country_verdict_copy','pass',ok,'us',dUS->>'decision','de',dDE->>'decision')); IF NOT ok THEN failed:=failed+1; END IF;
  PERFORM public.fn_evaluate_product_market(t,sG,'US','USD', jsonb_build_object('buyer_search_intent',jsonb_build_object('subscore',40),'stock_state','UNKNOWN','compliance_risk','UNKNOWN'), NULL,'{}'::jsonb,true,true);
  res := public.fn_pod_evaluate(t,sG,'US','pod_v1',false);
  ok := coalesce((res->>'decision') IN ('WATCH','AVOID') AND (res->>'overall_evidence_confidence') IN ('NONE','LOW'),false);
  results := results || jsonb_build_array(jsonb_build_object('scenario','G_MISSING_STALE','invariant','missing_info_cautious','pass',ok,'decision',res->>'decision','conf',res->>'overall_evidence_confidence')); IF NOT ok THEN failed:=failed+1; END IF;
  PERFORM public.fn_evaluate_product_market(t,sH,'US','USD', ev_strong || jsonb_build_object('observed_market_price',jsonb_build_object('source_class','INFERRED')), econ_pos,'{}'::jsonb,true,true);
  res := public.fn_pod_evaluate(t,sH,'US','pod_v1',false);
  ok := coalesce((res->>'decision')='WATCH' AND (res->>'metric_scope')='CROSS_MARKET_REFERENCE',false);
  results := results || jsonb_build_array(jsonb_build_object('scenario','H_HIGH_LOOKING_INSUFFICIENT','invariant','insufficient_evidence_cautious','pass',ok,'decision',res->>'decision','metric_scope',res->>'metric_scope')); IF NOT ok THEN failed:=failed+1; END IF;
  PERFORM public.fn_evaluate_product_market(t,sI,'US','USD', jsonb_build_object('buyer_search_intent',jsonb_build_object('subscore',62),'demand_momentum',jsonb_build_object('subscore',58),'marketplace_validation',jsonb_build_object('subscore',60),'observed_market_price',jsonb_build_object('source_class','OBSERVED'),'supplier_availability_stock',jsonb_build_object('subscore',60),'stock_state','IN_STOCK','compliance_risk','LOW','fulfilment_usable','true'), econ_pos,'{}'::jsonb,true,true);
  res := public.fn_pod_evaluate(t,sI,'US','pod_v1',false);
  ok := coalesce((res->>'decision') IN ('TEST','WATCH') AND (res->>'opportunity_band') NOT IN ('AVOID','INSUFFICIENT') AND (res->>'product_opportunity_score') IS NOT NULL AND jsonb_array_length(res->'decision_reasons')>0,false);
  results := results || jsonb_build_array(jsonb_build_object('scenario','I_GENUINE_EMERGING','invariant','emerging_gets_reasoned_recommendation','pass',ok,'decision',res->>'decision','band',res->>'opportunity_band')); IF NOT ok THEN failed:=failed+1; END IF;
  PERFORM public.fn_evaluate_product_market(t,sJ,'US','USD', jsonb_build_object('advertising_activity',jsonb_build_object('subscore',80),'stock_state','UNKNOWN','compliance_risk','UNKNOWN'), NULL,'{}'::jsonb,true,true);
  res := public.fn_pod_evaluate(t,sJ,'US','pod_v1',false);
  ok := coalesce((res->>'decision')<>'TEST' AND (SELECT extended->>'identity_resolution' FROM public.commerce_products WHERE id=sJ)='provisional_unresolved',false);
  results := results || jsonb_build_array(jsonb_build_object('scenario','J_UNRESOLVED_IDENTITY','invariant','unresolved_identity_not_sku_qualified','pass',ok,'decision',res->>'decision')); IF NOT ok THEN failed:=failed+1; END IF;
  pmc := public.fn_pmc_summary(t,sA,'US','USD');
  ok := coalesce(coalesce((pmc->'marketplace'->>'direct_listings')::int,0)=0 AND coalesce((pmc->'advertising'->>'advertiser_diversity')::int,0)=8,false);
  results := results || jsonb_build_array(jsonb_build_object('scenario','INV_ADVERTISERS_NOT_SELLERS','invariant','advertisers_not_confused_with_sellers','pass',ok,'sellers',pmc->'marketplace'->>'direct_listings','advertisers',pmc->'advertising'->>'advertiser_diversity')); IF NOT ok THEN failed:=failed+1; END IF;

  DELETE FROM public.product_opportunity_decisions WHERE tenant_id=t AND product_id = ANY(pids);
  DELETE FROM public.product_market_competitors WHERE tenant_id=t AND product_id = ANY(pids);
  DELETE FROM public.product_market_evaluations WHERE tenant_id=t AND product_id = ANY(pids);
  DELETE FROM public.commerce_products WHERE user_id=t AND id = ANY(pids);

  RETURN jsonb_build_object('suite','w004_opportunity_scenarios','total',jsonb_array_length(results),'failed',failed,
    'all_pass',(failed=0),'results',results,'residue_products',(SELECT count(*) FROM public.commerce_products WHERE id=ANY(pids)),
    'contract','w004_opportunity_scenarios_v1','note','synthetic fixtures only; real-data GOLD benchmark is NOT implied by these passes');
END; $function$;
