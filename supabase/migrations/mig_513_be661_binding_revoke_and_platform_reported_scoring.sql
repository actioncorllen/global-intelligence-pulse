-- mig_513_be661_binding_revoke_and_platform_reported_scoring
-- BE661 §3 (finalize) + §4 (scoring integrity). No chargeable calls. Idempotent.
--
-- ============================================================================
-- Part A — §3 finalize: lock down the edge-only identity-binding helper.
-- ============================================================================
-- fn_kalodata_detail_identity_binding (mig_512) is consulted ONLY by the
-- kalodata-product-detail edge via service_role rpc. It had been left with the
-- default PUBLIC EXECUTE grant, so `authenticated`/`anon` could call it directly.
-- It performs no chargeable action (read-only ownership/binding boolean), but it
-- is an internal chokepoint helper and should not be a front-end callable
-- ownership oracle. Revoke it from PUBLIC and the front-end roles; service_role
-- (used by the edge) bypasses grants and is unaffected.
REVOKE EXECUTE ON FUNCTION public.fn_kalodata_detail_identity_binding(uuid,uuid,text,text) FROM PUBLIC, authenticated, anon;

-- ============================================================================
-- Part B — §4 scoring integrity: PLATFORM_REPORTED is a provider estimate,
--          not an independently verified observation.
-- ============================================================================
-- Prior behaviour bundled source_class PLATFORM_REPORTED with OBSERVED, giving
-- both the FULL verified price subscore (100) AND price_gate=PASS. A single
-- platform-reported figure (e.g. a PricesAPI retail scrape or a Kalodata
-- platform-reported price) is NOT an independently verified observation, so it
-- must not receive full verified confidence at the price gate.
--
-- Correction (smallest safe change — only the two price branches differ from the
-- deployed definition; every other line is byte-identical):
--   * OBSERVED          -> gate PASS,  subscore 100  (independently verified; unchanged)
--   * PLATFORM_REPORTED -> gate WATCH, subscore  60  (provider estimate: useful for
--                                                     directional screening, below a
--                                                     verified observation, above a
--                                                     derived ESTIMATE)
--   * ESTIMATED         -> gate WATCH, subscore  45  (unchanged)
--   * INFERRED          -> gate WATCH, subscore  30  (unchanged)
--   * else              -> gate WATCH, subscore NULL (unchanged)
--
-- Live-regression check (performed before applying): no OBSERVED rows exist in
-- product_market_evaluations; all 11 PLATFORM_REPORTED rows are WATCH with
-- evidence_confidence NONE/LOW (none MEDIUM/HIGH, none promoted). Lowering the
-- subscore and moving the gate PASS->WATCH is strictly the conservative direction
-- and cannot falsely promote or un-promote any live row. Classification and
-- promotion safeguards (score_verified gate, fn_pm_decision) are preserved.

CREATE OR REPLACE FUNCTION public.fn_evaluate_product_market(p_tenant uuid, p_product uuid, p_country text, p_market_currency text, p_evidence jsonb, p_economics_inputs jsonb DEFAULT NULL::jsonb, p_policy jsonb DEFAULT '{}'::jsonb, p_is_fixture boolean DEFAULT false, p_persist boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  W jsonb := coalesce(p_policy->'weights', jsonb_build_object(
    'buyer_search_intent',22,'demand_momentum',8,'marketplace_validation',15,
    'competition_saturation_gap',10,'advertising_activity',15,'market_price_support',10,
    'supplier_availability_stock',8,'landed_economics',12));
  reserve numeric := coalesce(nullif(p_economics_inputs->>'ad_reserve','')::numeric,15);
  target numeric := coalesce(nullif(p_economics_inputs->>'target_contribution','')::numeric,15);
  sell numeric := nullif(p_economics_inputs->>'selling_price','')::numeric;
  price_sc text := coalesce(p_economics_inputs->>'selling_price_source_class', p_evidence->'observed_market_price'->>'source_class','UNKNOWN');
  econ jsonb; contrib numeric; le_sub numeric; econ_gate text;
  price_gate text; stock_gate text; comp_gate text; fulfil_gate text;
  stock_state text := coalesce(p_evidence->>'stock_state','UNKNOWN');
  compliance text := coalesce(p_evidence->>'compliance_risk','UNKNOWN');
  fulfil_usable text := p_evidence->>'fulfilment_usable';
  comps jsonb; sc jsonb; dec jsonb; gates jsonb; row_id uuid; be_cpa numeric;
  function_sub numeric;
BEGIN
  -- economics (reuse canonical breakeven); local market currency preserved
  IF p_economics_inputs IS NULL OR sell IS NULL OR (p_economics_inputs->>'landed_cost') IS NULL THEN
    econ := jsonb_build_object('economics_state','UNKNOWN','known',false,'reason','price_or_landed_unknown');
    contrib := NULL;
  ELSE
    econ := public.fn_economics_breakeven(sell, nullif(p_economics_inputs->>'landed_cost','')::numeric,
              p_economics_inputs->>'landed_currency', coalesce(p_market_currency,'EUR'), p_economics_inputs->'fees');
    be_cpa := nullif(econ->>'break_even_cpa','')::numeric;   -- contribution before ads (per unit)
    IF be_cpa IS NOT NULL THEN contrib := round(be_cpa - reserve, 2); END IF;
  END IF;

  -- landed_economics subscore (derived, explainable)
  IF contrib IS NULL THEN le_sub := NULL; econ_gate := 'WATCH';
  ELSIF contrib < 0 THEN le_sub := 0; econ_gate := 'FAIL';
  ELSE le_sub := round(least(1, contrib/GREATEST(target,0.01))*100, 1); econ_gate := 'PASS';
  END IF;

  -- market_price_support subscore + gate (cross-market converted price is NOT local validation)
  -- BE661 §4: PLATFORM_REPORTED is a single-provider platform-reported figure, NOT an
  -- independently verified observation; it must not pass the price gate at full verified
  -- strength. OBSERVED stays PASS/100; PLATFORM_REPORTED is a provider-estimate tier
  -- (gate WATCH, subscore 60 — directional, below verified, above a derived ESTIMATE).
  price_gate := CASE WHEN price_sc = 'OBSERVED' THEN 'PASS'
                     WHEN price_sc = 'PLATFORM_REPORTED' THEN 'WATCH'
                     WHEN price_sc IN ('ESTIMATED','INFERRED') THEN 'WATCH' ELSE 'WATCH' END;
  function_sub := CASE WHEN price_sc = 'OBSERVED' THEN 100
                       WHEN price_sc = 'PLATFORM_REPORTED' THEN 60
                       WHEN price_sc = 'ESTIMATED' THEN 45 WHEN price_sc = 'INFERRED' THEN 30 ELSE NULL END;

  stock_gate := CASE stock_state WHEN 'IN_STOCK' THEN 'PASS' WHEN 'OUT_OF_STOCK' THEN 'FAIL'
                     WHEN 'FACTORY_ONLY' THEN 'WATCH' ELSE 'WATCH' END;   -- UNKNOWN -> WATCH (fail-closed)
  comp_gate := CASE compliance WHEN 'LOW' THEN 'PASS' WHEN 'MEDIUM' THEN 'PASS'
                     WHEN 'HIGH' THEN 'WATCH' WHEN 'CRITICAL' THEN 'FAIL' ELSE 'WATCH' END;
  fulfil_gate := CASE fulfil_usable WHEN 'true' THEN 'PASS' WHEN 'false' THEN 'FAIL' ELSE 'WATCH' END;

  -- assemble component subscores (market-specific; null = UNKNOWN, excluded from denominator)
  comps := jsonb_build_object(
    'buyer_search_intent', jsonb_build_object('subscore', p_evidence->'buyer_search_intent'->>'subscore','weight', W->>'buyer_search_intent'),
    'demand_momentum', jsonb_build_object('subscore', p_evidence->'demand_momentum'->>'subscore','weight', W->>'demand_momentum'),
    'marketplace_validation', jsonb_build_object('subscore', p_evidence->'marketplace_validation'->>'subscore','weight', W->>'marketplace_validation'),
    'competition_saturation_gap', jsonb_build_object('subscore', p_evidence->'competition_saturation_gap'->>'subscore','weight', W->>'competition_saturation_gap'),
    'advertising_activity', jsonb_build_object('subscore', p_evidence->'advertising_activity'->>'subscore','weight', W->>'advertising_activity'),
    'market_price_support', jsonb_build_object('subscore', function_sub,'weight', W->>'market_price_support'),
    'supplier_availability_stock', jsonb_build_object('subscore', p_evidence->'supplier_availability_stock'->>'subscore','weight', W->>'supplier_availability_stock'),
    'landed_economics', jsonb_build_object('subscore', le_sub,'weight', W->>'landed_economics'));

  sc := public.fn_pm_score(comps);
  gates := jsonb_build_object('stock',stock_gate,'economics',econ_gate,'price',price_gate,'compliance',comp_gate,'fulfilment',fulfil_gate);
  dec := public.fn_pm_decision(nullif(sc->>'market_opportunity_score','')::numeric, sc->>'evidence_confidence', gates, p_policy);

  IF p_persist THEN
    INSERT INTO public.product_market_evaluations
      (tenant_id, product_id, country_code, market_currency, component_scores,
       market_opportunity_score, coverage, evidence_confidence, gate_state, market_decision,
       decision_reasons, risk_flags, evidence, stock_state, compliance_risk, economics, is_fixture, provenance)
    VALUES (p_tenant, p_product, p_country, p_market_currency, comps,
       nullif(sc->>'market_opportunity_score','')::numeric, nullif(sc->>'coverage','')::numeric, sc->>'evidence_confidence',
       gates, dec->>'market_decision', dec->'decision_reasons',
       coalesce(p_evidence->'risk_flags','[]'::jsonb), p_evidence, stock_state, compliance,
       econ || jsonb_build_object('ad_reserve',reserve,'contribution_after_reserve',contrib), p_is_fixture,
       jsonb_build_object('score_version','pm_score_v1','engine','fn_evaluate_product_market'))
    ON CONFLICT (tenant_id, product_id, country_code, score_version) DO UPDATE
      SET component_scores=EXCLUDED.component_scores, market_opportunity_score=EXCLUDED.market_opportunity_score,
          coverage=EXCLUDED.coverage, evidence_confidence=EXCLUDED.evidence_confidence, gate_state=EXCLUDED.gate_state,
          market_decision=EXCLUDED.market_decision, decision_reasons=EXCLUDED.decision_reasons, evidence=EXCLUDED.evidence,
          stock_state=EXCLUDED.stock_state, compliance_risk=EXCLUDED.compliance_risk, economics=EXCLUDED.economics,
          evaluation_ts=now()
    RETURNING id INTO row_id;
  END IF;

  RETURN jsonb_build_object(
    'evaluation_id', row_id, 'tenant_id', p_tenant, 'product_id', p_product, 'country_code', p_country,
    'market_currency', p_market_currency, 'component_scores', comps,
    'market_opportunity_score', nullif(sc->>'market_opportunity_score','')::numeric,
    'coverage', nullif(sc->>'coverage','')::numeric, 'evidence_confidence', sc->>'evidence_confidence',
    'gate_state', gates, 'market_decision', dec->>'market_decision', 'decision_reasons', dec->'decision_reasons',
    'economics', econ || jsonb_build_object('ad_reserve',reserve,'contribution_after_reserve',contrib),
    'stock_state', stock_state, 'compliance_risk', compliance, 'is_fixture', p_is_fixture,
    'score_version','pm_score_v1', 'contract','pulse_product_market_v1');
END; $function$;
