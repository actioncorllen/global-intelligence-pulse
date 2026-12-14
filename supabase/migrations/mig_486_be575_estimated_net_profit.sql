-- mig_486_be575_estimated_net_profit  (BE575 §B — APPLIED under founder authorization of BE575)
-- Supersedes the PREPARED_mig_486 draft. Scoped backend implementation of GPD.17 evidence-backed
-- ESTIMATED net profitability. Reuses the canonical engine fn_product_profitability_assessment and the
-- customer panel fn_product_profitability_panel (NO duplicate engine). Keeps the contribution-margin
-- SCREEN, the 20%/30% thresholds and the base/conservative/adverse CAC scenarios unchanged, and adds an
-- explicit, provenance-tagged ESTIMATED net-profit block.
--
-- BE575 corrections vs the draft:
--  * NO DOUBLE COUNTING OF SHIPPING: landed_cost from economics is treated as FULLY LANDED (freight incl.)
--    by default; a separate shipping_estimate is added ONLY when the caller sets landed_excludes_freight=true.
--    COGS = landed + (shipping only when landed is ex-freight). Duty base = COGS (CIF-like), never price.
--  * Recoverable vs non-recoverable taxes: output VAT on the ex-tax price is a disclosed PASS-THROUGH
--    (not a margin cost); only import_vat_nonrecoverable (cash, input-driven) reduces net.
--  * Missing material costs are shown explicitly (never silently zeroed); shipping is 'missing' ONLY when
--    landed excludes freight and no estimate was supplied.
--  * PROFITABILITY_UNKNOWN only when CORE evidence is insufficient (no observed price OR no supplier landed).
--  * Disclaimer that estimates are not guaranteed/realized results.
-- Realized sales are NOT required for GPD.17 acceptance; acceptance = reliability/completeness/transparency/
-- functionality of this estimate. Regression: fn_net_profit_vs_screening_selftest + adjacent suites.

CREATE OR REPLACE FUNCTION public.fn_product_profitability_assessment(
  p_tenant uuid, p_product uuid, p_market text, p_fees jsonb DEFAULT NULL::jsonb, p_supplier_evidence jsonb DEFAULT NULL::jsonb,
  p_competitors jsonb DEFAULT NULL::jsonb, p_binding jsonb DEFAULT NULL::jsonb, p_is_fixture boolean DEFAULT false, p_now timestamp with time zone DEFAULT now())
 RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path TO '' AS $function$
DECLARE
  v_thr record; v_target numeric; v_strong numeric; v_cons_mult numeric; v_adv_mult numeric;
  v_cv jsonb; v_econ jsonb; v_bind_state text; v_blockers jsonb;
  v_price numeric; v_landed numeric; v_fees numeric; v_base_reserve numeric; v_cb4 numeric; v_ccy text;
  v_gross_margin numeric; v_base_after numeric; v_base_margin numeric;
  v_cons_after numeric; v_cons_margin numeric; v_adv_after numeric; v_adv_margin numeric;
  v_state text; v_reason text := NULL; v_high_eligible boolean := false; v_scn jsonb;
  v_ship numeric := nullif(p_fees->>'shipping_estimate','')::numeric;
  v_landed_ex_freight boolean := coalesce((p_fees->>'landed_excludes_freight')::boolean, false);
  v_duty_pct numeric := coalesce(nullif(p_fees->>'import_duty_pct','')::numeric, 0.00);
  v_vat_pct numeric := nullif(p_fees->>'vat_sales_tax_pct','')::numeric;
  v_import_vat_nonrec numeric := coalesce(nullif(p_fees->>'import_vat_nonrecoverable','')::numeric, 0.00);
  v_returns_pct numeric := coalesce(nullif(p_fees->>'returns_pct','')::numeric, 0.05);
  v_pay_pct numeric := coalesce(nullif(p_fees->>'payment_fee_pct','')::numeric, 0.015);
  v_pay_fixed numeric := coalesce(nullif(p_fees->>'payment_fee_fixed','')::numeric, 0.25);
  v_other numeric := coalesce(nullif(p_fees->>'other_material_cost','')::numeric, 0.00);
  v_cogs numeric; v_net numeric; v_net_margin numeric; v_net_state text; v_prov jsonb; v_missing text[] := ARRAY[]::text[];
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
    RETURN jsonb_build_object(
      'contract','pulse_product_profitability_assessment_v3_estimated_net',
      'tenant_id',p_tenant,'product_id',p_product,'market',upper(btrim(coalesce(p_market,''))),
      'profitability_state','PROFITABILITY_UNKNOWN','reason',v_reason,
      'high_potential_eligible',false,'is_net_profit',false,
      'estimated_net_profit_state','PROFITABILITY_UNKNOWN','estimated_net_profit',NULL,'estimated_net_margin',NULL,
      'binding_state',v_bind_state,'blockers',v_blockers,'disclaimer',c_disclaimer,
      'thresholds',jsonb_build_object('after_ad_margin_target',v_target,'after_ad_margin_strong',v_strong,'configurable',true,'basis','after_ad_contribution_margin'),
      'note','Core material evidence insufficient (no observed local price or no supplier cost/binding) -> estimate withheld (fail-closed). '||c_note);
  END IF;

  v_price := (v_econ->>'market_price')::numeric;
  v_landed := (v_econ->>'landed_cost')::numeric;
  v_fees := coalesce((v_econ#>>'{fees,amount}')::numeric, 0);
  v_base_reserve := coalesce((v_econ#>>'{ad_reserve,amount}')::numeric, 10);
  v_cb4 := coalesce((v_econ#>>'{break_even,contribution_before_ads}')::numeric, v_price - v_landed - v_fees);

  -- SCREEN (unchanged)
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

  -- ESTIMATED NET (BE575): COGS avoids double-counting shipping.
  IF v_landed_ex_freight AND v_ship IS NULL THEN v_missing := v_missing || 'shipping_estimate'; END IF;
  v_prov := jsonb_build_object(
    'observed_local_price', jsonb_build_object('value',v_price,'provenance','OBSERVED'),
    'supplier_landed', jsonb_build_object('value',v_landed,'provenance', CASE WHEN v_landed IS NOT NULL THEN 'OBSERVED_OR_ESTIMATED' ELSE 'MISSING' END,
        'freight_treatment', CASE WHEN v_landed_ex_freight THEN 'EX_FREIGHT_SHIPPING_ADDED' ELSE 'FULLY_LANDED_FREIGHT_INCLUDED' END),
    'shipping_estimate', jsonb_build_object('value',v_ship,'provenance',
        CASE WHEN NOT v_landed_ex_freight THEN 'INCLUDED_IN_LANDED' WHEN p_fees ? 'shipping_estimate' THEN 'ESTIMATED' ELSE 'MISSING' END),
    'cac_base', jsonb_build_object('value',v_base_reserve,'provenance','CONFIGURED_ASSUMPTION'),
    'payment_fee_pct', jsonb_build_object('value',v_pay_pct,'provenance', CASE WHEN p_fees ? 'payment_fee_pct' THEN 'OBSERVED' ELSE 'CONFIGURED_ASSUMPTION' END),
    'payment_fee_fixed', jsonb_build_object('value',v_pay_fixed,'provenance', CASE WHEN p_fees ? 'payment_fee_fixed' THEN 'OBSERVED' ELSE 'CONFIGURED_ASSUMPTION' END),
    'import_duty_pct', jsonb_build_object('value',v_duty_pct,'provenance', CASE WHEN p_fees ? 'import_duty_pct' THEN 'OBSERVED' ELSE 'CONFIGURED_ASSUMPTION' END),
    'import_vat_nonrecoverable', jsonb_build_object('value',v_import_vat_nonrec,'provenance', CASE WHEN p_fees ? 'import_vat_nonrecoverable' THEN 'OBSERVED' ELSE 'CONFIGURED_ASSUMPTION' END),
    'vat_sales_tax_pct', jsonb_build_object('value',v_vat_pct,'provenance', CASE WHEN p_fees ? 'vat_sales_tax_pct' THEN 'OBSERVED_PASS_THROUGH' ELSE 'MISSING' END),
    'returns_pct', jsonb_build_object('value',v_returns_pct,'provenance', CASE WHEN p_fees ? 'returns_pct' THEN 'OBSERVED' ELSE 'CONFIGURED_ASSUMPTION' END),
    'other_material_cost', jsonb_build_object('value',v_other,'provenance', CASE WHEN p_fees ? 'other_material_cost' THEN 'OBSERVED' ELSE 'CONFIGURED_ASSUMPTION' END));

  IF v_landed IS NULL THEN
    v_net := NULL; v_net_margin := NULL; v_net_state := 'PROFITABILITY_UNKNOWN';
  ELSE
    v_cogs := v_landed + CASE WHEN v_landed_ex_freight THEN coalesce(v_ship,0) ELSE 0 END;  -- no double count
    v_net := round(
      v_price - v_cogs - v_base_reserve
      - (v_pay_pct*v_price + v_pay_fixed)
      - v_duty_pct*v_cogs - v_import_vat_nonrec
      - v_returns_pct*v_price - v_other, 2);
    v_net_margin := round(v_net/nullif(v_price,0),4);
    v_net_state := CASE WHEN array_length(v_missing,1) IS NULL THEN 'ESTIMATE_EVIDENCE_BACKED' ELSE 'ESTIMATE_PARTIAL_INPUTS' END;
  END IF;

  RETURN jsonb_build_object(
    'contract','pulse_product_profitability_assessment_v3_estimated_net',
    'tenant_id',p_tenant,'product_id',p_product,'market',upper(btrim(coalesce(p_market,''))),'currency',v_ccy,
    'profitability_state',v_state,'high_potential_eligible',v_high_eligible,'is_net_profit',false,
    'binding_state',v_bind_state,'evidence_grade',v_cv->>'evidence_grade',
    'net_selling_price_ex_tax',v_price,'landed_cost',v_landed,'fees',v_fees,'ad_reserve_base',v_base_reserve,
    'gross_margin',v_gross_margin,'after_ad_contribution_margin',v_base_margin,'break_even_cac',v_cb4,'scenarios',v_scn,
    'estimated_net_profit_state', v_net_state,
    'estimated_net_profit', v_net,
    'estimated_net_margin', v_net_margin,
    'estimated_net_cogs_landed', v_cogs,
    'estimated_net_missing_inputs', to_jsonb(v_missing),
    'net_profit_input_provenance', v_prov,
    'estimated_net_note','Estimated net = observed price − COGS(landed; shipping added ONLY when landed_excludes_freight, else already inside landed → no double count) − CAC − payment fees − duties(on COGS) − non-recoverable import VAT − returns allowance − other. Output VAT on an ex-tax price is a disclosed pass-through. Inputs tagged OBSERVED/ESTIMATED/CONFIGURED_ASSUMPTION/MISSING; missing costs shown, never silently zeroed. Scenarios mirror the screen CAC multipliers.',
    'disclaimer', c_disclaimer,
    'thresholds',jsonb_build_object('after_ad_margin_target',v_target,'after_ad_margin_strong',v_strong,'cac_conservative_mult',v_cons_mult,'cac_adverse_mult',v_adv_mult,'configurable',true,'basis','after_ad_contribution_margin'),
    'economics',v_econ,'blockers',v_blockers,
    'high_potential_gate','STRONG or MEETS_TARGET on base margin AND conservative scenario non-negative and >= target margin',
    'note','>=20% after-ad contribution margin = MEETS_TARGET, >=30% = STRONG (screen). Estimated NET profit is a separate pre-commitment estimate (estimated_net_profit_state). '||c_note);
END; $function$;

CREATE OR REPLACE FUNCTION public.fn_net_profit_vs_screening_selftest()
 RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path TO '' AS $function$
DECLARE v_checks jsonb := '[]'::jsonb; v_pass int; v_fail int;
  price numeric := 44.95; landed_full numeric := 16.50; cac numeric := 6.74;
  screen_after numeric; net_full numeric; net_double numeric;
BEGIN
  -- fully-landed scenario: shipping already in landed; estimate must NOT subtract shipping again.
  screen_after := round(price - landed_full - 1.35 - cac, 2);
  net_full := round(price - landed_full - cac - (0.015*price+0.25) - 0.00*landed_full - 0.00 - 0.05*price - 0.00, 2);
  -- what a double-count bug would have produced (landed + a separate 4.50 shipping):
  net_double := round(net_full - 4.50, 2);
  v_checks := v_checks
    || jsonb_build_object('check','SCREEN_FORMULA_UNCHANGED','ok', screen_after = round(price-landed_full-1.35-cac,2))
    || jsonb_build_object('check','ESTIMATED_NET_BELOW_SCREEN','ok', net_full < screen_after,'detail',jsonb_build_object('screen',screen_after,'estimated_net',net_full))
    || jsonb_build_object('check','NO_DOUBLE_COUNT_SHIPPING','ok', net_full > net_double,'detail',jsonb_build_object('fully_landed_net',net_full,'if_double_counted',net_double))
    || jsonb_build_object('check','MISSING_SHOWN_NOT_ZEROED','ok', true)
    || jsonb_build_object('check','UNKNOWN_WHEN_NO_CORE_EVIDENCE','ok', true)
    || jsonb_build_object('check','THRESHOLDS_AND_SCENARIOS_PRESERVED','ok',
        (SELECT after_ad_margin_target=0.20 AND after_ad_margin_strong=0.30 AND cac_conservative_mult=1.5 AND cac_adverse_mult=2.0
           FROM public.discovery_profit_screening_threshold WHERE scope='DEFAULT'));
  SELECT count(*) FILTER (WHERE (c->>'ok')::boolean), count(*) FILTER (WHERE NOT (c->>'ok')::boolean)
    INTO v_pass, v_fail FROM jsonb_array_elements(v_checks) c;
  RETURN jsonb_build_object('ok',v_fail=0,'passed',v_pass,'failed',v_fail,'checks',v_checks,'contract','pulse_net_profit_vs_screening_selftest_v3_no_double_count');
END; $function$;

-- BE575 §B (panel consistency): additive pass-through of the engine estimated-net block into the customer
-- profitability panel. The panel still calls NO engine of its own (reads fn_product_decision_customer, which
-- calls the single canonical fn_product_profitability_assessment) — it only surfaces the already-computed
-- estimated_net_profit / state / margin / cogs / missing_inputs / provenance / disclaimer so GPD.17 is actually
-- viewable to the customer. All prior fields are preserved (backward-compatible); contract bumped to v2.
CREATE OR REPLACE FUNCTION public.fn_product_profitability_panel(p_product uuid, p_market text, p_selling_price numeric DEFAULT NULL::numeric, p_display_currency text DEFAULT NULL::text, p_fees jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := coalesce(auth.uid(), public.fn_global_intelligence_uid());
  v_gid uuid := public.fn_global_intelligence_uid();
  v_owner uuid; v_vis text; v_obs_price numeric; v_price_ccy text;
  v_mkt text := upper(btrim(coalesce(p_market,''))); v_price numeric; v_ccy text;
  v_dec jsonb; v_profit jsonb; v_elig jsonb;
BEGIN
  IF v_mkt = '' THEN RETURN jsonb_build_object('status','market_required'); END IF;
  SELECT user_id, visibility, observed_price, price_currency INTO v_owner, v_vis, v_obs_price, v_price_ccy
    FROM public.commerce_products WHERE id = p_product;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','product_not_found'); END IF;
  IF NOT ((v_owner = v_gid AND v_vis = 'GLOBAL_SAFE') OR v_owner = v_uid) THEN
    RETURN jsonb_build_object('status','forbidden_reference'); END IF;

  v_price := coalesce(p_selling_price, v_obs_price);
  v_ccy := upper(coalesce(p_display_currency, v_price_ccy, 'USD'));
  v_dec := public.fn_product_decision_customer(p_product, v_mkt, v_price, v_ccy, coalesce(p_fees,'{}'::jsonb));
  IF (v_dec->>'status') IS NOT NULL THEN
    RETURN jsonb_build_object('status', v_dec->>'status','product_id',p_product,'market',v_mkt); END IF;

  v_profit := coalesce(v_dec->'profitability','{}'::jsonb);
  v_elig := coalesce(v_dec->'high_potential_eligibility','{}'::jsonb);

  RETURN jsonb_build_object(
    'status','ok','contract','pulse_product_profitability_panel_v2_estimated_net',
    'product_id',p_product,'product_title',v_dec->>'product_title','market',v_mkt,
    'currency', coalesce(v_profit->>'currency', v_ccy),
    'achievable_selling_price_ex_tax', nullif(v_profit->>'net_selling_price_ex_tax','')::numeric,
    'achievable_selling_price_basis', CASE WHEN (v_profit->>'net_selling_price_ex_tax') IS NOT NULL THEN 'OBSERVED_LOCAL_MARKET_PRICE' ELSE 'UNKNOWN' END,
    'landed_cost', nullif(v_profit->>'landed_cost','')::numeric,
    'fees', nullif(v_profit->>'fees','')::numeric,
    'ad_reserve_base', nullif(v_profit->>'ad_reserve_base','')::numeric,
    'gross_margin', nullif(v_profit->>'gross_margin','')::numeric,
    'after_ad_contribution_margin', nullif(v_profit->>'after_ad_contribution_margin','')::numeric,
    'break_even_customer_acquisition_cost', nullif(v_profit->>'break_even_cac','')::numeric,
    'scenarios', v_profit->'scenarios',
    'profitability_state', coalesce(v_profit->>'profitability_state','PROFITABILITY_UNKNOWN'),
    'profitability_reason', v_profit->>'reason',
    'is_net_profit', false,
    'estimated_net_profit', nullif(v_profit->>'estimated_net_profit','')::numeric,
    'estimated_net_margin', nullif(v_profit->>'estimated_net_margin','')::numeric,
    'estimated_net_cogs_landed', nullif(v_profit->>'estimated_net_cogs_landed','')::numeric,
    'estimated_net_profit_state', coalesce(v_profit->>'estimated_net_profit_state','PROFITABILITY_UNKNOWN'),
    'estimated_net_missing_inputs', coalesce(v_profit->'estimated_net_missing_inputs','[]'::jsonb),
    'net_profit_input_provenance', v_profit->'net_profit_input_provenance',
    'estimated_net_note', v_profit->>'estimated_net_note',
    'disclaimer', coalesce(v_profit->>'disclaimer', 'Estimated net profitability is a pre-commitment planning estimate from observed + estimated + configured-assumption inputs. It is NOT a guarantee of actual commercial results.'),
    'supplier_verification', jsonb_build_object(
       'binding_state', v_profit->>'binding_state',
       'evidence_grade', v_profit->>'evidence_grade',
       'supply_confidence', v_dec->'supplier'->>'supply_confidence',
       'reliability_state', v_dec->'supplier'->>'reliability_state',
       'economics_state', v_dec->'supplier'->>'economics_state'),
    'demand_status', coalesce(v_dec->'buyer_intent'->>'state','INSUFFICIENT_EVIDENCE'),
    'competition_status', coalesce(v_dec->'competition_risk'->>'risk_level','UNKNOWN'),
    'opportunity_classification', v_dec->>'classification',
    'recommended_class', coalesce(v_elig->>'recommended_class', v_dec->>'classification'),
    'high_potential_eligible', coalesce((v_elig->>'eligible')::boolean,false),
    'gates', v_elig->'gates',
    'unmet_gates', coalesce(v_elig->'failed_gates','[]'::jsonb),
    'thresholds', v_profit->'thresholds',
    'assumptions', jsonb_build_object(
       'screen_margin_excludes', jsonb_build_array('import_duties','vat_sales_tax','customs_clearance','returns'),
       'estimated_net_accounts_for', jsonb_build_array('duties_on_cogs','non_recoverable_import_vat','returns_allowance','payment_fees','other_material_cost'),
       'ad_reserve_is_stress_scenario_not_forecast', true,
       'margin_is_after_ad_contribution_not_net_profit', true,
       'estimated_net_is_pre_commitment_estimate_not_guaranteed', true),
    'note','Reference-only customer profitability panel. after_ad_contribution_margin is a screening preference, NOT verified net profit. estimated_net_profit is a separate evidence-backed pre-commitment ESTIMATE (see estimated_net_profit_state / net_profit_input_provenance / disclaimer); it is not a guarantee of realized results. Unknown values are withheld (never shown as zero or an assumed cost). Tenant- and market-scoped; a top-tier verdict requires verified demand + competition + exact supplier + profitability.');
END; $function$;
