-- STRATELOQ — BE364. Complete Customer-Facing Profitability & Opportunity-Verdict integration.
--
-- DEMONSTRATED DEFECT: the customer-facing HIGH POTENTIAL label is emitted ONLY by
-- public.score_commerce_products (-> commerce_product_opportunities -> get_own_opportunity_recommendations
-- / get_own_discovery_intelligence / upsert_tenant_product_evaluation(_v2) read by the Product Explorer).
-- Its top-tier gate is purely `overall_score>=70 AND confidence>=0.65 AND has_product_fact`, with NO
-- requirement for a verified exact supplier, usable landed costs, positive conservative-case profitability,
-- base-case after-ad contribution margin >= the configured target, measured competitor evidence, or
-- country demand. (Its own high_potential recommended_actions even include 'validate_supplier' — i.e. the
-- supplier is explicitly UNVALIDATED at the moment the product is badged HIGH POTENTIAL.) So HIGH POTENTIAL
-- can bypass the profitability requirements. This migration closes that bypass.
--
-- Design: ADDITIVE, smallest-safe, reuse-first. It does NOT replace any engine or rebuild infrastructure.
--   1) New canonical gate fn_high_potential_eligibility(...) evaluating the 8 mandatory HIGH-POTENTIAL
--      evidence gates. Gates 5/6/7 (verified exact supplier + usable costs; positive conservative-case
--      profitability; base-case after-ad contribution margin >= configured target) REUSE BE363's
--      fn_product_profitability_assessment (which itself reuses fn_stage3b_verify_commercial and fails
--      closed to PROFITABILITY_UNKNOWN with no genuine EXACT_SUPPLIER_IDENTITY_RESOLVED/bound=true binding).
--      Production callers pass NULL binding/supplier/competitors -> real DB resolution (fail-closed).
--      Optional fixture pass-through exists ONLY for deterministic rule testing (never for production).
--   2) score_commerce_products: when it would emit 'high_potential', it must pass the gate, else it is
--      DOWNGRADED to 'emerging' (VALIDATE_FURTHER) with an explicit unmet-gate + profitability reason; the
--      full gate contract is persisted under factor_scores._high_potential_gate. Lower tiers are UNCHANGED.
--   3) fn_product_decision_customer (per-product customer Research detail RPC): an ADDITIVE 'profitability'
--      + 'high_potential_eligibility' block is added to the return (gross margin, after-ad contribution
--      margin, break-even acquisition cost, conservative/base/adverse scenarios shown SEPARATELY, state,
--      is_net_profit=false, unmet reasons). Classification/recommendation VALUES are not changed.
--   4) fn_high_potential_gate_selftest: proves the defect is closed (a score-qualifying product with no
--      supplier binding is NOT HIGH-eligible) and the positive path still works (bound + strong margins +
--      full evidence -> eligible), plus each individual gate.
--
-- The fixed $25-$30 absolute target is NOT the screening basis on this path: the gate's profitability
-- comes from the configurable after-ad contribution-margin screen (discovery_profit_screening_threshold,
-- BE363). $25-$30 survives only as a display artifact in fn_stage3b_unit_economics (compatibility), and it
-- never determines HIGH POTENTIAL. No rights/config/licensing flag is changed. GOLD 11/22 unchanged.

-- ============================================================================================
-- 1) Canonical HIGH-POTENTIAL eligibility gate (8 mandatory evidence gates; reuse-first; fail-closed)
-- ============================================================================================
CREATE OR REPLACE FUNCTION public.fn_high_potential_eligibility(
  p_tenant uuid, p_product uuid, p_market text,
  p_identity_ok boolean,            -- gate 1: exact product identity resolved (authoritative identity basis)
  p_demand_state text,              -- gate 2: country demand present (NOT UNKNOWN / INSUFFICIENT_EVIDENCE)
  p_competition_state text,         -- gate 3: adequate competitor evidence (measured; NOT UNKNOWN / LOW_EVIDENCE)
  p_saturation_excessive boolean,   -- gate 4: VERIFIED excessive saturation present? (true => blocked)
  p_rights_attributable boolean,    -- gate 8: current licensed + attributable evidence
  p_fees jsonb DEFAULT NULL::jsonb,
  p_supplier_evidence jsonb DEFAULT NULL::jsonb,   -- production: NULL => resolved from DB (fail-closed)
  p_binding jsonb DEFAULT NULL::jsonb,             -- production: NULL => resolved from DB (fail-closed)
  p_competitors jsonb DEFAULT NULL::jsonb,         -- production: NULL => resolved from DB
  p_is_fixture boolean DEFAULT false,              -- ONLY true in deterministic rule tests
  p_now timestamptz DEFAULT now())
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_profit jsonb;
  v_pstate text; v_target numeric;
  v_cons_after numeric; v_base_margin numeric;
  g1 boolean; g2 boolean; g3 boolean; g4 boolean; g5 boolean; g6 boolean; g7 boolean; g8 boolean;
  v_failed text[] := '{}';
  v_demand text := upper(btrim(coalesce(p_demand_state,'')));
  v_comp text := upper(btrim(coalesce(p_competition_state,'')));
BEGIN
  -- Gates 5/6/7 come from the configurable after-ad contribution-margin screen (BE363), fail-closed.
  v_profit := public.fn_product_profitability_assessment(
                p_tenant, p_product, p_market, p_fees,
                p_supplier_evidence, p_competitors, p_binding, p_is_fixture, p_now);
  v_pstate := coalesce(v_profit->>'profitability_state','PROFITABILITY_UNKNOWN');
  v_target := coalesce((v_profit#>>'{thresholds,after_ad_margin_target}')::numeric, 0.20);
  v_cons_after := nullif(v_profit#>>'{scenarios,conservative,after_ad_contribution}','')::numeric;
  v_base_margin := nullif(v_profit->>'after_ad_contribution_margin','')::numeric;

  -- Gate 1 — exact product identity resolved.
  g1 := coalesce(p_identity_ok,false);
  -- Gate 2 — country demand present (UNKNOWN / INSUFFICIENT => fail; never inferred-from-absence).
  g2 := v_demand <> '' AND v_demand NOT IN ('UNKNOWN','INSUFFICIENT_EVIDENCE','NOT_OBSERVED','SOURCE_BLOCKED','NONE');
  -- Gate 3 — adequate competitor evidence actually MEASURED (UNKNOWN / LOW_EVIDENCE => fail; never treat
  --          absence of observations as LOW competition).
  g3 := v_comp <> '' AND v_comp NOT IN ('UNKNOWN','LOW_EVIDENCE','NOT_OBSERVED','SOURCE_BLOCKED','NONE');
  -- Gate 4 — no VERIFIED excessive saturation.
  g4 := NOT coalesce(p_saturation_excessive,false);
  -- Gate 5 — verified exact supplier + usable costs (economics known with a genuine binding).
  g5 := (v_pstate <> 'PROFITABILITY_UNKNOWN');
  -- Gate 6 — positive conservative-case profitability.
  g6 := (v_cons_after IS NOT NULL AND v_cons_after > 0);
  -- Gate 7 — base-case after-ad contribution margin at/above the configured target.
  g7 := (v_base_margin IS NOT NULL AND v_base_margin >= v_target);
  -- Gate 8 — current licensed + attributable evidence.
  g8 := coalesce(p_rights_attributable,false);

  IF NOT g1 THEN v_failed := array_append(v_failed,'exact_identity_unresolved'); END IF;
  IF NOT g2 THEN v_failed := array_append(v_failed,'country_demand_not_established'); END IF;
  IF NOT g3 THEN v_failed := array_append(v_failed,'competitor_evidence_insufficient'); END IF;
  IF NOT g4 THEN v_failed := array_append(v_failed,'verified_excessive_saturation'); END IF;
  IF NOT g5 THEN v_failed := array_append(v_failed,'supplier_or_costs_unverified'); END IF;
  IF NOT g6 THEN v_failed := array_append(v_failed,'conservative_profit_not_positive'); END IF;
  IF NOT g7 THEN v_failed := array_append(v_failed,'base_margin_below_configured_target'); END IF;
  IF NOT g8 THEN v_failed := array_append(v_failed,'evidence_not_licensed_or_attributable'); END IF;

  RETURN jsonb_build_object(
    'contract','pulse_high_potential_eligibility_v1',
    'tenant_id',p_tenant,'product_id',p_product,'market',upper(btrim(coalesce(p_market,''))),
    'eligible', (g1 AND g2 AND g3 AND g4 AND g5 AND g6 AND g7 AND g8),
    'gates', jsonb_build_object(
      'exact_identity', g1,
      'country_demand', g2,
      'competitor_evidence', g3,
      'no_verified_excessive_saturation', g4,
      'verified_supplier_and_usable_costs', g5,
      'positive_conservative_profitability', g6,
      'base_margin_at_or_above_configured_target', g7,
      'licensed_attributable_evidence', g8),
    'failed_gates', to_jsonb(v_failed),
    'profitability', v_profit,
    'thresholds', jsonb_build_object('after_ad_margin_target', v_target, 'configurable', true, 'basis','after_ad_contribution_margin'),
    'is_net_profit', false,
    'note','HIGH POTENTIAL requires ALL 8 evidence gates. Gates 5-7 are the configurable after-ad contribution-margin screen (BE363), NOT the retired fixed $25-$30 absolute target. Missing mandatory evidence keeps the product below the top tier; competition UNKNOWN/absent is never treated as LOW. is_net_profit=false (screening preference, not guaranteed net profit).');
END; $function$;

-- ============================================================================================
-- 2) score_commerce_products — gate the ONLY HIGH POTENTIAL emitter on eligibility (downgrade else).
--    Full body preserved verbatim; only the gate block + reason + persisted contract are added.
-- ============================================================================================
CREATE OR REPLACE FUNCTION public.score_commerce_products(p_source_run_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_ver text := 'ecom005c-v2';
  v_user uuid; v_niche text; v_industry text; p record;
  v_n_observed int; v_sources int; v_last timestamptz; v_age numeric;
  v_avail text; v_price_known boolean; v_fit boolean; v_fresh numeric; v_stale boolean;
  v_comp_level text; v_mom text; v_demand text; v_gap boolean; v_att text; v_haspf boolean;
  v_factors jsonb; v_sum numeric; v_wsum numeric;
  v_score int; v_conf numeric; v_class text; v_decision text;
  v_pos jsonb; v_risk jsonb; v_prov text; v_why text; v_whynow text;
  v_evidence jsonb; v_signals jsonb; v_scored int := 0;
  v_hpgate jsonb;  -- BE364: HIGH POTENTIAL profitability + evidence gate result
  base_types text[] := ARRAY['product_discovered','price_observed','availability_observed','promotion_observed','market_attention_observed'];
  pf_types text[] := ARRAY['product_discovered','price_observed','availability_observed','promotion_observed'];
BEGIN
  IF p_source_run_id IS NULL THEN RETURN jsonb_build_object('status','missing_run'); END IF;
  SELECT user_id INTO v_user FROM public.discovery_runs WHERE id=p_source_run_id;
  IF v_user IS NULL THEN RETURN jsonb_build_object('status','run_not_found'); END IF;

  PERFORM public.derive_commerce_competition(p_source_run_id);
  PERFORM public.normalize_commerce_demand_from_run(p_source_run_id);
  PERFORM public.derive_commerce_gaps(p_source_run_id);
  PERFORM public.derive_commerce_momentum(p_source_run_id);

  SELECT dna_extended->'commerce'->>'niche' INTO v_niche FROM public.member_business_dna WHERE user_id=v_user AND source_run_id=p_source_run_id;
  SELECT industry INTO v_industry FROM public.business_profiles WHERE user_id=v_user LIMIT 1;

  FOR p IN SELECT * FROM public.commerce_products WHERE source_run_id=p_source_run_id AND user_id=v_user AND product_role='own' LOOP
    SELECT count(DISTINCT s.signal_type) FILTER (WHERE s.provenance->>'signal'='OBSERVED' AND s.signal_type = ANY(base_types)),
           max(s.observed_at) FILTER (WHERE s.signal_type = ANY(base_types))
      INTO v_n_observed, v_last FROM public.commerce_signals s WHERE s.product_id=p.id AND s.source_run_id=p_source_run_id;
    v_n_observed := coalesce(v_n_observed,0);
    SELECT count(DISTINCT coalesce(nullif(btrim(e->>'source_url'),''), nullif(btrim(e->>'claim'),''), lower(btrim(e->>'source_name'))))
      INTO v_sources FROM public.commerce_signals s, jsonb_array_elements(s.evidence) e
      WHERE s.product_id=p.id AND s.source_run_id=p_source_run_id AND s.signal_type = ANY(base_types);
    v_sources := coalesce(v_sources,0);

    -- has at least one OBSERVED product fact (excludes attention) -> gates high_potential
    SELECT EXISTS(SELECT 1 FROM public.commerce_signals s WHERE s.product_id=p.id AND s.source_run_id=p_source_run_id
                  AND s.signal_type = ANY(pf_types) AND s.provenance->>'signal'='OBSERVED') INTO v_haspf;

    v_age := CASE WHEN v_last IS NULL THEN NULL ELSE extract(epoch FROM (now()-v_last))/86400.0 END;
    v_fresh := CASE WHEN v_age IS NULL THEN 0 WHEN v_age<=7 THEN 1 WHEN v_age<=30 THEN 0.75 WHEN v_age<=90 THEN 0.45 ELSE 0.2 END;
    v_stale := v_age IS NOT NULL AND v_age>90;
    v_avail := lower(coalesce(p.availability,'')); v_price_known := p.observed_price IS NOT NULL;
    v_fit := v_niche IS NOT NULL AND (coalesce(p.category,'') ILIKE '%'||split_part(v_niche,' ',1)||'%' OR coalesce(p.title,'') ILIKE '%'||split_part(v_niche,' ',1)||'%');

    SELECT (value->>'level') INTO v_comp_level FROM public.commerce_signals
      WHERE user_id=v_user AND source_run_id=p_source_run_id AND signal_type='competition_density' AND lower(value->>'category')=lower(coalesce(p.category,'')) LIMIT 1;
    SELECT signal_type INTO v_mom FROM public.commerce_signals
      WHERE product_id=p.id AND source_run_id=p_source_run_id AND signal_type IN ('price_down','price_up','back_in_stock','out_of_stock','product_appeared','prominence_up','prominence_down') ORDER BY observed_at DESC LIMIT 1;
    SELECT (value->>'strength') INTO v_demand FROM public.commerce_signals
      WHERE product_id=p.id AND source_run_id=p_source_run_id AND signal_type='demand_evidence' LIMIT 1;
    SELECT EXISTS(SELECT 1 FROM public.commerce_signals WHERE product_id=p.id AND source_run_id=p_source_run_id AND signal_type='differentiation_gap') INTO v_gap;
    SELECT (value->>'strength') INTO v_att FROM public.commerce_signals
      WHERE product_id=p.id AND source_run_id=p_source_run_id AND signal_type='market_attention_observed' LIMIT 1;

    v_factors := '{}'::jsonb; v_sum := 0; v_wsum := 0;
    IF v_avail IN ('in_stock','out_of_stock') THEN
      v_factors := v_factors || jsonb_build_object('availability_health', jsonb_build_object('score',CASE WHEN v_avail='in_stock' THEN 80 ELSE 20 END,'weight',0.20));
      v_sum := v_sum + (CASE WHEN v_avail='in_stock' THEN 80 ELSE 20 END)*0.20; v_wsum := v_wsum+0.20; END IF;
    IF v_price_known THEN
      v_factors := v_factors || jsonb_build_object('pricing_clarity', jsonb_build_object('score',60,'weight',0.08));
      v_sum := v_sum + 60*0.08; v_wsum := v_wsum+0.08; END IF;
    IF v_niche IS NOT NULL THEN
      v_factors := v_factors || jsonb_build_object('dna_fit', jsonb_build_object('score',CASE WHEN v_fit THEN 75 ELSE 30 END,'weight',0.22));
      v_sum := v_sum + (CASE WHEN v_fit THEN 75 ELSE 30 END)*0.22; v_wsum := v_wsum+0.22; END IF;
    IF v_comp_level IS NOT NULL AND v_comp_level <> 'LOW_EVIDENCE' THEN
      v_factors := v_factors || jsonb_build_object('competition_opportunity', jsonb_build_object('score',CASE v_comp_level WHEN 'LOW' THEN 80 WHEN 'MODERATE' THEN 50 ELSE 25 END,'weight',0.15,'basis',v_comp_level));
      v_sum := v_sum + (CASE v_comp_level WHEN 'LOW' THEN 80 WHEN 'MODERATE' THEN 50 ELSE 25 END)*0.15; v_wsum := v_wsum+0.15; END IF;
    IF v_mom IS NOT NULL THEN
      v_factors := v_factors || jsonb_build_object('momentum', jsonb_build_object('score',CASE WHEN v_mom IN ('price_down','back_in_stock','product_appeared','prominence_up') THEN 70 WHEN v_mom IN ('price_up','out_of_stock','product_disappeared','prominence_down') THEN 40 ELSE 50 END,'weight',0.10,'basis',v_mom));
      v_sum := v_sum + (CASE WHEN v_mom IN ('price_down','back_in_stock','product_appeared','prominence_up') THEN 70 WHEN v_mom IN ('price_up','out_of_stock','product_disappeared','prominence_down') THEN 40 ELSE 50 END)*0.10; v_wsum := v_wsum+0.10; END IF;
    IF v_demand IS NOT NULL AND v_demand <> 'INSUFFICIENT_EVIDENCE' THEN
      v_factors := v_factors || jsonb_build_object('demand_strength', jsonb_build_object('score',CASE v_demand WHEN 'STRONG' THEN 80 WHEN 'MODERATE' THEN 55 ELSE 35 END,'weight',0.15,'basis',v_demand,'provenance','RESEARCHED'));
      v_sum := v_sum + (CASE v_demand WHEN 'STRONG' THEN 80 WHEN 'MODERATE' THEN 55 ELSE 35 END)*0.15; v_wsum := v_wsum+0.15; END IF;
    IF v_att IS NOT NULL THEN
      v_factors := v_factors || jsonb_build_object('attention_strength', jsonb_build_object('score',CASE v_att WHEN 'STRONG' THEN 80 WHEN 'MODERATE' THEN 55 ELSE 35 END,'weight',0.15,'basis',v_att,'provenance','OBSERVED'));
      v_sum := v_sum + (CASE v_att WHEN 'STRONG' THEN 80 WHEN 'MODERATE' THEN 55 ELSE 35 END)*0.15; v_wsum := v_wsum+0.15; END IF;
    IF v_gap THEN
      v_factors := v_factors || jsonb_build_object('differentiation_gap', jsonb_build_object('score',75,'weight',0.10,'basis','demand_with_low_competition'));
      v_sum := v_sum + 75*0.10; v_wsum := v_wsum+0.10; END IF;

    v_score := CASE WHEN v_wsum=0 THEN NULL ELSE greatest(0, least(100, round(v_sum/v_wsum)::int)) END;

    -- CONFIDENCE: OBSERVED base evidence only (RESEARCHED demand / INFERRED competition never inflate it)
    v_conf := 0.30*least(v_n_observed,3)/3.0 + 0.30*least(v_sources,3)/3.0 + 0.25*v_fresh + 0.15*(CASE WHEN v_n_observed>0 THEN 1 ELSE 0 END);
    IF v_stale THEN v_conf := least(v_conf,0.60); END IF;
    v_conf := round(greatest(0, least(1, v_conf))::numeric, 2);
    v_factors := v_factors || jsonb_build_object('_confidence', jsonb_build_object('observed_signal_types',v_n_observed,'evidence_families',v_sources,'freshness',round(v_fresh*100)::int,'stale_capped',v_stale,'has_product_fact',v_haspf));

    v_class := CASE WHEN v_n_observed=0 OR v_conf<0.25 THEN 'insufficient_evidence'
      WHEN coalesce(v_score,0)>=70 AND v_conf>=0.65 AND v_haspf THEN 'high_potential'
      WHEN coalesce(v_score,0)>=55 THEN 'emerging' WHEN coalesce(v_score,0)>=35 THEN 'watch' ELSE 'deprioritized' END;
    v_decision := CASE v_class WHEN 'insufficient_evidence' THEN 'VALIDATE_FURTHER'
      WHEN 'high_potential' THEN CASE WHEN v_avail='in_stock' THEN 'PREPARE_OFFER' ELSE 'TEST' END
      WHEN 'emerging' THEN 'VALIDATE_FURTHER' WHEN 'watch' THEN 'WATCH' ELSE 'DEPRIORITIZE' END;

    -- BE364: HIGH POTENTIAL must not bypass the profitability/evidence requirements.
    -- Reuse the canonical 8-gate evaluator (gates 5-7 = BE363 configurable after-ad margin screen, fail-closed).
    -- Production: NULL binding/supplier -> fn_product_profitability_assessment resolves the genuine binding
    -- from the DB; no binding / no usable costs -> PROFITABILITY_UNKNOWN -> not eligible -> downgrade.
    v_hpgate := NULL;
    IF v_class = 'high_potential' THEN
      v_hpgate := public.fn_high_potential_eligibility(
        v_user, p.id, upper(btrim(coalesce(p.extended->>'market',''))),
        (coalesce(p.identity_basis,'') NOT IN ('','name','title','heuristic','inferred','guess','unknown')),
        v_demand, v_comp_level, (v_comp_level = 'HIGH'), true, NULL, NULL, NULL, NULL, false, now());
      IF NOT coalesce((v_hpgate->>'eligible')::boolean, false) THEN
        v_class := 'emerging';
        v_decision := 'VALIDATE_FURTHER';
      END IF;
      v_factors := v_factors || jsonb_build_object('_high_potential_gate', v_hpgate);
    END IF;

    v_pos := '[]'::jsonb; v_risk := '[]'::jsonb;
    IF v_avail='in_stock' THEN v_pos := v_pos||to_jsonb('In stock at observation'::text); END IF;
    IF v_fit THEN v_pos := v_pos||to_jsonb('Fits stated niche/category'::text); END IF;
    IF v_att IN ('STRONG','MODERATE') THEN v_pos := v_pos||to_jsonb(('Observed market attention: '||v_att)::text); END IF;
    IF v_demand IN ('STRONG','MODERATE') THEN v_pos := v_pos||to_jsonb(('Demand evidence: '||v_demand||' (researched)')::text); END IF;
    IF v_gap THEN v_pos := v_pos||to_jsonb('Differentiation gap (demand + low competition)'::text); END IF;
    IF v_comp_level='LOW' THEN v_pos := v_pos||to_jsonb('Low observed competition (proxy)'::text); END IF;
    IF v_mom IN ('price_down','back_in_stock','prominence_up','product_appeared') THEN v_pos := v_pos||to_jsonb(('Favorable momentum: '||v_mom)::text); END IF;
    IF v_n_observed>=2 THEN v_pos := v_pos||to_jsonb(('Observed across '||v_n_observed||' signal types')::text); END IF;

    IF v_avail='out_of_stock' THEN v_risk := v_risk||to_jsonb('Out of stock at observation'::text); END IF;
    IF v_comp_level='HIGH' THEN v_risk := v_risk||to_jsonb('High observed competition (proxy)'::text); END IF;
    IF v_demand='LOW' THEN v_risk := v_risk||to_jsonb('Weak demand evidence'::text); END IF;
    IF NOT v_haspf THEN v_risk := v_risk||to_jsonb('No observed product facts yet (attention/demand only) — validate before investing'::text); END IF;
    IF v_mom IN ('price_up','out_of_stock','prominence_down') THEN v_risk := v_risk||to_jsonb(('Unfavorable momentum: '||v_mom)::text); END IF;
    IF v_n_observed<=1 THEN v_risk := v_risk||to_jsonb('Thin observed evidence (≤1 type)'::text); END IF;
    IF v_sources<=1 THEN v_risk := v_risk||to_jsonb('Single evidence-family dependency'::text); END IF;
    IF v_stale THEN v_risk := v_risk||to_jsonb('Stale evidence (>90 days)'::text); END IF;
    IF v_niche IS NOT NULL AND NOT v_fit THEN v_risk := v_risk||to_jsonb('Unclear fit with stated niche'::text); END IF;
    -- BE364: if HIGH POTENTIAL was withheld, say exactly which mandatory gates are unmet + the profitability state.
    IF v_hpgate IS NOT NULL AND NOT coalesce((v_hpgate->>'eligible')::boolean,false) THEN
      v_risk := v_risk||to_jsonb(('HIGH POTENTIAL withheld — unmet gates: '
        ||coalesce(nullif(array_to_string(ARRAY(SELECT jsonb_array_elements_text(v_hpgate->'failed_gates')),', '),''),'profitability')
        ||'; profitability: '||coalesce(v_hpgate->'profitability'->>'profitability_state','PROFITABILITY_UNKNOWN')
        ||' (verify exact supplier + after-ad contribution margin ≥ configured target with a non-negative conservative scenario before presenting as a top opportunity)')::text);
    END IF;

    SELECT CASE WHEN bool_or(s.provenance->>'signal'='OBSERVED') THEN 'OBSERVED'
                WHEN bool_or(s.provenance->>'signal'='RESEARCHED') THEN 'RESEARCHED'
                WHEN bool_or(s.provenance->>'signal'='INFERRED') THEN 'INFERRED' ELSE 'EXISTING_PULSE' END
      INTO v_prov FROM public.commerce_signals s WHERE s.product_id=p.id AND s.source_run_id=p_source_run_id AND s.signal_type = ANY(base_types);
    v_prov := coalesce(v_prov,'INFERRED');

    v_why := CASE WHEN jsonb_array_length(v_pos)>0 THEN 'Strongest factors: '||(SELECT string_agg(x,'; ') FROM jsonb_array_elements_text(v_pos) x) ELSE 'Insufficient observed evidence to establish product-specific strengths.' END;
    v_whynow := CASE WHEN v_mom IN ('price_down','back_in_stock','prominence_up') THEN 'Recent change ('||v_mom||') supports acting soon.'
                     WHEN v_att IN ('STRONG','MODERATE') THEN 'Observed attention is currently '||v_att||' — worth investigating now.'
                     WHEN v_age IS NOT NULL AND v_age<=7 THEN 'Recent observation (within 7 days) supports acting soon.'
                     ELSE 'Current evidence does not establish unusual urgency.' END;
    SELECT coalesce(jsonb_agg(DISTINCT e),'[]'::jsonb) INTO v_evidence FROM public.commerce_signals s, jsonb_array_elements(s.evidence) e WHERE s.product_id=p.id AND s.source_run_id=p_source_run_id;
    SELECT coalesce(jsonb_agg(s.id),'[]'::jsonb) INTO v_signals FROM public.commerce_signals s WHERE s.product_id=p.id AND s.source_run_id=p_source_run_id;

    INSERT INTO public.commerce_product_opportunities
      (user_id, product_id, source_run_id, overall_score, confidence, opportunity_class, factor_scores,
       positive_factors, risk_factors, evidence_refs, signal_refs, why_this_product, why_now,
       recommended_decision, recommended_actions, content_context, provenance, scoring_version, last_evidence_at)
    VALUES (v_user, p.id, p_source_run_id, v_score, v_conf, v_class, v_factors, v_pos, v_risk, v_evidence, v_signals, v_why, v_whynow, v_decision,
       CASE v_class WHEN 'high_potential' THEN jsonb_build_array('validate_supplier','test_price_point','create_product_creative','monitor_product_signal')
         WHEN 'emerging' THEN jsonb_build_array('inspect_competitor_positioning','monitor_product_signal') WHEN 'watch' THEN jsonb_build_array('monitor_product_signal')
         WHEN 'insufficient_evidence' THEN jsonb_build_array('gather_more_evidence') ELSE jsonb_build_array('deprioritize') END,
       jsonb_build_object('product_title',p.title,'category',p.category,'price',p.observed_price,'currency',p.price_currency,'availability',p.availability,
         'audience',coalesce(v_industry,v_niche),'angle',v_why,'differentiator',(v_pos->0),
         'claim_restrictions','No unverified sales/revenue/ROAS/units or best-seller claims.','cta',CASE WHEN v_class IN ('high_potential','emerging') THEN 'Learn more' ELSE NULL END),
       jsonb_build_object('opportunity',v_prov), v_ver, v_last)
    ON CONFLICT (user_id, product_id, source_run_id) DO UPDATE SET
       overall_score=excluded.overall_score, confidence=excluded.confidence, opportunity_class=excluded.opportunity_class,
       factor_scores=excluded.factor_scores, positive_factors=excluded.positive_factors, risk_factors=excluded.risk_factors,
       evidence_refs=excluded.evidence_refs, signal_refs=excluded.signal_refs, why_this_product=excluded.why_this_product,
       why_now=excluded.why_now, recommended_decision=excluded.recommended_decision, recommended_actions=excluded.recommended_actions,
       content_context=excluded.content_context, provenance=excluded.provenance, scoring_version=excluded.scoring_version, last_evidence_at=excluded.last_evidence_at;
    v_scored := v_scored+1;
  END LOOP;

  WITH ranked AS (
    SELECT id, row_number() OVER (ORDER BY (opportunity_class='insufficient_evidence') ASC, overall_score DESC NULLS LAST, confidence DESC NULLS LAST, last_evidence_at DESC NULLS LAST, product_id ASC) AS rn
    FROM public.commerce_product_opportunities WHERE user_id=v_user AND source_run_id=p_source_run_id)
  UPDATE public.commerce_product_opportunities o SET rank=ranked.rn FROM ranked WHERE o.id=ranked.id;

  RETURN jsonb_build_object('status','ok','scoring_version',v_ver,'scored',v_scored);
END;
$function$;

-- ============================================================================================
-- 3) fn_product_decision_customer — ADDITIVE profitability + eligibility block (display contract).
--    Full body preserved verbatim; only the two assessment calls, the BUT reason, and two return keys
--    are added. Classification / recommendation VALUES are unchanged.
-- ============================================================================================
CREATE OR REPLACE FUNCTION public.fn_product_decision_customer(p_product_id uuid, p_market text, p_selling_price numeric, p_display_currency text, p_fees jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_prod public.commerce_products%rowtype; v_prof jsonb; v_dec jsonb; v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_sd jsonb; v_anchor jsonb; v_ctx jsonb; v_handoff jsonb; v_class text; v_rec text;
  v_why text[] := '{}'; v_but text[] := '{}'; v_next text[] := '{}'; r text; d jsonb;
  v_profit jsonb; v_hpelig jsonb;  -- BE364: customer-facing profitability contract + HIGH-POTENTIAL eligibility
BEGIN
  SELECT * INTO v_prod FROM public.commerce_products WHERE id=p_product_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','product_not_found'); END IF;
  v_prof := public.fn_build_evidence_profile_v2(p_product_id, v_mkt);
  IF v_prof->>'status' <> 'ok' THEN RETURN v_prof; END IF;
  v_dec := public.fn_canonical_product_decision_v2(v_prof->'profile', v_prof->'product', v_prof->'supplier',
             v_prof->'reviews', NULL, v_prof->'market_advantage', p_fees, v_prof->'cx_signals', v_mkt, p_selling_price, p_display_currency);
  v_class := v_dec->>'classification'; v_rec := v_dec->>'recommendation';

  -- BE364: canonical customer profitability (gross margin, after-ad contribution margin, break-even CAC,
  -- conservative/base/adverse scenarios shown separately) + the 8-gate HIGH-POTENTIAL eligibility. Fail-closed
  -- (PROFITABILITY_UNKNOWN) with no genuine supplier binding/usable costs. Display-only; never gates verification.
  v_profit := public.fn_product_profitability_assessment(v_prod.user_id, p_product_id, v_mkt, p_fees, NULL, NULL, NULL, false, now());
  v_hpelig := public.fn_high_potential_eligibility(
     v_prod.user_id, p_product_id, v_mkt,
     (coalesce(v_prod.identity_basis,'') NOT IN ('','name','title','heuristic','inferred','guess','unknown')),
     CASE WHEN (v_dec->'buyer_intent'->>'state')='OBSERVED' THEN 'OBSERVED' ELSE 'INSUFFICIENT_EVIDENCE' END,
     CASE WHEN (v_dec->'competition_risk'->>'risk_level')='UNKNOWN' THEN 'UNKNOWN' ELSE 'MEASURED' END,
     ((v_dec->'competition_risk'->>'risk_level')='CONFIRMED_RISK' AND upper(coalesce(v_dec->'competition_risk'->>'severity',''))='SEVERE'),
     true, p_fees, NULL, NULL, NULL, false, now());

  SELECT value INTO v_sd FROM public.commerce_signals WHERE product_id=p_product_id AND signal_type='SEARCH_DEMAND'
     AND upper(value->>'market')=v_mkt ORDER BY observed_at DESC LIMIT 1;
  SELECT jsonb_build_object('price_min',min((value->>'price')::numeric),'price_max',max((value->>'price')::numeric),
         'currency',min(value->>'currency'),'listings',count(*)) INTO v_anchor
     FROM public.commerce_signals WHERE product_id=p_product_id AND signal_type='MARKETPLACE_ACTIVITY' AND upper(value->>'market')=v_mkt;

  -- WHY (positives)
  FOR r IN SELECT jsonb_array_elements_text(coalesce(v_dec->'reasons_for','[]'::jsonb)) LOOP v_why := array_append(v_why, r); END LOOP;
  IF (v_dec->'buyer_intent'->>'state')='OBSERVED' THEN
    v_why := array_append(v_why,'Real buyer intent OBSERVED (score '||coalesce(v_dec->'buyer_intent'->>'score','?')||', band '||coalesce(v_sd->>'buyer_intent_band','?')||') — estimated search volume, inferred intent');
  END IF;
  IF (v_dec->'marketplace_validation'->>'state')='OBSERVED' THEN
    v_why := array_append(v_why,'Active marketplace presence OBSERVED ('||coalesce(v_anchor->>'listings','?')||' eBay listings, '||coalesce(v_anchor->>'price_min','?')||'-'||coalesce(v_anchor->>'price_max','?')||' '||coalesce(v_anchor->>'currency','')||') — listings, NOT sales');
  END IF;

  -- BUT (limitations / missing / binding constraints)
  FOR r IN SELECT jsonb_array_elements_text(coalesce(v_dec->'reasons_against','[]'::jsonb)) LOOP v_but := array_append(v_but, r); END LOOP;
  IF (v_dec->'advertising_validation'->>'state') <> 'OBSERVED' THEN v_but := array_append(v_but,'Advertising/competitor creative '||(v_dec->'advertising_validation'->>'state')||' in this market'); END IF;
  IF (v_dec->'viral_potential'->>'state') <> 'PARTIAL' THEN v_but := array_append(v_but,'Social/viral momentum not observed for this product'); END IF;
  IF (v_dec->'competition_risk'->>'risk_level')='UNKNOWN' THEN v_but := array_append(v_but,'Competition/saturation not yet measurable (needs full marketplace census / trend history)'); END IF;
  IF (v_dec->>'supply_confidence')='BETA_ACCEPTABLE_RELIABILITY_UNOBSERVED' THEN v_but := array_append(v_but,'Supplier reliability NOT observable from CJ — beta-acceptable, caps confidence below full verification'); END IF;
  IF nullif(v_dec->>'opportunity_score','')::numeric < 70 THEN v_but := array_append(v_but,'Opportunity score '||(v_dec->>'opportunity_score')||' is below the 70 STRONG-TEST band'); END IF;
  -- BE364: explicit HIGH-POTENTIAL eligibility (never present as a top opportunity when gates are unmet).
  IF NOT coalesce((v_hpelig->>'eligible')::boolean,false) THEN
    v_but := array_append(v_but,'Not a HIGH-POTENTIAL / top opportunity yet — unmet: '
      ||coalesce(nullif(array_to_string(ARRAY(SELECT jsonb_array_elements_text(v_hpelig->'failed_gates')),', '),''),'profitability')
      ||' (profitability '||coalesce(v_profit->>'profitability_state','PROFITABILITY_UNKNOWN')||'; after-ad contribution margin, not verified net profit)');
  END IF;

  -- NEXT
  v_next := array_append(v_next, 'Primary action: '||coalesce(v_dec->>'recommended_next_action','GET_MORE_EVIDENCE'));
  FOR r IN SELECT jsonb_array_elements_text(coalesce(v_dec->'evidence_needed_next','[]'::jsonb)) LOOP v_next := array_append(v_next,'Gather: '||r); END LOOP;

  v_ctx := jsonb_build_object('product_id',p_product_id,'product_title',v_prod.title,
    'positioning', coalesce(v_sd->>'headline_query', v_prod.extended->>'normalized_name', v_prod.title),
    'supplier_reference', jsonb_build_object('source', v_prof->'supplier'->>'source','cj_source_product_id', v_prod.extended->>'cj_source_product_id'),
    'selling_price', p_selling_price, 'display_currency', p_display_currency,
    'buyer_intent', jsonb_build_object('score', v_sd->>'buyer_intent_score','band', v_sd->>'buyer_intent_band','subscores', v_sd->'subscores'),
    'competitive_price_anchor', v_anchor,
    'product_assets', NULL, 'audience_evidence', NULL,
    'provenance', jsonb_build_object('engine','wps_v2','buyer_intent','GOOGLE_ADS_via_DATAFORSEO','marketplace','EBAY_BROWSE_API','supply','CJ'));
  v_handoff := public.fn_store_builder_payload(v_dec, v_ctx);

  RETURN jsonb_build_object(
    'product_id', p_product_id, 'product_title', v_prod.title, 'target_market', v_mkt,
    'classification', v_class, 'recommended_action', v_rec, 'operational_next_action', v_dec->>'recommended_next_action',
    'opportunity_score', v_dec->>'opportunity_score', 'evidence_confidence', v_dec->>'evidence_confidence',
    'buyer_intent', v_dec->'buyer_intent', 'marketplace_validation', v_dec->'marketplace_validation',
    'advertising_validation', v_dec->'advertising_validation', 'viral_potential', v_dec->'viral_potential',
    'competition_risk', v_dec->'competition_risk',
    'supplier', jsonb_build_object('supply_confidence', v_dec->>'supply_confidence',
        'reliability_state', v_dec->'supplier_execution'->>'reliability_state',
        'execution_gate', v_dec->'supplier_execution'->>'supplier_execution_gate',
        'landed_cost_display', v_dec->'economics'->>'landed_cost_display', 'selling_price', p_selling_price,
        'margin', v_dec->'economics'->>'margin', 'margin_pct', v_dec->'economics'->>'margin_pct',
        'economics_state', v_dec->'economics'->>'economics_state', 'delivery', v_dec->'supplier_execution'->'delivery'),
    'product_trust', jsonb_build_object('gate', v_dec->'product_trust'->>'gate'),
    -- BE364: customer-facing profitability contract + HIGH-POTENTIAL eligibility (display-only; never gates verification).
    'profitability', v_profit,
    'high_potential_eligibility', v_hpelig,
    'explanation', jsonb_build_object('DECISION', v_class, 'WHY', to_jsonb(v_why), 'BUT', to_jsonb(v_but), 'WHAT_TO_DO_NEXT', to_jsonb(v_next)),
    'action_handoff', jsonb_build_object('classification', v_class, 'auto_launch_campaign', false,
        'allowed_next', CASE WHEN v_rec='TEST' THEN jsonb_build_array('BUILD_PRODUCT_PAGE','AD_STUDIO_DRAFT')
                             WHEN v_class='AVOID' THEN jsonb_build_array('DROP_CANDIDATE')
                             ELSE jsonb_build_array('CONTINUE_WATCH','GET_MORE_EVIDENCE') END,
        'campaign_launch', CASE WHEN v_rec='TEST' THEN 'PAUSED_DRAFT_ONLY_requires_explicit_founder_approval' ELSE 'BLOCKED_requires_TEST_decision' END,
        'note','WATCH/AVOID never auto-launch a campaign; WINNER is post-spend only'),
    'store_builder_handoff', v_handoff,
    'lifecycle_note', v_dec->>'lifecycle_note',
    'claim_safety','buyer intent ESTIMATED/INFERRED; marketplace/advertising = presence not sales; supplier reliability unobserved; profitability = after-ad contribution margin (screening preference), NOT verified net profit; no WINNER pre-spend');
END; $function$;

-- ============================================================================================
-- 4) Selftest — the defect is closed, the positive path works, and each gate behaves.
-- ============================================================================================
CREATE OR REPLACE FUNCTION public.fn_high_potential_gate_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  pass int := 0; fail int := 0; results jsonb := '[]'::jsonb; v jsonb;
  v_now timestamptz := '2026-10-14T12:00:00Z'; v_fresh text := '2026-10-10T12:00:00Z';
  t uuid := '00000000-0000-0000-0000-00000000c363';
  p uuid := '00000000-0000-0000-0000-00000000c364';
  bind_exact jsonb := jsonb_build_object('identity_result','EXACT_SUPPLIER_IDENTITY_RESOLVED','bound',true,
      'selected_supplier','CJDROPSHIPPING','selected_supplier_product_id','CJFIX1','selected_sku','SKU-FIX-1',
      'selected_variant', jsonb_build_object('vid','V1'), 'bound_at', v_fresh);
  bind_nobind jsonb := jsonb_build_object('identity_result','NO_VALID_CJ_MATCH','bound',false);
  sup_strong jsonb := jsonb_build_object('supplier_cost','8.00','cost_currency','EUR','shipping_cost','3.50',
      'delivery_estimate', jsonb_build_object('est_min_days','7','est_max_days','12','destination','DE','shipping_cost','3.50','shipping_currency','EUR','source','CJ_FREIGHT_CALCULATE','observed_at', v_fresh),
      'stock', jsonb_build_object('total_inventory','250','observed_at', v_fresh));
  comp_de jsonb := jsonb_build_array(
    jsonb_build_object('competitor_identity','ShopA','match_class','EXACT_PRODUCT',
       'price', jsonb_build_object('amount','39.90','currency','EUR','source_class','OBSERVED','country','DE'),'price_observed_at',v_fresh),
    jsonb_build_object('competitor_identity','ShopB','match_class','CLOSE_COMPARABLE',
       'price', jsonb_build_object('amount','45.00','currency','EUR','source_class','OBSERVED','country','DE'),'price_observed_at',v_fresh));
  fees jsonb := jsonb_build_object('payment_fee_pct','0.03','platform_fee_pct','0');
BEGIN
  -- 1) DEFECT CLOSED: a product that would pass the old score gate but has NO supplier binding is NOT HIGH-eligible,
  --    and the unmet gates name the supplier/profitability failure (identity/demand/competition all satisfied here).
  v := public.fn_high_potential_eligibility(t,p,'DE', true,'STRONG','MODERATE',false,true, fees, sup_strong, bind_nobind, comp_de, true, v_now);
  IF (v->>'eligible')='false'
     AND (v#>>'{gates,verified_supplier_and_usable_costs}')='false'
     AND (v#>>'{profitability,profitability_state}')='PROFITABILITY_UNKNOWN'
     AND (v->'failed_gates') ? 'supplier_or_costs_unverified'
  THEN pass:=pass+1; ELSE fail:=fail+1; results:=results||jsonb_build_array(jsonb_build_object('check','defect_closed_no_binding_not_high','got',v)); END IF;

  -- 2) POSITIVE PATH: bound + strong margins + full evidence -> eligible, all 8 gates true.
  v := public.fn_high_potential_eligibility(t,p,'DE', true,'STRONG','MODERATE',false,true, fees, sup_strong, bind_exact, comp_de, true, v_now);
  IF (v->>'eligible')='true'
     AND (v#>>'{gates,verified_supplier_and_usable_costs}')='true'
     AND (v#>>'{gates,positive_conservative_profitability}')='true'
     AND (v#>>'{gates,base_margin_at_or_above_configured_target}')='true'
     AND (v#>>'{profitability,profitability_state}') IN ('STRONG','MEETS_TARGET')
     AND jsonb_array_length(v->'failed_gates')=0
  THEN pass:=pass+1; ELSE fail:=fail+1; results:=results||jsonb_build_array(jsonb_build_object('check','positive_path_eligible','got',v)); END IF;

  -- 3) COUNTRY DEMAND gate: demand UNKNOWN -> not eligible even with strong profitability.
  v := public.fn_high_potential_eligibility(t,p,'DE', true,'UNKNOWN','MODERATE',false,true, fees, sup_strong, bind_exact, comp_de, true, v_now);
  IF (v->>'eligible')='false' AND (v#>>'{gates,country_demand}')='false' AND (v->'failed_gates') ? 'country_demand_not_established'
  THEN pass:=pass+1; ELSE fail:=fail+1; results:=results||jsonb_build_array(jsonb_build_object('check','demand_unknown_blocks','got',v)); END IF;

  -- 4) COMPETITOR EVIDENCE gate: competition UNKNOWN -> not eligible (never LOW from empty observations).
  v := public.fn_high_potential_eligibility(t,p,'DE', true,'STRONG','UNKNOWN',false,true, fees, sup_strong, bind_exact, comp_de, true, v_now);
  IF (v->>'eligible')='false' AND (v#>>'{gates,competitor_evidence}')='false' AND (v->'failed_gates') ? 'competitor_evidence_insufficient'
  THEN pass:=pass+1; ELSE fail:=fail+1; results:=results||jsonb_build_array(jsonb_build_object('check','competition_unknown_blocks','got',v)); END IF;

  -- 5) SATURATION gate: verified excessive saturation -> not eligible.
  v := public.fn_high_potential_eligibility(t,p,'DE', true,'STRONG','HIGH',true,true, fees, sup_strong, bind_exact, comp_de, true, v_now);
  IF (v->>'eligible')='false' AND (v#>>'{gates,no_verified_excessive_saturation}')='false' AND (v->'failed_gates') ? 'verified_excessive_saturation'
  THEN pass:=pass+1; ELSE fail:=fail+1; results:=results||jsonb_build_array(jsonb_build_object('check','excessive_saturation_blocks','got',v)); END IF;

  -- 6) IDENTITY gate: identity not resolved -> not eligible.
  v := public.fn_high_potential_eligibility(t,p,'DE', false,'STRONG','MODERATE',false,true, fees, sup_strong, bind_exact, comp_de, true, v_now);
  IF (v->>'eligible')='false' AND (v#>>'{gates,exact_identity}')='false' AND (v->'failed_gates') ? 'exact_identity_unresolved'
  THEN pass:=pass+1; ELSE fail:=fail+1; results:=results||jsonb_build_array(jsonb_build_object('check','identity_unresolved_blocks','got',v)); END IF;

  -- 7) RIGHTS gate: evidence not licensed/attributable -> not eligible.
  v := public.fn_high_potential_eligibility(t,p,'DE', true,'STRONG','MODERATE',false,false, fees, sup_strong, bind_exact, comp_de, true, v_now);
  IF (v->>'eligible')='false' AND (v#>>'{gates,licensed_attributable_evidence}')='false' AND (v->'failed_gates') ? 'evidence_not_licensed_or_attributable'
  THEN pass:=pass+1; ELSE fail:=fail+1; results:=results||jsonb_build_array(jsonb_build_object('check','rights_blocks','got',v)); END IF;

  -- 8) CONTRACT: the profitability block carries the correct customer financial terminology, separately,
  --    and is NOT presented as net profit.
  v := public.fn_high_potential_eligibility(t,p,'DE', true,'STRONG','MODERATE',false,true, fees, sup_strong, bind_exact, comp_de, true, v_now);
  IF (v->'profitability'->>'gross_margin') IS NOT NULL
     AND (v->'profitability'->>'after_ad_contribution_margin') IS NOT NULL
     AND (v->'profitability'->>'break_even_cac') IS NOT NULL
     AND (v#>>'{profitability,scenarios,base,after_ad_contribution}') IS NOT NULL
     AND (v#>>'{profitability,scenarios,conservative,after_ad_contribution}') IS NOT NULL
     AND (v#>>'{profitability,scenarios,adverse,after_ad_contribution}') IS NOT NULL
     AND (v->>'is_net_profit')='false' AND (v->'profitability'->>'is_net_profit')='false'
     AND (v#>>'{thresholds,basis}')='after_ad_contribution_margin'
  THEN pass:=pass+1; ELSE fail:=fail+1; results:=results||jsonb_build_array(jsonb_build_object('check','customer_financial_terminology_contract','got',v)); END IF;

  RETURN jsonb_build_object('suite','high_potential_eligibility_gate','total',pass+fail,'passed',pass,'failed',fail,'all_pass',(fail=0),
    'note','HIGH POTENTIAL cannot bypass profitability: 8 mandatory gates, gates 5-7 = configurable after-ad contribution-margin screen (BE363), fixed $25-$30 not the screening basis; competition UNKNOWN never counts as LOW; is_net_profit=false.','results',results);
END; $function$;
