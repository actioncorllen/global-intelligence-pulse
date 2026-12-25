# PricesAPI Controlled Activation & Five-Market Commercial Validation

**Date:** 2026-12-25 · **Outcome:** controlled activation executed within the strict authorization. **1 credit consumed** (one AU Snapshot); the other 4 of the 5 authorized credits **preserved**; temporary budget **closed and reconciled**; no active chargeable budget remains. Balance **2,424 → 2,423**. No top-ups, subscriptions or cash expenditure. 13 premium requirements, licensing restrictions, Product Asset Lock, country/tenant isolation preserved. GOLD remains **11/22** (no gate flips, no fabricated qualification). Kalodata social release and founder-accepted frontend tests untouched.

## 1. Catalogue integration — deployed & verified
Already live from the prior turn (edge `pricesapi-execute` **v21**, `mig_573`/`mig_574`, committed `9da56f6`) — not redeployed. Re-verified live this turn: zero-credit `limits` + `catalog` resolve via the `ZEROCREDIT_READS` principal; chargeable `search` still fail-closed. Existing adapter + security controls used throughout (reserve/reconcile, single-use nonce, emergency-stop, founder-only, tenant isolation).

## 2. Credits, entitlements, schedule allowance (live, 0-credit probe)
- **Credits:** 576/3,000 used → **2,423 remaining** after this validation (was 2,424; one-time allowance, `resets_at=null`, top-up 0).
- **Scheduled-refresh allowance:** **600 refreshes/month, 0 used, resets 2027-01-01** (free).
- Rate limits: catalogue/lookup 60/min, live-search 6/min, history 60/min; products-per-search 3.

## 3–4. Free catalogue searches + identity validation (US/GB/DE/AU/SG, 0 credits)
Refined branded/shorter queries on existing priority products (ledger-verified 0 credits):

| Market | Product | Candidates | Credible identity? |
|---|---|---|---|
| **AU** | Provecta Astronaut Galaxy Projector `eec98431` | **10 (COMPARABLE)** | **Yes** — exact-title match `126226726` at Bunnings + eBay AU |
| US | 6-Lights Dog Fetch Toy `f6dcb8f9` | 3 (NO_MATCH) | No — top result "All For Paws Fetch N Treat" is a *different* product |
| GB | Shark CryoGlow `65918358` | 0 | No |
| DE | reisenthel carrybag `38e0f116` | 0 | No |
| SG | Marilyn bias-cut skirt `e1eb04e8` | 0 | No |

**Identity/variant evidence:** the AU candidate's title is an exact string match ("Provecta Astronaut Galaxy Starry Sky Projector LED Night Light White") with PricesAPI id `126226726`, catalog_id `9947366760539635690`, cluster_id `2714629177237350973`. It is classified **COMPARABLE_PRODUCT** (not EXACT) because there is **no shared GTIN/ASIN** — a catalogue id never confers exact identity. The other four markets returned **no credible identity match**.

## 5. Targeted Snapshot — exactly 1 credit (AU only, conditional authorization honoured)
Only the AU candidate was credible, so **one Snapshot** ran (id `126226726`, market `au`) = **1 credit**; the US/GB/DE/SG credits were preserved (no credible match). Live evidence:
- **Seller:** Bunnings Warehouse (bunnings.com.au) · **Price:** **AUD 35.99** · **Shipping:** free · **Availability:** in_stock · offer position 1.
- Catalogue coverage (0-credit lookup): 2 sellers (Bunnings, eBay), 14 offers across 9 days, first 2026-08-31 / last 2026-12-01.

## 6. Verification — including an important freshness finding
- **Seller count:** 1 live offer (Bunnings) in the snapshot; 2 sellers in the catalogue coverage window.
- **Local pricing:** AUD 35.99 (local currency, local retailer).
- **Availability:** in_stock, free delivery.
- **Exact-product identity:** **not** exact — high-confidence COMPARABLE (exact title + "Provecta" brand) but no shared identifier.
- **FRESHNESS:** the provider flags the observation **`stale:true`** — observed **2026-12-01** (~24 days old; stale-after ~26h). It is a **retained historical observation, not a fresh live price**.

## 7. Integration into existing engines (honest + conservative)
Integrated via the sanctioned `fn_pricesapi_ingest_observations` engine, stamped with the **true (stale) observed date 2026-12-01** (not now). The identity engine conservatively persisted the single retail listing as **CATEGORY-CONTEXT** (not a product-specific commercial comparable): `market_price_observations` category band AUD 35.99, commercial band empty; one `product_market_competitors` category-context row. Rights preserved (display-derived + analyse cleared; raw retailer images/URLs excluded; **image_url never surfaced — PAL**).

## 8. 13-premium-requirement recalculation (AU projector)
`fn_be674_premium_qualify` → **3/13, premium_qualified=false** (unchanged from screening): **PASS** cq04 country_isolated, cq05 competition_saturation, cq12 commercial_rights. The snapshot did **not** flip any gate — honest and correct:
- **cq07 local_price** stays FALSE — the observation is **stale (24 days) + category-context**, not a fresh commercial/exact price.
- **cq01 exact_identity** stays FALSE — COMPARABLE, no shared identifier.
- cq02 demand, cq03 social, cq06 supplier/stock, cq08 profit, cq09 compliance, cq10 monitoring, cq11 predictions, cq13 lifecycle remain blocked (external dependencies, not code).

## 9. Provider-managed scheduled refreshes (assessed; NOT activated)
The **600 refreshes/month, free** allowance can serve as a zero-credit monitoring mechanism. Recovery configuration (prepared, not executed — no recurring external schedule initiated): use the wired `schedules` edge action (`list` first to avoid duplicates, then `create`; ≤25 terms/bounded trial), enrolling products with a resolved stable PricesAPI id (e.g. the AU projector `126226726`); keep the local census only where no catalogue id exists. The `schedules` action is deliberately excluded from the zero-credit-read allowlist, so creation requires a founder-activated AUTOMATION budget; the refreshes themselves stay 0-credit.

## 10. Budget closure & reconciliation
Temporary budget `43e8522d` (ceiling 5, 2-hour expiry) — **CLOSED (`active=false`), `consumed_calls=1`**. Reconciliation: 1 charged Snapshot; 2 subsequent identical Snapshot calls served from the 24h durable cache at **0 credits** (idempotency working). **No active chargeable budget remains** — only the no-spend `ZEROCREDIT_READS` authorization (max_calls=0) stays active for free reads.

## Consolidated summary
- **Live evidence:** AU projector — Bunnings AUD 35.99, in_stock, free delivery, observed 2026-12-01 (stale).
- **Credit consumption:** **1 credit** (one AU Snapshot). Balance **2,423**; 4 authorized credits preserved; budget closed.
- **Exact matches:** none (no shared identifier anywhere). **Comparable matches:** AU projector (high-confidence COMPARABLE, exact title). **No match:** US/GB/DE/SG.
- **Qualification outcomes:** AU projector **3/13** (unchanged); US/GB/DE/SG unchanged (no catalogue identity). No product reaches premium; nothing fabricated.
- **Coverage limitation (as required):** PricesAPI's catalogue indexes **retail / marketplace sellers** (Amazon/Google-Shopping/Bunnings-class). TikTok-native generics and even some branded items (GB Shark CryoGlow, DE reisenthel) are **absent from their market's retail index**; only the AU projector — also sold through mainstream AU retail (Bunnings) — matched, and even that observation is 24 days stale. Exact-identity binding still needs a shared GTIN/ASIN from an identity-bound source.
- **GOLD reconciliation:** **11/22** — no change. No gate flipped; the one credible candidate is COMPARABLE + stale, which correctly does not confer exact identity or a fresh commercial price.
- **Smallest further commercial step:** a *fresh* AU Snapshot on `126226726` (the cached one is stale) would cost 1 credit but still yields only a COMPARABLE price; the binding blocker remains exact identity (GTIN/ASIN via an authorized identity-bound source) — not addressed here, and eBay Browse / DataForSEO Amazon / CJ freight were **not** activated.

**Controls honoured:** temporary bounded budget only; ≤5 credits (1 used); no top-ups/subscriptions/cash; no eBay Browse, DataForSEO Amazon, CJ transactional freight or restricted sources activated; licensing, PAL, country/tenant isolation, 13 premium requirements preserved; Kalodata social release and founder-accepted frontend tests untouched.
