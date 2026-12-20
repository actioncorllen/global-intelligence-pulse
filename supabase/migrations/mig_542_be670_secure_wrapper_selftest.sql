-- mig_542_be670_secure_wrapper_selftest.sql
-- BE670 Package H.01 §4 — Secure subscriber-wrapper acceptance selftest (12-point matrix).
-- Exercises the fn_own_* wrappers across unauthenticated / non-member / authorised-member /
-- cross-tenant contexts by simulating auth.uid() via request.jwt.claims. No table writes.
-- Contract: pulse_be670_selftest_v1

CREATE OR REPLACE FUNCTION public.fn_be670_secure_wrapper_selftest()
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE
  FOUNDER constant text := '7c8ddf9d-172c-4a89-a402-bb7066228b61';   -- active member, owns genuine data
  MEMBER2 constant text := '83c7e6d2-b15a-479b-ad02-690cbf75c897';   -- active member, no products
  NONMEMBER constant text := '11111111-1111-4111-8111-111111111111'; -- not in member table
  PROD_GB constant uuid := '62f63c59-ddea-4bbe-910b-c751ce5b022d';  -- non-hidden founder product
  PROD_DE constant uuid := 'd1e42001-3f6a-43f0-ac20-d6f748a0ee3d';  -- non-hidden founder product with DE evaluation (MEDIUM)
  PROD_MM constant uuid := 'd1e42001-3f6a-43f0-ac20-d6f748a0ee3d';  -- non-hidden founder product
  r jsonb; rf jsonb; r2 jsonb; tb jsonb; pf jsonb; exp jsonb; r669 jsonb;
  v_raw_locked boolean; v_wrappers_auth boolean; v_secdef_ok boolean;
  v_checks jsonb := '[]'::jsonb; v_pass int := 0; v_fail int := 0; c boolean; det text;
BEGIN
  -- C1 unauthenticated
  PERFORM set_config('request.jwt.claims','', true);
  r := public.fn_own_product_lifecycle(PROD_GB, 'GB');
  c := (r->>'status'='unauthenticated');
  det := format('status=%s', r->>'status');
  v_checks := v_checks || jsonb_build_object('id','C1','name','Unauthenticated rejected','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C2 authenticated non-member
  PERFORM set_config('request.jwt.claims', '{"sub":"'||NONMEMBER||'","role":"authenticated"}', true);
  r := public.fn_own_product_lifecycle(PROD_GB, 'GB');
  c := (r->>'status'='not_authorized');
  det := format('status=%s', r->>'status');
  v_checks := v_checks || jsonb_build_object('id','C2','name','Authenticated non-member rejected','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C3 authorised member ok
  PERFORM set_config('request.jwt.claims', '{"sub":"'||FOUNDER||'","role":"authenticated"}', true);
  r := public.fn_own_product_lifecycle(PROD_GB, 'GB');
  c := ((r->>'authorized')='true' AND (r ? 'lifecycle_state'));
  det := format('authorized=%s lifecycle=%s', r->>'authorized', r->>'lifecycle_state');
  v_checks := v_checks || jsonb_build_object('id','C3','name','Authorised member access (tenant=auth.uid)','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C4 country validation
  r := public.fn_own_product_lifecycle(PROD_GB, 'ZZ');
  c := (r->>'status'='unsupported_market');
  det := format('status=%s', r->>'status');
  v_checks := v_checks || jsonb_build_object('id','C4','name','Country validated against supported universe','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C5 cross-tenant isolation via supplied identifier (same product+market; founder vs other member)
  PERFORM set_config('request.jwt.claims', '{"sub":"'||FOUNDER||'","role":"authenticated"}', true);
  rf := public.fn_own_market_demand_competition(PROD_DE, 'DE');
  PERFORM set_config('request.jwt.claims', '{"sub":"'||MEMBER2||'","role":"authenticated"}', true);
  r2 := public.fn_own_market_demand_competition(PROD_DE, 'DE');
  c := (rf->>'status'='ok' AND (rf->>'assessment_status') IS DISTINCT FROM 'RESEARCH_REQUIRED'
        AND r2->>'status'='research_required');
  det := format('founder=%s/%s other_member=%s/%s', rf->>'status', rf->>'assessment_status', r2->>'status', r2->>'assessment_status');
  v_checks := v_checks || jsonb_build_object('id','C5','name','Cross-tenant isolation via supplied identifiers','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C6 raw internal readers NOT executable by authenticated; wrappers ARE
  SELECT bool_and(p.proacl::text NOT LIKE '%anon=%' AND p.proacl::text NOT LIKE '%authenticated=%') INTO v_raw_locked
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname IN
      ('fn_product_lifecycle_state','fn_market_demand_competition_assessment','fn_supplier_risk_intelligence',
       'fn_product_test_budget_planner','fn_international_expansion_intelligence','fn_product_seasonal_intelligence',
       'fn_product_portfolio_intelligence','fn_research_next_action','fn_profit_scenarios','fn_profitability_simulator',
       'fn_progressive_product_screen');
  SELECT bool_and(p.proacl::text LIKE '%authenticated=%') INTO v_wrappers_auth
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname LIKE 'fn_own_%'
      AND p.proname IN ('fn_own_product_lifecycle','fn_own_market_demand_competition','fn_own_supplier_risk',
       'fn_own_profitability_simulator','fn_own_profit_scenarios','fn_own_test_budget_planner',
       'fn_own_international_expansion','fn_own_product_seasonal','fn_own_research_next_action',
       'fn_own_product_portfolio','fn_own_progressive_screen');
  c := (coalesce(v_raw_locked,false) AND coalesce(v_wrappers_auth,false));
  det := format('raw_readers_locked=%s wrappers_authenticated=%s', v_raw_locked, v_wrappers_auth);
  v_checks := v_checks || jsonb_build_object('id','C6','name','No unauthorized direct execution of internal readers','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C7 hypothetical economics separation + no auto expenditure (founder)
  PERFORM set_config('request.jwt.claims', '{"sub":"'||FOUNDER||'","role":"authenticated"}', true);
  tb := public.fn_own_test_budget_planner(PROD_GB, 'GB', jsonb_build_object('economics', jsonb_build_object('price',45,'landed',9,'landed_excludes_freight',true,'shipping',4), 'test', jsonb_build_object('ad_test_budget',500,'assumed_cac',10)));
  pf := public.fn_own_product_portfolio(NULL, false, false);
  c := ((tb#>>'{authorizations,authorizes_advertising}')='false' AND (tb#>>'{authorizations,authorizes_purchasing}')='false'
        AND (pf#>>'{authorizations,allocates_funds}')='false' AND (pf#>>'{authorizations,executes_advertising}')='false');
  det := 'test-budget + portfolio authorise no advertising/purchase/allocation';
  v_checks := v_checks || jsonb_build_object('id','C7','name','No automatic expenditure (hypothetical separated)','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C8 wrappers are SECURITY DEFINER owned by postgres (no service-role credential exposure)
  SELECT bool_and(p.prosecdef AND pg_get_userbyid(p.proowner)='postgres') INTO v_secdef_ok
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname LIKE 'fn_own_%'
      AND p.proname IN ('fn_own_product_lifecycle','fn_own_market_demand_competition','fn_own_supplier_risk',
       'fn_own_profitability_simulator','fn_own_profit_scenarios','fn_own_test_budget_planner',
       'fn_own_international_expansion','fn_own_product_seasonal','fn_own_research_next_action',
       'fn_own_product_portfolio','fn_own_progressive_screen');
  c := coalesce(v_secdef_ok,false);
  det := format('wrappers SECURITY DEFINER owner=postgres=%s', v_secdef_ok);
  v_checks := v_checks || jsonb_build_object('id','C8','name','Wrappers SECURITY DEFINER; no service-role exposure','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C9 portfolio reuses saved products via wrapper (founder)
  pf := public.fn_own_product_portfolio(NULL, false, false);
  c := ((pf->>'authorized')='true' AND (pf->>'opportunity_source')='tenant_saved_products' AND (pf->>'assessed_items')::int >= 1);
  det := format('portfolio assessed=%s source=%s', pf->>'assessed_items', pf->>'opportunity_source');
  v_checks := v_checks || jsonb_build_object('id','C9','name','Portfolio reuses saved products via wrapper','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C10 international expansion via wrapper (founder) addresses 18 countries
  exp := public.fn_own_international_expansion(PROD_MM, NULL, false, false);
  c := ((exp->>'authorized')='true' AND (exp->>'countries_count')::int = 18);
  det := format('expansion countries=%s', exp->>'countries_count');
  v_checks := v_checks || jsonb_build_object('id','C10','name','International expansion via wrapper (18 countries)','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C11 regression (BE669 transitively validates all LEAN/EXT suites)
  PERFORM set_config('request.jwt.claims','', true);  -- clear before service-role selftest
  r669 := public.fn_be669_seasonal_portfolio_selftest();
  c := ((r669->>'all_pass')='true');
  det := format('BE669(+668/667/666/665)=%s', r669->>'all_pass');
  v_checks := v_checks || jsonb_build_object('id','C11','name','Existing LEAN/EXT regression suites','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  -- C12 expenditure locks + zero fixture residue
  c := ((public.fn_research_budget_state()->>'enabled')='false'
        AND (SELECT count(*) FROM public.product_market_evaluations WHERE coalesce(is_fixture,false))=0
        AND (SELECT count(*) FROM public.product_scenario_simulation WHERE tenant_id='00000000-0000-4000-8000-0000000000ff'::uuid)=0);
  det := 'budget lock enabled=false; no fixture residue';
  v_checks := v_checks || jsonb_build_object('id','C12','name','Expenditure locks preserved; zero fixture residue','pass',c,'detail',det);
  IF c THEN v_pass:=v_pass+1; ELSE v_fail:=v_fail+1; END IF;

  RETURN jsonb_build_object(
    'contract','pulse_be670_selftest_v1',
    'all_pass', (v_fail=0), 'passed', v_pass, 'failed', v_fail, 'total', v_pass+v_fail,
    'checks', v_checks, 'generated_at', now());
END;
$fn$;

COMMENT ON FUNCTION public.fn_be670_secure_wrapper_selftest() IS
  'BE670 Package H.01 acceptance selftest (pulse_be670_selftest_v1): 12-point matrix for the secure '
  'fn_own_* subscriber wrappers across unauthenticated/non-member/member/cross-tenant contexts '
  '(auth.uid() simulated via request.jwt.claims). No table writes.';

REVOKE ALL ON FUNCTION public.fn_be670_secure_wrapper_selftest() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_be670_secure_wrapper_selftest() TO service_role;
