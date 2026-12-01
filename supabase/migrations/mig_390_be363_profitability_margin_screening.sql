-- STRATELOQ — BE363 (PRODUCT DISCOVERY COMPLETION, Phase 3). Retires the fixed $25-$30 absolute
-- contribution target as the profitability SCREENING basis and replaces it with CONFIGURABLE
-- after-ad contribution-MARGIN thresholds (initial preference >=20% target, >=30% stronger), per
-- the founder directive. Adds the canonical normalized profitability contract consumed by the
-- customer product-country report: gross margin, after-ad contribution margin, break-even CAC,
-- and conservative/base/adverse scenarios shown separately, with explicit states
-- PROFITABILITY_UNKNOWN | UNECONOMIC | THIN | MEETS_TARGET | STRONG.
--
-- Design: ADDITIVE and zero-blast-radius. It REUSES the existing economics engine
-- (fn_stage3b_verify_commercial -> fn_stage3b_unit_economics -> fn_supplier_economics /
-- fn_economics_breakeven): no existing function or selftest is modified. The legacy absolute
-- $25-$30 target remains only as a display artifact inside fn_stage3b_unit_economics and NO LONGER
-- determines the profitability verdict — the canonical screen here is margin-based and configurable.
-- Fail-closed is preserved: missing supplier binding / supplier evidence / landed cost / local
-- market price => PROFITABILITY_UNKNOWN (never an assumed supplier, never a fabricated profit).
-- Negative conservative economics are ineligible for HIGH POTENTIAL. is_net_profit stays false:
-- these are screening thresholds, NOT guaranteed profit benchmarks.

CREATE TABLE IF NOT EXISTS public.discovery_profit_screening_threshold (
  scope text PRIMARY KEY DEFAULT 'DEFAULT',
  after_ad_margin_target numeric NOT NULL DEFAULT 0.20,
  after_ad_margin_strong numeric NOT NULL DEFAULT 0.30,
  cac_conservative_mult numeric NOT NULL DEFAULT 1.5,
  cac_adverse_mult numeric NOT NULL DEFAULT 2.0,
  note text,
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.discovery_profit_screening_threshold(scope, after_ad_margin_target, after_ad_margin_strong, cac_conservative_mult, cac_adverse_mult, note)
VALUES ('DEFAULT', 0.20, 0.30, 1.5, 2.0,
  'BE363 initial operating preference: >=20% after-ad contribution margin = MEETS_TARGET, >=30% = STRONG. Configurable screening thresholds, NOT guaranteed profit. CAC scenario multipliers: conservative 1.5x, adverse 2.0x of the base ad reserve.')
ON CONFLICT (scope) DO NOTHING;

CREATE OR REPLACE FUNCTION public.fn_product_profitability_assessment(
  p_tenant uuid, p_product uuid, p_market text,
  p_fees jsonb DEFAULT NULL::jsonb,
  p_supplier_evidence jsonb DEFAULT NULL::jsonb,
  p_competitors jsonb DEFAULT NULL::jsonb,
  p_binding jsonb DEFAULT NULL::jsonb,
  p_is_fixture boolean DEFAULT false,
  p_now timestamptz DEFAULT now())
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_thr record;
  v_target numeric; v_strong numeric; v_cons_mult numeric; v_adv_mult numeric;
  v_cv jsonb; v_econ jsonb; v_known boolean; v_landed_known boolean;
  v_bind_state text; v_blockers jsonb;
  v_price numeric; v_landed numeric; v_fees numeric; v_base_reserve numeric; v_cb4 numeric;
  v_ccy text;
  v_gross_margin numeric; v_base_after numeric; v_base_margin numeric;
  v_cons_after numeric; v_cons_margin numeric; v_adv_after numeric; v_adv_margin numeric;
  v_state text; v_reason text := NULL; v_high_eligible boolean := false;
  v_scn jsonb;
  FUNCTION_note constant text := 'Configurable after-ad contribution-margin screening (BE363). Screening thresholds are an operating preference, NOT guaranteed net profit; is_net_profit=false.';
BEGIN
  SELECT * INTO v_thr FROM public.discovery_profit_screening_threshold WHERE scope='DEFAULT' LIMIT 1;
  v_target := coalesce(v_thr.after_ad_margin_target, 0.20);
  v_strong := coalesce(v_thr.after_ad_margin_strong, 0.30);
  v_cons_mult := coalesce(v_thr.cac_conservative_mult, 1.5);
  v_adv_mult := coalesce(v_thr.cac_adverse_mult, 2.0);

  -- Reuse the existing commercial-verification economics engine (binding + supplier + market pricing + fail-closed).
  v_cv := public.fn_stage3b_verify_commercial(p_tenant, p_product, p_market, p_supplier_evidence, p_competitors, p_binding, p_fees, 10, 25, 30, 336, p_is_fixture, false, p_now);
  v_bind_state := v_cv->>'state';
  v_blockers := coalesce(v_cv->'blockers','[]'::jsonb);
  v_econ := v_cv->'economics';
  v_ccy := v_cv->>'currency';

  -- Fail-closed -> PROFITABILITY_UNKNOWN (never assume a supplier or a price).
  IF v_bind_state = 'BLOCKED_NO_BINDING' THEN v_reason := 'NO_SUPPLIER_BINDING';
  ELSIF (v_cv->>'error') IS NOT NULL THEN v_reason := v_cv->>'error';
  ELSIF v_econ IS NULL OR coalesce((v_econ->>'known')::boolean,false) = false THEN
    v_reason := CASE WHEN v_blockers ? 'ECONOMICS_UNKNOWN' THEN 'ECONOMICS_UNKNOWN'
                     WHEN v_blockers ? 'SUPPLIER_EVIDENCE_MISSING' THEN 'SUPPLIER_EVIDENCE_MISSING'
                     WHEN v_blockers ? 'NO_LOCAL_MARKET_PRICE' THEN 'NO_LOCAL_MARKET_PRICE'
                     ELSE coalesce(v_econ->>'reason','economics_unknown') END;
  END IF;

  IF v_reason IS NOT NULL THEN
    RETURN jsonb_build_object(
      'contract','pulse_product_profitability_assessment_v1',
      'tenant_id',p_tenant,'product_id',p_product,'market',upper(btrim(coalesce(p_market,''))),
      'profitability_state','PROFITABILITY_UNKNOWN','reason',v_reason,
      'high_potential_eligible',false,'is_net_profit',false,
      'binding_state',v_bind_state,'blockers',v_blockers,
      'thresholds',jsonb_build_object('after_ad_margin_target',v_target,'after_ad_margin_strong',v_strong,'configurable',true),
      'note','Missing supplier binding / supplier evidence / landed cost / local market price -> profitability cannot be computed; withheld (fail-closed). '||FUNCTION_note);
  END IF;

  v_price := (v_econ->>'market_price')::numeric;
  v_landed := (v_econ->>'landed_cost')::numeric;
  v_fees := coalesce((v_econ#>>'{fees,amount}')::numeric, 0);
  v_base_reserve := coalesce((v_econ#>>'{ad_reserve,amount}')::numeric, 10);
  v_cb4 := coalesce((v_econ#>>'{break_even,contribution_before_ads}')::numeric, v_price - v_landed - v_fees);

  v_gross_margin := round((v_price - v_landed) / nullif(v_price,0), 4);
  v_base_after := round(v_cb4 - v_base_reserve, 2);
  v_base_margin := round(v_base_after / nullif(v_price,0), 4);
  v_cons_after := round(v_cb4 - v_base_reserve*v_cons_mult, 2);
  v_cons_margin := round(v_cons_after / nullif(v_price,0), 4);
  v_adv_after := round(v_cb4 - v_base_reserve*v_adv_mult, 2);
  v_adv_margin := round(v_adv_after / nullif(v_price,0), 4);

  -- State on the BASE after-ad margin; HIGH-eligibility additionally requires a non-negative conservative scenario.
  v_state := CASE
    WHEN v_base_after <= 0 THEN 'UNECONOMIC'
    WHEN v_base_margin >= v_strong THEN 'STRONG'
    WHEN v_base_margin >= v_target THEN 'MEETS_TARGET'
    ELSE 'THIN' END;
  v_high_eligible := (v_state IN ('STRONG','MEETS_TARGET')) AND (v_cons_after > 0) AND (v_cons_margin >= v_target);

  v_scn := jsonb_build_object(
    'base', jsonb_build_object('cac', v_base_reserve, 'after_ad_contribution', v_base_after, 'after_ad_contribution_margin', v_base_margin),
    'conservative', jsonb_build_object('cac', round(v_base_reserve*v_cons_mult,2), 'after_ad_contribution', v_cons_after, 'after_ad_contribution_margin', v_cons_margin, 'multiple', v_cons_mult),
    'adverse', jsonb_build_object('cac', round(v_base_reserve*v_adv_mult,2), 'after_ad_contribution', v_adv_after, 'after_ad_contribution_margin', v_adv_margin, 'multiple', v_adv_mult));

  RETURN jsonb_build_object(
    'contract','pulse_product_profitability_assessment_v1',
    'tenant_id',p_tenant,'product_id',p_product,'market',upper(btrim(coalesce(p_market,''))),'currency',v_ccy,
    'profitability_state',v_state,'high_potential_eligible',v_high_eligible,'is_net_profit',false,
    'binding_state',v_bind_state,'evidence_grade',v_cv->>'evidence_grade',
    'net_selling_price_ex_tax',v_price,'landed_cost',v_landed,'fees',v_fees,'ad_reserve_base',v_base_reserve,
    'gross_margin',v_gross_margin,
    'after_ad_contribution_margin',v_base_margin,
    'break_even_cac',v_cb4,
    'scenarios',v_scn,
    'thresholds',jsonb_build_object('after_ad_margin_target',v_target,'after_ad_margin_strong',v_strong,'cac_conservative_mult',v_cons_mult,'cac_adverse_mult',v_adv_mult,'configurable',true,'basis','after_ad_contribution_margin'),
    'economics',v_econ,'blockers',v_blockers,
    'high_potential_gate','STRONG or MEETS_TARGET on base margin AND conservative scenario non-negative and >= target margin; negative conservative economics are NOT HIGH-eligible',
    'note','Screening preference: >=20% after-ad contribution margin = MEETS_TARGET, >=30% = STRONG (configurable). Retires the fixed $25-$30 absolute target as the screening basis. '||FUNCTION_note);
END; $function$;

CREATE OR REPLACE FUNCTION public.fn_product_profitability_assessment_selftest()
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
  sup_thin jsonb := jsonb_build_object('supplier_cost','25.00','cost_currency','EUR','shipping_cost','3.50',
      'delivery_estimate', jsonb_build_object('est_max_days','12','destination','DE','shipping_cost','3.50','shipping_currency','EUR','source','CJ_FREIGHT_CALCULATE','observed_at', v_fresh),
      'stock', jsonb_build_object('total_inventory','250','observed_at', v_fresh));
  sup_uneco jsonb := jsonb_build_object('supplier_cost','40.00','cost_currency','EUR','shipping_cost','3.50',
      'delivery_estimate', jsonb_build_object('est_max_days','12','destination','DE','shipping_cost','3.50','shipping_currency','EUR','source','CJ_FREIGHT_CALCULATE','observed_at', v_fresh),
      'stock', jsonb_build_object('total_inventory','250','observed_at', v_fresh));
  sup_noship jsonb := jsonb_build_object('supplier_cost','8.00','cost_currency','EUR',
      'stock', jsonb_build_object('total_inventory','250','observed_at', v_fresh));
  comp_de jsonb := jsonb_build_array(
    jsonb_build_object('competitor_identity','ShopA','match_class','EXACT_PRODUCT',
       'price', jsonb_build_object('amount','39.90','currency','EUR','source_class','OBSERVED','country','DE'),'price_observed_at',v_fresh),
    jsonb_build_object('competitor_identity','ShopB','match_class','CLOSE_COMPARABLE',
       'price', jsonb_build_object('amount','45.00','currency','EUR','source_class','OBSERVED','country','DE'),'price_observed_at',v_fresh));
  fees jsonb := jsonb_build_object('payment_fee_pct','0.03','platform_fee_pct','0');
BEGIN
  -- 1) No binding -> PROFITABILITY_UNKNOWN (never assume supplier)
  v := public.fn_product_profitability_assessment(t,p,'DE',fees,sup_strong,comp_de,bind_nobind,true,v_now);
  IF (v->>'profitability_state')='PROFITABILITY_UNKNOWN' AND (v->>'reason')='NO_SUPPLIER_BINDING' AND (v->>'high_potential_eligible')='false'
  THEN pass:=pass+1; ELSE fail:=fail+1; results:=results||jsonb_build_array(jsonb_build_object('check','no_binding_unknown','got',v)); END IF;

  -- 2) Binding but no shipping/landed -> PROFITABILITY_UNKNOWN (ECONOMICS_UNKNOWN)
  v := public.fn_product_profitability_assessment(t,p,'DE',fees,sup_noship,comp_de,bind_exact,true,v_now);
  IF (v->>'profitability_state')='PROFITABILITY_UNKNOWN' AND (v->>'high_potential_eligible')='false'
  THEN pass:=pass+1; ELSE fail:=fail+1; results:=results||jsonb_build_array(jsonb_build_object('check','no_landed_unknown','got',v)); END IF;

  -- 3) Strong margins (landed 11.50, price 42.45) -> STRONG, high-eligible, conservative non-negative
  v := public.fn_product_profitability_assessment(t,p,'DE',fees,sup_strong,comp_de,bind_exact,true,v_now);
  IF (v->>'profitability_state')='STRONG' AND (v->>'high_potential_eligible')='true'
     AND (v#>>'{scenarios,conservative,after_ad_contribution}')::numeric > 0
     AND (v->>'after_ad_contribution_margin')::numeric >= 0.30
  THEN pass:=pass+1; ELSE fail:=fail+1; results:=results||jsonb_build_array(jsonb_build_object('check','strong','got',v)); END IF;

  -- 4) Thin base margin but NEGATIVE conservative -> THIN and NOT high-eligible (reject negative conservative)
  v := public.fn_product_profitability_assessment(t,p,'DE',fees,sup_thin,comp_de,bind_exact,true,v_now);
  IF (v->>'profitability_state')='THIN' AND (v->>'high_potential_eligible')='false'
     AND (v#>>'{scenarios,conservative,after_ad_contribution}')::numeric <= 0
  THEN pass:=pass+1; ELSE fail:=fail+1; results:=results||jsonb_build_array(jsonb_build_object('check','thin_neg_conservative_not_high','got',v)); END IF;

  -- 5) Landed above price -> UNECONOMIC, not high-eligible
  v := public.fn_product_profitability_assessment(t,p,'DE',fees,sup_uneco,comp_de,bind_exact,true,v_now);
  IF (v->>'profitability_state')='UNECONOMIC' AND (v->>'high_potential_eligible')='false'
  THEN pass:=pass+1; ELSE fail:=fail+1; results:=results||jsonb_build_array(jsonb_build_object('check','uneconomic','got',v)); END IF;

  -- 6) Thresholds are configurable + present + margin-based (fixed $25-$30 retired as screening basis)
  v := public.fn_product_profitability_assessment(t,p,'DE',fees,sup_strong,comp_de,bind_exact,true,v_now);
  IF (v#>>'{thresholds,basis}')='after_ad_contribution_margin' AND (v#>>'{thresholds,after_ad_margin_target}')::numeric=0.20
     AND (v#>>'{thresholds,after_ad_margin_strong}')::numeric=0.30 AND (v#>>'{thresholds,configurable}')='true'
     AND (v->>'is_net_profit')='false' AND (v->>'break_even_cac') IS NOT NULL AND (v->>'gross_margin') IS NOT NULL
  THEN pass:=pass+1; ELSE fail:=fail+1; results:=results||jsonb_build_array(jsonb_build_object('check','configurable_margin_thresholds','got',v)); END IF;

  RETURN jsonb_build_object('suite','product_profitability_assessment','total',pass+fail,'passed',pass,'failed',fail,'all_pass',(fail=0),
    'note','margin-based configurable screening; PROFITABILITY_UNKNOWN fail-closed; negative conservative not HIGH-eligible; fixed $25-$30 retired as screening basis','results',results);
END; $function$;
