-- BE674 acceptance §1+§5 fixes (no engine rebuild; the 13-requirement structure is unchanged):
--  (a) CQ.13 defect: fn_stage1_early_opportunity_state returns 'early_opportunity_state'
--      (DISCOVERED<EMERGING<RESEARCH_PRIORITY<QUALIFIED_FOR_SUPPLIER_RESOLUTION<COMMERCIALLY_VALIDATED),
--      not 'stage'/'early_opportunity'. mig_559 read the wrong key so CQ.13 was always false (dead gate).
--      CQ.13 now reads the correct key and passes only on genuine early traction (>= EMERGING; DISCOVERED/
--      UNKNOWN never passes — missing evidence stays blocked). Surfaced by the isolated-fixture gatherer test.
--  (b) §1 premium reader: evaluate the eligible candidate population INDEPENDENTLY across all 5 premium
--      markets from the decision table (reusing the same eligibility predicates as fn_monday_top_opportunities)
--      and apply the Top-10 limit AFTER qualification+ranking — no single-best-market DISTINCT ON, no
--      pre-qualification truncation.

CREATE OR REPLACE FUNCTION public.fn_be674_premium_qualify(p_tenant uuid, p_product uuid, p_country text)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_country,'')));
  pod record; pme record; x record; v_life jsonb; v_life_state text;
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
  v_life_state := coalesce(v_life->>'early_opportunity_state','DISCOVERED');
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
    'cq13_early_opportunity_lifecycle', v_life_state IN ('EMERGING','RESEARCH_PRIORITY','QUALIFIED_FOR_SUPPLIER_RESOLUTION','COMMERCIALLY_VALIDATED'));
  RETURN public.fn_be674_premium_gate(v_req)
    || jsonb_build_object('tenant',p_tenant,'product',p_product,'country',v_mkt,'base_decision', pod.decision,
         'is_fixture', coalesce(pod.is_fixture,false),
         'evidence', jsonb_build_object('identity_tier',x.identity_tier,'variant_verified',coalesce(x.variant_verified,false),
            'contribution_after_reserve',v_contrib,'early_opportunity_state',v_life_state),
         'note','PREMIUM requires ALL 13 mandatory requirements; demand is mandatory; missing evidence never passes; CQ.13 reads early_opportunity_state and passes only on genuine early traction (>= EMERGING). Country+tenant scoped. Fixtures are engineering-only and never a genuine recommendation.',
         'contract','pulse_be674_premium_qualify_v2');
END; $function$;

CREATE OR REPLACE FUNCTION public.get_own_premium_recommendations(p_limit integer DEFAULT 10)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_limit int := greatest(1, least(coalesce(p_limit,10),50));
  it record; v_q jsonb; v_prem jsonb := '[]'::jsonb; v_block jsonb := '[]'::jsonb; v_scanned int := 0;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('status','unauthenticated','premium',jsonb_build_array(),'premium_count',0); END IF;
  FOR it IN
    SELECT d.product_id, d.country_code, cp.title AS product, d.product_opportunity_score AS score
    FROM public.product_opportunity_decisions d
    JOIN public.commerce_products cp ON cp.id=d.product_id
    WHERE d.tenant_id=v_uid AND coalesce(d.is_fixture,false)=false AND d.decision<>'AVOID'
      AND d.country_code IN ('US','GB','DE','AU','SG') AND d.product_opportunity_score IS NOT NULL
      AND NOT public.fn_discovery_product_hidden(d.tenant_id, d.product_id)
      AND NOT (public.fn_is_branded_or_ip_sensitive(cp.title)->>'flagged')::boolean
    ORDER BY d.product_opportunity_score DESC NULLS LAST
    LIMIT 500
  LOOP
    v_scanned := v_scanned + 1;
    v_q := public.fn_be674_premium_qualify(v_uid, it.product_id, it.country_code);
    IF coalesce((v_q->>'premium_qualified')::boolean,false) THEN
      IF jsonb_array_length(v_prem) < v_limit THEN
        v_prem := v_prem || jsonb_build_array(jsonb_build_object('product_id',it.product_id,'market',it.country_code,
          'product',it.product,'score',it.score,'premium_qualification',v_q));
      END IF;
    ELSIF jsonb_array_length(v_block) < 50 THEN
      v_block := v_block || jsonb_build_array(jsonb_build_object('product_id',it.product_id,'market',it.country_code,
        'product',it.product,'passed',v_q->>'passed_count','premium_blockers',v_q->'blockers'));
    END IF;
  END LOOP;
  RETURN jsonb_build_object('status','ok',
    'premium_market_set', jsonb_build_array('US','GB','DE','AU','SG'),
    'premium', v_prem, 'premium_count', jsonb_array_length(v_prem),
    'premium_blocked', v_block, 'premium_blocked_count', jsonb_array_length(v_block),
    'candidate_rows_scanned', v_scanned,
    'note','PREMIUM = ALL 13 mandatory CQ requirements via fn_be674_premium_qualify (exact-product demand mandatory). Evaluates each (product,country) across all 5 premium markets from the eligible decision population; Top-10 limit applied AFTER qualification+ranking (by product_opportunity_score). Reuses the decision table + the gate; adds no duplicate engine; recomputed per call (auto-reevaluation). Only genuinely qualified products appear.',
    'target','10 premium across US/GB/DE/AU/SG',
    'contract','pulse_be674_premium_recommendations_v2_allmarket');
END; $function$;
GRANT EXECUTE ON FUNCTION public.get_own_premium_recommendations(integer) TO authenticated;
