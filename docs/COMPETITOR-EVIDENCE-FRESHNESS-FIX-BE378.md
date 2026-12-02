# BE378 — Competitor-evidence freshness fix (observed_at / price_observed_at)

**Executed:** 2026-12-02 · **Migration:** `mig_401` (prod version `20261202180000`). **Scope:** quality/freshness only — no rights-gating, `display_cleared`, score, or customer-publication change; no provider call; no paid credit; no Lovable. **GOLD 11/22 unchanged.** Addresses the pre-existing defect surfaced (and partially mitigated) during BE377.

---

## Problem
Every competitor-evidence row, across **every** source, had `observed_at` and `price_observed_at` NULL — verified: EBAY_BROWSE 1992/1992, DATAFORSEO_SELLERS 18/18, BRIGHTDATA 120/120. The subscriber-facing reader `fn_product_competitor_evidence` computes `freshness.newest_observed_at` / `stale` from those columns, so **freshness/staleness could never compute** for any product/market. Root cause: the **shared** persistence engine `fn_pmc_evaluate` (used by all sources) read `observed_at`/`price_observed_at` from each competitor JSON element but left them NULL whenever callers omitted them — which all ingest callers (eBay, DataForSEO, Bright Data) do.

## Fix (mig_401)
1. **`fn_pmc_evaluate`** — default `observed_at` and `price_observed_at` to `now()` on INSERT when the caller omits them (`coalesce(nullif(c->>'observed_at','')::timestamptz, now())`; `price_observed_at` only when a price exists). Caller-supplied values still honoured. **Only those two VALUES expressions changed** — all counts, saturation, gaps, scores and the return object are unchanged. Source-agnostic, so eBay/DataForSEO/Bright Data all benefit.
2. **Backfill** — `observed_at = created_at` (and `price_observed_at = created_at` where `price_original IS NOT NULL`) on every row where `observed_at IS NULL` (~2,010 historical eBay/DataForSEO rows; Bright Data's 120 were already backfilled under BE377). Conservative and non-destructive (`created_at` ≈ ingest/observation time).
3. **`fn_brightdata_integration_selftest`** — its **global** residue check (check 10) assumed the tables were globally empty of Bright Data rows, which became invalid once BE377 persisted real pilot evidence; it also had a latent `text[] || 'literal'` crash on the failure path. Scoped the residue check to the selftest's own synthetic tenant/product + selftest acquisition key, and switched all failure appends to `array_append`. Logic/assertions unchanged; test-only.

## Verification (prod)
- `observed_at` NULL rows = **0 / 2,130**; priced rows missing `price_observed_at` = **0**.
- Selftests: `fn_brightdata_integration_selftest` **10/10**; `fn_product_competitor_evidence_selftest` **6/6**; `fn_gpd01_aggregate_display_selftest` **5/5**; `fn_dataforseo_demand_sellers_selftest`, `fn_ecommerce_intelligence_contracts_selftest`, `fn_w004_opportunity_scenarios_selftest` all pass. No regression.
- Live evidence: IE pilot freshness now `newest_observed_at` populated, `stale=false`; `display_cleared` still false (publication unchanged); rights boundary intact (uncleared sources still excluded).

## Records
This report + master-doc Addendum 150 + migration file `mig_401` + Build Evidence row BE378 (committed on `claude/sharp-archimedes-n0l0tl`). This is the properly-scoped completion of the suggested-task flagged in BE377. GOLD 11/22 unchanged; no GPD gate closed; 18 Dec 2026 target preserved. Next BE id: BE379.
