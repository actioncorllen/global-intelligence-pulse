# CJ Supplier Resolution (AU Projector) + PAYG Monitoring Design

**Date:** 2026-12-25 · **Outcome:** executed the single bounded, free, read-only CJ supplier resolution for the AU projector `eec98431`; the CJ paused state was restored immediately after. **No exact CJ supplier exists** for the Provecta Astronaut projector — CJ carries only comparable generic galaxy/star projectors — so exact identity was **not** established, COMPARABLE classification is preserved, and **cq01/cq06 remain NOT passed**. **0 cash, 0 PricesAPI credits** (2 free CJ point-based reads); PricesAPI balance **2,423 preserved**; chargeable budgets inactive. CJ ticket **T202612241211272061 preserved**; no duplicate enquiry; no CJ transactional freight. GOLD **11/22**; the 13 premium requirements preserved.

## Execution (bounded, read-only, enable → restore)
- **Enabled** `cj_live_calls_enabled=true` for this one candidate + opened a bounded AU CJ budget (6-call ceiling, 90-min expiry).
- Ran **2 read-only `product.list` searches** (free; CJ points, no cash): `"astronaut galaxy night projector"` (403 records) and `"astronaut projector"` (65 records). Audit: both `authorized`, 1 CJ point each, 0 cash.
- **Restored** `cj_live_calls_enabled=false` immediately + closed the AU CJ budget. Switch verified OFF.

## Verified outcome (exact identity / supplier / variant / stock / price / AU shipping)
- **CJ carries only COMPARABLE generics**, in stock, e.g. "Galaxy Projector Starry Sky…" (SKU CJSN1392391, $14.23–30.65, 272,621 units), "Night light of Star Projector" (SKU CJXFJTTY00160, $5.46, 160,000 units), plus 403 galaxy/starry projectors and 65 generic "projector" results.
- **No astronaut-figure projector** matching the Provecta Astronaut Galaxy design appeared, under either keyword; the results are differently-named generic galaxy/star/home projectors.
- **Exact product identity: NOT established.** There is no astronaut-figure form and **no shared product identifier** linking the Bunnings/Provecta retail listing to any CJ generic. Per the directive, **no comparable was classified as exact** and **no comparable supplier was bound**.
- **Supplier URL / variant / stock / price:** comparable products have CJ URLs, variants, in-stock inventory and price ranges, but none was bound to `eec98431` (would be comparable substitution — prohibited). **Australia-specific shipping was not pursued**, because `logistic.available_logistics`/`freight.calculate` require a bound exact supplier variant, and none qualified.
- **cq01 (exact identity): NOT passed** — insufficient identity evidence (no EXACT_VARIANT_VERIFIED; no shared identifier).
- **cq06 (supplier stock/shipping): NOT passed** — no exact supplier bound (comparable in-stock projectors do not satisfy an exact-supplier requirement).

## §13-requirement reconciliation (AU projector `eec98431`, AU)
Unchanged at **3/13** (cq04 country-isolated, cq05 competition-saturation, cq12 commercial-rights); `premium_qualified=false`. No gate flipped; nothing bound, nothing fabricated. This confirms last turn's cross-provider finding with live CJ data: a generic/TikTok-native product has **no shared identifier on either the retail (PricesAPI/Bunnings) or supplier (CJ) side**, so EXACT_VARIANT_VERIFIED is unreachable and genuine premium qualification stays out of reach for this candidate class.

## PAYG scheduled-refresh monitoring — independent of PricesAPI's personal pool (DESIGN ONLY)
**Yes — Strateloq's existing monitoring infrastructure can perform scheduled PAYG refreshes independently of PricesAPI's (full) Free personal schedule pool.** It already exists and does not touch the provider pool:
- **Scheduler (existing):** the active pg_cron job `saved-products-monitor-sweep` (daily 03:17) → `fn_monitor_saved_products_sweep` → `fn_monitor_saved_products`. This is Strateloq's own scheduler, wholly independent of PricesAPI's provider-managed schedules.
- **Refresh mechanism (existing):** per monitored product with a resolved identity and a stale observation, call `pricesapi-execute` `snapshot` (1 credit) — **pay-as-you-go per call** from the credit balance via the atomic `fn_pricesapi_budget_reserve`/`_reconcile`, with single-flight (mig_548) + the 24h durable cache preventing duplicate spend. History (1cr/day) available where a trend is needed.
- **Why it is independent:** it consumes **our** credit balance per call under **our** cron, never the provider's free shared schedule pool (which returns `cap_reached/personal_pool`). It needs no PricesAPI schedule slot.
- **PAYG governance (design):** gate the sweep on an **active, bounded PAYG budget** (monthly ceiling = max spend), a **freshness threshold** (refresh only if the last observation is older than N days — bounds spend and avoids churn), and a **per-tick cap** (≤K products/run). **Termination:** deactivate the budget → the cron keeps running but makes zero chargeable calls (fail-closed) — exactly today's state.
- **Current state:** the sweep is active but makes **no chargeable calls** because no PAYG budget is active (chargeable budgets inactive). **No paid execution performed or scheduled here.** Activation is a one-line founder decision (enable a bounded PAYG budget); no new infrastructure is required.

## Remaining blockers
- **Exact identity (cq01):** structurally blocked — no shared identifier on either the retail or CJ side for this generic; the only remaining path (variant-image vision) is a separate build and would still leave cq06/cq07.
- **Verified supplier (cq06):** CJ offers only comparable projectors for this product; no exact supplier to bind.
- **Local price (cq07) / profit (cq08):** no cleared exact local price (PricesAPI EXACT returns 0 for a generic); landed cost not computable without a bound exact supplier.
- Plus cq03/09/11/13.

## Controls honoured
CJ enabled only for this candidate and **restored OFF immediately**; 2 free read-only CJ reads (points, no cash); **no comparable classified as exact**; cq01/cq06 **not** marked passed; **PricesAPI 2,423 preserved**, chargeable budgets inactive; CJ ticket T202612241211272061 preserved; no duplicate enquiries; no CJ transactional freight; no subscription, no paid API calls, no additional provider spend; strict exact/variant matching + country/tenant isolation + PAL preserved. **GOLD 11/22** unchanged.
