-- BE665 Package C — Profitability Intelligence (LEAN.05 / LEAN.06 / EXT.08)
-- mig_524: shared scenario/break-even math CORE + LEAN.05/06 verified wrapper
--          + additive Package-B (BE664) Stage-5 profitability classification.
--
-- REUSE-FIRST / NO DUPLICATE ENGINE:
--  * The canonical fn_product_profitability_assessment (pulse_product_profitability_assessment_v3_estimated_net)
--    is NOT modified. It stays the single source of the verified net/screen numbers and the
--    production-gate input. Its estimated-net formula is MIRRORED exactly by the core below and
--    guarded by a consistency self-test (mig_526) so there is ONE definition of the arithmetic.
--  * fn_profit_scenario_model is a PURE (IMMUTABLE) arithmetic core. LEAN.05 (fn_profit_scenarios),
--    LEAN.06 (break-even/ROAS/sensitivity, inside the core) and EXT.08 (mig_525 simulator) all call it.
--    No parallel scoring system; no canonical scoring change.
--  * Adds only the genuinely missing capabilities: OPTIMISTIC scenario (4th), max-CAC-at-target,
--    break-even & target ROAS, break-even/target min viable price, ad/supplier/shipping sensitivity,
--    operating-overhead -> estimated net OPERATING profit, and the USER_ENTERED provenance class.
--
-- $0 provider / $0 Lovable. No canonical scoring change. GOLD 11/22 preserved.

-- =====================================================================================
-- CORE: fn_profit_scenario_model(p_inputs jsonb) -> jsonb   (PURE, IMMUTABLE)
-- =====================================================================================
-- Canonical net formula mirrored (see fn_product_profitability_assessment):
--   cogs      = landed + (shipping WHEN landed_excludes_freight ELSE 0)          [no double count]
--   est_net   = price - cogs - cac_base
--               - (payment_fee_pct*price + payment_fee_fixed)
--               - import_duty_pct*cogs - import_vat_nonrecoverable
--               - returns_pct*price - other
-- Contribution (screen, after-ad) mirrors fn_economics_breakeven + canonical after_ad:
--   cb4       = price - landed - payment_fee_pct*price - platform_fee_pct*price
--               - payment_fixed_screen - other_variable_screen           (contribution before ads)
--   contribution_profit = cb4 - cac_base
-- NEW operating line (LEAN.05): est_net_operating = est_net - packaging - platform_fee_pct*price
--                                                   - coalesce(overhead,0)   [each itemised + flagged]
CREATE OR REPLACE FUNCTION public.fn_profit_scenario_model(p_inputs jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO ''
AS $function$
DECLARE
  v_ccy text := upper(coalesce(nullif(btrim(p_inputs->>'display_currency'),''),'USD'));
  -- core numeric inputs (defaults mirror the canonical engine)
  v_price   numeric := nullif(btrim(p_inputs->>'price'),'')::numeric;
  v_landed  numeric := nullif(btrim(p_inputs->>'landed'),'')::numeric;
  v_ex_freight boolean := coalesce((p_inputs->>'landed_excludes_freight')::boolean, false);
  v_ship    numeric := nullif(btrim(p_inputs->>'shipping'),'')::numeric;
  v_pay_pct numeric := coalesce(nullif(btrim(p_inputs->>'payment_fee_pct'),'')::numeric, 0.015);
  v_pay_fixed numeric := coalesce(nullif(btrim(p_inputs->>'payment_fee_fixed'),'')::numeric, 0.25);
  v_plat_pct numeric := coalesce(nullif(btrim(p_inputs->>'platform_fee_pct'),'')::numeric, 0.00);
  v_duty_pct numeric := coalesce(nullif(btrim(p_inputs->>'import_duty_pct'),'')::numeric, 0.00);
  v_import_vat numeric := coalesce(nullif(btrim(p_inputs->>'import_vat_nonrecoverable'),'')::numeric, 0.00);
  v_vat_pct numeric := nullif(btrim(p_inputs->>'vat_sales_tax_pct'),'')::numeric;
  v_returns_pct numeric := coalesce(nullif(btrim(p_inputs->>'returns_pct'),'')::numeric, 0.05);
  v_packaging numeric := nullif(btrim(p_inputs->>'packaging'),'')::numeric;      -- may be NULL (missing)
  v_other   numeric := coalesce(nullif(btrim(p_inputs->>'other'),'')::numeric, 0.00);
  v_cac     numeric := coalesce(nullif(btrim(p_inputs->>'cac_base'),'')::numeric, 10);
  v_overhead numeric := nullif(btrim(p_inputs->>'overhead'),'')::numeric;        -- may be NULL (unallocated)
  v_target  numeric := coalesce(nullif(btrim(p_inputs->>'target_margin'),'')::numeric, 0.20);
  v_strong  numeric := coalesce(nullif(btrim(p_inputs->>'strong_margin'),'')::numeric, 0.30);
  v_m_opt   numeric := coalesce(nullif(btrim(p_inputs->>'cac_optimistic_mult'),'')::numeric, 0.5);
  v_m_cons  numeric := coalesce(nullif(btrim(p_inputs->>'cac_conservative_mult'),'')::numeric, 1.5);
  v_m_adv   numeric := coalesce(nullif(btrim(p_inputs->>'cac_adverse_mult'),'')::numeric, 2.0);
  v_prov    jsonb := coalesce(p_inputs->'provenance','{}'::jsonb);

  v_cogs numeric; v_cb4 numeric; v_net numeric; v_net_before_ad numeric;
  v_contribution numeric; v_contribution_margin numeric; v_net_margin numeric;
  v_pkg_eff numeric; v_oh_eff numeric; v_net_op numeric; v_net_op_margin numeric;
  v_var_rate numeric;             -- fraction of price consumed by pct-variable costs (contribution basis)
  v_fixed_plus_landed numeric;    -- non-price-proportional cost basis (contribution basis)
  v_missing text[] := ARRAY[]::text[];
  v_flags jsonb; v_scn jsonb; v_be jsonb; v_sens jsonb;
  v_max_cac_t numeric; v_max_cac_s numeric;
  v_be_roas numeric; v_t_roas numeric; v_s_roas numeric;
  v_minp_be numeric; v_minp_t numeric; v_minp_s numeric;
  v_den_be numeric; v_den_t numeric; v_den_s numeric;

  -- helper closures emulated inline
  FUNCTION_dummy int := 0;
BEGIN
  -- ---- validity gates (safe handling of invalid/zero price, missing landed) ----
  IF v_price IS NULL OR v_price <= 0 THEN
    RETURN jsonb_build_object(
      'contract','pulse_profit_scenario_model_v1','valid',false,'state','INVALID_OR_ZERO_PRICE',
      'display_currency',v_ccy,'is_net_profit',false,
      'reason','a positive market-supported selling price is required (pricing is market-led, never cost-plus-markup)',
      'inputs_echo', p_inputs);
  END IF;

  IF v_landed IS NULL THEN
    v_missing := array_append(v_missing, 'landed_cost');
  END IF;

  -- cogs (no double count of freight)
  v_cogs := CASE WHEN v_landed IS NULL THEN NULL
                 ELSE v_landed + CASE WHEN v_ex_freight THEN coalesce(v_ship,0) ELSE 0 END END;
  IF v_ex_freight AND v_ship IS NULL THEN v_missing := array_append(v_missing, 'shipping_estimate'); END IF;

  -- If landed unknown, we cannot compute contribution/net: fail-closed to UNKNOWN (never assume 0).
  IF v_cogs IS NULL THEN
    RETURN jsonb_build_object(
      'contract','pulse_profit_scenario_model_v1','valid',false,'state','LANDED_UNKNOWN',
      'display_currency',v_ccy,'price',v_price,'is_net_profit',false,
      'reason','landed/supplier cost unknown; contribution and net cannot be computed (never assumed 0)',
      'missing_inputs', to_jsonb(v_missing),'inputs_echo', p_inputs);
  END IF;

  -- ---- contribution (screen, mirrors fn_economics_breakeven contribution_before_ads) ----
  v_cb4 := round(v_price - v_landed - (v_pay_pct*v_price) - (v_plat_pct*v_price) - v_pay_fixed - v_other, 2);
  v_contribution := round(v_cb4 - v_cac, 2);                       -- after-ad contribution (base CAC)
  v_contribution_margin := round(v_contribution / nullif(v_price,0), 4);

  -- ---- estimated NET (mirrors canonical fn_product_profitability_assessment exactly) ----
  v_net := round(
      v_price - v_cogs - v_cac
      - (v_pay_pct*v_price + v_pay_fixed)
      - v_duty_pct*v_cogs - v_import_vat
      - v_returns_pct*v_price - v_other, 2);
  v_net_margin := round(v_net / nullif(v_price,0), 4);
  v_net_before_ad := round(v_net + v_cac, 2);

  -- ---- estimated NET OPERATING profit (LEAN.05 additional operating lines) ----
  v_pkg_eff := coalesce(v_packaging, 0);
  v_oh_eff  := coalesce(v_overhead, 0);
  IF v_packaging IS NULL THEN v_missing := array_append(v_missing, 'packaging_handling'); END IF;
  IF v_overhead IS NULL THEN v_missing := array_append(v_missing, 'allocated_operating_overhead'); END IF;
  v_net_op := round(v_net - v_pkg_eff - (v_plat_pct*v_price) - v_oh_eff, 2);
  v_net_op_margin := round(v_net_op / nullif(v_price,0), 4);

  -- ---- LEAN.06: break-even / ROAS / max-CAC / min viable price ----
  -- max CAC at target/strong after-ad contribution margin m: cb4 - cac >= m*price
  v_max_cac_t := round(v_cb4 - v_target*v_price, 2);
  v_max_cac_s := round(v_cb4 - v_strong*v_price, 2);
  -- break-even ROAS = revenue per ad-$ to break even on contribution = price / break_even_cac (cb4)
  v_be_roas := CASE WHEN v_cb4 > 0 THEN round(v_price / v_cb4, 2) ELSE NULL END;
  v_t_roas  := CASE WHEN v_max_cac_t > 0 THEN round(v_price / v_max_cac_t, 2) ELSE NULL END;
  v_s_roas  := CASE WHEN v_max_cac_s > 0 THEN round(v_price / v_max_cac_s, 2) ELSE NULL END;
  -- min viable selling price (solve contribution=target*price for price); denom = 1 - pct_vars - m
  v_var_rate := v_pay_pct + v_plat_pct;                                   -- price-proportional screen vars
  v_fixed_plus_landed := v_landed + v_pay_fixed + v_other + v_cac;        -- + cac for post-ad target
  v_den_be := (1 - v_var_rate - 0);                                       -- break-even: m=0, EXCLUDE cac
  v_den_t  := (1 - v_var_rate - v_target);
  v_den_s  := (1 - v_var_rate - v_strong);
  v_minp_be := CASE WHEN v_den_be > 0 THEN round((v_landed + v_pay_fixed + v_other) / v_den_be, 2) ELSE NULL END;
  v_minp_t  := CASE WHEN v_den_t  > 0 THEN round(v_fixed_plus_landed / v_den_t, 2) ELSE NULL END;
  v_minp_s  := CASE WHEN v_den_s  > 0 THEN round(v_fixed_plus_landed / v_den_s, 2) ELSE NULL END;

  v_be := jsonb_build_object(
    'break_even_cac', v_cb4,
    'break_even_cac_basis','after-ad contribution before advertising (= max CAC to break even on contribution)',
    'max_cac_at_target_margin', v_max_cac_t,
    'max_cac_at_strong_margin', v_max_cac_s,
    'break_even_roas', v_be_roas,
    'target_roas', v_t_roas,
    'strong_roas', v_s_roas,
    'roas_basis','ROAS = selling price / max allowable CAC; break-even uses contribution-before-ads, target/strong use max CAC at that after-ad contribution margin',
    'min_viable_price_breakeven', v_minp_be,
    'min_viable_price_target', v_minp_t,
    'min_viable_price_strong', v_minp_s,
    'min_viable_price_note','Minimum defensible selling price for break-even / target / strong AFTER-AD contribution margin, given current landed + fees + CAC. Shown as evidence; price remains market-led and is never inflated above a defensible market price.',
    'target_margin', v_target, 'strong_margin', v_strong,
    'negative_contribution', (v_contribution < 0));

  -- ---- Scenarios: optimistic / base / conservative / adverse (vary CAC) ----
  v_scn := (
    SELECT jsonb_object_agg(k, obj) FROM (
      SELECT s.k,
        jsonb_build_object(
          'cac', round(v_cac*s.mult,2), 'multiple', s.mult,
          'after_ad_contribution', round(v_cb4 - v_cac*s.mult, 2),
          'after_ad_contribution_margin', round((v_cb4 - v_cac*s.mult)/nullif(v_price,0), 4),
          'estimated_net', round(v_net_before_ad - v_cac*s.mult, 2),
          'estimated_net_margin', round((v_net_before_ad - v_cac*s.mult)/nullif(v_price,0), 4),
          'viable', ((v_net_before_ad - v_cac*s.mult) > 0),
          'meets_target', (((v_cb4 - v_cac*s.mult)/nullif(v_price,0)) >= v_target)
        ) AS obj
      FROM (VALUES ('optimistic', v_m_opt), ('base', 1.0), ('conservative', v_m_cons), ('adverse', v_m_adv)) AS s(k,mult)
    ) q);

  -- ---- Sensitivity tables ----
  v_sens := jsonb_build_object(
    'advertising_cac', (
      SELECT coalesce(jsonb_agg(jsonb_build_object(
        'multiple', m, 'cac', round(v_cac*m,2),
        'after_ad_contribution', round(v_cb4 - v_cac*m, 2),
        'after_ad_contribution_margin', round((v_cb4 - v_cac*m)/nullif(v_price,0),4),
        'estimated_net', round(v_net_before_ad - v_cac*m,2),
        'estimated_net_margin', round((v_net_before_ad - v_cac*m)/nullif(v_price,0),4),
        'viable', ((v_net_before_ad - v_cac*m) > 0)) ORDER BY m),'[]'::jsonb)
      FROM unnest(ARRAY[0.5,0.75,1.0,1.25,1.5,2.0]::numeric[]) m),
    'supplier_cost', (
      SELECT coalesce(jsonb_agg(jsonb_build_object(
        'delta_pct', d,
        'landed', round(v_landed*(1+d),2),
        'estimated_net', round(v_net - v_landed*d - v_duty_pct*(v_landed*d),2),
        'estimated_net_margin', round((v_net - v_landed*d - v_duty_pct*(v_landed*d))/nullif(v_price,0),4),
        'viable', ((v_net - v_landed*d - v_duty_pct*(v_landed*d)) > 0)) ORDER BY d),'[]'::jsonb)
      FROM unnest(ARRAY[-0.2,-0.1,0,0.1,0.2]::numeric[]) d),
    'shipping_cost', CASE
      WHEN v_ex_freight AND v_ship IS NOT NULL THEN (
        SELECT coalesce(jsonb_agg(jsonb_build_object(
          'delta_pct', d, 'shipping', round(v_ship*(1+d),2),
          'estimated_net', round(v_net - v_ship*d - v_duty_pct*(v_ship*d),2),
          'estimated_net_margin', round((v_net - v_ship*d - v_duty_pct*(v_ship*d))/nullif(v_price,0),4),
          'viable', ((v_net - v_ship*d - v_duty_pct*(v_ship*d)) > 0)) ORDER BY d),'[]'::jsonb)
        FROM unnest(ARRAY[-0.2,-0.1,0,0.1,0.2]::numeric[]) d)
      ELSE jsonb_build_object('note','shipping is already inside the fully-landed cost (landed_excludes_freight=false) or shipping unknown; see supplier_cost sensitivity') END);

  v_flags := jsonb_build_object(
    'negative_contribution', (v_contribution < 0),
    'negative_net', (v_net < 0),
    'negative_net_operating', (v_net_op < 0),
    'unallocated_overhead', (v_overhead IS NULL),
    'packaging_missing', (v_packaging IS NULL),
    'vat_sales_tax_pass_through_disclosed', (v_vat_pct IS NOT NULL),
    'missing_inputs', to_jsonb(v_missing),
    'currency_single_display_assumed', true);

  RETURN jsonb_build_object(
    'contract','pulse_profit_scenario_model_v1','valid',true,'state','COMPUTED',
    'display_currency', v_ccy, 'price', v_price, 'cogs_landed', v_cogs, 'is_net_profit', false,
    -- three distinct figures, never conflated:
    'contribution_profit', v_contribution,
    'contribution_margin', v_contribution_margin,
    'estimated_net_profit', v_net,
    'estimated_net_margin', v_net_margin,
    'estimated_net_operating_profit', v_net_op,
    'estimated_net_operating_margin', v_net_op_margin,
    'operating_overhead', jsonb_build_object('amount', v_oh_eff, 'allocated', (v_overhead IS NOT NULL),
        'provenance', CASE WHEN v_overhead IS NOT NULL THEN coalesce(v_prov->>'overhead','USER_ENTERED') ELSE 'MISSING' END,
        'note', CASE WHEN v_overhead IS NULL THEN 'operating overhead not allocated; net operating profit shown before unallocated overhead' ELSE 'allocated per-unit operating overhead applied' END),
    'additional_operating_lines', jsonb_build_object(
        'packaging_handling', jsonb_build_object('amount', v_pkg_eff, 'provenance', CASE WHEN v_packaging IS NOT NULL THEN coalesce(v_prov->>'packaging','USER_ENTERED') ELSE 'MISSING' END),
        'platform_fee', jsonb_build_object('amount', round(v_plat_pct*v_price,2), 'pct', v_plat_pct, 'provenance', CASE WHEN (p_inputs ? 'platform_fee_pct') THEN coalesce(v_prov->>'platform_fee_pct','USER_ENTERED') ELSE 'CONFIGURED_ASSUMPTION' END)),
    'break_even', v_be,
    'scenarios', v_scn,
    'sensitivity', v_sens,
    'vat_sales_tax', jsonb_build_object('pct', v_vat_pct, 'treatment', CASE WHEN v_vat_pct IS NOT NULL THEN 'DISCLOSED_PASS_THROUGH_ON_EX_TAX_PRICE' ELSE 'MISSING' END),
    'input_provenance', v_prov,
    'flags', v_flags,
    'figures_definition', jsonb_build_object(
       'contribution_profit','selling price minus variable selling costs and advertising (NOT net profit)',
       'estimated_net_profit','contribution minus duties, non-recoverable import VAT and a returns allowance (pre-commitment ESTIMATE, NOT guaranteed net profit)',
       'estimated_net_operating_profit','estimated net minus packaging/handling, platform fees and allocated operating overhead where available'),
    'disclaimer','Scenario economics are a pre-commitment planning model from observed + estimated + assumption inputs. They are NOT a guarantee of realised commercial results, and a hypothetical scenario never satisfies verified commercial acceptance.',
    'note','Shared economics core reused by LEAN.05 (verified wrapper), LEAN.06 (break-even/ROAS/sensitivity) and EXT.08 (simulator). Net formula mirrors the canonical fn_product_profitability_assessment (consistency self-tested). Missing costs are flagged, never silently zeroed; contribution profit is never described as net profit.');
END; $function$;

COMMENT ON FUNCTION public.fn_profit_scenario_model(jsonb) IS
  'BE665 LEAN.05/06 shared PURE economics core: contribution/net/net-operating, 4 CAC scenarios (optimistic/base/conservative/adverse), break-even & target ROAS, max-CAC-at-target, min viable price, ad/supplier/shipping sensitivity. Net mirrors canonical fn_product_profitability_assessment (consistency-guarded). is_net_profit=false; missing costs flagged not zeroed. Reused by the verified wrapper and the EXT.08 simulator; not a parallel engine.';

-- =====================================================================================
-- LEAN.05 verified wrapper: fn_profit_scenarios  (SECURITY DEFINER, tenant/market scoped)
-- Pulls the VERIFIED price/landed/net from the canonical engine, then enriches with the
-- shared core (optimistic scenario + LEAN.06 break-even/ROAS/sensitivity + net operating).
-- Carries a Stage-5 classification used by the Package-B progressive screen.
-- =====================================================================================
CREATE OR REPLACE FUNCTION public.fn_profit_scenarios(
  p_tenant uuid, p_product uuid, p_market text,
  p_fees jsonb DEFAULT NULL, p_supplier_evidence jsonb DEFAULT NULL,
  p_competitors jsonb DEFAULT NULL, p_binding jsonb DEFAULT NULL,
  p_is_fixture boolean DEFAULT false, p_now timestamptz DEFAULT now())
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_assess jsonb; v_pstate text; v_netstate text;
  v_price numeric; v_landed numeric; v_cac numeric; v_ccy text;
  v_thr record; v_core_in jsonb; v_core jsonb; v_cls text;
  v_fees jsonb := coalesce(p_fees,'{}'::jsonb);
BEGIN
  IF p_tenant IS NULL OR v_mkt='' THEN
    RETURN jsonb_build_object('error','tenant_and_market_required','contract','pulse_profit_scenarios_v1'); END IF;

  v_assess := public.fn_product_profitability_assessment(
                p_tenant, p_product, v_mkt, p_fees, p_supplier_evidence, p_competitors, p_binding, p_is_fixture, p_now);
  v_pstate  := coalesce(v_assess->>'profitability_state','PROFITABILITY_UNKNOWN');
  v_netstate:= coalesce(v_assess->>'estimated_net_profit_state','PROFITABILITY_UNKNOWN');
  v_price   := nullif(v_assess->>'net_selling_price_ex_tax','')::numeric;
  v_landed  := nullif(v_assess->>'landed_cost','')::numeric;
  v_cac     := coalesce(nullif(v_assess->>'ad_reserve_base','')::numeric, 10);
  v_ccy     := coalesce(v_assess->>'currency', public.fn_currency_for_country(v_mkt), 'USD');

  SELECT * INTO v_thr FROM public.discovery_profit_screening_threshold WHERE scope='DEFAULT' LIMIT 1;

  -- Stage-5 classification (Package B §6): four distinct profitability states.
  v_cls := CASE
    WHEN v_pstate='PROFITABILITY_UNKNOWN' THEN 'PROFITABILITY_RESEARCH_REQUIRED'
    WHEN v_pstate='UNECONOMIC' THEN 'CONFIRMED_UNECONOMIC'
    WHEN v_pstate IN ('STRONG','MEETS_TARGET','THIN') AND v_netstate='ESTIMATE_EVIDENCE_BACKED'
         THEN 'PROFITABILITY_EVIDENCE_SUFFICIENT'
    ELSE 'SCENARIO_ONLY' END;

  -- When the verified base is computable, enrich via the shared core. landed is already fully-landed
  -- display cost from the canonical engine, so feed landed_excludes_freight=false (freight already inside).
  IF v_price IS NOT NULL AND v_landed IS NOT NULL THEN
    v_core_in := jsonb_build_object(
      'display_currency', v_ccy, 'price', v_price, 'landed', v_landed, 'landed_excludes_freight', false,
      'payment_fee_pct', coalesce(nullif(v_fees->>'payment_fee_pct','')::numeric, 0.015),
      'payment_fee_fixed', coalesce(nullif(v_fees->>'payment_fee_fixed','')::numeric, 0.25),
      'platform_fee_pct', coalesce(nullif(v_fees->>'platform_fee_pct','')::numeric, 0.00),
      'import_duty_pct', coalesce(nullif(v_fees->>'import_duty_pct','')::numeric, 0.00),
      'import_vat_nonrecoverable', coalesce(nullif(v_fees->>'import_vat_nonrecoverable','')::numeric, 0.00),
      'vat_sales_tax_pct', nullif(v_fees->>'vat_sales_tax_pct','')::numeric,
      'returns_pct', coalesce(nullif(v_fees->>'returns_pct','')::numeric, 0.05),
      'packaging', nullif(v_fees->>'packaging','')::numeric,
      'other', coalesce(nullif(v_fees->>'other_material_cost','')::numeric, 0.00),
      'cac_base', v_cac,
      'overhead', nullif(v_fees->>'operating_overhead','')::numeric,
      'target_margin', coalesce(v_thr.after_ad_margin_target, 0.20),
      'strong_margin', coalesce(v_thr.after_ad_margin_strong, 0.30),
      'cac_conservative_mult', coalesce(v_thr.cac_conservative_mult, 1.5),
      'cac_adverse_mult', coalesce(v_thr.cac_adverse_mult, 2.0),
      'provenance', jsonb_build_object('price','VERIFIED','landed','VERIFIED','cac_base','CONFIGURED_ASSUMPTION'));
    v_core := public.fn_profit_scenario_model(v_core_in);
  ELSE
    v_core := jsonb_build_object('valid',false,'state','VERIFIED_INPUTS_INSUFFICIENT',
      'reason', coalesce(v_assess->>'reason','economics_unknown'));
  END IF;

  RETURN jsonb_build_object(
    'contract','pulse_profit_scenarios_v1','source','VERIFIED_ASSESSMENT',
    'tenant_scoped', true, 'product_id', p_product, 'market', v_mkt, 'currency', v_ccy,
    'profitability_state', v_pstate,
    'estimated_net_profit_state', v_netstate,
    'stage5_classification', v_cls,
    'verified', jsonb_build_object(
       'profitability_state', v_pstate,
       'after_ad_contribution_margin', nullif(v_assess->>'after_ad_contribution_margin','')::numeric,
       'break_even_cac', nullif(v_assess->>'break_even_cac','')::numeric,
       'estimated_net_profit', nullif(v_assess->>'estimated_net_profit','')::numeric,
       'estimated_net_margin', nullif(v_assess->>'estimated_net_margin','')::numeric,
       'screen_scenarios', v_assess->'scenarios',
       'thresholds', v_assess->'thresholds',
       'blockers', v_assess->'blockers',
       'high_potential_eligible', coalesce((v_assess->>'high_potential_eligible')::boolean,false)),
    'scenario_model', v_core,
    'is_net_profit', false,
    'invariants', jsonb_build_object(
       'verified_numbers_from_canonical_engine', true,
       'core_net_mirrors_canonical', true,
       'scenario_or_simulation_never_satisfies_verified_acceptance', true,
       'contribution_not_called_net_profit', true,
       'missing_costs_never_zeroed_silently', true),
    'disclaimer', coalesce(v_assess->>'disclaimer','Estimated profitability is a pre-commitment planning estimate, not a guarantee of realised results.'),
    'note','LEAN.05/06 verified profitability: verified figures are the canonical assessment; the scenario_model adds the optimistic scenario, break-even & target ROAS, max-CAC, min viable price, net operating profit and sensitivity. stage5_classification feeds the progressive screen.');
END; $function$;

COMMENT ON FUNCTION public.fn_profit_scenarios(uuid,uuid,text,jsonb,jsonb,jsonb,jsonb,boolean,timestamptz) IS
  'BE665 LEAN.05/06 verified profitability wrapper: reuses canonical fn_product_profitability_assessment for verified numbers and fn_profit_scenario_model for the added scenario/break-even/ROAS/sensitivity metrics. Emits stage5_classification (EVIDENCE_SUFFICIENT/SCENARIO_ONLY/RESEARCH_REQUIRED/CONFIRMED_UNECONOMIC) for the Package-B progressive screen. No canonical scoring change.';

-- =====================================================================================
-- Package B §6 integration: additive Stage-5 classification in fn_progressive_product_screen.
-- Only the Stage-5 object gains a 'stage5_classification' field (and uses fn_profit_scenarios
-- for it). All other stages, outcomes, invariants and the production-gate subordination are
-- unchanged. This is NOT a canonical scoring change.
-- =====================================================================================
CREATE OR REPLACE FUNCTION public.fn_progressive_product_screen(p_tenant uuid, p_product uuid, p_country text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_country,'')));
  v_title text; v_exists boolean;
  v_hidden boolean; v_brand jsonb;
  v_suit jsonb; v_prodsuit text;
  v_early jsonb; v_estate text;
  v_sstate jsonb; v_match text;
  v_profit jsonb; v_pstate text; v_scen jsonb; v_cls text;
  v_eval record; v_has_eval boolean := false;
  v_posture jsonb;
  v_stages jsonb := '[]'::jsonb;
  v_furthest int := 0; v_excluded boolean := false;
  v_s1 jsonb; v_s2 jsonb; v_s3 jsonb; v_s4 jsonb; v_s5 jsonb; v_s6 jsonb;
  v_prio text;
BEGIN
  IF p_tenant IS NULL OR v_mkt='' THEN
    RETURN jsonb_build_object('error','tenant_and_country_required','contract','pulse_progressive_screen_v1');
  END IF;
  SELECT title, true INTO v_title, v_exists FROM public.commerce_products WHERE id=p_product AND user_id=p_tenant;
  IF NOT coalesce(v_exists,false) THEN
    RETURN jsonb_build_object('error','PRODUCT_NOT_FOUND_OR_NOT_OWNED','market',v_mkt,'contract','pulse_progressive_screen_v1');
  END IF;

  v_hidden := public.fn_discovery_product_hidden(p_tenant, p_product);
  v_brand  := public.fn_is_branded_or_ip_sensitive(coalesce(v_title,''));
  IF v_hidden THEN
    v_s1 := jsonb_build_object('stage',1,'name','Discovery & basic eligibility','outcome','EXCLUDED',
      'reason','product is hidden/suppressed for this tenant','evidence_gaps',jsonb_build_array(),
      'next_research_action','none — product de-listed from discovery');
    v_excluded := true;
  ELSIF coalesce((v_brand->>'flagged')::boolean,false) THEN
    v_s1 := jsonb_build_object('stage',1,'name','Discovery & basic eligibility','outcome','EXCLUDED',
      'reason','branded / IP-sensitive — ineligible for generic-only active discovery',
      'brand', v_brand->'matched', 'evidence_gaps',jsonb_build_array(),
      'next_research_action','exclude from active discovery (generic-only policy)');
    v_excluded := true;
  ELSE
    v_s1 := jsonb_build_object('stage',1,'name','Discovery & basic eligibility','outcome','PASS',
      'reason','generic, not hidden — eligible for screening','evidence_gaps',jsonb_build_array(),
      'next_research_action','proceed to suitability & feasibility');
    v_furthest := 1;
  END IF;
  v_stages := v_stages || jsonb_build_array(v_s1);

  IF NOT v_excluded THEN
    v_suit := public.fn_supplier_suitability_assessment(p_tenant, p_product, v_mkt);
    v_prodsuit := v_suit#>>'{product_suitability,state}';
    v_s2 := jsonb_build_object('stage',2,'name','Product suitability & commercial feasibility',
      'outcome', CASE
        WHEN v_prodsuit = 'RESTRICTED_BRANDED_OR_IP' THEN 'EXCLUDED'
        WHEN v_prodsuit IN ('REVIEW_REQUIRED','RESEARCH_REQUIRED') THEN 'PROVISIONAL'
        ELSE 'PASS' END,
      'reason', 'general product suitability = '||coalesce(v_prodsuit,'UNKNOWN'),
      'product_suitability', v_suit->'product_suitability',
      'evidence_gaps', (SELECT coalesce(jsonb_agg(d->>'dimension'),'[]'::jsonb)
                        FROM jsonb_array_elements(v_suit#>'{product_suitability,dimensions}') d
                        WHERE d->>'state' = 'RESEARCH_REQUIRED'),
      'next_research_action', CASE
        WHEN v_prodsuit='RESTRICTED_BRANDED_OR_IP' THEN 'exclude — branded/IP'
        ELSE 'gather handling/dimensions/fragility/safety evidence where missing' END);
    IF (v_s2->>'outcome')='EXCLUDED' THEN v_excluded := true; ELSE v_furthest := 2; END IF;
    v_stages := v_stages || jsonb_build_array(v_s2);
  END IF;

  IF NOT v_excluded THEN
    v_early := public.fn_stage1_early_opportunity_state(p_tenant, p_product, v_mkt, 336);
    v_estate := v_early->>'early_opportunity_state';
    v_s3 := jsonb_build_object('stage',3,'name','Country-specific demand & competition evidence',
      'outcome', CASE
        WHEN v_estate IN ('QUALIFIED_FOR_SUPPLIER_RESOLUTION','RESEARCH_PRIORITY') THEN 'PASS'
        WHEN v_estate = 'EMERGING' THEN 'PROVISIONAL'
        ELSE 'RESEARCH_REQUIRED' END,
      'reason','early opportunity state = '||coalesce(v_estate,'UNKNOWN')||' (country-isolated, rights-gated)',
      'early_opportunity_state', v_estate,
      'qualifying_family_count', v_early->'qualifying_family_count',
      'present_family_count', v_early->'present_family_count',
      'evidence_gaps', CASE WHEN coalesce((v_early->>'qualifying_family_count')::int,0) < 2
                            THEN jsonb_build_array('independent_qualifying_evidence_families') ELSE jsonb_build_array() END,
      'next_research_action', CASE
        WHEN v_estate IN ('DISCOVERED','EMERGING') THEN 'gather additional independent country demand/competition evidence'
        ELSE 'proceed to identity & supplier assessment' END);
    v_furthest := 3;
    v_stages := v_stages || jsonb_build_array(v_s3);

    v_sstate := public.fn_product_supplier_state(p_tenant, p_product, v_mkt);
    v_match := v_sstate->>'state';
    v_s4 := jsonb_build_object('stage',4,'name','Product identity & supplier assessment',
      'outcome', CASE
        WHEN v_match='VERIFIED_SUPPLIER' THEN 'PASS'
        WHEN v_match='POTENTIAL_SUPPLIER_NOT_VERIFIED' THEN 'PROVISIONAL'
        ELSE 'RESEARCH_REQUIRED' END,
      'reason','supplier state = '||coalesce(v_match,'UNKNOWN')||' (suitability separate from verified match)',
      'supplier_match_state', v_match,
      'supplier_suitability', v_suit->'supplier_match',
      'evidence_gaps', CASE WHEN v_match <> 'VERIFIED_SUPPLIER'
                            THEN jsonb_build_array('authoritative_exact_identity','official_supplier_link') ELSE jsonb_build_array() END,
      'next_research_action', CASE
        WHEN v_match='VERIFIED_SUPPLIER' THEN 'proceed to profitability research eligibility'
        ELSE 'resolve authoritative exact product/variant identity + official supplier link' END);
    v_furthest := 4;
    v_stages := v_stages || jsonb_build_array(v_s4);

    -- BE665: Stage-5 now carries the four-way profitability classification from fn_profit_scenarios.
    v_scen := public.fn_profit_scenarios(p_tenant, p_product, v_mkt, NULL, NULL, NULL, NULL, false, now());
    v_profit := v_scen->'verified';
    v_pstate := coalesce(v_scen->>'profitability_state','PROFITABILITY_UNKNOWN');
    v_cls := coalesce(v_scen->>'stage5_classification','PROFITABILITY_RESEARCH_REQUIRED');
    v_s5 := jsonb_build_object('stage',5,'name','Profitability research eligibility',
      'outcome', CASE
        WHEN v_pstate IN ('MEETS_TARGET','STRONG') THEN 'PASS'
        WHEN v_pstate='THIN' THEN 'PROVISIONAL'
        WHEN v_pstate='UNECONOMIC' THEN 'NEGATIVE_EVIDENCE'
        ELSE 'RESEARCH_REQUIRED' END,
      'reason','profitability state = '||v_pstate||' (estimated, pre-commitment; never realized profit)',
      'profitability_state', v_pstate,
      'stage5_classification', v_cls,
      'classification_meaning', CASE v_cls
        WHEN 'PROFITABILITY_EVIDENCE_SUFFICIENT' THEN 'evidence-backed estimate sufficient for canonical assessment'
        WHEN 'SCENARIO_ONLY' THEN 'scenario economics only (partial/assumption inputs) — not evidence-sufficient'
        WHEN 'CONFIRMED_UNECONOMIC' THEN 'reliably uneconomic on current evidence'
        ELSE 'profitability research required (material evidence missing)' END,
      'scenario_summary', jsonb_build_object(
         'optimistic', v_scen#>'{scenario_model,scenarios,optimistic}',
         'base', v_scen#>'{scenario_model,scenarios,base}',
         'conservative', v_scen#>'{scenario_model,scenarios,conservative}',
         'adverse', v_scen#>'{scenario_model,scenarios,adverse}'),
      'evidence_gaps', CASE WHEN v_pstate='PROFITABILITY_UNKNOWN'
                            THEN jsonb_build_array('verified_supplier_cost','shipping_landed_cost','observed_local_price') ELSE jsonb_build_array() END,
      'next_research_action', CASE
        WHEN v_pstate='PROFITABILITY_UNKNOWN' THEN 'obtain verified supplier cost + landed/shipping + observed local price'
        WHEN v_pstate='UNECONOMIC' THEN 'reliable negative economics — deprioritise'
        ELSE 'proceed to commercial testing consideration' END);
    v_furthest := 5;
    v_stages := v_stages || jsonb_build_array(v_s5);

    SELECT market_decision, market_opportunity_score, evidence_confidence, gate_state
      INTO v_eval FROM public.product_market_evaluations
      WHERE product_id=p_product AND country_code=v_mkt AND (tenant_id=p_tenant OR is_fixture)
      ORDER BY evaluation_ts DESC NULLS LAST LIMIT 1;
    v_has_eval := FOUND;
    v_posture := public.fn_opportunity_research_posture(
      CASE WHEN v_has_eval THEN v_eval.market_opportunity_score ELSE NULL END,
      CASE WHEN v_has_eval THEN v_eval.evidence_confidence ELSE NULL END,
      CASE WHEN v_has_eval THEN coalesce((v_eval.gate_state->>'eligible')::boolean,false) ELSE false END,
      CASE WHEN v_has_eval THEN v_eval.market_decision ELSE NULL END);
    v_s6 := jsonb_build_object('stage',6,'name','Commercial testing consideration',
      'outcome', CASE
        WHEN NOT v_has_eval THEN 'RESEARCH_REQUIRED'
        WHEN coalesce((v_eval.gate_state->>'eligible')::boolean,false) THEN 'PASS'
        ELSE 'PROVISIONAL' END,
      'reason', CASE WHEN v_has_eval
        THEN 'canonical market decision = '||coalesce(v_eval.market_decision,'UNKNOWN')||'; production gate eligible = '||coalesce((v_eval.gate_state->>'eligible')::text,'false')
        ELSE 'no canonical market evaluation stored yet for this country' END,
      'market_decision', CASE WHEN v_has_eval THEN v_eval.market_decision ELSE NULL END,
      'research_posture', v_posture,
      'evidence_gaps', CASE WHEN NOT v_has_eval THEN jsonb_build_array('canonical_market_evaluation') ELSE jsonb_build_array() END,
      'next_research_action', CASE
        WHEN NOT v_has_eval THEN 'run the canonical country evaluation for this product/market'
        WHEN coalesce((v_eval.gate_state->>'eligible')::boolean,false) THEN 'eligible for commercial-test consideration under existing production gate'
        ELSE 'remains a research candidate — production gate not satisfied' END);
    v_furthest := 6;
    v_stages := v_stages || jsonb_build_array(v_s6);
  END IF;

  v_prio := CASE
    WHEN v_excluded THEN 'EXCLUDED'
    WHEN v_estate IN ('QUALIFIED_FOR_SUPPLIER_RESOLUTION','RESEARCH_PRIORITY') THEN 'HIGH'
    WHEN v_estate='EMERGING' THEN 'MEDIUM'
    ELSE 'LOW' END;

  RETURN jsonb_build_object(
    'contract','pulse_progressive_screen_v1',
    'tenant_scoped', true, 'product_id', p_product, 'country', v_mkt,
    'stages', v_stages,
    'furthest_stage_reached', v_furthest,
    'excluded', v_excluded,
    'priority_signal', v_prio,
    'research_posture', v_posture,
    'cost', jsonb_build_object('external_api_calls',0),
    'invariants', jsonb_build_object(
      'missing_evidence_is_research_not_rejection', true,
      'hard_exclude_only_for_ineligibility', true,
      'country_isolated', true,
      'subordinate_to_production_gates', true,
      'no_product_quota', true,
      'no_manufactured_candidates', true,
      'verified_high_potential_only_via_production_gate', true,
      'unknown_is_never_zero', true,
      'stage5_distinguishes_evidence_sufficient_vs_scenario_only', true),
    'note','Progressive screening composes existing eligibility, early-opportunity, supplier and profitability engines plus the stored canonical decision. Stage 5 now distinguishes evidence-sufficient / scenario-only / research-required / confirmed-uneconomic profitability. It prioritises research effort and never promotes a product to a verified high-potential opportunity outside the existing production gate.');
END; $function$;
