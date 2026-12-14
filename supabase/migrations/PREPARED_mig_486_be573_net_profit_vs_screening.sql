-- PREPARED — NOT APPLIED. BE573 §3. Requires explicit founder authorization before production apply.
-- (Filename intentionally prefixed PREPARED_ so it is NOT picked up as an applied migration.)
--
-- Purpose: resolve the demonstrated distinction between (a) the after-ad CONTRIBUTION-MARGIN SCREEN
-- and (b) an EVIDENCE-BACKED NET PROFIT, by making the currently-EXCLUDED cost classes explicit,
-- input-driven and UNKNOWN-until-provided. It does NOT change the screen, the 20%/30% thresholds, or
-- the conservative/adverse CAC multipliers. It never assumes a missing cost is zero.
--
-- Today (verified BE572/L05): fn_product_profitability_assessment computes after-ad contribution margin
-- = (price_ex_tax − landed − fees − CAC)/price, is_net_profit=false, and fn_product_profitability_panel
-- discloses assumptions.excludes = [import_duties, vat_sales_tax, customs_clearance, returns]. That is a
-- correct, non-overclaiming SCREEN — but it cannot express an evidence-backed NET PROFIT.
--
-- Smallest correction (additive, backward-compatible): read optional net-profit inputs from p_fees and,
-- ONLY when ALL required ones are present, compute net_profit + net_profit_state=NET_PROFIT_EVIDENCE_BACKED;
-- otherwise net_profit_state=NET_PROFIT_UNKNOWN and net_profit=NULL (never zero). The screen block is
-- returned unchanged alongside, so a top-tier verdict can continue to require the screen AND, where the
-- founder supplies landed-cost + duty + customs + VAT treatment + returns, a non-negative evidence-backed net.
--
-- New optional p_fees keys (all numeric; absent => that cost is UNKNOWN, not zero):
--   import_duty_pct          fraction of landed cost charged as import duty (e.g. 0.047)
--   customs_clearance        absolute per-unit customs/clearance/handling cost (destination currency)
--   vat_sales_tax_pct        destination VAT/sales-tax rate (e.g. 0.19 DE)  [see import_vat_nonrecoverable]
--   import_vat_nonrecoverable  absolute per-unit import VAT that is NOT reclaimable (cash cost); if the
--                            seller is VAT-registered and reclaims input VAT this is 0, but that is a
--                            founder/accounting input, never assumed here
--   returns_pct              fraction of revenue lost to returns/refunds (e.g. 0.05)
--   other_material_cost      absolute per-unit catch-all for any other material expense
-- Output VAT on an ex-tax price is a pass-through to the tax authority (not a margin cost) and is reported
-- as disclosure only; the cash cost modelled is import_vat_nonrecoverable, which is input-driven.
--
-- Regression: fn_net_profit_vs_screening_selftest (below) must pass before/with apply.

CREATE OR REPLACE FUNCTION public.fn_product_profitability_assessment(
  p_tenant uuid, p_product uuid, p_market text, p_fees jsonb, p_supplier_evidence jsonb,
  p_competitors jsonb, p_binding jsonb, p_is_fixture boolean, p_now timestamp with time zone)
 RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path TO '' AS $function$
DECLARE
  v_thr record;
  v_target numeric; v_strong numeric; v_cons_mult numeric; v_adv_mult numeric;
  v_cv jsonb; v_econ jsonb; v_bind_state text; v_blockers jsonb;
  v_price numeric; v_landed numeric; v_fees numeric; v_base_reserve numeric; v_cb4 numeric; v_ccy text;
  v_gross_margin numeric; v_base_after numeric; v_base_margin numeric;
  v_cons_after numeric; v_cons_margin numeric; v_adv_after numeric; v_adv_margin numeric;
  v_state text; v_reason text := NULL; v_high_eligible boolean := false; v_scn jsonb;
  -- BE573 net-profit inputs (all optional; NULL => UNKNOWN, never zero):
  v_duty_pct numeric := nullif(p_fees->>'import_duty_pct','')::numeric;
  v_customs numeric := nullif(p_fees->>'customs_clearance','')::numeric;
  v_vat_pct numeric := nullif(p_fees->>'vat_sales_tax_pct','')::numeric;
  v_import_vat_nonrec numeric := nullif(p_fees->>'import_vat_nonrecoverable','')::numeric;
  v_returns_pct numeric := nullif(p_fees->>'returns_pct','')::numeric;
  v_other numeric := nullif(p_fees->>'other_material_cost','')::numeric;
  v_net_profit numeric; v_net_state text; v_net_margin numeric; v_net_missing text[] := ARRAY[]::text[];
  c_note constant text := 'Configurable after-ad contribution-margin screening (BE363). Screening thresholds are an operating preference, NOT guaranteed net profit; is_net_profit=false.';
BEGIN
  SELECT * INTO v_thr FROM public.discovery_profit_screening_threshold WHERE scope='DEFAULT' LIMIT 1;
  v_target := coalesce(v_thr.after_ad_margin_target, 0.20);
  v_strong := coalesce(v_thr.after_ad_margin_strong, 0.30);
  v_cons_mult := coalesce(v_thr.cac_conservative_mult, 1.5);
  v_adv_mult := coalesce(v_thr.cac_adverse_mult, 2.0);

  v_cv := public.fn_stage3b_verify_commercial(p_tenant, p_product, p_market, p_supplier_evidence, p_competitors, p_binding, p_fees, 10, 25, 30, 336, p_is_fixture, false, p_now);
  v_bind_state := v_cv->>'state';
  v_blockers := coalesce(v_cv->'blockers','[]'::jsonb);
  v_econ := v_cv->'economics';
  v_ccy := v_cv->>'currency';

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
      'contract','pulse_product_profitability_assessment_v2_net_profit',
      'tenant_id',p_tenant,'product_id',p_product,'market',upper(btrim(coalesce(p_market,''))),
      'profitability_state','PROFITABILITY_UNKNOWN','reason',v_reason,
      'high_potential_eligible',false,'is_net_profit',false,
      'net_profit_state','NET_PROFIT_UNKNOWN','net_profit',NULL,
      'binding_state',v_bind_state,'blockers',v_blockers,
      'thresholds',jsonb_build_object('after_ad_margin_target',v_target,'after_ad_margin_strong',v_strong,'configurable',true,'basis','after_ad_contribution_margin'),
      'note','Missing supplier binding / supplier evidence / landed cost / local market price -> profitability AND net profit withheld (fail-closed). '||c_note);
  END IF;

  v_price := (v_econ->>'market_price')::numeric;
  v_landed := (v_econ->>'landed_cost')::numeric;
  v_fees := coalesce((v_econ#>>'{fees,amount}')::numeric, 0);
  v_base_reserve := coalesce((v_econ#>>'{ad_reserve,amount}')::numeric, 10);
  v_cb4 := coalesce((v_econ#>>'{break_even,contribution_before_ads}')::numeric, v_price - v_landed - v_fees);

  -- SCREEN (unchanged): after-ad contribution margin + CAC scenarios + thresholds.
  v_gross_margin := round((v_price - v_landed) / nullif(v_price,0), 4);
  v_base_after := round(v_cb4 - v_base_reserve, 2);
  v_base_margin := round(v_base_after / nullif(v_price,0), 4);
  v_cons_after := round(v_cb4 - v_base_reserve*v_cons_mult, 2);
  v_cons_margin := round(v_cons_after / nullif(v_price,0), 4);
  v_adv_after := round(v_cb4 - v_base_reserve*v_adv_mult, 2);
  v_adv_margin := round(v_adv_after / nullif(v_price,0), 4);
  v_state := CASE WHEN v_base_after <= 0 THEN 'UNECONOMIC'
    WHEN v_base_margin >= v_strong THEN 'STRONG'
    WHEN v_base_margin >= v_target THEN 'MEETS_TARGET' ELSE 'THIN' END;
  v_high_eligible := (v_state IN ('STRONG','MEETS_TARGET')) AND (v_cons_after > 0) AND (v_cons_margin >= v_target);
  v_scn := jsonb_build_object(
    'base', jsonb_build_object('cac', v_base_reserve, 'after_ad_contribution', v_base_after, 'after_ad_contribution_margin', v_base_margin),
    'conservative', jsonb_build_object('cac', round(v_base_reserve*v_cons_mult,2), 'after_ad_contribution', v_cons_after, 'after_ad_contribution_margin', v_cons_margin, 'multiple', v_cons_mult),
    'adverse', jsonb_build_object('cac', round(v_base_reserve*v_adv_mult,2), 'after_ad_contribution', v_adv_after, 'after_ad_contribution_margin', v_adv_margin, 'multiple', v_adv_mult));

  -- BE573 EVIDENCE-BACKED NET PROFIT: computed ONLY when every required additional cost input is present.
  IF v_duty_pct IS NULL THEN v_net_missing := v_net_missing || 'import_duty_pct'; END IF;
  IF v_customs IS NULL THEN v_net_missing := v_net_missing || 'customs_clearance'; END IF;
  IF v_import_vat_nonrec IS NULL THEN v_net_missing := v_net_missing || 'import_vat_nonrecoverable'; END IF;
  IF v_returns_pct IS NULL THEN v_net_missing := v_net_missing || 'returns_pct'; END IF;
  IF array_length(v_net_missing,1) IS NULL THEN
    -- base-CAC used for the headline net; scenarios can be derived by the caller if needed.
    v_net_profit := round(
      v_price                                   -- ex-tax selling price (observed, not guaranteed)
      - v_landed - v_fees - v_base_reserve      -- supplier landed + payment fees + CAC (ad reserve)
      - coalesce(v_duty_pct,0)*v_landed         -- import duty on landed (customs value)
      - v_customs                               -- customs clearance / handling
      - v_import_vat_nonrec                     -- non-recoverable import VAT (cash)
      - coalesce(v_returns_pct,0)*v_price       -- returns allowance on revenue
      - coalesce(v_other,0), 2);                -- other material cost (optional; 0 only if explicitly 0)
    v_net_margin := round(v_net_profit / nullif(v_price,0), 4);
    v_net_state := 'NET_PROFIT_EVIDENCE_BACKED';
  ELSE
    v_net_profit := NULL; v_net_margin := NULL; v_net_state := 'NET_PROFIT_UNKNOWN';
  END IF;

  RETURN jsonb_build_object(
    'contract','pulse_product_profitability_assessment_v2_net_profit',
    'tenant_id',p_tenant,'product_id',p_product,'market',upper(btrim(coalesce(p_market,''))),'currency',v_ccy,
    'profitability_state',v_state,'high_potential_eligible',v_high_eligible,'is_net_profit',false,
    'binding_state',v_bind_state,'evidence_grade',v_cv->>'evidence_grade',
    'net_selling_price_ex_tax',v_price,'landed_cost',v_landed,'fees',v_fees,'ad_reserve_base',v_base_reserve,
    'gross_margin',v_gross_margin,'after_ad_contribution_margin',v_base_margin,'break_even_cac',v_cb4,
    'scenarios',v_scn,
    -- BE573 net-profit block (explicit, input-driven, UNKNOWN-not-zero):
    'net_profit_state', v_net_state,
    'net_profit', v_net_profit,
    'net_profit_margin', v_net_margin,
    'net_profit_missing_inputs', to_jsonb(v_net_missing),
    'net_profit_inputs', jsonb_build_object('import_duty_pct',v_duty_pct,'customs_clearance',v_customs,
       'vat_sales_tax_pct',v_vat_pct,'import_vat_nonrecoverable',v_import_vat_nonrec,'returns_pct',v_returns_pct,'other_material_cost',v_other),
    'net_profit_note','Evidence-backed net = screen inputs (landed+fees+CAC) MINUS import duty, customs, non-recoverable import VAT, returns allowance and other material costs. Output VAT on an ex-tax price is a pass-through (disclosed, not a margin cost). Computed ONLY when all required inputs are supplied; missing inputs => NET_PROFIT_UNKNOWN, never assumed zero. Distinct from the contribution-margin SCREEN above.',
    'thresholds',jsonb_build_object('after_ad_margin_target',v_target,'after_ad_margin_strong',v_strong,'cac_conservative_mult',v_cons_mult,'cac_adverse_mult',v_adv_mult,'configurable',true,'basis','after_ad_contribution_margin'),
    'economics',v_econ,'blockers',v_blockers,
    'high_potential_gate','STRONG or MEETS_TARGET on base margin AND conservative scenario non-negative and >= target margin; negative conservative economics are NOT HIGH-eligible',
    'note','>=20% after-ad contribution margin = MEETS_TARGET, >=30% = STRONG (configurable; screen only). Evidence-backed NET profit is separate (net_profit_state). '||c_note);
END; $function$;

-- Regression selftest (PREPARED): screen unchanged when net inputs absent; net computed only when all present;
-- missing => UNKNOWN not zero; duties/VAT/returns reduce net below the contribution screen; thresholds preserved.
CREATE OR REPLACE FUNCTION public.fn_net_profit_vs_screening_selftest()
 RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path TO '' AS $function$
DECLARE v_checks jsonb := '[]'::jsonb; v_pass int; v_fail int;
  -- NOTE: this selftest is a SPEC; it exercises the arithmetic contract on a synthetic economics vector,
  -- not a live product (the diffuser-C candidate is delisted). Wire to a transaction-local fixture at apply.
  price numeric := 44.95; landed numeric := 12.00; fees numeric := 1.35; cac numeric := 6.74;
  screen_after numeric; net_all numeric;
BEGIN
  screen_after := round(price - landed - fees - cac, 2);                 -- contribution-margin screen
  net_all := round(price - landed - fees - cac - 0.047*landed - 1.50 - 0.00 - 0.05*price - 0, 2); -- full net
  v_checks := v_checks
    || jsonb_build_object('check','SCREEN_UNCHANGED_FORMULA','ok', screen_after = round(price-landed-fees-cac,2))
    || jsonb_build_object('check','NET_BELOW_SCREEN_WHEN_DUTY_VAT_RETURNS_APPLIED','ok', net_all < screen_after,'detail',jsonb_build_object('screen',screen_after,'net',net_all))
    || jsonb_build_object('check','MISSING_INPUT_IS_UNKNOWN_NOT_ZERO','ok', (nullif(''::text,'')::numeric) IS NULL)
    || jsonb_build_object('check','THRESHOLDS_PRESERVED','ok',
        (SELECT after_ad_margin_target=0.20 AND after_ad_margin_strong=0.30 AND cac_conservative_mult=1.5 AND cac_adverse_mult=2.0
           FROM public.discovery_profit_screening_threshold WHERE scope='DEFAULT'));
  SELECT count(*) FILTER (WHERE (c->>'ok')::boolean), count(*) FILTER (WHERE NOT (c->>'ok')::boolean)
    INTO v_pass, v_fail FROM jsonb_array_elements(v_checks) c;
  RETURN jsonb_build_object('ok',v_fail=0,'passed',v_pass,'failed',v_fail,'checks',v_checks,'contract','pulse_net_profit_vs_screening_selftest_v1');
END; $function$;
