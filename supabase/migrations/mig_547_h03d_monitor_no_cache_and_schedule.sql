-- mig_547 — H.03D §4/§3: monitoring must observe the LIVE market (never the H.03C cache) + schedule the tick.
--
-- §4 anti-waste: the H.03C durable response cache would let a scheduled monitoring tick read a <24h cached
-- snapshot as if it were fresh market evidence (defeating change detection). FIX: the edge (v19) skips the
-- cache READ when the request carries no_cache=true, and fn_pricesapi_monitor_trial_tick now sets no_cache=true
-- on its search body. Verified live: a no_cache=true call on an already-cached query did a FRESH charged call
-- (served_from_cache=null, cost 6); the same query WITHOUT no_cache returned cache_hit cost 0.
--
-- §3 monitoring: the intended daily tick was NOT actually scheduled in pg_cron (only the saved-products sweep
-- was), which is why the trial never resumed after 2026-12-16 (budget_exhausted). Scheduled it at 03:07 UTC,
-- reusing the 4 EXISTING assignments (no duplicate monitoring). It self-caps: <=1 search/assignment/day,
-- <=40 searches, the AUTOMATION budget ceiling, 7-day trial auto-expiry, and discovery_orchestration_control
-- emergency_stop. The trial was reactivated under a fresh bounded AUTOMATION budget so the GPD.08 temporal
-- census can begin accumulating (FULL 30-day census remains an elapsed-time dependency).

-- 1. monitor tick: add no_cache=true to the edge search body (idempotent).
DO $f$ DECLARE src text; newsrc text; BEGIN
  PERFORM set_config('check_function_bodies','off',true);
  src := pg_get_functiondef('public.fn_pricesapi_monitor_trial_tick()'::regprocedure);
  IF position('''no_cache'',true' in src) > 0 THEN
    RAISE NOTICE 'monitor tick already sets no_cache';
  ELSE
    newsrc := replace(src, 'jsonb_build_object(''action'',''search'',''q'',v_a.term', 'jsonb_build_object(''action'',''search'',''no_cache'',true,''q'',v_a.term');
    IF newsrc = src THEN RAISE EXCEPTION 'mig_547: tick search-body pattern not found'; END IF;
    EXECUTE newsrc;
  END IF;
END $f$;

-- 2. Schedule the daily tick (idempotent via cron.schedule upsert-by-name).
SELECT cron.schedule('pricesapi-monitor-trial-tick', '7 3 * * *', 'SELECT public.fn_pricesapi_monitor_trial_tick()');
