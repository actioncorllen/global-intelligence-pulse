-- mig_534_be667_supplier_risk_test_budget_selftest.sql
-- BE667 Package E — EXT.03 / EXT.04 acceptance selftest (15-point matrix) + integration safeguards.
--
-- No table writes. Deterministic math via the pure cores (fn_supplier_risk_classify,
-- fn_test_budget_model); integration / isolation / regression against genuine stored products and
-- the reused engines. Zero production fixture residue by construction (C15 asserts it).
--
-- Contract: pulse_be667_selftest_v1

CREATE OR REPLACE FUNCTION public.fn_be667_supplier_risk_test_budget_selftest()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE
  FOUNDER constant uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61';
  FAKE    constant uuid := '00000000-0000-4000-8000-0000000000ff';
  PROD_SUP constant uuid := '7e6ac322-1863-48eb-9410-1e8b665642df';  -- GB, bound supplier
  PROD_GB  constant uuid := '62f63c59-ddea-4bbe-910b-c751ce5b022d';

  sr jsonb; sr_de jsonb; sr_fake jsonb;
  allunknown jsonb;
  core jsonb;                    -- EXT.04 deterministic budget
  pl jsonb; pl_noassume jsonb; pl_fake jsonb; pl_invalid jsonb;
  r665 jsonb; r666 jsonb; suit jsonb;
  v_acl_ok boolean;
  v_checks jsonb := '[]'::jsonb;
  v_pass int := 0; v_fail int := 0;
  c boolean; det text;
BEGIN
  -- EXT.03 real + synthetic
  sr        := public.fn_supplier_risk_intelligence(FOUNDER, PROD_SUP, 'GB');
  sr_de     := public.fn_supplier_risk_intelligence(FOUNDER, PROD_SUP, 'DE');
  sr_fake   := public.fn_supplier_risk_intelligence(FAKE, PROD_SUP, 'GB');
  allunknown := public.fn_supplier_risk_classify(jsonb_build_object(
      'supplier_match', jsonb_build_object('state','NOT_SEARCHED',
        'availability',jsonb_build_object('known',false),
        'delivery',jsonb_build_object('known',false),
        'economics',jsonb_build_object('present',false),
        'reliability',jsonb_build_object('observable',false)),
      'product_suitability', jsonb_build_object('dimensions', jsonb_build_array(
        jsonb_build_object('dimension','fragility_return_risk','known',false,'state','RESEARCH_REQUIRED'),
        jsonb_build_object('dimension','safety_regulatory','known',false,'state','RESEARCH_REQUIRED')))), 0);

  -- EXT.04 deterministic core
  core := public.fn_test_budget_model(jsonb_build_object(
      'scenario_label','standard','econ_valid',true,'contribution_before_ad',35.08,'base_cac',10,'adverse_cac',20,
      'max_cac_breakeven',35.08,'max_cac_target',26.08,'landed_per_unit',9,'currency','GBP',
      'fulfilment_per_order',5,'returns_pct',0.05,
      'sample_units',3,'storefront_cost',100,'creative_cost',150,'ad_test_budget',500,'other_opex',50,'assumed_cac',10));

  -- EXT.04 readers
  pl         := public.fn_product_test_budget_planner(FOUNDER, PROD_SUP, 'GB', jsonb_build_object(
      'economics', jsonb_build_object('price',45,'landed',9,'landed_excludes_freight',true,'shipping',4,'packaging',1,'overhead',2),
      'test', jsonb_build_object('sample_units',3,'storefront_cost',100,'creative_cost',150,'ad_test_budget',500,'other_opex',50,'assumed_cac',10,'fulfilment_per_order',5)));
  pl_noassume := public.fn_product_test_budget_planner(FOUNDER, PROD_SUP, 'GB', jsonb_build_object(
      'economics', jsonb_build_object('price',45,'landed',9,'landed_excludes_freight',true,'shipping',4),
      'test', jsonb_build_object('ad_test_budget',500)));
  pl_fake    := public.fn_product_test_budget_planner(FAKE, PROD_SUP, 'GB', jsonb_build_object(
      'economics', jsonb_build_object('price',45,'landed',9)));
  pl_invalid := public.fn_product_test_budget_planner(FOUNDER, PROD_SUP, '', '{}'::jsonb);

  -- regression suites + reused engine
  r665 := public.fn_be665_profitability_intelligence_selftest();
  r666 := public.fn_be666_lifecycle_research_selftest();
  suit := public.fn_supplier_suitability_assessment(FOUNDER, PROD_SUP, 'GB');

  SELECT bool_and(p.proacl::text NOT LIKE '%anon=%' AND p.proacl::text NOT LIKE '%authenticated=%')
    INTO v_acl_ok
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public' AND p.proname IN ('fn_supplier_risk_intelligence','fn_product_test_budget_planner');

  -- ---- checks ----
  c := (sr->>'status'='ok' AND sr->>'supplier_risk_posture'='CONFIRMED_RISKS_PRESENT'
        AND jsonb_array_length(sr->'dimensions')=11
        AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(sr->'dimensions') x WHERE (x->>'basis') IS NULL)
        AND EXISTS (SELECT 1 FROM jsonb_array_elements(sr->'dimensions') x WHERE x->>'dimension'='ip_restriction' AND x->>'risk_class'='CONFIRMED_RISK'));
  det := format('posture=%s dims=%s', sr->>'supplier_risk_posture', jsonb_array_length(sr->'dimensions'));
  v_checks := v_checks || jsonb_build_object('id','C1','name','Supplier risk classification + evidence provenance','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := (allunknown->>'supplier_risk_posture'='SUPPLIER_RISK_RESEARCH_REQUIRED'
        AND (allunknown#>>'{counts,unknown}')::int=11
        AND (allunknown#>>'{counts,confirmed}')::int=0);
  det := format('posture=%s unknown=%s confirmed=%s', allunknown->>'supplier_risk_posture', allunknown#>>'{counts,unknown}', allunknown#>>'{counts,confirmed}');
  v_checks := v_checks || jsonb_build_object('id','C2','name','Unknown supplier evidence -> UNKNOWN, not failure','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := (EXISTS (SELECT 1 FROM jsonb_array_elements(allunknown->'dimensions') x WHERE x->>'dimension'='supplier_reliability' AND x->>'risk_class'='UNKNOWN')
        AND EXISTS (SELECT 1 FROM jsonb_array_elements(allunknown->'dimensions') x WHERE x->>'dimension'='delivery_feasibility' AND x->>'risk_class'='UNKNOWN'));
  det := 'reliability & delivery with no evidence classified UNKNOWN';
  v_checks := v_checks || jsonb_build_object('id','C3','name','Missing reliability/delivery not confirmed failure','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := ((sr#>>'{invariants,no_numeric_probabilities}')='true'
        AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(sr->'dimensions') x WHERE x ? 'probability'));
  det := 'no numeric probabilities emitted';
  v_checks := v_checks || jsonb_build_object('id','C4','name','No unsupported numeric risk probabilities','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := ((sr#>>'{invariants,country_isolated}')='true' AND (sr#>>'{invariants,variant_isolated}')='true'
        AND sr->>'market'='GB' AND sr_de->>'market'='DE');
  det := format('GB market=%s DE market=%s isolated', sr->>'market', sr_de->>'market');
  v_checks := v_checks || jsonb_build_object('id','C5','name','Exact variant & country isolation','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := ((core#>>'{budget_breakdown,total_initial_test_budget}')::numeric=1112.00
        AND (core#>>'{budget_breakdown,product_sample_expenditure}')::numeric=27.00
        AND (core#>>'{budget_breakdown,expected_fulfilment_expenditure}')::numeric=250.00
        AND (core#>>'{budget_breakdown,returns_refund_contingency}')::numeric=35.00);
  det := format('total=%s sample=%s fulfil=%s returns=%s',
                core#>>'{budget_breakdown,total_initial_test_budget}', core#>>'{budget_breakdown,product_sample_expenditure}',
                core#>>'{budget_breakdown,expected_fulfilment_expenditure}', core#>>'{budget_breakdown,returns_refund_contingency}');
  v_checks := v_checks || jsonb_build_object('id','C6','name','Accurate test budget calculations','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := ((core#>>'{orders,estimated_orders}')::int=50
        AND (core#>>'{orders,break_even_order_requirement}')::int=14
        AND (core#>>'{max_affordable_cac,break_even}')::numeric=35.08
        AND (core#>>'{orders,per_order_after_ad_contribution}')::numeric=25.08);
  det := format('est_orders=%s break_even=%s max_cac_be=%s', core#>>'{orders,estimated_orders}', core#>>'{orders,break_even_order_requirement}', core#>>'{max_affordable_cac,break_even}');
  v_checks := v_checks || jsonb_build_object('id','C7','name','Break-even order & acquisition calculations','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := ((core#>>'{adverse_exposure,adverse_break_even_orders}')::int=22
        AND (core#>>'{adverse_exposure,worst_case_loss}')::numeric=1112.00);
  det := format('adverse_be=%s worst_case=%s', core#>>'{adverse_exposure,adverse_break_even_orders}', core#>>'{adverse_exposure,worst_case_loss}');
  v_checks := v_checks || jsonb_build_object('id','C8','name','Adverse scenario handling','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := ((pl_noassume#>>'{scenarios,standard,orders,estimated_orders}') IS NULL
        AND (pl_noassume#>>'{scenarios,standard,orders,estimated_orders_basis}')='UNSPECIFIED_NO_ASSUMPTION'
        AND pl_invalid->>'status'='invalid');
  det := format('noassume_orders=%s invalid_status=%s', coalesce(pl_noassume#>>'{scenarios,standard,orders,estimated_orders}','null'), pl_invalid->>'status');
  v_checks := v_checks || jsonb_build_object('id','C9','name','Missing/invalid input handling (no fabrication)','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := ((pl_fake#>>'{economics_basis,hypothetical_valid}')='false'
        AND pl_fake->>'tenant_id'=FAKE::text
        AND sr_fake->>'tenant_id'=FAKE::text
        AND sr_fake->>'supplier_risk_posture' <> 'CONFIRMED_RISKS_PRESENT');
  det := format('fake planner econ_valid=%s fake sr posture=%s', pl_fake#>>'{economics_basis,hypothetical_valid}', sr_fake->>'supplier_risk_posture');
  v_checks := v_checks || jsonb_build_object('id','C10','name','Tenant isolation (no cross-tenant leakage)','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := coalesce(v_acl_ok,false);
  det := format('EXT.03/04 readers service_role only (no anon/authenticated)=%s', v_acl_ok);
  v_checks := v_checks || jsonb_build_object('id','C11','name','Rights-gated subscriber access (service_role only)','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := ((pl#>>'{authorizations,authorizes_advertising}')='false'
        AND (pl#>>'{authorizations,authorizes_purchasing}')='false'
        AND (pl#>>'{authorizations,authorizes_storefront_publishing}')='false'
        AND (pl#>>'{authorizations,authorizes_paid_research}')='false'
        AND (pl#>>'{authorizations,founder_only_store_and_ad_execution_preserved}')='true'
        AND (sr#>>'{integration,auto_promotion}')='false');
  det := 'no advertising/purchasing/storefront/paid-research authorised; no auto-promotion';
  v_checks := v_checks || jsonb_build_object('id','C12','name','No automatic expenditure or commercial promotion','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := ((r665->>'all_pass')='true' AND (r666->>'all_pass')='true'
        AND suit->>'contract'='pulse_supplier_suitability_v1');
  det := format('BE665=%s BE666=%s suitability=%s', r665->>'all_pass', r666->>'all_pass', suit->>'contract');
  v_checks := v_checks || jsonb_build_object('id','C13','name','Regression: supplier + profitability + LEAN suites','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := ((sr#>>'{integration,remains_research_candidate}')='true'
        AND (sr#>>'{integration,blocks_verified_launch}')='true'
        AND (sr#>>'{integration,verified_supplier_acceptance_satisfied}')='false');
  det := 'attractive + unresolved supplier risk stays a research candidate; verified acceptance not satisfied';
  v_checks := v_checks || jsonb_build_object('id','C14','name','Integration: unresolved supplier risk stays research candidate','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  c := ((SELECT count(*) FROM public.product_scenario_simulation WHERE tenant_id=FAKE)=0
        AND (SELECT count(*) FROM public.product_market_evaluations WHERE tenant_id=FAKE)=0
        AND (SELECT count(*) FROM public.product_market_evaluations WHERE coalesce(is_fixture,false))=0);
  det := 'no sentinel-tenant rows; no is_fixture residue';
  v_checks := v_checks || jsonb_build_object('id','C15','name','Zero production fixture residue','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  RETURN jsonb_build_object(
    'contract','pulse_be667_selftest_v1',
    'all_pass', (v_fail=0),
    'passed', v_pass,
    'failed', v_fail,
    'total', v_pass+v_fail,
    'checks', v_checks,
    'generated_at', now());
END;
$fn$;

COMMENT ON FUNCTION public.fn_be667_supplier_risk_test_budget_selftest() IS
  'BE667 Package E acceptance selftest (pulse_be667_selftest_v1): 15-point matrix for EXT.03 + EXT.04. '
  'No table writes; pure cores exercised with synthetic inputs; integration/isolation/regression against '
  'genuine products and reused engines. Zero production fixture residue.';

REVOKE ALL ON FUNCTION public.fn_be667_supplier_risk_test_budget_selftest() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_be667_supplier_risk_test_budget_selftest() TO service_role;
