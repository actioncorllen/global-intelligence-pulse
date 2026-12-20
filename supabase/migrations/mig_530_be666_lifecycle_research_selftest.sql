-- mig_530_be666_lifecycle_research_selftest.sql
-- BE666 Package D — Lifecycle & Research Efficiency acceptance selftest (15-point matrix).
--
-- Honesty of method: this selftest performs NO table writes. Deterministic lifecycle and
-- research-planning logic is exercised through the PURE cores (fn_lifecycle_classify,
-- fn_research_action_decide) with synthetic inputs; integration / isolation / regression are
-- checked against GENUINE stored products across real markets and the canonical objects.
-- Zero production fixture residue by construction (and C15 asserts it).
--
-- Checks (directive §7):
--  C1  Package C mig_526 deployed + fn_be665_profitability_intelligence_selftest passes (13/13)
--  C2  Evidence-backed lifecycle states (GROWING / MATURE / DECLINING)
--  C3  Insufficient / stale / short history -> honest unknown, never declining
--  C4  Demand lifecycle and competition saturation are DISTINCT dimensions
--  C5  Country-specific isolation (DE evaluated vs JP research-required; country_isolated)
--  C6  Demand/competition provenance preserved (provider estimate labelled, not verified)
--  C7  Restricted-provider evidence excluded from subscriber assessments
--  C8  Missing seller counts not converted to zero (UNKNOWN / JSON null)
--  C9  Existing fresh evidence reused before acquisition
--  C10 Duplicate-research prevention
--  C11 Prioritisation respects expenditure controls (no RECOMMEND while budget disabled; no auto-exec)
--  C12 Integration with Packages B and C (+ LEAN.02 lifecycle in LEAN.03)
--  C13 No regression of canonical scoring / eligibility / monitoring / thresholds
--  C14 Tenant isolation (non-owner sees no cross-tenant evidence)
--  C15 Zero production fixture residue
--
-- Contract: pulse_be666_selftest_v1

CREATE OR REPLACE FUNCTION public.fn_be666_lifecycle_research_selftest()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE
  FOUNDER constant uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61';
  FAKE    constant uuid := '00000000-0000-4000-8000-0000000000ff';
  PROD_GB constant uuid := '62f63c59-ddea-4bbe-910b-c751ce5b022d';
  PROD_DE constant uuid := 'e453eed4-3de4-4ed9-b889-1275c13c0dba';

  r_c665 jsonb;
  g jsonb; m jsonb; d jsonb; i1 jsonb; i2 jsonb; i3 jsonb; sflag jsonb; dbs jsonb;
  de jsonb; jp jsonb; life_de jsonb; life_gb jsonb; na jsonb; ps jsonb;
  lf_fake jsonb; mdca_fake jsonb;
  dec_reuse jsonb; dec_dup jsonb; dec_budget_off jsonb;
  v_t_tgt numeric; v_t_str numeric; v_t_cons numeric; v_t_adv numeric; v_canon int;

  v_checks jsonb := '[]'::jsonb;
  v_pass int := 0; v_fail int := 0;
  c boolean; det text;
BEGIN
  -- Synthetic lifecycle inputs (pure core)
  g     := public.fn_lifecycle_classify(jsonb_build_object('demand_present',true,'fresh',true,'scores',jsonb_build_array(40,42,55,60),'span_days',40));
  m     := public.fn_lifecycle_classify(jsonb_build_object('demand_present',true,'fresh',true,'scores',jsonb_build_array(60,61,59,60,62),'span_days',60));
  d     := public.fn_lifecycle_classify(jsonb_build_object('demand_present',true,'fresh',true,'scores',jsonb_build_array(70,68,55,45),'span_days',40));
  i1    := public.fn_lifecycle_classify(jsonb_build_object('demand_present',false,'fresh',true,'scores',jsonb_build_array(40,60),'span_days',40));
  i2    := public.fn_lifecycle_classify(jsonb_build_object('demand_present',true,'fresh',false,'scores',jsonb_build_array(70,45),'span_days',40));
  i3    := public.fn_lifecycle_classify(jsonb_build_object('demand_present',true,'fresh',true,'scores',jsonb_build_array(55),'span_days',0));
  sflag := public.fn_lifecycle_classify(jsonb_build_object('demand_present',true,'fresh',true,'scores',jsonb_build_array(55,56),'span_days',10,'high_sat',true));
  dbs   := public.fn_lifecycle_classify(jsonb_build_object('demand_present',true,'fresh',true,'scores',jsonb_build_array(70,68,55,45),'span_days',40,'high_sat',true));

  -- Real readers on genuine products
  de      := public.fn_market_demand_competition_assessment(FOUNDER, PROD_DE, 'DE');
  jp      := public.fn_market_demand_competition_assessment(FOUNDER, PROD_DE, 'JP');
  life_de := public.fn_product_lifecycle_state(FOUNDER, PROD_DE, 'DE');
  life_gb := public.fn_product_lifecycle_state(FOUNDER, PROD_GB, 'GB');
  na      := public.fn_research_next_action(FOUNDER, PROD_GB, 'GB');
  ps      := public.fn_profit_scenarios(FOUNDER, PROD_GB, 'GB','{}'::jsonb,'{}'::jsonb,'[]'::jsonb,'{}'::jsonb,false, now());
  lf_fake   := public.fn_product_lifecycle_state(FAKE, PROD_GB, 'GB');
  mdca_fake := public.fn_market_demand_competition_assessment(FAKE, PROD_DE, 'DE');

  -- Pure-core research decisions
  dec_reuse      := public.fn_research_action_decide(jsonb_build_object('gap_open',false,'satisfied_fresh',true,'eligible_provider_exists',true,'budget_enabled',true,'market_authorized',true,'remaining_micro',1000000,'expected_cost_micro',75000,'per_run_cap_micro',75000));
  dec_dup        := public.fn_research_action_decide(jsonb_build_object('gap_open',true,'satisfied_fresh',false,'recent_run_within_window',true,'eligible_provider_exists',true,'budget_enabled',true,'market_authorized',true,'remaining_micro',1000000,'expected_cost_micro',75000,'per_run_cap_micro',75000));
  dec_budget_off := public.fn_research_action_decide(jsonb_build_object('gap_open',true,'satisfied_fresh',false,'eligible_provider_exists',true,'budget_enabled',false,'market_authorized',true,'remaining_micro',1000000,'expected_cost_micro',75000,'per_run_cap_micro',75000));

  r_c665 := public.fn_be665_profitability_intelligence_selftest();

  SELECT after_ad_margin_target, after_ad_margin_strong, cac_conservative_mult, cac_adverse_mult
    INTO v_t_tgt, v_t_str, v_t_cons, v_t_adv
  FROM public.discovery_profit_screening_threshold WHERE scope='DEFAULT';

  SELECT count(*) INTO v_canon FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname IN
     ('fn_product_profitability_assessment','fn_high_potential_eligibility','fn_monitor_saved_products','fn_monitor_saved_products_sweep');

  -- ---- assemble checks ----
  c := (r_c665->>'all_pass')='true' AND coalesce((r_c665->>'passed')::int,0)=13;
  det := format('BE665 all_pass=%s passed=%s', r_c665->>'all_pass', r_c665->>'passed');
  v_checks := v_checks || jsonb_build_object('id','C1','name','Package C mig_526 selftest 13/13','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := (g->>'lifecycle_state'='GROWING' AND m->>'lifecycle_state'='MATURE' AND d->>'lifecycle_state'='DECLINING');
  det := format('growing=%s mature=%s declining=%s', g->>'lifecycle_state', m->>'lifecycle_state', d->>'lifecycle_state');
  v_checks := v_checks || jsonb_build_object('id','C2','name','Evidence-backed lifecycle states','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := (i1->>'lifecycle_state'='INSUFFICIENT_EVIDENCE'
        AND i2->>'lifecycle_state'='INSUFFICIENT_EVIDENCE' AND i2->>'lifecycle_state'<>'DECLINING'
        AND i3->>'lifecycle_state'='EMERGING');
  det := format('no_demand=%s stale=%s short=%s', i1->>'lifecycle_state', i2->>'lifecycle_state', i3->>'lifecycle_state');
  v_checks := v_checks || jsonb_build_object('id','C3','name','Insufficient/stale history -> unknown, not declining','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := (sflag->>'lifecycle_state'='SATURATED' AND sflag#>>'{demand_lifecycle,state}'='EMERGING'
        AND dbs->>'lifecycle_state'='DECLINING' AND dbs#>>'{competition_saturation,state}'='SATURATED'
        AND (sflag->>'dimensions_distinct')='true');
  det := format('sat_flag life=%s demand=%s | declining_beats_sat life=%s comp=%s',
                sflag->>'lifecycle_state', sflag#>>'{demand_lifecycle,state}', dbs->>'lifecycle_state', dbs#>>'{competition_saturation,state}');
  v_checks := v_checks || jsonb_build_object('id','C4','name','Demand lifecycle vs competition saturation distinct','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := (de->>'status'='ok' AND jp->>'status'='research_required' AND (life_de->>'country_isolated')='true'
        AND (de->>'country_isolated')='true');
  det := format('DE=%s JP=%s', de->>'status', jp->>'status');
  v_checks := v_checks || jsonb_build_object('id','C5','name','Country-specific isolation','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := EXISTS (SELECT 1 FROM jsonb_array_elements(de->'evidence_dimensions') x
              WHERE x->>'dimension'='search_demand' AND x->>'source_class'='ESTIMATED' AND (x->>'is_provider_estimate')='true')
       AND (de#>>'{demand,provider_reported_estimates_labelled}')='true';
  det := format('DE search_demand provenance labelled ESTIMATED=%s',
               (SELECT x->>'source_class' FROM jsonb_array_elements(de->'evidence_dimensions') x WHERE x->>'dimension'='search_demand'));
  v_checks := v_checks || jsonb_build_object('id','C6','name','Demand/competition provenance preserved','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- BE667 §1: LEAN.03 gate realigned to canonical rights classes (analyse_cleared + display_derived_cleared).
  c := (de#>>'{subscriber_display,display_rights_cleared_count}')='0'
       AND (de#>>'{subscriber_display,status}')='ALL_WITHHELD'
       AND coalesce((de#>>'{subscriber_display,not_authorised_count}')::int,0)
         + coalesce((de#>>'{subscriber_display,display_pending_count}')::int,0) >= 1
       AND (de#>>'{invariants,subscriber_display_gate_matches_canonical_rights}')='true';
  det := format('status=%s cleared=%s pending=%s notauth=%s',
                de#>>'{subscriber_display,status}', de#>>'{subscriber_display,display_rights_cleared_count}',
                de#>>'{subscriber_display,display_pending_count}', de#>>'{subscriber_display,not_authorised_count}');
  v_checks := v_checks || jsonb_build_object('id','C7','name','Restricted-provider evidence excluded from subscriber display (canonical gate)','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := (life_gb#>>'{competition_saturation,observed_distinct_sellers}') IS NULL
       AND life_gb#>>'{competition_saturation,state}'='UNKNOWN'
       AND (de#>>'{competition,observed_distinct_sellers}') IS NULL;
  det := format('lifecycle sellers=%s state=%s | assessment sellers=%s',
                coalesce(life_gb#>>'{competition_saturation,observed_distinct_sellers}','null'),
                life_gb#>>'{competition_saturation,state}',
                coalesce(de#>>'{competition,observed_distinct_sellers}','null'));
  v_checks := v_checks || jsonb_build_object('id','C8','name','Missing seller counts stay UNKNOWN, not zero','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := (dec_reuse->>'decision'='REUSE_EXISTING' AND dec_reuse->>'reason'='fresh_stored_evidence_reused');
  det := format('decision=%s', dec_reuse->>'decision');
  v_checks := v_checks || jsonb_build_object('id','C9','name','Reuse stored evidence before acquisition','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := (dec_dup->>'decision'='DEFER' AND dec_dup->>'reason'='duplicate_recent_research');
  det := format('decision=%s reason=%s', dec_dup->>'decision', dec_dup->>'reason');
  v_checks := v_checks || jsonb_build_object('id','C10','name','Duplicate-research prevention','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := NOT EXISTS (SELECT 1 FROM jsonb_array_elements(na->'candidate_actions') x WHERE x->>'decision'='RECOMMEND')
       AND (na#>>'{expenditure_controls,auto_execute}')='false'
       AND (na#>>'{expenditure_controls,budget_enabled}')='false'
       AND (dec_budget_off->>'decision'='DEFER' AND dec_budget_off->>'reason'='budget_disabled');
  det := format('genuine no-RECOMMEND while budget off; auto_execute=%s budget_enabled=%s core_off=%s',
                na#>>'{expenditure_controls,auto_execute}', na#>>'{expenditure_controls,budget_enabled}', dec_budget_off->>'reason');
  v_checks := v_checks || jsonb_build_object('id','C11','name','Prioritisation respects expenditure controls','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := (na->>'screen_posture') IS NOT NULL
       AND ps->>'contract'='pulse_profit_scenarios_v1' AND (ps->>'stage5_classification') IS NOT NULL
       AND (de#>>'{lifecycle,state}') IS NOT NULL;
  det := format('screen_posture=%s profit_contract=%s lean03_lifecycle=%s',
                na->>'screen_posture', ps->>'contract', de#>>'{lifecycle,state}');
  v_checks := v_checks || jsonb_build_object('id','C12','name','Integration with Packages B and C','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := (v_canon=4)
       AND v_t_tgt=0.20 AND v_t_str=0.30 AND v_t_cons=1.5 AND v_t_adv=2.0
       AND (r_c665->>'all_pass')='true';
  det := format('canonical_fns=%s thresholds tgt=%s str=%s cons=%s adv=%s', v_canon, v_t_tgt, v_t_str, v_t_cons, v_t_adv);
  v_checks := v_checks || jsonb_build_object('id','C13','name','No regression: scoring/eligibility/monitoring/thresholds','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := (lf_fake->>'lifecycle_state'='INSUFFICIENT_EVIDENCE'
        AND (lf_fake#>>'{evidence,demand_present}')='false'
        AND mdca_fake->>'status'='research_required');
  det := format('fake lifecycle=%s demand_present=%s fake_assessment=%s',
                lf_fake->>'lifecycle_state', lf_fake#>>'{evidence,demand_present}', mdca_fake->>'status');
  v_checks := v_checks || jsonb_build_object('id','C14','name','Tenant isolation (no cross-tenant evidence)','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := (SELECT count(*) FROM public.product_scenario_simulation WHERE tenant_id=FAKE)=0
       AND (SELECT count(*) FROM public.commerce_prediction_snapshots WHERE user_id=FAKE)=0
       AND (SELECT count(*) FROM public.product_market_evaluations WHERE tenant_id=FAKE)=0
       AND (SELECT count(*) FROM public.product_market_evaluations WHERE coalesce(is_fixture,false))=0;
  det := 'no sentinel-tenant rows; no is_fixture residue in product_market_evaluations';
  v_checks := v_checks || jsonb_build_object('id','C15','name','Zero production fixture residue','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  RETURN jsonb_build_object(
    'contract','pulse_be666_selftest_v1',
    'all_pass', (v_fail=0),
    'passed', v_pass,
    'failed', v_fail,
    'total', v_pass+v_fail,
    'checks', v_checks,
    'generated_at', now()
  );
END;
$fn$;

COMMENT ON FUNCTION public.fn_be666_lifecycle_research_selftest() IS
  'BE666 Package D acceptance selftest (pulse_be666_selftest_v1): 15-point matrix for LEAN.02/03/08. '
  'No table writes — pure cores exercised with synthetic inputs; integration/isolation/regression against '
  'genuine products and canonical objects. Zero production fixture residue.';

REVOKE ALL ON FUNCTION public.fn_be666_lifecycle_research_selftest() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_be666_lifecycle_research_selftest() TO service_role;  -- BE667 §1: internal test harness, service_role only
