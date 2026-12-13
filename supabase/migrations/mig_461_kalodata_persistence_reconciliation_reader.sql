-- mig_461: Canonical Kalodata persistence reconciliation reader (Assignment D §1, P0).
--
-- P0 reconciliation outcome: the "24 persisted candidates (DE10/GB6/US8), 0.3 credits, balance
-- 12.4" finding was CORRECT. The later "zero Kalodata product records" claim was a QUERY DEFECT
-- in the reporting step, NOT a persistence failure. Kalodata product-native candidates are
-- ingested into public.commerce_products by fn_kalodata_ingest_candidates and tagged in the
-- `extended` jsonb:
--     extended->>'provider_product_native' = 'KALODATA'
--     extended ? 'kalodata_product_id'
--     identity_basis = 'platform_id'
-- while the `provenance` column is 'PLATFORM_REPORTED' (it does NOT contain the string
-- "kalodata"). The earlier reconciliation query filtered on provenance::text ~* 'kalodata' and a
-- provenance->>'source'/'provider' coalesce, both of which miss the real tag -> false zero.
-- Verified true state (2026-12-13): 164 Kalodata candidates across 9 markets
-- (DE 33, US 28, GB 24, SG 20, IT 19, MY/FR/PH/ES 10 each); cycle-1 (2026-12-12 22:34) added
-- exactly DE 10 + GB 6 + US 8 = 24; all founder-owned; pilot est_credits_spent 0.3, balance 12.4.
--
-- No ingestion/persistence defect exists. This migration adds a READ-ONLY canonical reconciliation
-- reader so any future count uses the correct tag and the miscount cannot recur. No behaviour
-- change to ingestion, the pilot, or any gate.

CREATE OR REPLACE FUNCTION public.fn_kalodata_persistence_reconciliation()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  WITH k AS (
    SELECT id, user_id, created_at, coalesce(extended->>'market','?') AS market
    FROM public.commerce_products
    WHERE extended->>'provider_product_native' = 'KALODATA'
       OR extended ? 'kalodata_product_id'
  ),
  by_market AS (
    SELECT market, count(*) n, min(created_at) first_seen, max(created_at) last_seen
    FROM k GROUP BY market
  ),
  ps AS (SELECT last_balance, est_credits_spent, pilot_markets, last_dispatch_date FROM public.kalodata_pilot_state WHERE singleton LIMIT 1)
  SELECT jsonb_build_object(
    'contract','pulse_kalodata_persistence_reconciliation_v1',
    'canonical_tag','commerce_products.extended->>''provider_product_native''=''KALODATA'' (also extended ? ''kalodata_product_id''); provenance=''PLATFORM_REPORTED'' (NOT a kalodata string)',
    'total_persisted', (SELECT count(*) FROM k),
    'distinct_markets', (SELECT count(*) FROM by_market),
    'all_founder_owned', (SELECT bool_and(user_id = '7c8ddf9d-172c-4a89-a402-bb7066228b61'::uuid) FROM k),
    'per_market', (SELECT jsonb_object_agg(market, jsonb_build_object('n',n,'first_seen',first_seen,'last_seen',last_seen)) FROM by_market),
    'pilot_state', (SELECT to_jsonb(ps) FROM ps),
    'note','Read-only reconciliation. Kalodata candidates are commerce_products rows tagged in extended, not provenance; count by the canonical_tag above. UNKNOWN market stored as ? when extended->>market absent.'
  );
$function$;
