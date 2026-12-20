-- mig_537_be668_international_expansion_selftest.sql
-- BE668 Package F — EXT.01 International Expansion Intelligence acceptance selftest (15-point matrix).
--
-- No table writes. Deterministic classification via the pure core (fn_expansion_market_classify);
-- integration / isolation / regression against genuine stored products and the reused engines.
-- Zero production fixture residue by construction (C15). Genuine products are used wherever available;
-- genuine cross-market matches and profitable outcomes are NOT manufactured.
--
-- Contract: pulse_be668_selftest_v1

CREATE OR REPLACE FUNCTION public.fn_be668_international_expansion_selftest()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE
  FOUNDER constant uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61';
  FAKE    constant uuid := '00000000-0000-4000-8000-0000000000ff';
  PROD_MM constant uuid := 'efca8b59-d814-404b-be1b-65e833fab9b8';  -- 7 genuine markets
  PROD_GB constant uuid := '62f63c59-ddea-4bbe-910b-c751ce5b022d';
  PROD_SUP constant uuid := '7e6ac322-1863-48eb-9410-1e8b665642df'; -- bound supplier (EXT.03)

  ext18 jsonb; ext_sub jsonb; ext_fake jsonb; sr jsonb; mdca jsonb;
  cls_cand jsonb; cls_ident jsonb; cls_unsuit jsonb;
  r665 jsonb; r666 jsonb; r667 jsonb;
  v_genuine_markets int; v_canon int; v_t_tgt numeric; v_t_str numeric; v_t_cons numeric; v_t_adv numeric;
  v_acl_readers_ok boolean; v_acl_locked_ok boolean;
  v_gb_ccy text; v_de_ccy text;
  v_checks jsonb := '[]'::jsonb; v_pass int := 0; v_fail int := 0; c boolean; det text;
BEGIN
  ext18    := public.fn_international_expansion_intelligence(FOUNDER, PROD_MM, NULL, false, false);
  ext_sub  := public.fn_international_expansion_intelligence(FOUNDER, PROD_GB, ARRAY['GB','DE'], true, true);
  ext_fake := public.fn_international_expansion_intelligence(FAKE, PROD_MM, ARRAY['GB','DE'], false, false);
  sr       := public.fn_supplier_risk_intelligence(FOUNDER, PROD_SUP, 'GB');
  mdca     := public.fn_market_demand_competition_assessment(FOUNDER, 'e453eed4-3de4-4ed9-b889-1275c13c0dba'::uuid, 'DE');

  cls_cand  := public.fn_expansion_market_classify(jsonb_build_object('identity_resolved',true,'has_evaluation',true,'decision','TEST','confidence','HIGH','score_verified',true,'score',80));
  cls_ident := public.fn_expansion_market_classify(jsonb_build_object('identity_resolved',false));
  cls_unsuit:= public.fn_expansion_market_classify(jsonb_build_object('identity_resolved',true,'has_evaluation',true,'decision','AVOID'));

  r665 := public.fn_be665_profitability_intelligence_selftest();
  r666 := public.fn_be666_lifecycle_research_selftest();
  r667 := public.fn_be667_supplier_risk_test_budget_selftest();

  SELECT count(DISTINCT country_code) INTO v_genuine_markets FROM public.product_market_evaluations WHERE coalesce(is_fixture,false)=false;
  SELECT count(*) INTO v_canon FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname IN ('fn_product_profitability_assessment','fn_high_potential_eligibility','fn_monitor_saved_products','fn_monitor_saved_products_sweep');
  SELECT after_ad_margin_target, after_ad_margin_strong, cac_conservative_mult, cac_adverse_mult
    INTO v_t_tgt, v_t_str, v_t_cons, v_t_adv FROM public.discovery_profit_screening_threshold WHERE scope='DEFAULT';

  SELECT bool_and(p.proacl::text NOT LIKE '%anon=%' AND p.proacl::text NOT LIKE '%authenticated=%') INTO v_acl_readers_ok
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname = 'fn_international_expansion_intelligence';
  SELECT bool_and(p.proacl::text NOT LIKE '%anon=%' AND p.proacl::text NOT LIKE '%authenticated=%') INTO v_acl_locked_ok
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname IN ('fn_profit_scenarios','fn_profitability_simulator','fn_progressive_product_screen');

  v_gb_ccy := (SELECT m#>>'{economics,currency}' FROM jsonb_array_elements(ext18->'markets') m WHERE m->>'country'='GB');
  v_de_ccy := (SELECT m#>>'{economics,currency}' FROM jsonb_array_elements(ext18->'markets') m WHERE m->>'country'='DE');

  -- C1
  c := (ext18->>'status'='ok' AND (ext18->>'countries_count')::int=18 AND jsonb_array_length(ext18->'markets')=18);
  det := format('countries_count=%s markets=%s', ext18->>'countries_count', jsonb_array_length(ext18->'markets'));
  v_checks := v_checks || jsonb_build_object('id','C1','name','All 18 supported countries independently addressable','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C2
  c := (v_genuine_markets >= 5);
  det := format('genuine distinct markets=%s', v_genuine_markets);
  v_checks := v_checks || jsonb_build_object('id','C2','name','Genuine stored evaluations across >=5 markets','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C3 same-product identity vs comparable distinction
  c := (cls_ident->>'classification'='PRODUCT_IDENTITY_UNRESOLVED'
        AND cls_cand->>'classification'='EVIDENCE_SUPPORTED_CANDIDATE'
        AND (ext18#>>'{invariants,comparable_not_treated_as_exact}')='true');
  det := 'identity-unresolved gated; resolved+evidenced -> candidate; comparable != exact';
  v_checks := v_checks || jsonb_build_object('id','C3','name','Same-product identity and comparable-product distinctions','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C4 different outcomes across countries
  c := ((SELECT count(DISTINCT m#>>'{canonical,evaluation_state}') FROM jsonb_array_elements(ext18->'markets') m) >= 2
        AND cls_cand->>'classification' <> cls_unsuit->>'classification');
  det := format('distinct eval states across countries=%s; core distinct classifications',
                (SELECT count(DISTINCT m#>>'{canonical,evaluation_state}') FROM jsonb_array_elements(ext18->'markets') m));
  v_checks := v_checks || jsonb_build_object('id','C4','name','Different opportunity outcomes across countries','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C5 no cross-country evidence leakage
  c := ((ext18#>>'{invariants,evidence_never_transferred_across_countries}')='true'
        AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(ext18->'markets') m WHERE (m->>'country_isolated')<>'true'));
  det := 'every market row country_isolated; evidence never transferred';
  v_checks := v_checks || jsonb_build_object('id','C5','name','No cross-country evidence leakage','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C6 honest missing-market handling (unevaluated/ambiguous -> not a candidate)
  c := EXISTS (SELECT 1 FROM jsonb_array_elements(ext18->'markets') m
               WHERE m->>'classification' IN ('PRODUCT_IDENTITY_UNRESOLVED','INSUFFICIENT_EVIDENCE','PROMISING_RESEARCH_REQUIRED'))
       AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(ext18->'markets') m
               WHERE m->>'classification'='EVIDENCE_SUPPORTED_CANDIDATE' AND (m#>>'{identity,resolved}')='false');
  det := 'missing/unresolved markets classified honestly; no candidate without resolved identity';
  v_checks := v_checks || jsonb_build_object('id','C6','name','Honest missing-market handling','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C7 no unsupported market rankings
  c := (ext18#>>'{summary,best_market}' IS NULL
        AND (ext18#>>'{summary,best_market_note}') LIKE 'No best market%');
  det := format('best_market=%s', coalesce(ext18#>>'{summary,best_market}','null'));
  v_checks := v_checks || jsonb_build_object('id','C7','name','No unsupported market rankings','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C8 local currency + profitability integrity
  c := (v_gb_ccy='GBP' AND v_de_ccy='EUR'
        AND (ext18#>>'{invariants,no_cross_currency_absolute_comparison_without_dated_fx}')='true'
        AND (ext18#>>'{invariants,local_currency_preserved}')='true');
  det := format('GB=%s DE=%s; no cross-currency absolute comparison', v_gb_ccy, v_de_ccy);
  v_checks := v_checks || jsonb_build_object('id','C8','name','Local currency and profitability integrity','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C9 supplier delivery and risk isolation (EXT.03 reused, country+variant isolated)
  c := ((sr#>>'{invariants,country_isolated}')='true' AND (sr#>>'{invariants,variant_isolated}')='true'
        AND (sr#>>'{invariants,no_numeric_probabilities}')='true');
  det := 'EXT.03 supplier risk country- and variant-isolated';
  v_checks := v_checks || jsonb_build_object('id','C9','name','Supplier delivery and risk isolation','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C10 rights-gated subscriber evidence (canonical LEAN.03 gate holds; EXT.01 not anon/authenticated)
  c := ((mdca#>>'{invariants,subscriber_display_gate_matches_canonical_rights}')='true'
        AND (mdca#>>'{invariants,genuinely_restricted_sources_preserved}')='true'
        AND coalesce(v_acl_readers_ok,false));
  det := 'LEAN.03 canonical rights gate preserved; EXT.01 reader not anon/authenticated';
  v_checks := v_checks || jsonb_build_object('id','C10','name','Rights-gated subscriber evidence','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C11 tenant isolation + secure execution grants
  c := (ext_fake->>'tenant_id'=FAKE::text
        AND (ext_fake#>>'{summary,evidence_supported_candidate}')::int=0
        AND (ext_fake#>>'{summary,best_market}') IS NULL
        AND coalesce(v_acl_readers_ok,false) AND coalesce(v_acl_locked_ok,false));
  det := format('fake candidates=%s; EXT.01 + locked readers service_role only', ext_fake#>>'{summary,evidence_supported_candidate}');
  v_checks := v_checks || jsonb_build_object('id','C11','name','Tenant isolation and secure execution grants','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C12 research planning without paid execution
  c := ((ext_sub#>>'{authorizations,triggers_provider_calls}')='false'
        AND (ext_sub#>>'{authorizations,reserves_funds}')='false'
        AND (ext_sub#>>'{authorizations,authorizes_expenditure}')='false'
        AND EXISTS (SELECT 1 FROM jsonb_array_elements(ext_sub->'markets') m WHERE (m#>>'{research_recommendation,planning_only}')='true'));
  det := 'per-market research planning only; no provider calls / reserves / expenditure';
  v_checks := v_checks || jsonb_build_object('id','C12','name','Research planning without paid execution','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C13 integration with existing LEAN and EXT engines
  c := (jsonb_array_length(ext18->'reused_engines')=5
        AND EXISTS (SELECT 1 FROM jsonb_array_elements(ext_sub->'markets') m
               WHERE (m#>>'{lifecycle,state}') IS NOT NULL AND (m#>>'{economics,currency}') IS NOT NULL
                 AND (m#>'{research_recommendation,recommended_next}') IS NOT NULL
                 AND (m#>>'{economics,test_budget,status}') IS NOT NULL));
  det := 'reused market_comparison + identity + LEAN.02 + LEAN.08 + EXT.04';
  v_checks := v_checks || jsonb_build_object('id','C13','name','Integration with existing LEAN and EXT engines','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C14 canonical scoring and eligibility regression
  c := ((r665->>'all_pass')='true' AND (r666->>'all_pass')='true' AND (r667->>'all_pass')='true'
        AND v_canon=4 AND v_t_tgt=0.20 AND v_t_str=0.30 AND v_t_cons=1.5 AND v_t_adv=2.0);
  det := format('BE665=%s BE666=%s BE667=%s canon_fns=%s thresholds ok', r665->>'all_pass', r666->>'all_pass', r667->>'all_pass', v_canon);
  v_checks := v_checks || jsonb_build_object('id','C14','name','Canonical scoring and eligibility regression','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C15 zero fixture residue
  c := ((SELECT count(*) FROM public.product_scenario_simulation WHERE tenant_id=FAKE)=0
        AND (SELECT count(*) FROM public.product_market_evaluations WHERE tenant_id=FAKE)=0
        AND (SELECT count(*) FROM public.product_market_evaluations WHERE coalesce(is_fixture,false))=0);
  det := 'no sentinel-tenant rows; no is_fixture residue';
  v_checks := v_checks || jsonb_build_object('id','C15','name','Zero fixture residue','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  RETURN jsonb_build_object(
    'contract','pulse_be668_selftest_v1',
    'all_pass', (v_fail=0), 'passed', v_pass, 'failed', v_fail, 'total', v_pass+v_fail,
    'checks', v_checks, 'generated_at', now());
END;
$fn$;

COMMENT ON FUNCTION public.fn_be668_international_expansion_selftest() IS
  'BE668 Package F acceptance selftest (pulse_be668_selftest_v1): 15-point matrix for EXT.01. No table '
  'writes; pure core with synthetic inputs; integration/isolation/regression against genuine products and '
  'reused engines. Zero production fixture residue.';

REVOKE ALL ON FUNCTION public.fn_be668_international_expansion_selftest() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_be668_international_expansion_selftest() TO service_role;
