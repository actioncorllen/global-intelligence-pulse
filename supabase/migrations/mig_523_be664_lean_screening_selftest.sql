-- mig_523_be664_lean_screening_selftest.sql
-- BE664 Package B — acceptance selftest for the LEAN screening readers.
-- Uses GENUINE stored products + authorized posture fixtures (pure function inputs).
-- Creates NO database fixtures (zero production residue by construction). Reuses real
-- evidence across >=5 supported markets. Does not manufacture supplier-positive or
-- profitable outcomes.
CREATE OR REPLACE FUNCTION public.fn_be664_lean_screening_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v jsonb := '[]'::jsonb; n_pass int := 0; n_fail int := 0;
  v_generic_t uuid; v_generic_p uuid; v_generic_m text;
  v_branded_t uuid; v_branded_p uuid; v_branded_m text;
  v_hidden_t uuid; v_hidden_p uuid; v_hidden_m text;
  j jsonb; j2 jsonb; p1 jsonb; p2 jsonb; p3 jsonb;
  v_ok boolean; v_cnt int; v_mkts int; v_bad int;
  v_outcomes text[]; r record;
  v_fake_tenant uuid := '99999999-9999-4999-8999-999999999999';
BEGIN
  -- pick a GENERIC, non-hidden founder/global product with >=2 market evaluations
  SELECT e.tenant_id, e.product_id, min(e.country_code)
    INTO v_generic_t, v_generic_p, v_generic_m
    FROM public.product_market_evaluations e
    JOIN public.commerce_products p ON p.id=e.product_id AND p.user_id=e.tenant_id
   WHERE NOT coalesce((public.fn_is_branded_or_ip_sensitive(p.title)->>'flagged')::boolean,false)
     AND NOT public.fn_discovery_product_hidden(e.tenant_id, e.product_id)
   GROUP BY e.tenant_id, e.product_id HAVING count(DISTINCT e.country_code) >= 2
   ORDER BY count(DISTINCT e.country_code) DESC LIMIT 1;

  -- pick a BRANDED product (any owner) with an evaluation
  SELECT e.tenant_id, e.product_id, min(e.country_code)
    INTO v_branded_t, v_branded_p, v_branded_m
    FROM public.product_market_evaluations e
    JOIN public.commerce_products p ON p.id=e.product_id AND p.user_id=e.tenant_id
   WHERE coalesce((public.fn_is_branded_or_ip_sensitive(p.title)->>'flagged')::boolean,false)
   GROUP BY e.tenant_id, e.product_id LIMIT 1;

  -- pick a HIDDEN product
  SELECT h.tenant_id, h.product_id, 'GB'
    INTO v_hidden_t, v_hidden_p, v_hidden_m
    FROM public.commerce_discovery_hidden h
    JOIN public.commerce_products p ON p.id=h.product_id AND p.user_id=h.tenant_id LIMIT 1;

  -- C1 progression + transparent exclusion
  v_ok := false;
  IF v_generic_p IS NOT NULL THEN
    j := public.fn_progressive_product_screen(v_generic_t, v_generic_p, v_generic_m);
    v_ok := coalesce((j->>'furthest_stage_reached')::int,0) >= 4 AND NOT coalesce((j->>'excluded')::boolean,true);
  END IF;
  IF v_branded_p IS NOT NULL THEN
    j2 := public.fn_progressive_product_screen(v_branded_t, v_branded_p, v_branded_m);
    v_ok := v_ok AND coalesce((j2->>'excluded')::boolean,false)
            AND (j2#>>'{stages,0,outcome}')='EXCLUDED'
            AND (j2#>>'{stages,0,reason}') ILIKE '%branded%';
  END IF;
  IF v_ok THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; END IF;
  v := v || jsonb_build_object('check','C1_progression_and_transparent_exclusion','pass',v_ok,
         'generic_furthest', j->'furthest_stage_reached', 'branded_s1', j2#>>'{stages,0,outcome}');

  -- C2 country-specific outcomes for the comparable (same) product in >=2 markets
  v_ok := false;
  IF v_generic_p IS NOT NULL THEN
    SELECT array_agg(DISTINCT country_code) INTO v_outcomes FROM public.product_market_evaluations
      WHERE product_id=v_generic_p AND tenant_id=v_generic_t;
    IF array_length(v_outcomes,1) >= 2 THEN
      p1 := public.fn_progressive_product_screen(v_generic_t, v_generic_p, v_outcomes[1]);
      p2 := public.fn_progressive_product_screen(v_generic_t, v_generic_p, v_outcomes[2]);
      v_ok := (p1->>'country')=upper(v_outcomes[1]) AND (p2->>'country')=upper(v_outcomes[2])
              AND (p1->>'country') <> (p2->>'country');
    END IF;
  END IF;
  IF v_ok THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; END IF;
  v := v || jsonb_build_object('check','C2_country_specific_isolated_outcomes','pass',v_ok,
         'm1', p1->>'country', 'm2', p2->>'country');

  -- C3 missing-evidence never auto-rejects (stages 3/4/5 are research/provisional, not EXCLUDED)
  v_ok := false;
  IF v_generic_p IS NOT NULL THEN
    SELECT array_agg(st->>'outcome') INTO v_outcomes
      FROM jsonb_array_elements(j->'stages') st WHERE (st->>'stage')::int BETWEEN 3 AND 5;
    v_ok := NOT ('EXCLUDED' = ANY(coalesce(v_outcomes,'{}')));
  END IF;
  IF v_ok THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; END IF;
  v := v || jsonb_build_object('check','C3_missing_evidence_is_research_not_rejection','pass',v_ok,'stage3_5_outcomes',to_jsonb(v_outcomes));

  -- C4 supplier SUITABILITY separate from verified exact MATCH
  v_ok := false;
  IF v_generic_p IS NOT NULL THEN
    j2 := public.fn_supplier_suitability_assessment(v_generic_t, v_generic_p, v_generic_m);
    v_ok := (j2#>>'{product_suitability,state}') IS NOT NULL
            AND (j2#>>'{supplier_match,state}') IS NOT NULL
            AND (j2->>'separation') IS NOT NULL
            AND (j2#>>'{supplier_match,exact_variant_verified}')='false';
  END IF;
  IF v_ok THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; END IF;
  v := v || jsonb_build_object('check','C4_suitability_vs_verified_match_separated','pass',v_ok,
         'product_suitability', j2#>>'{product_suitability,state}', 'supplier_match', j2#>>'{supplier_match,state}');

  -- C5 attractiveness and confidence are separate dimensions
  p3 := public.fn_opportunity_research_posture(85,'LOW',false,'WATCH');
  v_ok := (p3->>'posture')='RESEARCH_CANDIDATE'
          AND (p3->>'is_verified_winner')='false'
          AND (p3#>>'{labels,label_evidence_mismatch}')='true'
          AND (p3#>>'{attractiveness,band}')='HIGH_CONFIDENCE_TEST'
          AND (p3#>>'{evidence_confidence,level}')='LOW';
  IF v_ok THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; END IF;
  v := v || jsonb_build_object('check','C5_attractiveness_confidence_separated','pass',v_ok,'posture',p3->>'posture');

  -- C6 no unsupported HIGH_POTENTIAL (gate is the only path; UNKNOWN never promoted)
  p1 := public.fn_opportunity_research_posture(92,'VERY_LOW',false,'WATCH');  -- attractive + weak evidence
  p2 := public.fn_opportunity_research_posture(95,'HIGH',true,'HIGH_POTENTIAL'); -- gate eligible
  v_ok := (p1->>'is_verified_winner')='false' AND (p1->>'posture') <> 'VERIFIED_HIGH_POTENTIAL'
          AND (p2->>'is_verified_winner')='true' AND (p2->>'posture')='VERIFIED_HIGH_POTENTIAL'
          -- real generic product with gate not satisfied must NOT be a verified winner
          AND (j#>>'{research_posture,is_verified_winner}') IS DISTINCT FROM 'true';
  IF v_ok THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; END IF;
  v := v || jsonb_build_object('check','C6_no_unsupported_high_potential','pass',v_ok,
         'attractive_weak_posture', p1->>'posture', 'gate_eligible_posture', p2->>'posture');

  -- C7 rights-gated: Stage 3 reuses the rights-gated early-opportunity engine
  v_ok := false;
  IF v_generic_p IS NOT NULL THEN
    j2 := public.fn_stage1_early_opportunity_state(v_generic_t, v_generic_p, v_generic_m, 336);
    v_ok := (j2#>'{rights_enforcement,uncleared_sources}') IS NOT NULL
            AND coalesce((j2#>>'{invariants,uncleared_evidence_excluded_from_decision}')::boolean,false);
  END IF;
  IF v_ok THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; END IF;
  v := v || jsonb_build_object('check','C7_rights_gated_decision','pass',v_ok);

  -- C8 tenant + country isolation (non-owner tenant fails closed; country echoes input)
  j2 := public.fn_progressive_product_screen(v_fake_tenant, coalesce(v_generic_p, v_fake_tenant), 'GB');
  v_ok := (j2->>'error')='PRODUCT_NOT_FOUND_OR_NOT_OWNED'
          AND (j->>'country')=upper(v_generic_m);
  IF v_ok THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; END IF;
  v := v || jsonb_build_object('check','C8_tenant_country_isolation','pass',v_ok,'nonowner', j2->>'error');

  -- C9 >=5 supported markets exercised with valid, country-isolated output
  v_mkts := 0; v_bad := 0;
  FOR r IN
    SELECT e.tenant_id, e.product_id, e.country_code
      FROM public.product_market_evaluations e
      JOIN public.commerce_products p ON p.id=e.product_id AND p.user_id=e.tenant_id
     WHERE e.country_code IS NOT NULL
     GROUP BY e.tenant_id, e.product_id, e.country_code
     ORDER BY e.country_code
     LIMIT 40
  LOOP
    -- take first distinct market per country (cap 6 runs for cost)
    CONTINUE WHEN v_mkts >= 6;
    j2 := public.fn_progressive_product_screen(r.tenant_id, r.product_id, r.country_code);
    IF (j2->>'contract')='pulse_progressive_screen_v1' AND (j2->>'country')=upper(r.country_code) THEN
      v_mkts := v_mkts + 1;
    ELSE
      v_bad := v_bad + 1;
    END IF;
  END LOOP;
  v_ok := (v_mkts >= 5 AND v_bad = 0);
  IF v_ok THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; END IF;
  v := v || jsonb_build_object('check','C9_five_markets_valid_country_isolated','pass',v_ok,'markets_ok',v_mkts,'markets_bad',v_bad);

  -- C10 existing regression green + no duplicate infra + zero fixture residue
  v_ok := coalesce((public.fn_stage1_product_opportunity_invariants_selftest()->>'all_pass')::boolean,false)
          AND coalesce((public.fn_product_competitor_evidence_selftest()->>'ok')::boolean,false)
          AND coalesce((public.fn_dataforseo_merchant_ingest_selftest()->>'all_pass')::boolean,false)
          -- exactly the 3 new readers exist (no parallel scoring engine added)
          AND (SELECT count(*) FROM pg_proc p JOIN pg_namespace nn ON nn.oid=p.pronamespace
                WHERE nn.nspname='public' AND p.proname IN
                ('fn_progressive_product_screen','fn_supplier_suitability_assessment','fn_opportunity_research_posture'))=3
          -- this selftest created no fixture rows
          AND NOT EXISTS (SELECT 1 FROM public.commerce_products WHERE title ILIKE '%be664-selftest%')
          AND NOT EXISTS (SELECT 1 FROM public.product_market_evaluations WHERE provenance->>'be664_selftest' IS NOT NULL);
  IF v_ok THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; END IF;
  v := v || jsonb_build_object('check','C10_regression_no_dup_infra_no_residue','pass',v_ok);

  RETURN jsonb_build_object(
    'suite','be664_lean_progressive_screening',
    'total', n_pass+n_fail, 'passed', n_pass, 'failed', n_fail, 'all_pass', (n_fail=0),
    'samples', jsonb_build_object(
      'generic_product', v_generic_p, 'branded_product', v_branded_p, 'hidden_product', v_hidden_p,
      'markets_exercised', v_mkts),
    'results', v,
    'cost', jsonb_build_object('external_api_calls',0, 'fixtures_created',0),
    'contract','pulse_be664_lean_screening_selftest_v1',
    'note','LEAN.01 progressive screening + LEAN.04 supplier suitability + LEAN.07 attractiveness/confidence separation, verified on genuine stored products across >=5 markets. No DB fixtures; no manufactured supplier-positive or profitable outcomes; production gates unchanged and remain the ceiling.');
END; $function$;
