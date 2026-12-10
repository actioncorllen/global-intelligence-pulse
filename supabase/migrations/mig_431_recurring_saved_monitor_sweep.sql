-- mig_431 — BE389 §1/§2/§3: establish RECURRING monitoring for saved products, reusing the
-- existing non-chargeable per-user driver and the existing pg_cron scheduler.
--
-- Context: mig_428 enrols a product (baseline) at save time, but that is not recurring monitoring.
-- The existing per-user re-check driver fn_monitor_saved_products (loops the caller's saved_products,
-- re-snapshots STORED evidence via fn_saved_product_evidence_snapshot and applies via fn_monitor_apply)
-- is NON-CHARGEABLE (no net.http / pg_net) but is auth.uid()-scoped, so it cannot run in cron directly.
-- fn_reliability_monitor (which uses pg_net to fetch FRESH provider evidence) is the CHARGEABLE path and
-- is deliberately NOT scheduled here — chargeable evidence acquisition stays separately gated.
--
-- This adds a thin service-role batch that REUSES fn_monitor_saved_products once per distinct saved-products
-- user (simulating each user's context), so there is no duplicate monitoring logic. It is scheduled on the
-- EXISTING pg_cron scheduler (one new job), alongside discovery-refresh-reconcile. Non-chargeable; idempotent
-- (events are deduped by dedupe_key; a re-check with unchanged stored evidence creates no new events).

CREATE OR REPLACE FUNCTION public.fn_monitor_saved_products_sweep(p_stale_days int DEFAULT 30, p_score_delta numeric DEFAULT 10)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_saved_claims text := current_setting('request.jwt.claims', true);
  r record;
  v_users int := 0; v_err int := 0; v_checked int := 0; v_events int := 0;
  v_res jsonb;
BEGIN
  -- Drive the existing per-user, non-chargeable re-check once per saved-products user.
  FOR r IN SELECT DISTINCT user_id FROM public.saved_products LOOP
    BEGIN
      PERFORM set_config('request.jwt.claims', json_build_object('sub', r.user_id::text)::text, true);
      v_res := public.fn_monitor_saved_products(NULL, p_stale_days, p_score_delta);
      v_users := v_users + 1;
      v_checked := v_checked + coalesce((v_res->>'checked')::int, 0);
      v_events := v_events + coalesce((v_res->>'events_created')::int, 0);
    EXCEPTION WHEN OTHERS THEN
      v_err := v_err + 1;  -- one user's failure must not abort the sweep
    END;
  END LOOP;
  PERFORM set_config('request.jwt.claims', coalesce(v_saved_claims, ''), true);
  RETURN jsonb_build_object('status','ok','ran_at', now(), 'users', v_users, 'errors', v_err,
    'checked', v_checked, 'events_created', v_events, 'stale_days', p_stale_days, 'score_delta', p_score_delta,
    'note', 'recurring stored-evidence re-check; non-chargeable; no provider call');
END;
$function$;

REVOKE ALL ON FUNCTION public.fn_monitor_saved_products_sweep(int, numeric) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_monitor_saved_products_sweep(int, numeric) TO service_role;

-- Schedule on the EXISTING pg_cron scheduler (upsert by name). Daily 03:17 UTC (off-peak, non-:00).
SELECT cron.schedule('saved-products-monitor-sweep', '17 3 * * *', $cron$SELECT public.fn_monitor_saved_products_sweep(30, 10)$cron$);