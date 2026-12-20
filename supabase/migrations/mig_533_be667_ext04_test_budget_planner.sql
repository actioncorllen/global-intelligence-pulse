-- mig_533_be667_ext04_test_budget_planner.sql
-- BE667 Package E — EXT.04 Product Test Budget Planner (backend, planning-only).
--
-- Extends the shared Package C economics core/simulator (fn_profitability_simulator ->
-- fn_profit_scenario_model) with a HYPOTHETICAL commercial-testing budget overlay. It does NOT
-- build a parallel economics engine: per-unit contribution, max affordable CAC and break-even come
-- from the reused simulator's hypothetical model; the planner only arranges test-budget line items,
-- break-even orders, estimated orders and adverse exposure on top.
--
-- Honesty / safeguards:
--   * Does NOT invent conversion rates, supplier prices or advertising performance. Every performance
--     input (CAC, conversion, sessions) comes from the caller's assumptions or the reused economics;
--     when absent, the dependent figure is NULL / UNSPECIFIED, never fabricated.
--   * Hypothetical test plans are kept separate from verified evidence (verified figures from the
--     simulator remain authoritative). Writes nothing; promotes nothing.
--   * A hypothetical affordable budget authorises NOTHING: no advertising, purchasing, storefront
--     publishing or paid research. Founder-only store creation / ad execution preserved.
--   * low / standard / expanded scenarios scale the discretionary BUDGET SIZE (ad budget, sample &
--     sourcing units) via configurable multipliers — a planning choice, never a performance claim.
--
-- Contracts: pulse_test_budget_model_v1 (pure core), pulse_test_budget_planner_v1 (reader)

-- ---------------------------------------------------------------------------
-- Pure test-budget model (no table access)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_test_budget_model(p_in jsonb)
RETURNS jsonb
LANGUAGE plpgsql
IMMUTABLE
SET search_path TO ''
AS $fn$
DECLARE
  -- economics basis (from reused simulator hypothetical model)
  v_valid boolean := coalesce((p_in->>'econ_valid')::boolean,false);
  v_contrib_before_ad numeric := nullif(btrim(p_in->>'contribution_before_ad'),'')::numeric;
  v_base_cac numeric := nullif(btrim(p_in->>'base_cac'),'')::numeric;
  v_adverse_cac numeric := nullif(btrim(p_in->>'adverse_cac'),'')::numeric;
  v_max_cac_be numeric := nullif(btrim(p_in->>'max_cac_breakeven'),'')::numeric;
  v_max_cac_t numeric := nullif(btrim(p_in->>'max_cac_target'),'')::numeric;
  v_landed numeric := nullif(btrim(p_in->>'landed_per_unit'),'')::numeric;
  v_ccy text := coalesce(p_in->>'currency','USD');
  v_fulfil numeric := nullif(btrim(p_in->>'fulfilment_per_order'),'')::numeric;
  v_returns_pct numeric := coalesce(nullif(btrim(p_in->>'returns_pct'),'')::numeric, 0.05);
  v_refund numeric := nullif(btrim(p_in->>'refund_per_return'),'')::numeric;
  -- test assumptions (this scenario)
  v_label text := coalesce(p_in->>'scenario_label','standard');
  v_sample_u numeric := coalesce(nullif(btrim(p_in->>'sample_units'),'')::numeric, 0);
  v_sample_c numeric := nullif(btrim(p_in->>'sample_unit_cost'),'')::numeric;
  v_src_u numeric := coalesce(nullif(btrim(p_in->>'sourcing_units'),'')::numeric, 0);
  v_src_c numeric := nullif(btrim(p_in->>'sourcing_unit_cost'),'')::numeric;
  v_store numeric := coalesce(nullif(btrim(p_in->>'storefront_cost'),'')::numeric, 0);
  v_creative numeric := coalesce(nullif(btrim(p_in->>'creative_cost'),'')::numeric, 0);
  v_ad numeric := coalesce(nullif(btrim(p_in->>'ad_test_budget'),'')::numeric, 0);
  v_other numeric := coalesce(nullif(btrim(p_in->>'other_opex'),'')::numeric, 0);
  v_assumed_cac numeric := nullif(btrim(p_in->>'assumed_cac'),'')::numeric;
  v_conv numeric := nullif(btrim(p_in->>'assumed_conversion_rate'),'')::numeric;
  v_sessions numeric := nullif(btrim(p_in->>'assumed_sessions'),'')::numeric;
  -- derived
  v_sample_unit numeric; v_src_unit numeric;
  v_sample_exp numeric; v_src_exp numeric; v_store_creative numeric;
  v_est_orders numeric; v_orders_basis text;
  v_eff_cac numeric;
  v_fulfil_exp numeric; v_returns_cont numeric;
  v_non_ad_fixed numeric; v_total numeric;
  v_per_order_after_ad numeric; v_be_orders numeric; v_be_state text;
  v_adv_per_order numeric; v_adv_be_orders numeric; v_adv_state text;
  v_flags text[] := '{}';
BEGIN
  -- unit cost basis for sample / sourcing (reused landed cost, or explicit override)
  v_sample_unit := coalesce(v_sample_c, v_landed);
  v_src_unit := coalesce(v_src_c, v_landed);
  IF v_sample_u > 0 AND v_sample_unit IS NULL THEN v_flags := array_append(v_flags,'sample_unit_cost_unknown'); END IF;
  IF v_src_u > 0 AND v_src_unit IS NULL THEN v_flags := array_append(v_flags,'sourcing_unit_cost_unknown'); END IF;

  v_sample_exp := CASE WHEN v_sample_u > 0 AND v_sample_unit IS NOT NULL THEN round(v_sample_u * v_sample_unit,2) ELSE 0 END;
  v_src_exp := CASE WHEN v_src_u > 0 AND v_src_unit IS NOT NULL THEN round(v_src_u * v_src_unit,2) ELSE 0 END;
  v_store_creative := round(v_store + v_creative,2);

  -- estimated orders (ONLY from supplied assumptions; never invented)
  IF v_assumed_cac IS NOT NULL AND v_assumed_cac > 0 AND v_ad > 0 THEN
    v_est_orders := floor(v_ad / v_assumed_cac); v_orders_basis := 'ad_budget_div_assumed_cac';
  ELSIF v_conv IS NOT NULL AND v_conv > 0 AND v_sessions IS NOT NULL AND v_sessions > 0 THEN
    v_est_orders := floor(v_sessions * v_conv); v_orders_basis := 'sessions_times_conversion_rate';
  ELSE
    v_est_orders := NULL; v_orders_basis := 'UNSPECIFIED_NO_ASSUMPTION';
    v_flags := array_append(v_flags,'estimated_orders_unspecified');
  END IF;

  -- effective per-order CAC used for break-even (assumed, else implied by budget/orders, else reused base)
  v_eff_cac := coalesce(
    v_assumed_cac,
    CASE WHEN v_est_orders IS NOT NULL AND v_est_orders > 0 AND v_ad > 0 THEN round(v_ad / v_est_orders,2) END,
    v_base_cac);

  v_fulfil_exp := CASE WHEN v_est_orders IS NOT NULL AND v_fulfil IS NOT NULL THEN round(v_est_orders * v_fulfil,2) ELSE NULL END;
  IF v_est_orders IS NOT NULL AND v_fulfil IS NULL THEN v_flags := array_append(v_flags,'fulfilment_per_order_unspecified'); END IF;

  v_returns_cont := CASE WHEN v_est_orders IS NOT NULL
                         THEN round(v_est_orders * v_returns_pct * coalesce(v_refund, coalesce(v_landed,0) + coalesce(v_fulfil,0)),2)
                         ELSE NULL END;

  v_non_ad_fixed := round(v_sample_exp + v_src_exp + v_store_creative + v_other,2);
  v_total := round(v_non_ad_fixed + v_ad + coalesce(v_fulfil_exp,0) + coalesce(v_returns_cont,0),2);

  -- break-even orders: how many orders' after-ad contribution recover the non-ad fixed test cost
  IF v_valid AND v_contrib_before_ad IS NOT NULL AND v_eff_cac IS NOT NULL THEN
    v_per_order_after_ad := round(v_contrib_before_ad - v_eff_cac,2);
    IF v_per_order_after_ad > 0 THEN
      v_be_orders := ceil(v_non_ad_fixed / v_per_order_after_ad); v_be_state := 'COMPUTED';
    ELSE
      v_be_orders := NULL; v_be_state := 'UNACHIEVABLE_AT_CAC';
      v_flags := array_append(v_flags,'break_even_unachievable_at_cac');
    END IF;
  ELSE
    v_per_order_after_ad := NULL; v_be_orders := NULL; v_be_state := 'ECONOMICS_UNKNOWN';
    v_flags := array_append(v_flags,'economics_unknown');
  END IF;

  -- adverse exposure
  IF v_valid AND v_contrib_before_ad IS NOT NULL AND v_adverse_cac IS NOT NULL THEN
    v_adv_per_order := round(v_contrib_before_ad - v_adverse_cac,2);
    IF v_adv_per_order > 0 THEN v_adv_be_orders := ceil(v_non_ad_fixed / v_adv_per_order); v_adv_state := 'COMPUTED';
    ELSE v_adv_be_orders := NULL; v_adv_state := 'UNACHIEVABLE_AT_ADVERSE_CAC'; END IF;
  ELSE
    v_adv_per_order := NULL; v_adv_be_orders := NULL; v_adv_state := 'ECONOMICS_UNKNOWN';
  END IF;

  RETURN jsonb_build_object(
    'contract','pulse_test_budget_model_v1',
    'scenario_label', v_label,
    'currency', v_ccy,
    'budget_breakdown', jsonb_build_object(
      'product_sample_expenditure', v_sample_exp,
      'initial_sourcing_inventory_expenditure', v_src_exp,
      'storefront_and_creative', v_store_creative,
      'advertising_test_budget', v_ad,
      'expected_fulfilment_expenditure', v_fulfil_exp,
      'returns_refund_contingency', v_returns_cont,
      'other_operational_expenses', v_other,
      'non_ad_fixed_subtotal', v_non_ad_fixed,
      'total_initial_test_budget', v_total),
    'orders', jsonb_build_object(
      'estimated_orders', v_est_orders,
      'estimated_orders_basis', v_orders_basis,
      'effective_cac_used', v_eff_cac,
      'break_even_order_requirement', v_be_orders,
      'break_even_state', v_be_state,
      'per_order_after_ad_contribution', v_per_order_after_ad),
    'max_affordable_cac', jsonb_build_object(
      'break_even', v_max_cac_be,
      'at_target_margin', v_max_cac_t,
      'note','max affordable CAC comes from the reused economics model (contribution-before-ad / target-margin)'),
    'adverse_exposure', jsonb_build_object(
      'worst_case_loss', v_total,
      'worst_case_basis','full initial test budget at risk if zero orders are won (hypothetical)',
      'sunk_non_recoverable', round(v_store_creative + v_ad + v_other,2),
      'adverse_cac', v_adverse_cac,
      'adverse_per_order_after_ad_contribution', v_adv_per_order,
      'adverse_break_even_orders', v_adv_be_orders,
      'adverse_break_even_state', v_adv_state),
    'flags', to_jsonb(v_flags),
    'provenance','HYPOTHETICAL_USER_ENTERED',
    'invariants', jsonb_build_object(
      'no_invented_conversion_cac_or_supplier_prices', true,
      'unspecified_inputs_stay_null_not_fabricated', true,
      'reuses_package_c_economics_core', true)
  );
END;
$fn$;

COMMENT ON FUNCTION public.fn_test_budget_model(jsonb) IS
  'BE667 EXT.04 pure test-budget core (pulse_test_budget_model_v1). IMMUTABLE, no table access. Arranges '
  'test-budget line items, break-even orders, estimated orders (only from supplied CAC/conversion '
  'assumptions) and adverse exposure over reused Package C economics figures. Never invents performance '
  'numbers; unspecified inputs stay NULL.';

REVOKE ALL ON FUNCTION public.fn_test_budget_model(jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_test_budget_model(jsonb) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Reader: reuses the EXT.08 simulator for economics basis (service_role only)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_product_test_budget_planner(
  p_tenant uuid,
  p_product uuid,
  p_market text,
  p_assumptions jsonb DEFAULT '{}'::jsonb,
  p_now timestamptz DEFAULT now()
) RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE
  v_c text := upper(nullif(btrim(coalesce(p_market,'')),''));
  v_econ jsonb := coalesce(p_assumptions->'economics','{}'::jsonb);
  v_test jsonb := coalesce(p_assumptions->'test','{}'::jsonb);
  v_mult jsonb := coalesce(p_assumptions->'scenario_multipliers',
                           jsonb_build_object('low',0.5,'standard',1.0,'expanded',2.0));
  v_sim jsonb; v_hyp jsonb;
  v_valid boolean := false;
  v_contrib_before_ad numeric; v_base_cac numeric; v_adverse_cac numeric;
  v_max_cac_be numeric; v_max_cac_t numeric; v_landed numeric; v_ccy text;
  v_fulfil numeric; v_returns_pct numeric;
  v_scenarios jsonb := '{}'::jsonb;
  s text; v_m numeric; v_in jsonb; v_row jsonb;
BEGIN
  IF p_tenant IS NULL OR p_product IS NULL OR v_c IS NULL THEN
    RETURN jsonb_build_object('contract','pulse_test_budget_planner_v1','status','invalid',
      'reason','missing_tenant_product_or_market');
  END IF;

  -- REUSE EXT.08 simulator (tenant-isolated; verified vs hypothetical; writes nothing)
  v_sim := public.fn_profitability_simulator(p_tenant, p_product, v_c, v_econ);
  v_hyp := v_sim->'hypothetical';
  v_valid := coalesce(v_hyp->>'valid','false')='true' AND coalesce(v_hyp->>'state','')='COMPUTED';

  IF v_valid THEN
    v_contrib_before_ad := nullif(v_hyp#>>'{break_even,break_even_cac}','')::numeric;  -- contribution before ad = max CAC to break even
    v_base_cac := nullif(v_hyp#>>'{scenarios,base,cac}','')::numeric;
    v_adverse_cac := nullif(v_hyp#>>'{scenarios,adverse,cac}','')::numeric;
    v_max_cac_be := nullif(v_hyp#>>'{break_even,break_even_cac}','')::numeric;
    v_max_cac_t := nullif(v_hyp#>>'{break_even,max_cac_at_target_margin}','')::numeric;
    v_landed := nullif(v_hyp->>'cogs_landed','')::numeric;
    v_ccy := coalesce(v_hyp->>'display_currency', v_econ->>'display_currency', 'USD');
  ELSE
    v_ccy := coalesce(v_econ->>'display_currency','USD');
  END IF;

  -- fulfilment per order + returns pct (from assumptions, else reused economics; else NULL/default)
  v_fulfil := coalesce(nullif(btrim(v_test->>'fulfilment_per_order'),'')::numeric,
                       CASE WHEN (v_econ ? 'shipping') THEN coalesce(nullif(btrim(v_econ->>'shipping'),'')::numeric,0)
                                 + coalesce(nullif(btrim(v_econ->>'packaging'),'')::numeric,0) END);
  v_returns_pct := coalesce(nullif(btrim(v_test->>'returns_pct'),'')::numeric,
                            nullif(btrim(v_econ->>'returns_pct'),'')::numeric, 0.05);

  -- build low / standard / expanded by scaling discretionary budget size (not performance)
  FOREACH s IN ARRAY ARRAY['low','standard','expanded'] LOOP
    v_m := coalesce(nullif(btrim(v_mult->>s),'')::numeric, CASE s WHEN 'low' THEN 0.5 WHEN 'expanded' THEN 2.0 ELSE 1.0 END);
    v_in := jsonb_build_object(
      'scenario_label', s,
      'econ_valid', v_valid,
      'contribution_before_ad', v_contrib_before_ad,
      'base_cac', v_base_cac,
      'adverse_cac', v_adverse_cac,
      'max_cac_breakeven', v_max_cac_be,
      'max_cac_target', v_max_cac_t,
      'landed_per_unit', v_landed,
      'currency', v_ccy,
      'fulfilment_per_order', v_fulfil,
      'returns_pct', v_returns_pct,
      'refund_per_return', v_test->'refund_per_return',
      -- discretionary budget inputs scaled by scenario multiplier
      'sample_units', round(coalesce(nullif(btrim(v_test->>'sample_units'),'')::numeric,0) * v_m),
      'sample_unit_cost', v_test->'sample_unit_cost',
      'sourcing_units', round(coalesce(nullif(btrim(v_test->>'sourcing_units'),'')::numeric,0) * v_m),
      'sourcing_unit_cost', v_test->'sourcing_unit_cost',
      'storefront_cost', v_test->'storefront_cost',
      'creative_cost', v_test->'creative_cost',
      'ad_test_budget', round(coalesce(nullif(btrim(v_test->>'ad_test_budget'),'')::numeric,0) * v_m, 2),
      'other_opex', v_test->'other_opex',
      -- performance assumptions applied uniformly (NOT scaled, NOT invented)
      'assumed_cac', v_test->'assumed_cac',
      'assumed_conversion_rate', v_test->'assumed_conversion_rate',
      'assumed_sessions', v_test->'assumed_sessions'
    );
    v_row := public.fn_test_budget_model(v_in) || jsonb_build_object('budget_size_multiplier', v_m);
    v_scenarios := v_scenarios || jsonb_build_object(s, v_row);
  END LOOP;

  RETURN jsonb_build_object(
    'contract','pulse_test_budget_planner_v1',
    'status','ok',
    'tenant_id', p_tenant,
    'product_id', p_product,
    'market', v_c,
    'currency', v_ccy,
    'reused_simulator','fn_profitability_simulator (pulse_profit_simulator_v1)',
    'economics_basis', jsonb_build_object(
      'hypothetical_valid', v_valid,
      'contribution_before_ad_per_order', v_contrib_before_ad,
      'base_cac', v_base_cac,
      'max_affordable_cac_breakeven', v_max_cac_be,
      'max_affordable_cac_target', v_max_cac_t,
      'verified_profitability_state', v_sim#>>'{verified,profitability_state}',
      'verified_stage5', v_sim#>>'{verified,stage5_classification}',
      'note','Economics come from the reused simulator hypothetical model; verified figures stay authoritative and are unchanged.'),
    'scenarios', v_scenarios,
    'separation', jsonb_build_object(
      'hypothetical_is_planning_only', true,
      'verified_is_authoritative', true,
      'test_plan_separate_from_verified_evidence', true,
      'hypothetical_never_satisfies_commercial_acceptance', true),
    'authorizations', jsonb_build_object(
      'authorizes_advertising', false,
      'authorizes_purchasing', false,
      'authorizes_storefront_publishing', false,
      'authorizes_paid_research', false,
      'founder_only_store_and_ad_execution_preserved', true,
      'writes_verified_evidence', false,
      'auto_promotion', false,
      'note','A hypothetical affordable testing budget authorises no expenditure or publishing; it is a planning artefact only.'),
    'invariants', jsonb_build_object(
      'reuses_package_c_economics_and_simulator', true,
      'no_parallel_economics_engine', true,
      'no_invented_conversion_cac_or_supplier_prices', true,
      'country_isolated', true,
      'reader_only_no_scoring_change', true),
    'country_isolated', true,
    'evaluated_at', p_now
  );
END;
$fn$;

COMMENT ON FUNCTION public.fn_product_test_budget_planner(uuid,uuid,text,jsonb,timestamptz) IS
  'BE667 EXT.04 reader (pulse_test_budget_planner_v1). Reuses fn_profitability_simulator for the economics '
  'basis and overlays hypothetical low/standard/expanded test budgets via fn_test_budget_model. No invented '
  'performance numbers; hypothetical kept separate from verified; authorises no expenditure/publishing; '
  'tenant- and country-isolated; service_role only; reader-only.';

REVOKE ALL ON FUNCTION public.fn_product_test_budget_planner(uuid,uuid,text,jsonb,timestamptz) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_product_test_budget_planner(uuid,uuid,text,jsonb,timestamptz) TO service_role;
