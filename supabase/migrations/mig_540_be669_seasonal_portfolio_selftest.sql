-- mig_540_be669_seasonal_portfolio_selftest.sql
-- BE669 Package G — EXT.06 + EXT.07 acceptance selftest (16-point matrix).
-- No table writes. Pure cores exercised with synthetic inputs; integration/isolation/regression against
-- genuine stored products and reused engines. Zero production fixture residue (C16). Real seasonal demand
-- and commercially-successful portfolios are NOT manufactured.
--
-- Contract: pulse_be669_selftest_v1

CREATE OR REPLACE FUNCTION public.fn_be669_seasonal_portfolio_selftest()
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
  PROD_MM constant uuid := 'efca8b59-d814-404b-be1b-65e833fab9b8';

  seas_us jsonb; seas_sg jsonb;
  s_rec jsonb; s_ind jsonb; s_insuf jsonb;
  port jsonb; port_econ jsonb; dup_test jsonb; port_fake jsonb;
  b_ready jsonb; b_ident jsonb;
  mdca jsonb; r668 jsonb;
  v_acl_readers_ok boolean; v_acl_cores_ok boolean;
  v_checks jsonb := '[]'::jsonb; v_pass int := 0; v_fail int := 0; c boolean; det text;
BEGIN
  seas_us := public.fn_product_seasonal_intelligence(FOUNDER, PROD_GB, 'US');
  seas_sg := public.fn_product_seasonal_intelligence(FOUNDER, PROD_GB, 'SG');
  s_rec := public.fn_seasonality_classify(jsonb_build_object('observations', jsonb_build_array(
     jsonb_build_object('year',2024,'month',11,'value',80), jsonb_build_object('year',2024,'month',6,'value',40),
     jsonb_build_object('year',2025,'month',11,'value',85), jsonb_build_object('year',2025,'month',6,'value',42))));
  s_ind := public.fn_seasonality_classify(jsonb_build_object('observations', jsonb_build_array(
     jsonb_build_object('year',2025,'month',2,'value',30), jsonb_build_object('year',2025,'month',11,'value',85))));
  s_insuf := public.fn_seasonality_classify('{"observations":[]}'::jsonb);

  port := public.fn_product_portfolio_intelligence(FOUNDER, NULL, NULL, false, false, 3);
  port_econ := public.fn_product_portfolio_intelligence(FOUNDER,
      jsonb_build_array(jsonb_build_object('product',PROD_GB::text,'country','GB')), NULL, true, false, 1);
  dup_test := public.fn_product_portfolio_intelligence(FOUNDER,
      jsonb_build_array(jsonb_build_object('product',PROD_GB::text,'country','GB'),
                        jsonb_build_object('product',PROD_GB::text,'country','GB'),
                        jsonb_build_object('product',PROD_GB::text,'country','DE')), NULL, false, false, 10);
  port_fake := public.fn_product_portfolio_intelligence(FAKE, NULL, NULL, false, false, 10);

  b_ready := public.fn_portfolio_opportunity_bucket(jsonb_build_object('identity_resolved',true,'evidence_supported',true));
  b_ident := public.fn_portfolio_opportunity_bucket(jsonb_build_object('identity_resolved',false));

  mdca := public.fn_market_demand_competition_assessment(FOUNDER, 'e453eed4-3de4-4ed9-b889-1275c13c0dba'::uuid, 'DE');
  r668 := public.fn_be668_international_expansion_selftest();

  SELECT bool_and(p.proacl::text NOT LIKE '%anon=%' AND p.proacl::text NOT LIKE '%authenticated=%') INTO v_acl_readers_ok
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname IN ('fn_product_seasonal_intelligence','fn_product_portfolio_intelligence');
  SELECT bool_and(p.proacl::text NOT LIKE '%anon=%') INTO v_acl_cores_ok
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname IN ('fn_seasonality_classify','fn_portfolio_opportunity_bucket');

  -- C1
  c := (seas_us->>'status'='ok' AND (seas_us#>>'{seasonality,classification}') IS NOT NULL);
  det := format('classification=%s', seas_us#>>'{seasonality,classification}');
  v_checks := v_checks || jsonb_build_object('id','C1','name','Seasonal assessment using available historical evidence','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C2
  c := ((seas_us#>>'{seasonality,classification}')='INSUFFICIENT_HISTORICAL_EVIDENCE' AND (seas_us->>'research_required')='true'
        AND s_insuf->>'classification'='INSUFFICIENT_HISTORICAL_EVIDENCE');
  det := 'insufficient history -> honest unknown + research required';
  v_checks := v_checks || jsonb_build_object('id','C2','name','Insufficient history returns honest unknown','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C3
  c := (s_ind->>'classification'='INDICATIVE_SEASONAL_RELEVANCE' AND s_rec->>'classification'='EVIDENCE_SUPPORTED_RECURRING'
        AND (s_rec->>'peak_month')='11');
  det := format('short-term=%s recurring(2cyc)=%s peak=%s', s_ind->>'classification', s_rec->>'classification', s_rec->>'peak_month');
  v_checks := v_checks || jsonb_build_object('id','C3','name','Short-term growth not misclassified as recurring','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C4 country-specific seasonal isolation
  c := (EXISTS (SELECT 1 FROM jsonb_array_elements(seas_us#>'{calendar_planning,windows}') w WHERE w->>'label'='Thanksgiving')
        AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(seas_us#>'{calendar_planning,windows}') w WHERE w->>'label'='Singles Day 11.11')
        AND EXISTS (SELECT 1 FROM jsonb_array_elements(seas_sg#>'{calendar_planning,windows}') w WHERE w->>'label'='Singles Day 11.11')
        AND (seas_us#>>'{invariants,country_isolated}')='true');
  det := 'US calendar has Thanksgiving not 11.11; SG calendar has 11.11';
  v_checks := v_checks || jsonb_build_object('id','C4','name','Country-specific seasonal isolation','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C5 calendar separate from observed demand
  c := ((seas_us#>>'{calendar_planning,planning_basis}')='CALENDAR_PLANNING_ASSUMPTION'
        AND (seas_us#>>'{seasonality,invariants,calendar_is_planning_assumption_not_demand}')='true');
  det := 'calendar windows labelled planning-assumption, separate from observed demand';
  v_checks := v_checks || jsonb_build_object('id','C5','name','Calendar assumptions separate from observed demand','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C6 portfolio reuses existing saved products
  c := (port->>'opportunity_source'='tenant_saved_products'
        AND EXISTS (SELECT 1 FROM jsonb_array_elements_text(port->'reused_engines') e WHERE e='saved_products'));
  det := format('source=%s reuses saved_products', port->>'opportunity_source');
  v_checks := v_checks || jsonb_build_object('id','C6','name','Portfolio assessment reuses existing saved products','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C7 duplicate product/market handling
  c := ((dup_test->>'duplicates_removed')::int >= 1 AND (dup_test->>'deduped_opportunities')::int = 2);
  det := format('input=%s deduped=%s removed=%s', dup_test->>'input_opportunities', dup_test->>'deduped_opportunities', dup_test->>'duplicates_removed');
  v_checks := v_checks || jsonb_build_object('id','C7','name','Duplicate product and market handling','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C8 portfolio profitability + budget integrity
  c := EXISTS (SELECT 1 FROM jsonb_array_elements(port_econ->'items') it
               WHERE (it#>>'{economics,evidence_class}')='VERIFIED_CANONICAL'
                 AND (it#>'{economics,hypothetical_test_budget}') IS NOT NULL
                 AND (it#>>'{economics,hypothetical_test_budget,authorizations,authorizes_advertising}')='false');
  det := 'verified economics distinct from hypothetical test budget; budget authorises nothing';
  v_checks := v_checks || jsonb_build_object('id','C8','name','Portfolio profitability and budget calculation integrity','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C9 cross-currency aggregation protection
  c := (jsonb_typeof(port#>'{summary,economics_by_currency}')='array'
        AND (port#>>'{invariants,no_cross_currency_aggregation_without_dated_fx}')='true'
        AND (port#>>'{invariants,mutually_exclusive_scenarios_not_summed_as_commitments}')='true'
        AND (port#>'{summary,total_value}') IS NULL);
  det := 'economics grouped per currency; no cross-currency total; scenarios not summed';
  v_checks := v_checks || jsonb_build_object('id','C9','name','Cross-currency aggregation protection','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C10 supplier risk + evidence-confidence preservation
  c := NOT EXISTS (SELECT 1 FROM jsonb_array_elements(port->'items') it
                   WHERE (it#>>'{supplier_risk,posture}') IS NULL OR (it#>>'{canonical,confidence}') IS NULL);
  det := 'every portfolio item carries supplier_risk posture + canonical confidence';
  v_checks := v_checks || jsonb_build_object('id','C10','name','Supplier risk and evidence-confidence preservation','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C11 tenant isolation + secure grants
  c := ((port_fake->>'assessed_items')::int = 0 AND port_fake->>'tenant_id'=FAKE::text
        AND coalesce(v_acl_readers_ok,false) AND coalesce(v_acl_cores_ok,false));
  det := format('fake items=%s; EXT.06/07 readers service_role only; cores no anon', port_fake->>'assessed_items');
  v_checks := v_checks || jsonb_build_object('id','C11','name','Tenant isolation and secure execution grants','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C12 provider rights + release enforcement
  c := ((mdca#>>'{invariants,subscriber_display_gate_matches_canonical_rights}')='true'
        AND (mdca#>>'{invariants,genuinely_restricted_sources_preserved}')='true'
        AND coalesce(v_acl_readers_ok,false));
  det := 'canonical LEAN.03 rights gate preserved; seasonal/portfolio readers service_role only';
  v_checks := v_checks || jsonb_build_object('id','C12','name','Provider rights and release enforcement','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C13 monitoring + research-prioritization integration
  c := (NOT EXISTS (SELECT 1 FROM jsonb_array_elements(port->'items') it WHERE (it#>'{monitoring,has_alerts}') IS NULL)
        AND (port#>>'{invariants,reuses_saved_products_and_monitoring_no_duplicate_infra}')='true');
  det := 'portfolio items carry monitoring signals; reuses monitoring, no duplicate job';
  v_checks := v_checks || jsonb_build_object('id','C13','name','Monitoring and research-prioritization integration','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C14 no automatic expenditure or commercial promotion
  c := ((port#>>'{authorizations,allocates_funds}')='false' AND (port#>>'{authorizations,purchases_products}')='false'
        AND (port#>>'{authorizations,executes_advertising}')='false' AND (port#>>'{authorizations,initiates_paid_research}')='false'
        AND (port#>>'{authorizations,auto_promotion}')='false');
  det := 'portfolio authorises no allocation/purchase/advertising/paid-research/promotion';
  v_checks := v_checks || jsonb_build_object('id','C14','name','No automatic expenditure or commercial promotion','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C15 regression (BE668 transitively validates BE665/666/667)
  c := ((r668->>'all_pass')='true' AND b_ready->>'bucket'='READY_FOR_ASSESSMENT' AND b_ident->>'bucket'='UNRESOLVED_IDENTITY');
  det := format('BE668(+665/666/667)=%s', r668->>'all_pass');
  v_checks := v_checks || jsonb_build_object('id','C15','name','Existing LEAN and EXT regression suites','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C16 zero fixture residue
  c := ((SELECT count(*) FROM public.product_scenario_simulation WHERE tenant_id=FAKE)=0
        AND (SELECT count(*) FROM public.product_market_evaluations WHERE tenant_id=FAKE)=0
        AND (SELECT count(*) FROM public.product_market_evaluations WHERE coalesce(is_fixture,false))=0);
  det := 'no sentinel-tenant rows; no is_fixture residue';
  v_checks := v_checks || jsonb_build_object('id','C16','name','Zero production fixture residue','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  RETURN jsonb_build_object(
    'contract','pulse_be669_selftest_v1',
    'all_pass', (v_fail=0), 'passed', v_pass, 'failed', v_fail, 'total', v_pass+v_fail,
    'checks', v_checks, 'generated_at', now());
END;
$fn$;

COMMENT ON FUNCTION public.fn_be669_seasonal_portfolio_selftest() IS
  'BE669 Package G acceptance selftest (pulse_be669_selftest_v1): 16-point matrix for EXT.06 + EXT.07. '
  'No table writes; pure cores with synthetic inputs; integration/isolation/regression against genuine '
  'products and reused engines. Zero production fixture residue.';

REVOKE ALL ON FUNCTION public.fn_be669_seasonal_portfolio_selftest() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_be669_seasonal_portfolio_selftest() TO service_role;
