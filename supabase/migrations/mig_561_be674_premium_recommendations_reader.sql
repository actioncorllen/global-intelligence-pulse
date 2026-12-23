-- BE674 §2/§4: premium recommendations reader. ADDITIVE — reuses fn_monday_top_opportunities (no engine
-- rewrite, no duplicate) and governs PREMIUM promotion through the mandatory 13-requirement gate
-- (fn_be674_premium_qualify). Stateless: recomputed each call, so it auto-reflects evidence changes
-- (promote/downgrade) without a duplicate job. Country+tenant scoped; fixtures never surface.
CREATE OR REPLACE FUNCTION public.get_own_premium_recommendations(p_limit integer DEFAULT 10)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_limit int := greatest(1, least(coalesce(p_limit,10),50));
  v_base jsonb; it jsonb; v_q jsonb; v_prem jsonb := '[]'::jsonb; v_block jsonb := '[]'::jsonb;
  v_pid uuid; v_mkt text;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('status','unauthenticated','premium',jsonb_build_array(),'premium_count',0); END IF;
  v_base := public.fn_monday_top_opportunities(v_uid, 50);
  FOR it IN SELECT * FROM jsonb_array_elements(coalesce(v_base->'ready_to_test','[]'::jsonb)) LOOP
    v_pid := nullif(it->>'product_id','')::uuid;
    v_mkt := upper(coalesce(nullif(it->>'best_market',''), nullif(it->>'country',''), ''));
    IF v_pid IS NULL OR v_mkt='' THEN CONTINUE; END IF;
    v_q := public.fn_be674_premium_qualify(v_uid, v_pid, v_mkt);
    IF coalesce((v_q->>'premium_qualified')::boolean,false) THEN
      v_prem := v_prem || jsonb_build_array(it || jsonb_build_object('premium_qualification', v_q));
    ELSE
      v_block := v_block || jsonb_build_array(jsonb_build_object('product_id',v_pid,'best_market',v_mkt,
        'product', it->>'product','passed', v_q->>'passed_count','premium_blockers', v_q->'blockers'));
    END IF;
    EXIT WHEN jsonb_array_length(v_prem) >= v_limit;
  END LOOP;
  RETURN jsonb_build_object('status','ok',
    'premium_market_set', jsonb_build_array('US','GB','DE','AU','SG'),
    'premium', v_prem, 'premium_count', jsonb_array_length(v_prem),
    'premium_blocked', v_block, 'premium_blocked_count', jsonb_array_length(v_block),
    'ready_to_test_considered', jsonb_array_length(coalesce(v_base->'ready_to_test','[]'::jsonb)),
    'note','PREMIUM = ALL 13 mandatory CQ requirements via fn_be674_premium_qualify (exact-product demand is mandatory). Reuses the existing top-opportunity engine; adds no duplicate engine or job; recomputed per call (auto-reevaluation). Only genuinely qualified products appear.',
    'target','10 premium across US/GB/DE/AU/SG',
    'contract','pulse_be674_premium_recommendations_v1');
END; $function$;
GRANT EXECUTE ON FUNCTION public.get_own_premium_recommendations(integer) TO authenticated;
