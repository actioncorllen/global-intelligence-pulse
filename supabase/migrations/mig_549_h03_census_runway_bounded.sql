-- mig_549 — H.03 closeout §3: bounded 30-day temporal census runway (no uncontrolled expenditure).
--
-- The GPD.08 temporal census needs a 30-DAY SPAN, not maximal daily density. A full daily 4-assignment tick
-- costs 24cr/day (= ~720cr/30d) — more than necessary. Every-3-days spans the full 30 days at ~11 readings
-- for ~264cr, bounded in EVERY dimension: per_day_cap=1, trial max_searches, AUTOMATION budget ceiling,
-- budget expiry, trial expiry, and discovery_orchestration_control.emergency_stop. Reuses the 4 EXISTING
-- monitoring assignments (no duplicate monitoring). The tick passes no_cache=true (mig_547) so it never
-- reuses a cached snapshot as a fresh observation.
--
-- Applied via MCP execute_sql on prod (nxaunmyihhjixxxljcqt); reconciled into schema_migrations.

-- 1. Reschedule the tick to every 3 days at 03:07 UTC (was daily in mig_547).
SELECT cron.schedule('pricesapi-monitor-trial-tick', '7 3 */3 * *', 'SELECT public.fn_pricesapi_monitor_trial_tick()');

-- 2. Extend the bounded AUTOMATION budget to cover ~44 census searches (6cr each) over the 30-day span.
UPDATE public.provider_call_budget
   SET max_calls = 264, expires_at = '2027-01-24T00:00:00Z'
 WHERE id = 'd85f4dcb-5e4f-481e-9c94-78d5fc9e7996' AND provider='PRICESAPI' AND market='AUTOMATION';

-- 3. Extend the trial window + search cap to the bounded 30-day census (26 already dispatched + up to 44 more = 70).
UPDATE public.pricesapi_monitor_trial
   SET active=true, stopped_at=NULL, stopped_reason=NULL,
       ends_at='2027-01-24T00:00:00Z', max_searches=70,
       note='PA-R.03 bounded Strateloq-controlled 30-DAY TEMPORAL CENSUS (GPD.08). Every-3-days cron (03:07 UTC); 4 reused assignments; <=1 search/assignment/day; <=70 total searches; <=264-credit AUTOMATION ceiling; 30-day span to 2027-01-24; comparable-market scope (category-level, NOT exact-product); no_cache=true (never reuses cached snapshot as fresh); reuses adapter+ingest+saved_product_monitor_state.';
