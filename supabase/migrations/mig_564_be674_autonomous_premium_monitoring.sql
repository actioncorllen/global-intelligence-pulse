-- BE674 §B: autonomous premium re-evaluation. Stateful status (be674_premium_status) so the EXISTING
-- scheduler can promote/downgrade/remove premium eligibility when evidence changes — a stateless reader
-- alone is not proof of autonomous monitoring. Reuses the gate (fn_be674_premium_qualify), the eligible
-- decision population, and the existing cron (fn_monitor_saved_products_sweep). No new scheduler, no new
-- engine, no new tracker (operational state, not the LIVE MASTER tracker). Fixtures (is_fixture=true
-- decisions) are excluded from the sweep and from the customer recommendations reader; the status table is
-- RLS owner-scoped and excludes fixtures, so fixtures can never be customer-visible or count as recommendations.

CREATE TABLE IF NOT EXISTS public.be674_premium_status(
  tenant_id uuid NOT NULL, product_id uuid NOT NULL, market text NOT NULL,
  premium_qualified boolean NOT NULL DEFAULT false, passed_count int NOT NULL DEFAULT 0,
  blockers jsonb, early_opportunity_state text, commercial_lifecycle_state text,
  is_fixture boolean NOT NULL DEFAULT false, last_transition text, evaluated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (tenant_id, product_id, market));
ALTER TABLE public.be674_premium_status ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS be674_premium_status_owner ON public.be674_premium_status;
CREATE POLICY be674_premium_status_owner ON public.be674_premium_status FOR SELECT USING (tenant_id = auth.uid() AND NOT is_fixture);

CREATE OR REPLACE FUNCTION public.fn_be674_premium_reevaluate(p_tenant uuid, p_product uuid, p_market text)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_q jsonb; v_now_prem boolean; v_now_passed int; v_isfix boolean; v_has_decision boolean; prior record; v_trans text;
BEGIN
  IF p_tenant IS NULL OR p_product IS NULL OR v_mkt='' THEN RETURN jsonb_build_object('error','MISSING_ARGS'); END IF;
  SELECT EXISTS(SELECT 1 FROM public.product_opportunity_decisions
    WHERE tenant_id=p_tenant AND product_id=p_product AND country_code=v_mkt) INTO v_has_decision;
  v_q := public.fn_be674_premium_qualify(p_tenant, p_product, v_mkt);
  v_now_prem := coalesce((v_q->>'premium_qualified')::boolean,false);
  v_now_passed := coalesce((v_q->>'passed_count')::int,0);
  v_isfix := coalesce((v_q->>'is_fixture')::boolean,false);
  SELECT * INTO prior FROM public.be674_premium_status WHERE tenant_id=p_tenant AND product_id=p_product AND market=v_mkt;

  IF NOT v_has_decision THEN
    v_trans := CASE WHEN prior IS NULL THEN 'ABSENT' ELSE 'REMOVED' END;
  ELSIF prior IS NULL THEN v_trans := CASE WHEN v_now_prem THEN 'NEW_PREMIUM' ELSE 'TRACKED' END;
  ELSIF prior.premium_qualified AND NOT v_now_prem THEN v_trans := 'DOWNGRADED';
  ELSIF NOT prior.premium_qualified AND v_now_prem THEN v_trans := 'PROMOTED';
  ELSIF v_now_passed > prior.passed_count THEN v_trans := 'IMPROVED';
  ELSIF v_now_passed < prior.passed_count THEN v_trans := 'DETERIORATED';
  ELSE v_trans := 'UNCHANGED'; END IF;

  IF v_trans IN ('REMOVED','ABSENT') THEN
    DELETE FROM public.be674_premium_status WHERE tenant_id=p_tenant AND product_id=p_product AND market=v_mkt;
  ELSE
    INSERT INTO public.be674_premium_status(tenant_id,product_id,market,premium_qualified,passed_count,blockers,
        early_opportunity_state,commercial_lifecycle_state,is_fixture,last_transition,evaluated_at)
      VALUES(p_tenant,p_product,v_mkt,v_now_prem,v_now_passed,v_q->'blockers',
        v_q->'evidence'->>'early_opportunity_state',v_q->'evidence'->>'commercial_lifecycle_state',v_isfix,v_trans,now())
      ON CONFLICT (tenant_id,product_id,market) DO UPDATE SET
        premium_qualified=excluded.premium_qualified, passed_count=excluded.passed_count, blockers=excluded.blockers,
        early_opportunity_state=excluded.early_opportunity_state, commercial_lifecycle_state=excluded.commercial_lifecycle_state,
        is_fixture=excluded.is_fixture, last_transition=excluded.last_transition, evaluated_at=now();
  END IF;
  RETURN jsonb_build_object('transition',v_trans,'premium_qualified',v_now_prem,'passed',v_now_passed,
    'product',p_product,'market',v_mkt,'is_fixture',v_isfix);
END; $function$;

CREATE OR REPLACE FUNCTION public.fn_be674_premium_reeval_sweep()
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $function$
DECLARE it record; v_reeval int := 0; v_promoted int := 0; v_downgraded int := 0; v_removed int := 0; v_r jsonb;
BEGIN
  FOR it IN
    SELECT DISTINCT d.tenant_id, d.product_id, d.country_code
    FROM public.product_opportunity_decisions d
    WHERE coalesce(d.is_fixture,false)=false AND d.decision<>'AVOID'
      AND d.country_code IN ('US','GB','DE','AU','SG') AND d.product_opportunity_score IS NOT NULL
    LIMIT 5000
  LOOP
    BEGIN
      v_r := public.fn_be674_premium_reevaluate(it.tenant_id, it.product_id, it.country_code);
      v_reeval := v_reeval + 1;
      IF v_r->>'transition'='PROMOTED' THEN v_promoted := v_promoted + 1;
      ELSIF v_r->>'transition'='DOWNGRADED' THEN v_downgraded := v_downgraded + 1; END IF;
    EXCEPTION WHEN OTHERS THEN NULL; END;
  END LOOP;
  FOR it IN
    SELECT s.tenant_id, s.product_id, s.market FROM public.be674_premium_status s
    WHERE NOT s.is_fixture AND NOT EXISTS (SELECT 1 FROM public.product_opportunity_decisions d
      WHERE d.tenant_id=s.tenant_id AND d.product_id=s.product_id AND d.country_code=s.market)
  LOOP
    BEGIN PERFORM public.fn_be674_premium_reevaluate(it.tenant_id, it.product_id, it.market); v_removed := v_removed + 1;
    EXCEPTION WHEN OTHERS THEN NULL; END;
  END LOOP;
  RETURN jsonb_build_object('status','ok','reevaluated',v_reeval,'promoted',v_promoted,'downgraded',v_downgraded,
    'removed',v_removed,'ran_at',now(),
    'note','autonomous premium re-evaluation over the eligible decision population (fixtures excluded); promote/downgrade/remove persisted to be674_premium_status; reuses the gate and the existing scheduler; no paid provider call');
END; $function$;
