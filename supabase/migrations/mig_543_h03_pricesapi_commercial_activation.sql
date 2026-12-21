-- mig_543 — H.03: PricesAPI full commercial activation + ingest currency-fallback defect fix.
--
-- WRITTEN COMMERCIAL PERMISSION (recorded):
--   Andrew Yang (andrew@pricesapi.io) confirmed on 2026-12-21 that the commercial approval granted
--   on 2026-12-11 remains valid for BOTH pay-as-you-go credits AND monthly subscriptions. A $49/month
--   Developer plan is available (discounted until 2026-12-31) but is OPTIONAL — a monthly subscription
--   is NOT mandatory. This supersedes the earlier mig_491 assumption that commercial display was withheld
--   "until the $49 Developer plan activates (pinned 7 Jan 2027)": that precondition is now obsolete.
--
-- Rights registry (verified before this change): PRICESAPI already had analyse_cleared = display_derived_cleared
--   = provider_display_grant = TRUE; the ONLY flag gating subscriber display was commercial_display_active = false.
--
-- RESTRICTIONS PRESERVED (unchanged — enforced by the existing readers fn_pricesapi_research_read /
--   fn_stage1_commerce_evidence): derived intelligence only; raw retailer images/URLs and seller identities
--   are WITHHELD from subscribers; no raw-data resale, downloads or external redistribution; tenant + country
--   isolation; approved founding-member entitlement gate; product release controls; fail-closed by default.
--   Subscribers can NEVER invoke provider acquisition (edge subscriber_acquisition_forbidden); they read only
--   persisted, rights-gated derived evidence.
--
-- Applied in session (reconciled into schema_migrations; see docs BE661 §23). No schema change; no new provider;
-- no new integration; reuses provider_call_budget + provider_call_ledger + fn_pricesapi_targeted_research_dispatch.

-- ───────────────────────────────────────────────────────────────────────────────────────────────────────
-- 1. DEFECT FIX (demonstrated during the H.03 pilot): fn_pricesapi_ingest_observations stored the uppercase
--    MARKET CODE (e.g. 'AU','DE') in market_price_observations.currency whenever the commercial band was empty
--    (coalesce(v_comm_cur, upper(v_mkt))). A currency column must hold a real currency or NULL — never a
--    country code. Fix: fall back to the category-band currency (v_cat_cur); NULL if both are unknown.
--    Internal-only (the subscriber reader uses per-row price_currency, which was always correct). Retested:
--    a fresh AU ingest after the fix stores 'AUD'.
DO $fix$
DECLARE src text; newsrc text;
BEGIN
  PERFORM set_config('check_function_bodies','off',true);
  src := pg_get_functiondef('public.fn_pricesapi_ingest_observations(uuid,uuid,text,jsonb,text,text,timestamptz)'::regprocedure);
  IF position('coalesce(v_comm_cur, v_cat_cur)' in src) > 0 THEN
    RAISE NOTICE 'ingest currency fallback already fixed; skipping';
  ELSE
    newsrc := replace(src, 'coalesce(v_comm_cur, upper(v_mkt))', 'coalesce(v_comm_cur, v_cat_cur)');
    IF newsrc = src THEN RAISE EXCEPTION 'mig_543: currency fallback pattern not found'; END IF;
    EXECUTE newsrc;
  END IF;
END $fix$;

-- 1b. Correct any already-persisted observation rows that stored a market code as the currency.
UPDATE public.market_price_observations o
   SET currency = sub.cur
FROM (
  SELECT c.product_id, lower(c.country_code) AS mkt,
         (array_agg(c.price_currency ORDER BY (c.price_source_class='COMPARABLE_PRODUCT_PRICE') DESC NULLS LAST))[1] AS cur
  FROM public.product_market_competitors c
  WHERE c.source='PRICESAPI' AND c.price_currency IS NOT NULL
  GROUP BY c.product_id, lower(c.country_code)
) sub
WHERE o.source='PRICESAPI' AND o.product_id=sub.product_id AND lower(o.market)=sub.mkt
  AND upper(o.currency) IN ('AU','DE','US','GB','SG','FR','ES','IT','CA','NL','BE','AT','CH','IE','PL','HK','MY','PH');

-- ───────────────────────────────────────────────────────────────────────────────────────────────────────
-- 2. COMMERCIAL ACTIVATION: enable PricesAPI commercial display under the written commercial permission.
--    fn_pricesapi_display_active() = commercial_display_active AND display_derived_cleared AND provider_display_grant.
--    The reader entitlement gate still applies (paid subscriptions remain disabled at the platform level, so there
--    is no live subscriber audience yet — this makes the authorized capability ready, not externally exposed).
UPDATE public.catalogue_source_rights
   SET commercial_display_active = true, updated_at = now()
 WHERE source_provider = 'PRICESAPI';
