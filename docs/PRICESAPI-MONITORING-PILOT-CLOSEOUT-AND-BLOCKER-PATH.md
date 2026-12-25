# PricesAPI Free Monitoring Pilot — Closeout + Commercial-Blocker Path

**Date:** 2026-12-25 · **Outcome:** the bounded free monitoring pilot **could not be established** — the provider refuses Free-tier schedule creation because its **fleet-wide shared Free pool is full** (`cap_reached / personal_pool`), a documented condition whose only fixes are "remove one (we hold none) or upgrade." No schedule was created, **0 credits consumed**, the conditional Snapshot credit was **preserved** (no materially newer observation), and the temporary budget is closed. Balance **2,423**. The smallest remaining action to resolve exact-identity + verified-supplier qualification is identified below. Licensing, PAL, country/tenant isolation, the 13 premium requirements and GOLD (**11/22**) preserved. No restricted sources activated, no duplicate enquiries, no purchases, no cash.

## Pilot execution (steps 1–9)
1. **No duplicate:** schedule list returned **0 existing schedules** (slots_used 0) — no duplicate risk; reused the existing `schedules` adapter path.
2. **Bounded create attempted:** one schedule for the AU projector identity term, market `au`, weekly cadence (`frequency_minutes=10080` → ≤1 refresh in 7 days, within the authorized "≤3 refreshes / 7 days" envelope).
3. **Refresh cost + termination verified:** schedule management and background refreshes are **0 credits** (count against the 600/month refresh allowance, 0 used); termination control is `DELETE /api/v1/schedules/{id}` (wired as `op=remove`), confirmed available.
4. **Fresh-evidence check (free):** the catalogue status for `126226726` shows `last_date_with_offers = 2026-12-01`, offer_count 14 — **identical to the retained snapshot; no materially newer observation** (no refresh has run, since no schedule is active).
5. **Conditional Snapshot:** condition **not met** (no materially newer observation) → the 1 authorized credit was **NOT spent** (preserved).
6. **Evidence (unchanged, re-verified):** seller Bunnings Warehouse; price **AUD 35.99**; availability `in_stock`, free delivery; observation date **2026-12-01** (stale); identifiers catalog_id `9947366760539635690`, cluster_id `2714629177237350973`, **no GTIN/ASIN**.
7. **Classification:** **COMPARABLE preserved** (`bind_allowed=false`; no shared identifier → exact identity not genuinely established).
8. **Status:** AU projector remains a **technical-validation candidate only** — 3/13, `premium_qualified=false`, **not** an auto-qualified commercial recommendation.
9. **Reconcile + terminate:** no schedule exists to remove at the provider (none created); temporary budget `46b6f606` **CLOSED** (`active=false`, `consumed_calls=0`); **0 charged calls**; balance **2,423**; only the no-spend `ZEROCREDIT_READS` authorization remains active.

### Provider limitation (characterised)
Per the PricesAPI docs: "Free accounts draw on one fleet-wide shared pool of Schedules … A full pool returns per-item `cap_reached` even while `meta.slots_available` shows headroom," and `slots_available` "does not predict a create on Free." So the refusal is an **external shared-pool condition**, not our configuration (market format is correct as of edge v22; cadence/`evictable`/`auto_enrol` do not unlock it). Documented remedies: retry later, remove a schedule, or upgrade tier. The recovery configuration is ready to activate unchanged if the pool frees or the tier is raised; local `fn_monitor_saved_products` remains the monitoring fallback.

## Smallest remaining action to resolve exact-identity + verified-supplier qualification
**One action, using an existing provider relationship + existing infrastructure: a CJ supplier resolution for the AU projector.**
- **Mechanism (all existing):** query CJ for the projector via the existing `cj-execute` adapter, then run the existing `fn_resolve_cross_supplier_identity` against the result. CJ product records carry a CJ SKU and often a manufacturer barcode/GTIN.
- **Why it resolves BOTH blockers at once:**
  - **cq06 (verified supplier/stock/shipping):** a matching CJ supplier product is a *verified dropship supplier* with stock + shipping — exactly what retail availability (Bunnings) cannot provide.
  - **cq01 (exact identity):** if the CJ record carries a shared identifier (GTIN/barcode) that also matches the PricesAPI retail catalogue entry, `fn_resolve_cross_supplier_identity` can bind **EXACT_VARIANT_VERIFIED** — the only non-restricted way to obtain a shared identifier (the retail-side GTIN sources, eBay Browse / DataForSEO Amazon, are excluded).
- **Why it is the smallest:** one product, one existing provider (CJ — ticket `T202612241211272061` already on file, no new enquiry), reusing `cj-execute` + `fn_resolve_cross_supplier_identity` + the live PricesAPI catalogue; it addresses cq01 and cq06 together and feeds the conservative-profit (cq08) and compliance (cq09) gates once a verified supplier + landed cost exist.
- **Gate / founder decision:** CJ research reads are currently paused (CJ live switch OFF). Enabling a **bounded, free CJ product read** for this one candidate (read-only; not transactional freight) unblocks the action. If CJ does **not** carry the product (likely for a TikTok-native generic that happens to be stocked at Bunnings AU), exact identity would require a GTIN-bearing retail source outside the permitted set — so CJ is the only in-relationship path, and absent it the honest state is PROFITABILITY_UNKNOWN / COMPARABLE.

## Reconciliation
- **Credits consumed this turn:** **0** (pilot creation is free; the conditional Snapshot was preserved). Cumulative PricesAPI spend for this candidate remains **1 credit** (the prior Snapshot). **Balance 2,423.**
- **Monitoring:** free provider-managed pilot **not established** (Free shared pool full); config ready; local monitoring is the fallback.
- **Qualification:** AU projector **3/13** (cq04, cq05, cq12), unchanged; nothing fabricated.
- **GOLD:** **11/22**, unchanged.
- **Controls:** no restricted sources (eBay Browse / DataForSEO Amazon / CJ transactional freight) activated; no duplicate enquiries; no credit purchase; no cash; COMPARABLE preserved; PAL, licensing, country/tenant isolation and the 13 premium requirements intact.
