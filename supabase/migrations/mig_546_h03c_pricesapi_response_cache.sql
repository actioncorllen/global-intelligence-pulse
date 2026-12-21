-- mig_546 — H.03C §6: durable PricesAPI response cache (anti-waste idempotency + timeout recovery).
--
-- "Increasing the timeout alone is not sufficient proof that duplicate expenditure cannot recur." This adds a
-- durable cache that the pricesapi-execute edge function reads BEFORE a billable call and writes AFTER a
-- charged call (edge version 18):
--   • IDEMPOTENCY: a FRESH (<24h) identical billable request (same action|market|params) is served from this
--     cache with cost_credits = 0 and NO provider call — duplicate research cannot re-charge.
--   • DURABLE PERSISTENCE: every paid result is committed here in the edge's own request, so a dropped or
--     timed-out HTTP response to the caller does NOT lose the paid data.
--   • SAFE RETRY / RECOVERY: a retry of the same research hits the cache (cost 0) and returns the result for
--     ingestion — so a charged-but-not-ingested timeout is recoverable without a second charge.
-- Verified live: first call cost 6; identical re-dispatch returned cache_hit=true, cost_credits=0.
--
-- Service-role only (the edge uses the service key). Not exposed to anon/authenticated. A PostgREST schema
-- reload (NOTIFY pgrst,'reload schema') is required after creation so the edge's client can see the table.

CREATE TABLE IF NOT EXISTS public.pricesapi_response_cache (
  cache_key   text PRIMARY KEY,         -- sha256(action|market|params)
  action      text NOT NULL,
  market      text,
  params      jsonb,
  result      jsonb NOT NULL,           -- the raw provider result (durably persisted on charge)
  credits_used numeric,
  http_status int,
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_pricesapi_response_cache_created ON public.pricesapi_response_cache (created_at);
REVOKE ALL ON public.pricesapi_response_cache FROM anon, authenticated;

NOTIFY pgrst, 'reload schema';
