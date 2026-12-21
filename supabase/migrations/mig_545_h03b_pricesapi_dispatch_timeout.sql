-- mig_545 — H.03B §6: raise fn_pricesapi_targeted_research_dispatch HTTP timeout 25s -> 75s.
--
-- Demonstrated defect (H.03B): under current PricesAPI latency a single search (the edge performs
-- limits-before + search + limits-after; products_ms alone reached ~21s for broad queries) exceeded the
-- dispatch's hardcoded CURLOPT_TIMEOUT_MS = 25000. The edge still COMMITTED its side (PricesAPI charged +
-- provider_call_ledger + budget reconcile), but the Postgres dispatch transaction aborted on the net.http
-- timeout BEFORE fn_pricesapi_ingest_observations ran — so credits were spent with NO persisted evidence
-- (charged-but-not-ingested). Observed waste: ~26 credits across the H.03B broadening attempts.
--
-- FIX: raise the per-call timeout to 75000 ms so the dispatch waits for the slower (but successful) edge
-- response and completes the ingest in the same transaction. Verified: Shark (US, 38 offers / 36 sellers)
-- and Leopard tote (GB, 71 offers / 71 sellers) both dispatched + ingested cleanly after the change.
-- Also protects the scheduled-monitoring path (fn_pricesapi_monitor_trial_tick dispatches the same way).
-- No other behavior change; auth/metering/nonce/emergency-stop all unchanged.

DO $fix$
DECLARE src text; newsrc text;
BEGIN
  PERFORM set_config('check_function_bodies','off',true);
  src := pg_get_functiondef('public.fn_pricesapi_targeted_research_dispatch(uuid,uuid,text,text,text,int,boolean)'::regprocedure);
  IF position($q$'CURLOPT_TIMEOUT_MS', '75000'$q$ in src) > 0 THEN
    RAISE NOTICE 'dispatch timeout already 75000';
  ELSE
    newsrc := replace(src, $q$http_set_curlopt('CURLOPT_TIMEOUT_MS', '25000')$q$, $q$http_set_curlopt('CURLOPT_TIMEOUT_MS', '75000')$q$);
    IF newsrc = src THEN RAISE EXCEPTION 'mig_545: dispatch timeout pattern not found'; END IF;
    EXECUTE newsrc;
  END IF;
END $fix$;
