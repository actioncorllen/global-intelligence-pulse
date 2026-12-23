-- BE674 §2/§5: the 13-requirement PREMIUM commercial qualification gate. Composes EXISTING evidence
-- (product_opportunity_decisions, product_market_evaluations, commerce_cross_supplier_identity,
-- commerce_signals, market_price_observations, commerce_prediction_snapshots, saved_product_monitor_state,
-- catalogue_source_rights, fn_stage1_early_opportunity_state) — no duplicate engines. Demand is MANDATORY
-- (not a score). ALL 13 must pass for PREMIUM_QUALIFIED. Missing evidence never passes (fail-closed; missing
-- competition evidence is NOT low competition). Country + tenant scoped. (Final version — includes the
-- mig_559b column fix: commerce_prediction_snapshots.target_market, saved_product_monitor_state.market.)

CREATE OR REPLACE FUNCTION public.fn_be674_premium_gate(p_req jsonb)
 RETURNS jsonb LANGUAGE plpgsql IMMUTABLE AS $function$
DECLARE
  v_keys text[] := ARRAY['cq01_exact_identity','cq02_demand','cq03_social_proof','cq04_country_isolated',
    'cq05_competition_saturation','cq06_supplier_stock_shipping','cq07_local_price','cq08_conservative_profit',
    'cq09_compliance_fulfilment_risk','cq10_active_monitoring','cq11_commercial_predictions',
    'cq12_commercial_rights','cq13_early_opportunity_lifecycle'];
  k text; v_reqs jsonb := '{}'::jsonb; v_block jsonb := '[]'::jsonb; v_pass int := 0;
BEGIN
  FOREACH k IN ARRAY v_keys LOOP
    IF coalesce((p_req->>k)::boolean,false) THEN
      v_reqs := v_reqs || jsonb_build_object(k,true); v_pass := v_pass + 1;
    ELSE
      v_reqs := v_reqs || jsonb_build_object(k,false); v_block := v_block || to_jsonb(k);
    END IF;
  END LOOP;
  RETURN jsonb_build_object('premium_qualified', (jsonb_array_length(v_block)=0),
    'mandatory_count', 13, 'passed_count', v_pass, 'requirements', v_reqs, 'blockers', v_block,
    'contract','pulse_be674_premium_gate_v1_all_mandatory');
END; $function$;

CREATE OR REPLACE FUNCTION public.fn_be674_premium_qualify(p_tenant uuid, p_product uuid, p_country text)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_country,'')));
  pod record; pme record; x record; v_life jsonb;
  v_demand boolean; v_social boolean; v_price boolean; v_pred boolean; v_mon boolean; v_rights boolean;
  v_contrib numeric; v_req jsonb;
BEGIN
  IF p_tenant IS NULL OR p_product IS NULL OR v_mkt='' THEN RETURN jsonb_build_object('error','MISSING_ARGS'); END IF;
  SELECT decision, hard_gates, saturation_state, country_code, coalesce(is_fixture,false) as is_fixture
    INTO pod FROM public.product_opportunity_decisions
    WHERE tenant_id=p_tenant AND product_id=p_product AND country_code=v_mkt ORDER BY created_at DESC LIMIT 1;
  SELECT gate_state, economics, market_decision, stock_state, compliance_risk
    INTO pme FROM public.product_market_evaluations
    WHERE tenant_id=p_tenant AND product_id=p_product AND country_code=v_mkt ORDER BY evaluation_ts DESC NULLS LAST LIMIT 1;
  SELECT identity_tier, coalesce(variant_verified,false) as variant_verified
    INTO x FROM public.commerce_cross_supplier_identity
    WHERE tenant_id=p_tenant AND opportunity_product_id=p_product AND market=v_mkt ORDER BY updated_at DESC NULLS LAST LIMIT 1;
  v_demand := EXISTS (SELECT 1 FROM public.commerce_signals s WHERE s.product_id=p_product
    AND s.signal_type IN ('COMMERCE_PRODUCT_NATIVE','COMMERCE_SALES_MOMENTUM')
    AND (s.value->>'market' IS NULL OR upper(s.value->>'market')=v_mkt));
  v_social := EXISTS (SELECT 1 FROM public.commerce_signals s WHERE s.product_id=p_product
    AND s.signal_type IN ('COMMUNITY_CREATOR_EVIDENCE','COMMUNITY_ATTENTION'));
  v_price := EXISTS (SELECT 1 FROM public.market_price_observations m WHERE m.product_id=p_product AND lower(m.market)=lower(v_mkt)
    AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r WHERE r.analyse_cleared AND upper(m.source) LIKE upper(r.source_provider)||'%'));
  v_pred := EXISTS (SELECT 1 FROM public.commerce_prediction_snapshots p WHERE p.product_id=p_product AND (p.target_market IS NULL OR upper(p.target_market)=v_mkt));
  v_mon := EXISTS (SELECT 1 FROM public.saved_product_monitor_state sm WHERE sm.product_id=p_product AND (sm.market IS NULL OR upper(sm.market)=v_mkt));
  v_rights := EXISTS (SELECT 1 FROM public.catalogue_source_rights r WHERE r.source_provider='CJ' AND r.analyse_cleared)
          AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r WHERE r.source_provider='PRICESAPI' AND r.analyse_cleared);
  BEGIN v_life := public.fn_stage1_early_opportunity_state(p_tenant, p_product, v_mkt, 336);
  EXCEPTION WHEN OTHERS THEN v_life := NULL; END;
  v_contrib := nullif(pme.economics->>'contribution_after_reserve','')::numeric;
  v_req := jsonb_build_object(
    'cq01_exact_identity', coalesce(x.variant_verified,false) AND coalesce(x.identity_tier,'') = 'EXACT_VARIANT_VERIFIED',
    'cq02_demand', coalesce(v_demand,false),
    'cq03_social_proof', coalesce(v_social,false),
    'cq04_country_isolated', (pod.country_code = v_mkt),
    'cq05_competition_saturation', (coalesce(pod.hard_gates->>'saturation','WATCH')='PASS' AND coalesce(pod.saturation_state->>'level','UNKNOWN') NOT IN ('VERY_HIGH','UNKNOWN')),
    'cq06_supplier_stock_shipping', (coalesce(pod.hard_gates->>'supplier','WATCH')='PASS' AND coalesce(pme.gate_state->>'stock','WATCH')='PASS'),
    'cq07_local_price', coalesce(v_price,false) AND coalesce(pod.hard_gates->>'market_price','WATCH')='PASS',
    'cq08_conservative_profit', (coalesce(pod.hard_gates->>'economics','WATCH')='PASS' AND coalesce(v_contrib,-1) > 0),
    'cq09_compliance_fulfilment_risk', (coalesce(pod.hard_gates->>'compliance','WATCH')='PASS' AND coalesce(pod.hard_gates->>'fulfilment','WATCH')='PASS'),
    'cq10_active_monitoring', coalesce(v_mon,false),
    'cq11_commercial_predictions', coalesce(v_pred,false),
    'cq12_commercial_rights', coalesce(v_rights,false),
    'cq13_early_opportunity_lifecycle', coalesce(v_life->>'stage','') IN ('EMERGING','EARLY_GROWTH') OR coalesce((v_life->>'early_opportunity')::boolean,false));
  RETURN public.fn_be674_premium_gate(v_req)
    || jsonb_build_object('tenant',p_tenant,'product',p_product,'country',v_mkt,'base_decision', pod.decision,
         'is_fixture', coalesce(pod.is_fixture,false),
         'evidence', jsonb_build_object('identity_tier',x.identity_tier,'variant_verified',coalesce(x.variant_verified,false),
            'contribution_after_reserve',v_contrib,'lifecycle_stage',v_life->>'stage'),
         'note','PREMIUM requires ALL 13 mandatory requirements; demand is mandatory; missing evidence never passes; country+tenant scoped. Fixtures are engineering-only and never a genuine recommendation.',
         'contract','pulse_be674_premium_qualify_v1');
END; $function$;

CREATE OR REPLACE FUNCTION public.fn_be674_premium_qualification_selftest()
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $function$
DECLARE
  v_keys text[] := ARRAY['cq01_exact_identity','cq02_demand','cq03_social_proof','cq04_country_isolated',
    'cq05_competition_saturation','cq06_supplier_stock_shipping','cq07_local_price','cq08_conservative_profit',
    'cq09_compliance_fulfilment_risk','cq10_active_monitoring','cq11_commercial_predictions',
    'cq12_commercial_rights','cq13_early_opportunity_lifecycle'];
  v_full jsonb := '{}'::jsonb; k text; v_res jsonb; v_cases jsonb := '[]'::jsonb; v_all boolean := true; v_neg_ok int := 0; v_one jsonb;
BEGIN
  FOREACH k IN ARRAY v_keys LOOP v_full := v_full || jsonb_build_object(k,true); END LOOP;
  v_res := public.fn_be674_premium_gate(v_full);
  IF coalesce((v_res->>'premium_qualified')::boolean,false) IS NOT TRUE OR (v_res->>'passed_count')::int <> 13 THEN v_all := false; END IF;
  v_cases := v_cases || jsonb_build_object('case','ALL_PASS','premium_qualified',v_res->>'premium_qualified','passed',v_res->>'passed_count');
  FOREACH k IN ARRAY v_keys LOOP
    v_one := v_full || jsonb_build_object(k,false);
    v_res := public.fn_be674_premium_gate(v_one);
    IF coalesce((v_res->>'premium_qualified')::boolean,true) = false AND (v_res->'blockers') @> to_jsonb(ARRAY[k]) AND (v_res->>'passed_count')::int = 12 THEN
      v_neg_ok := v_neg_ok + 1;
    ELSE v_all := false; v_cases := v_cases || jsonb_build_object('case','FAIL_'||k,'unexpected',v_res); END IF;
  END LOOP;
  v_res := public.fn_be674_premium_qualify('7c8ddf9d-172c-4a89-a402-bb7066228b61'::uuid, gen_random_uuid(), 'US');
  IF coalesce((v_res->>'premium_qualified')::boolean,true) <> false THEN v_all := false; END IF;
  v_cases := v_cases || jsonb_build_object('case','NO_EVIDENCE_PRODUCT','premium_qualified',v_res->>'premium_qualified','passed',v_res->>'passed_count');
  RETURN jsonb_build_object('all_pass', (v_all AND v_neg_ok=13), 'negatives_blocked', v_neg_ok, 'of', 13,
    'cases', v_cases, 'contract','pulse_be674_premium_qualification_selftest_v1',
    'note','Proves all 13 requirements are mandatory (each blocks promotion) and evidence-less products fail closed.');
END; $function$;