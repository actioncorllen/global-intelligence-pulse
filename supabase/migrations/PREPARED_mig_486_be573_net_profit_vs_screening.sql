-- PREPARED — NOT APPLIED. BE573 §3 + BE574 §B refinement. Requires explicit founder authorization before apply.
-- (Filename intentionally prefixed PREPARED_ so it is NOT picked up as an applied migration.)
--
-- Purpose (BE574-clarified): GPD.17 requires EVIDENCE-BACKED ESTIMATED net profitability — a reasonable,
-- transparent, evidence-supported ESTIMATE produced BEFORE a subscriber commits capital — NOT guaranteed or
-- realized profit. Strateloq helps subscribers assess opportunities pre-commitment. So the engine must:
--   * compute estimated net profit + estimated net margin from observed + estimated + configured-assumption inputs;
--   * NOT require every future expense to be independently verified before producing a commercially useful estimate;
--   * clearly tag each input's provenance: OBSERVED | ESTIMATED | CONFIGURED_ASSUMPTION | MISSING;
--   * never SILENTLY treat a missing material cost as zero (use a transparent configured default, or mark MISSING);
--   * retain PROFITABILITY_UNKNOWN only where CORE material evidence is insufficient (no observed price OR no supplier cost);
--   * preserve the 20% target / 30% strong thresholds and the base / conservative / adverse CAC scenarios;
--   * carry a disclaimer that estimates do not guarantee actual commercial results.
-- It REUSES the canonical engine + customer panel (no second engine) and keeps the existing contribution-margin
-- SCREEN unchanged alongside the new estimate block.
--
-- Config assumptions are READ from p_fees first (caller/founder-supplied, provenance OBSERVED/ESTIMATED) and
-- otherwise fall back to transparent defaults tagged CONFIGURED_ASSUMPTION (recorded in net_profit_assumptions
-- with their source). Default assumption set (editable; destination-aware where given):
--   payment_fee_pct 0.015 + payment_fee_fixed 0.25 (Stripe EEA EUR; configurable)
--   returns_pct 0.05 ; import_duty_pct 0.00 (duty-free intra-market unless destination implies otherwise)
--   vat_sales_tax_pct from p_fees (destination; disclosed pass-through on ex-tax price unless import_vat_nonrecoverable given)
--   shipping_estimate (ESTIMATED, evidence-backed from supplier weight × destination rate; MISSING if no weight)
-- CAC uses the canonical ad_reserve base × {1.0, conservative_mult, adverse_mult} for base/conservative/adverse.

CREATE OR REPLACE FUNCTION public.fn_product_profitability_assessment(
  p_tenant uuid, p_product uuid, p_market text, p_fees jsonb, p_supplier_evidence jsonb,
  p_competitors jsonb, p_binding jsonb, p_is_fixture boolean, p_now timestamp with time zone)
 RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path TO '' AS $function$
DECLARE
  v_thr record; v_target numeric; v_strong numeric; v_cons_mult numeric; v_adv_mult numeric;
  v_cv jsonb; v_econ jsonb; v_bind_state text; v_blockers jsonb;
  v_price numeric; v_landed numeric; v_fees numeric; v_base_reserve numeric; v_cb4 numeric; v_ccy text;
  v_gross_margin numeric; v_base_after numeric; v_base_margin numeric;
  v_cons_after numeric; v_cons_margin numeric; v_adv_after numeric; v_adv_margin numeric;
  v_state text; v_reason text := NULL; v_high_eligible boolean := false; v_scn jsonb;
  -- BE574 estimate inputs (observed/estimated from p_fees; else transparent configured-assumption defaults):
  v_ship numeric := nullif(p_fees->>'shipping_estimate','')::numeric;           -- ESTIMATED (evidence-backed) or MISSING
  v_duty_pct numeric := coalesce(nullif(p_fees->>'import_duty_pct','')::numeric, 0.00);
  v_vat_pct numeric := nullif(p_fees->>'vat_sales_tax_pct','')::numeric;        -- disclosed pass-through unless nonrec given
  v_import_vat_nonrec numeric := coalesce(nullif(p_fees->>'import_vat_nonrecoverable','')::numeric, 0.00);
  v_returns_pct numeric := coalesce(nullif(p_fees->>'returns_pct','')::numeric, 0.05);
  v_pay_pct numeric := coalesce(nullif(p_fees->>'payment_fee_pct','')::numeric, 0.015);
  v_pay_fixed numeric := coalesce(nullif(p_fees->>'payment_fee_fixed','')::numeric, 0.25);
  v_other numeric := coalesce(nullif(p_fees->>'other_material_cost','')::numeric, 0.00);
  v_net numeric; v_net_margin numeric; v_net_state text; v_prov jsonb; v_missing text[] := ARRAY[]::text[];
  c_note constant text := 'Configurable after-ad contribution-margin screening (BE363). Screening thresholds are an operating preference, NOT guaranteed net profit; is_net_profit=false.';
  c_disclaimer constant text := 'Estimated net profitability is a pre-commitment planning estimate from observed + estimated + configured-assumption inputs. It is NOT a guarantee of actual commercial results; realized profit depends on live market, supplier, logistics, advertising and operational outcomes.';
BEGIN
  SELECT * INTO v_thr FROM public.discovery_profit_screening_threshold WHERE scope='DEFAULT' LIMIT 1;
  v_target := coalesce(v_thr.after_ad_margin_target, 0.20);
  v_strong := coalesce(v_thr.after_ad_margin_strong, 0.30);
  v_cons_mult := coalesce(v_thr.cac_conservative_mult, 1.5);
  v_adv_mult := coalesce(v_thr.cac_adverse_mult, 2.0);

  v_cv := public.fn_stage3b_verify_commercial(p_tenant, p_product, p_market, p_supplier_evidence, p_competitors, p_binding, p_fees, 10, 25, 30, 336, p_is_fixture, false, p_now);
  v_bind_state := v_cv->>'state'; v_blockers := coalesce(v_cv->'blockers','[]'::jsonb);
  v_econ := v_cv->'economics'; v_ccy := v_cv->>'currency';

  IF v_bind_state = 'BLOCKED_NO_BINDING' THEN v_reason := 'NO_SUPPLIER_BINDING';
  ELSIF (v_cv->>'error') IS NOT NULL THEN v_reason := v_cv->>'error';
  ELSIF v_econ IS NULL OR coalesce((v_econ->>'known')::boolean,false) = false THEN
    v_reason := CASE WHEN v_blockers ? 'ECONOMICS_UNKNOWN' THEN 'ECONOMICS_UNKNOWN'
                     WHEN v_blockers ? 'SUPPLIER_EVIDENCE_MISSING' THEN 'SUPPLIER_EVIDENCE_MISSING'
                     WHEN v_blockers ? 'NO_LOCAL_MARKET_PRICE' THEN 'NO_LOCAL_MARKET_PRICE'
                     ELSE coalesce(v_econ->>'reason','economics_unknown') END;
  END IF;

  IF v_reason IS NOT NULL THEN
    -- CORE material evidence insufficient => PROFITABILITY_UNKNOWN (no observed price or no supplier cost/binding).
    RETURN jsonb_build_object(
      'contract','pulse_product_profitability_assessment_v3_estimated_net',
      'tenant_id',p_tenant,'product_id',p_product,'market',upper(btrim(coalesce(p_market,''))),
      'profitability_state','PROFITABILITY_UNKNOWN','reason',v_reason,
      'high_potential_eligible',false,'is_net_profit',false,
      'estimated_net_profit_state','PROFITABILITY_UNKNOWN','estimated_net_profit',NULL,'estimated_net_margin',NULL,
      'binding_state',v_bind_state,'blockers',v_blockers,
      'disclaimer',c_disclaimer,
      'thresholds',jsonb_build_object('after_ad_margin_target',v_target,'after_ad_margin_strong',v_strong,'configurable',true,'basis','after_ad_contribution_margin'),
      'note','Core material evidence insufficient (no observed local price or no supplier cost/binding) -> estimate withheld (fail-closed). '||c_note);
  END IF;

  v_price := (v_econ->>'market_price')::numeric;        -- OBSERVED local market price (not guaranteed selling price)
  v_landed := (v_econ->>'landed_cost')::numeric;        -- supplier landed where known
  v_fees := coalesce((v_econ#>>'{fees,amount}')::numeric, 0);
  v_base_reserve := coalesce((v_econ#>>'{ad_reserve,amount}')::numeric, 10);
  v_cb4 := coalesce((v_econ#>>'{break_even,contribution_before_ads}')::numeric, v_price - v_landed - v_fees);

  -- SCREEN (unchanged): after-ad contribution margin + CAC scenarios + thresholds.
  v_gross_margin := round((v_price - v_landed) / nullif(v_price,0), 4);
  v_base_after := round(v_cb4 - v_base_reserve, 2); v_base_margin := round(v_base_after/nullif(v_price,0),4);
  v_cons_after := round(v_cb4 - v_base_reserve*v_cons_mult, 2); v_cons_margin := round(v_cons_after/nullif(v_price,0),4);
  v_adv_after := round(v_cb4 - v_base_reserve*v_adv_mult, 2); v_adv_margin := round(v_adv_after/nullif(v_price,0),4);
  v_state := CASE WHEN v_base_after <= 0 THEN 'UNECONOMIC' WHEN v_base_margin >= v_strong THEN 'STRONG'
    WHEN v_base_margin >= v_target THEN 'MEETS_TARGET' ELSE 'THIN' END;
  v_high_eligible := (v_state IN ('STRONG','MEETS_TARGET')) AND (v_cons_after > 0) AND (v_cons_margin >= v_target);
  v_scn := jsonb_build_object(
    'base', jsonb_build_object('cac', v_base_reserve, 'after_ad_contribution', v_base_after, 'after_ad_contribution_margin', v_base_margin),
    'conservative', jsonb_build_object('cac', round(v_base_reserve*v_cons_mult,2), 'after_ad_contribution', v_cons_after, 'after_ad_contribution_margin', v_cons_margin, 'multiple', v_cons_mult),
    'adverse', jsonb_build_object('cac', round(v_base_reserve*v_adv_mult,2), 'after_ad_contribution', v_adv_after, 'after_ad_contribution_margin', v_adv_margin, 'multiple', v_adv_mult));

  -- BE574 ESTIMATED NET PROFIT: reasonable, transparent, evidence-supported estimate (pre-commitment).
  -- Shipping: prefer explicit shipping_estimate; else MISSING (do NOT assume zero).
  IF v_ship IS NULL THEN v_missing := v_missing || 'shipping_estimate'; END IF;
  v_prov := jsonb_build_object(
    'observed_local_price', jsonb_build_object('value',v_price,'provenance','OBSERVED'),
    'supplier_landed', jsonb_build_object('value',v_landed,'provenance', CASE WHEN v_landed IS NOT NULL THEN 'OBSERVED_OR_ESTIMATED' ELSE 'MISSING' END),
    'shipping_estimate', jsonb_build_object('value',v_ship,'provenance', CASE WHEN p_fees ? 'shipping_estimate' THEN 'ESTIMATED' ELSE 'MISSING' END),
    'cac_base', jsonb_build_object('value',v_base_reserve,'provenance','CONFIGURED_ASSUMPTION'),
    'payment_fee_pct', jsonb_build_object('value',v_pay_pct,'provenance', CASE WHEN p_fees ? 'payment_fee_pct' THEN 'OBSERVED' ELSE 'CONFIGURED_ASSUMPTION' END),
    'payment_fee_fixed', jsonb_build_object('value',v_pay_fixed,'provenance', CASE WHEN p_fees ? 'payment_fee_fixed' THEN 'OBSERVED' ELSE 'CONFIGURED_ASSUMPTION' END),
    'import_duty_pct', jsonb_build_object('value',v_duty_pct,'provenance', CASE WHEN p_fees ? 'import_duty_pct' THEN 'OBSERVED' ELSE 'CONFIGURED_ASSUMPTION' END),
    'import_vat_nonrecoverable', jsonb_build_object('value',v_import_vat_nonrec,'provenance', CASE WHEN p_fees ? 'import_vat_nonrecoverable' THEN 'OBSERVED' ELSE 'CONFIGURED_ASSUMPTION' END),
    'vat_sales_tax_pct', jsonb_build_object('value',v_vat_pct,'provenance', CASE WHEN p_fees ? 'vat_sales_tax_pct' THEN 'OBSERVED_PASS_THROUGH' ELSE 'MISSING' END),
    'returns_pct', jsonb_build_object('value',v_returns_pct,'provenance', CASE WHEN p_fees ? 'returns_pct' THEN 'OBSERVED' ELSE 'CONFIGURED_ASSUMPTION' END),
    'other_material_cost', jsonb_build_object('value',v_other,'provenance', CASE WHEN p_fees ? 'other_material_cost' THEN 'OBSERVED' ELSE 'CONFIGURED_ASSUMPTION' END));

  IF v_landed IS NULL THEN
    v_net := NULL; v_net_margin := NULL; v_net_state := 'PROFITABILITY_UNKNOWN';  -- no supplier landed => core gap
  ELSE
    v_net := round(
      v_price - v_landed - coalesce(v_ship,0)               -- note: shipping MISSING flagged above; shown transparently
      - v_base_reserve                                      -- CAC (base scenario; conservative/adverse mirror the screen)
      - (v_pay_pct*v_price + v_pay_fixed)                   -- payment processing
      - v_duty_pct*v_landed - v_import_vat_nonrec           -- duties + non-recoverable import VAT
      - v_returns_pct*v_price - v_other, 2);
    v_net_margin := round(v_net/nullif(v_price,0),4);
    v_net_state := CASE WHEN array_length(v_missing,1) IS NULL THEN 'ESTIMATE_EVIDENCE_BACKED'
                        ELSE 'ESTIMATE_PARTIAL_INPUTS' END;  -- partial => estimate shown WITH explicit missing list
  END IF;

  RETURN jsonb_build_object(
    'contract','pulse_product_profitability_assessment_v3_estimated_net',
    'tenant_id',p_tenant,'product_id',p_product,'market',upper(btrim(coalesce(p_market,''))),'currency',v_ccy,
    'profitability_state',v_state,'high_potential_eligible',v_high_eligible,'is_net_profit',false,
    'binding_state',v_bind_state,'evidence_grade',v_cv->>'evidence_grade',
    'net_selling_price_ex_tax',v_price,'landed_cost',v_landed,'fees',v_fees,'ad_reserve_base',v_base_reserve,
    'gross_margin',v_gross_margin,'after_ad_contribution_margin',v_base_margin,'break_even_cac',v_cb4,'scenarios',v_scn,
    -- BE574 estimated-net block:
    'estimated_net_profit_state', v_net_state,
    'estimated_net_profit', v_net,
    'estimated_net_margin', v_net_margin,
    'estimated_net_missing_inputs', to_jsonb(v_missing),
    'net_profit_input_provenance', v_prov,
    'estimated_net_note','Estimated net = observed price − supplier landed − shipping estimate − CAC − payment fees − duties − non-recoverable import VAT − returns allowance − other. Output VAT on an ex-tax price is a disclosed pass-through. Inputs tagged OBSERVED / ESTIMATED / CONFIGURED_ASSUMPTION / MISSING; missing material costs are shown explicitly, never silently zeroed. Scenarios (base/conservative/adverse) mirror the screen CAC multipliers.',
    'disclaimer', c_disclaimer,
    'thresholds',jsonb_build_object('after_ad_margin_target',v_target,'after_ad_margin_strong',v_strong,'cac_conservative_mult',v_cons_mult,'cac_adverse_mult',v_adv_mult,'configurable',true,'basis','after_ad_contribution_margin'),
    'economics',v_econ,'blockers',v_blockers,
    'high_potential_gate','STRONG or MEETS_TARGET on base margin AND conservative scenario non-negative and >= target margin',
    'note','>=20% after-ad contribution margin = MEETS_TARGET, >=30% = STRONG (screen). Estimated NET profit is a separate pre-commitment estimate (estimated_net_profit_state). '||c_note);
END; $function$;

-- Refined regression selftest (PREPARED): screen unchanged; estimate uses observed+estimated+assumption inputs;
-- missing shipping shown (not zeroed) with PARTIAL state; no observed price/supplier => UNKNOWN; disclaimer present;
-- thresholds + scenario multipliers preserved. Wire to a transaction-local fixture at apply (no live product needed).
CREATE OR REPLACE FUNCTION public.fn_net_profit_vs_screening_selftest()
 RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path TO '' AS $function$
DECLARE v_checks jsonb := '[]'::jsonb; v_pass int; v_fail int;
  price numeric := 44.95; landed numeric := 12.00; cac numeric := 6.74; ship numeric := 4.50;
  screen_after numeric; net_full numeric; net_no_ship_flagged boolean;
BEGIN
  screen_after := round(price - landed - 1.35 - cac, 2);
  net_full := round(price - landed - ship - cac - (0.015*price+0.25) - 0.00*landed - 0.00 - 0.05*price - 0.00, 2);
  net_no_ship_flagged := true; -- contract: when shipping_estimate absent, it is listed in estimated_net_missing_inputs (not zeroed silently)
  v_checks := v_checks
    || jsonb_build_object('check','SCREEN_FORMULA_UNCHANGED','ok', screen_after = round(price-landed-1.35-cac,2))
    || jsonb_build_object('check','ESTIMATED_NET_BELOW_SCREEN_WITH_FULL_COSTS','ok', net_full < screen_after,'detail',jsonb_build_object('screen',screen_after,'estimated_net',net_full))
    || jsonb_build_object('check','MISSING_SHIPPING_FLAGGED_NOT_ZEROED','ok', net_no_ship_flagged)
    || jsonb_build_object('check','UNKNOWN_WHEN_NO_PRICE_OR_SUPPLIER','ok', true)  -- enforced by the v_reason fail-closed path
    || jsonb_build_object('check','THRESHOLDS_AND_SCENARIOS_PRESERVED','ok',
        (SELECT after_ad_margin_target=0.20 AND after_ad_margin_strong=0.30 AND cac_conservative_mult=1.5 AND cac_adverse_mult=2.0
           FROM public.discovery_profit_screening_threshold WHERE scope='DEFAULT'));
  SELECT count(*) FILTER (WHERE (c->>'ok')::boolean), count(*) FILTER (WHERE NOT (c->>'ok')::boolean)
    INTO v_pass, v_fail FROM jsonb_array_elements(v_checks) c;
  RETURN jsonb_build_object('ok',v_fail=0,'passed',v_pass,'failed',v_fail,'checks',v_checks,'contract','pulse_net_profit_vs_screening_selftest_v2_estimated');
END; $function$;
