# PricesAPI Evidence Persistence Closeout (EXECUTED — free backend correction)

**Date:** 2026-12-11 · **Branch:** `claude/sharp-archimedes-n0l0tl` · **Supabase prod:** `nxaunmyihhjixxxljcqt`
**Migration:** `mig_443_pricesapi_evidence_persistence` (applied via migration history).
**Continues:** mig_442 / commit `4268713`; Package B FE `fcec7a4`+`02cef03`; Build Evidence row 522.
**Spend:** **$0** — backend only; no Lovable build, no provider call, no subscription/top-up. **GOLD 11/22 preserved.**

---

## 1 — Root cause (corrects the Package B §1 partial finding)

`fn_pricesapi_normalize` computes, per observation scope, `product_count`, `offer_count` and
`distinct_seller_count` — the latter being **distinct seller DOMAINS deduplicated across all
non-artifact products in the payload** (per-product counts are NOT summed). The ingest
`fn_pricesapi_ingest_observations` **already persisted these**: `market_price_observations.sample_size
= distinct_seller_count`, `.total_listings = offer_count`, with `provenance.price_source_class`
classifying comparable vs exact; the same counts are also captured in
`saved_product_monitor_state.last_snapshot` for over-time comparison.

**So the seller/offer evidence was never actually lost.** My Package B §1 conclusion that it "was not
persisted" was **incomplete** — I inspected `product_market_competitors` (comparable products only) and
`product_market_evaluations` (empty join) but **not** `market_price_observations`. The real defect was
that the **research reader `fn_pricesapi_research_read` reads only `product_market_competitors`**, so it
never surfaced the persisted counts; `mig_442` then returned `distinct_sellers`/`offers` as UNKNOWN
**overly conservatively**. (The "US 7 / GB 6 sellers" figures quoted earlier were incorrect; the real
persisted values are **US 14 sellers / 14 offers, GB 13 sellers / 20 offers** for the humidifier.)

## 2 — Permanent correction (`mig_443`) — reuse-first, no new table/pipeline

**Storage reused:** `market_price_observations` (the existing per-observation-scope table) — no new
table, no duplicate ingestion pipeline, no provider integration, no new monitoring system.

- **PART A — Ingest (independent retention + explicit aggregate):** `fn_pricesapi_ingest_observations`
  now scopes its replace by `price_source_class`, so a **comparable** and an **exact** observation for
  the same product+market coexist (retained independently) instead of overwriting. It also records an
  explicit, honestly-named derived-aggregate block in `market_price_observations.provenance.aggregate`:
  `evidence_class`, `is_exact`, `product_count`, `distinct_seller_count`, `offer_count`, `currency`,
  `observed_at`, `observation_scope`, `dedup_method` ("distinct seller domains within observation scope;
  per-product counts NOT summed"), `census:false`. No raw payloads, merchant identities beyond product
  titles, imagery or retailer URLs are retained (unchanged).
- **PART B — Reader (surface honestly, preserve mig_442):** `fn_pricesapi_research_read` now returns,
  each as a **distinct** metric: `comparable_products` (count of comparable product rows — mig_442
  semantics preserved), `distinct_sellers` (persisted deduped observed comparable-product sellers;
  UNKNOWN where no observation), `offers` (comparable offer count; UNKNOWN otherwise), and — **only where
  an EXACT observation exists (authoritative identity)** — `exact_products`, `exact_product_sellers`,
  `exact_product_offers` (else UNKNOWN). Guardrails in the payload: `saturation:'UNKNOWN'` +
  `saturation_note`, `observation.is_market_census:false`, and a `metric_basis` string stating comparable
  products are not sellers, offers are not distinct sellers, comparable sellers are not exact-product
  sellers, observed counts are not a census, and missing evidence is UNKNOWN (never favourable).
  Tenant isolation preserved (product-ownership guard, since `market_price_observations` has no tenant_id
  column; product_id is tenant-unique and ownership is verified against `commerce_products.user_id`).
- **PART C — Backfill:** the `aggregate` block was backfilled on all existing PRICESAPI observations
  **from their own reliable columns** (`sample_size`/`total_listings` — these ARE the ingested deduped
  counts); `backfilled:true`. No historical reconstruction from assumptions.

## 3 — Persisted metric definitions (independent)

| Metric | Source | Definition |
|---|---|---|
| `comparable_products` | `product_market_competitors` (COMPARABLE_PRODUCT_PRICE rows) | distinct comparable products (one representative retail price each) |
| `distinct_sellers` | `market_price_observations.sample_size` (comparable obs) | distinct observed seller **domains** for the comparable products, **deduplicated within a single snapshot** (not summed per product) |
| `offers` | `market_price_observations.total_listings` (comparable obs) | observed comparable-product listings |
| `exact_products` | `product_market_competitors` (EXACT_PRODUCT_PRICE rows) | distinct exact-product rows — only where authoritative identity observed |
| `exact_product_sellers` / `exact_product_offers` | `market_price_observations` (exact obs) | verified exact-product sellers/offers — only where an EXACT observation exists |
| currency / observed_at / evidence_class / scope / provenance | observation row + provenance.aggregate | local currency, snapshot time, classification, scope, acquisition provenance |

All others → **UNKNOWN** (never 0, never fabricated, never favourable).

## 4 — Historical evidence

No reconstruction from unsupported assumptions. All 4 existing PRICESAPI observations already carried the
real ingested `sample_size`/`total_listings`, so the `aggregate` block was backfilled directly from them
(reliable observation-level provenance) — **4/4 backfilled**. Future authorised acquisitions populate the
corrected metrics the same way. Where an observation genuinely lacks a count, it stays UNKNOWN.

## 5 — Verification (deterministic; $0)

- **Normalizer unit tests (pure, 7 scenarios):** multiple offers from one seller → 1 seller / 3 offers;
  one seller across 2 products → **1 seller (not summed)** / 2 offers; missing seller identity → skipped;
  empty response → 0/0/0; product-with-no-offers → 1 product / 0 offers; artifact filtered (placeholder
  removed); different sellers counted distinctly. **All correct.**
- **Ingest/reader fixture tests (controlled founder-tenant fixture, cleaned up in-transaction):**
  comparable US 2 products / 3 deduped sellers / 4 offers; GB isolation 1/1; **idempotent re-ingest**
  stable (2/3); **comparable survives EXACT ingest** (independent retention) with exact then KNOWN
  (1 product / 2 sellers); exact UNKNOWN before any exact observation; **non-owner reads no evidence**
  (tenant isolation); saturation UNKNOWN. **14/14 behaviours correct.** Fixture fully removed.
- **Live reader (founder tenant):** humidifier US `comparable_products:2, distinct_sellers:14, offers:14`;
  GB `3 / 13 / 20`; DE (uncovered) → UNKNOWN; saturation UNKNOWN; exact UNKNOWN.
- **Monitoring comparison integrity:** `saved_product_monitor_state.last_snapshot` retains
  `distinct_seller_count`/`offer_count`/`product_count` per observation (verified), enabling valid
  over-time comparison. **Trial budget/expiry/schedule/authorization untouched** (`trial_active=true`,
  `cron active=true`).

## 6 — Backward compatibility (Packages A & B) + FE adjustments for Package C

**Backward compatible.** The Package A/B decoder already reads `distinct_sellers` and `offers` via
`num(...)`; they previously decoded to null (UNKNOWN) and now decode to the real numbers, which the
existing `comparable-pricing-block` already renders. New keys (`exact_products`, `exact_product_sellers`,
`exact_product_offers`, `saturation`, `saturation_note`, `observation`) are ignored by the current FE.
**No Lovable build was initiated.**

**Exact FE changes to consolidate into Package C (prepared, not built):**
1. `src/lib/business-discovery/pricesapi-research-contract.ts` — decode the new fields:
   `exactProducts`, `exactProductSellers`, `exactProductOffers`, `saturation`, `saturationNote`,
   `observedAt`/`isMarketCensus` (all UNKNOWN-safe: null, never 0).
2. `src/components/business-discovery/comparable-pricing-block.tsx` — change the seller line to
   **"Distinct sellers: {n} (observed; not a complete market census)"** when known (UNKNOWN otherwise),
   and the offers line similarly; add a small **"Verified exact-product: {sellers}/{offers}"** line that
   renders only when `exactProductSellers`/`exactProductOffers` are present (clearly distinct from
   comparable); add a **"Market saturation: UNKNOWN — comparable retail competition alone does not
   establish saturation"** note.
3. `src/components/business-discovery/competitors-view.tsx` — the comparable block now shows real seller
   counts; label them "comparable-product sellers (observed, deduped within snapshot)", kept distinct
   from the exact-competitor "Distinct observed sellers" tile; keep saturation UNKNOWN.
4. Update the existing FE tests for the real-number seller/offer rendering + the "not a complete census"
   caption + the exact-product line.
These are label/display additions only; no new data fetch (same reader).

## 7 — Expenditure, references, blockers

- **Expenditure:** **$0** — no chargeable provider call, no Lovable build, no subscription/top-up. The
  authorised PricesAPI monitoring trial continues normally and unchanged.
- **References:** `mig_443_pricesapi_evidence_persistence` (applied); continues mig_442 (`4268713`).
- **Genuine remaining blockers:** none for persistence. The FE adjustments above are preview/Package-C
  work (no production deploy authorised here). Distinct-seller counts for products never yet observed
  remain UNKNOWN until a future authorised acquisition (by design).

**Controls honoured:** reuse-first (no new table/pipeline/provider/monitoring); permitted derived
aggregates only (no raw payloads, merchant identities beyond titles, imagery or retailer URLs); dedup by
distinct seller domain within scope (never summed); comparable never shown as exact, offers never as
sellers, observed never as census, comparable competition never as saturation, missing never favourable;
tenant + country isolation; monitoring trial authorization/budget/schedule untouched; Packages C/D,
Package 6, PIA.01–11 and AWD.01 remain pinned. GOLD DONE 11/22 preserved; no GPD unit flipped.
