# P0 — Catalogue-to-My-Research Evidence Continuity

**Date:** 2026-12-25 · **Status:** fixed, applied to production, verified end-to-end, recorded. Backend `mig_570` (+ `mig_570b`) applied via authorized `apply_migration`; frontend `67f7f0b` on `main` pushed + published via `deploy_project`. No paid provider calls, no fabricated evidence, no weakened qualification gates, no Lovable expenditure.

## Symptom (founder acceptance test)
After adopting the GB shared-catalogue product `3dd1a905-18a8-4be7-9cb8-e4c3fa880feb` into My research, the authorized Kalodata commercial intelligence (revenue, estimated units sold, revenue growth, observed price, evidence dates, source attribution) was **missing** — the adopted product appeared but with blank metrics.

## Trace (catalogue → adoption → storage → readers → render)
- **Catalogue source:** `platform_catalogue` row `3dd1a905` → `source_product_id = de943fc4-…` (the founder's own discovery, `user_id 7c8ddf9d`). The catalogue row holds no metric columns; the card's metrics derive from the source product.
- **Source evidence:** source product `de943fc4` has `extended.kalodata_metrics` (revenue_gmv 44745.87, sales_units 2977, selling_price 15.03, revenue_growth_rate 20.31 [7-day], channel revenue, observed_at 2026-12-08, `metric_class PROVIDER_ESTIMATE`) **and** one canonical `commerce_signals` row (`COMMERCE_PRODUCT_NATIVE`, source `kalodata`). The metrics in `extended` are `backfilled_from: retained_commerce_signal` — i.e. `commerce_signals` is the primary carrier.
- **Adoption (`fn_catalogue_adopt`):** mints a private `commerce_products` copy and **carries `extended.kalodata_metrics`** (via `v_native`) — good — but **never creates the tenant's `commerce_signals` row and never sets `observed_price`**. The adopted product `28a6f4a2` (subscriber `17bb631a`) therefore had `kalodata_metrics` in `extended` but **0 signal rows** and `observed_price = null`.
- **Readers:** `fn_product_explorer` (drives the My Research list + the individual drawer's commercial metrics) sources revenue/units/growth **only from `commerce_signals`** and price from `commerce_products.observed_price`. The adopted product surfaced via the `ADOPTED_RESEARCH` branch but with **every commercial metric blank**. (`fn_ecommerce_product_intelligence_core` returns evidence families / identity / observed counts, not these metrics.)

**Root cause:** adoption persisted the metrics only into `extended` (a backfill copy), not into the canonical `commerce_signals` row / `observed_price` that every subscriber-facing reader consumes.

## Fix — `mig_570` (no new infrastructure, no provider calls, no fabricated evidence)
1. **`fn_adopt_carry_metric_signal(uid, pid, catalogue_id, market, title, km)`** — shared helper that, from the already-carried authorized `kalodata_metrics`, restores the canonical `COMMERCE_PRODUCT_NATIVE` `commerce_signals` row for the adopting tenant and sets `observed_price` (only when unset — never clobbers a verified local price). Preserves the **original measurement instant** (`observed_at`) and the **original 7-day revenue growth** (never substitutes a catalogue/opportunity growth). Idempotent on the tenant-scoped `(user_id, dedup_key)` unique index (`dedup_key = catalogue_adopt:<cat>:<mkt>:commerce_product_native`).
2. **`fn_catalogue_adopt`** (→ `platform_catalogue_adopt_v6`) — calls the helper on both the new-adoption and re-adopt (self-heal) paths; returns `metric_continuity`. The opportunity decision is untouched (`RESEARCH`/`ADOPTED_RESEARCH`, band/score `NULL`) — **no promotion**.
3. **`fn_reconcile_adopted_catalogue_metrics()`** — backfills already-adopted products missing the signal, using existing authorized evidence only (no provider calls). Idempotent.
4. **`fn_catalogue_adopt_metric_continuity_selftest()`** — fixture regression: helper restores signal+price; idempotent; metrics preserved with original window (growth not substituted); tenant isolation; **no promotion** (no decision row created); reconcile scoped. **Result: PASS (6/6).**

## Frontend — item 7 (`67f7f0b`)
- The ambiguous **"Sales"** units tile → **"Estimated Units Sold"** on the shared-catalogue full-page view (`catalogue-product-page.tsx`) and the My Research explorer card (`product-explorer.tsx`); the catalogue tile also carries the "Provider estimate" sub (provider estimate kept distinct from verified local figures — item 5). German i18n added.
- **Duplicated compliance warning removed:** when an authoritative `restrictionLabel` is present it is shown once; the generic "Compliance not established…" line is only a fallback when no label exists. All mandatory disclosures retained (not-cleared-for-store/advertising, conformity evidence, research-compliance-restriction disclaimer, aging).
- Tests: rename + single-restriction assertions added; full suite **1308 passing**, tsc clean, `vite build` exit 0.

## Verification (production, subscriber `17bb631a`, product `28a6f4a2`, GB)
- Stored: `observed_price = 15.03`; `commerce_signals` `COMMERCE_PRODUCT_NATIVE` count = 1; decision `ADOPTED_RESEARCH` / band `-` / score `-` (unchanged — not promoted).
- `fn_product_explorer` (as the subscriber) now returns: price 15.03 GBP, revenue 44745.87, estimated units 2977, growth 20.31 `revenue_7d_pct` VERIFIED (original 7-day window preserved, not substituted), source KALODATA, `metrics_basis = {provenance: PROVIDER_REPORTED, reporting_window: LAST_7_DAYS, revenue_estimated: true}` (provider estimate clearly distinct), `opportunity_band`/`opportunity_score` null (no promotion), freshness honestly stale (evidence is from 2026-12-08).
- Reconciliation second run: `candidates: 0` (idempotent — already healed).

## Controls preserved
Tenant isolation (signal `user_id` = adopting tenant, `TENANT_PRIVATE`, dedup scoped per tenant); country scope (`value.market`); provider estimates labelled `PROVIDER_ESTIMATE`/`PLATFORM_REPORTED` distinct from verified local price; **no promotion** (band/score owned by `product_opportunity_decisions`, untouched); 13 premium qualification requirements, Product Asset Lock, source permissions intact; CLI.01, LEAN.08, BE674 + CJ ticket `T202612241211272061` unaffected; GOLD 11/22.
