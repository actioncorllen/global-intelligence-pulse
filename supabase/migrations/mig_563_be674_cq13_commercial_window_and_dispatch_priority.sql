-- BE674 §A: CQ.13 must require a genuine COMMERCIAL opportunity window, not merely research progression.
--  - research worthiness: fn_stage1_early_opportunity_state.early_opportunity_state >= EMERGING, AND
--  - commercial window: fn_product_lifecycle_state.lifecycle_state IN (EMERGING,GROWING) — reuses the existing
--    lifecycle engine (demand persistence via score trajectory, competition/saturation via distinct sellers,
--    search momentum) — excluding DECLINING / SATURATED / MATURE / INSUFFICIENT_EVIDENCE, AND
--  - not overcrowded: competition_saturation.state <> 'SATURATED' AND NOT observed_high_saturation.
-- Seasonal intelligence (fn_product_seasonal_intelligence) is a CALENDAR PLANNING ASSUMPTION, not observed
-- demand, so it is carried as advisory evidence only (never a hard gate — that would fabricate demand).
-- No new lifecycle engine; the 13-requirement structure and the pure gate are unchanged. Plus a non-circular
-- commercial-lifecycle priority gate on the research dispatch (deprioritize chargeable research on markets
-- the lifecycle shows DECLINING/overcrowded; fresh/unknown markets proceed).

CREATE OR REPLACE FUNCTION public.fn_be674_premium_qualify(p_tenant uuid, p_product uuid, p_country text)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_country,'')));
  pod record; pme record; x record; v_life jsonb; v_life_state text; v_clc jsonb; v_lc_state text; v_sat_state text; v_high_sat boolean;
  v_season jsonb; v_season_cls text;
  v_demand boolean; v_social boolean; v_price boolean; v_pred boolean; v_mon boolean; v_rights boolean;
  v_research_ok boolean; v_window_ok boolean;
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
  v_life_state := coalesce(v_life->>'early_opportunity_state','DISCOVERED');
  BEGIN v_clc := public.fn_product_lifecycle_state(p_tenant, p_product, v_mkt, 60, 21, now());
  EXCEPTION WHEN OTHERS THEN v_clc := NULL; END;
  v_lc_state := coalesce(v_clc->>'lifecycle_state','INSUFFICIENT_EVIDENCE');
  v_sat_state := coalesce(v_clc->'competition_saturation'->>'state','UNKNOWN');
  v_high_sat := coalesce((v_clc->'competition_saturation'->>'observed_high_saturation')::boolean,false);
  BEGIN v_season := public.fn_product_seasonal_intelligence(p_tenant, p_product, v_mkt, now());
  EXCEPTION WHEN OTHERS THEN v_season := NULL; END;
  v_season_cls := coalesce(v_season->'seasonality'->>'classification','UNKNOWN');

  v_research_ok := v_life_state IN ('EMERGING','RESEARCH_PRIORITY','QUALIFIED_FOR_SUPPLIER_RESOLUTION','COMMERCIALLY_VALIDATED');
  v_window_ok := v_lc_state IN ('EMERGING','GROWING') AND v_sat_state <> 'SATURATED' AND NOT v_high_sat;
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
    'cq13_early_opportunity_lifecycle', (v_research_ok AND v_window_ok));
  RETURN public.fn_be674_premium_gate(v_req)
    || jsonb_build_object('tenant',p_tenant,'product',p_product,'country',v_mkt,'base_decision', pod.decision,
         'is_fixture', coalesce(pod.is_fixture,false),
         'evidence', jsonb_build_object('identity_tier',x.identity_tier,'variant_verified',coalesce(x.variant_verified,false),
            'contribution_after_reserve',v_contrib,'early_opportunity_state',v_life_state,
            'commercial_lifecycle_state',v_lc_state,'competition_saturation_state',v_sat_state,'observed_high_saturation',v_high_sat,
            'seasonality_classification',v_season_cls,'seasonal_note','calendar planning assumption only; advisory, not a demand gate'),
         'note','PREMIUM requires ALL 13 mandatory requirements; demand is mandatory; missing evidence never passes. CQ.13 requires BOTH research worthiness (early_opportunity_state>=EMERGING) AND a genuine commercial window (lifecycle_state in EMERGING/GROWING, not DECLINING/SATURATED/MATURE/INSUFFICIENT, not overcrowded). Seasonal intelligence is advisory (planning assumption, not observed demand). Country+tenant scoped. Fixtures never count as genuine recommendations.',
         'contract','pulse_be674_premium_qualify_v3_commercial_window');
END; $function$;

CREATE OR REPLACE FUNCTION public.fn_auto_dispatch_candidate_research(p_user_id uuid, p_product_id uuid, p_market text)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $function$
DECLARE v_mkt text := upper(btrim(coalesce(p_market,''))); v_prod public.commerce_products%rowtype; v_registered boolean; v_lc jsonb;
BEGIN
  IF p_user_id IS NULL OR p_product_id IS NULL OR v_mkt='' THEN RETURN jsonb_build_object('status','MISSING_ARGS'); END IF;
  IF coalesce(current_setting('pulse.suppress_dispatch', true),'') = 'on' OR public.fn_dispatch_suppressed(p_user_id) THEN
    RETURN jsonb_build_object('status','DISPATCH_SUPPRESSED','product_id',p_product_id,'market',v_mkt,
      'note','dispatch suppressed (session GUC or run-scoped tenant suppression); auto-research not started, no paid provider call');
  END IF;
  SELECT * INTO v_prod FROM public.commerce_products WHERE id = p_product_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','PRODUCT_NOT_FOUND'); END IF;
  IF v_prod.user_id <> p_user_id THEN RETURN jsonb_build_object('status','NOT_AUTHORIZED'); END IF;
  SELECT EXISTS(SELECT 1 FROM public.monday_opportunity_registry r WHERE r.tenant_id = p_user_id AND r.product_id = p_product_id AND r.active
      AND EXISTS (SELECT 1 FROM jsonb_array_elements(r.markets) m WHERE upper(m->>'country') = v_mkt)) INTO v_registered;
  IF NOT v_registered THEN
    RETURN jsonb_build_object('status','NOT_ELIGIBLE','product_id',p_product_id,'market',v_mkt,'reason','candidate_not_registered_for_market',
      'note','only discovery-qualified, registered candidates enter deep research');
  END IF;
  BEGIN
    v_lc := public.fn_product_lifecycle_state(p_user_id, p_product_id, v_mkt, 60, 21, now());
    IF coalesce(v_lc->>'lifecycle_state','') IN ('DECLINING','SATURATED')
       OR coalesce((v_lc->'competition_saturation'->>'observed_high_saturation')::boolean,false) THEN
      RETURN jsonb_build_object('status','HELD_LIFECYCLE_DEPRIORITIZED','product_id',p_product_id,'market',v_mkt,
        'lifecycle_state', v_lc->>'lifecycle_state',
        'note','chargeable deep research deprioritized: commercial lifecycle shows a declining or overcrowded market; no paid call made. Research resumes automatically if the market re-enters an attractive window.');
    END IF;
  EXCEPTION WHEN OTHERS THEN NULL;
  END;
  RETURN public.fn_research_request_core(p_user_id, p_product_id, v_mkt, 168, 'auto_fresh_discovery');
END; $function$;
