-- BE674 §B: attach autonomous premium re-evaluation to the EXISTING monitoring scheduler (cron jobid 3 ->
-- fn_monitor_saved_products_sweep). No new cron/scheduler. Wrapped so a premium-sweep error never breaks
-- the saved-product monitoring sweep.
CREATE OR REPLACE FUNCTION public.fn_monitor_saved_products_sweep(p_stale_days integer DEFAULT 30, p_score_delta numeric DEFAULT 10)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_saved_claims text := current_setting('request.jwt.claims', true);
  r record; v_users int := 0; v_err int := 0; v_checked int := 0; v_events int := 0; v_res jsonb; v_premium jsonb;
BEGIN
  FOR r IN SELECT DISTINCT user_id FROM public.saved_products LOOP
    BEGIN
      PERFORM set_config('request.jwt.claims', json_build_object('sub', r.user_id::text)::text, true);
      v_res := public.fn_monitor_saved_products(NULL, p_stale_days, p_score_delta);
      v_users := v_users + 1;
      v_checked := v_checked + coalesce((v_res->>'checked')::int, 0);
      v_events := v_events + coalesce((v_res->>'events_created')::int, 0);
    EXCEPTION WHEN OTHERS THEN v_err := v_err + 1; END;
  END LOOP;
  PERFORM set_config('request.jwt.claims', coalesce(v_saved_claims, ''), true);
  BEGIN v_premium := public.fn_be674_premium_reeval_sweep();
  EXCEPTION WHEN OTHERS THEN v_premium := jsonb_build_object('status','error'); END;
  RETURN jsonb_build_object('status','ok','ran_at', now(), 'users', v_users, 'errors', v_err,
    'checked', v_checked, 'events_created', v_events, 'stale_days', p_stale_days, 'score_delta', p_score_delta,
    'premium_reeval', v_premium,
    'note', 'recurring stored-evidence re-check + autonomous premium re-evaluation; non-chargeable; no provider call');
END;
$function$;
