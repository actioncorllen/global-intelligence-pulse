# Monitoring Reconciliation + Supplier-First Exact-Variant Completion

**Date:** 2026-12-25 · **Credits:** PricesAPI **2,423 preserved** (no provider calls this assignment); chargeable budgets inactive. No paid calls, subscriptions, duplicate enquiries or new providers. PAL, commercial rights, country isolation and tenant security preserved. **GOLD 11/22** (unchanged). Delivered: fixed a latent production trigger bug, completed the BE388 supplier-first → exact-identity (cq01) wiring (proving generics are verifiable **without** a GTIN), and verified + prepared the product-ID snapshot monitor selector.

## §1 Monitoring reconciliation — no 03:07 duplicate exists
Full cron inventory: the **only** monitoring sweep is `saved-products-monitor-sweep` (jobid 3, **03:17 UTC**) → `fn_monitor_saved_products_sweep(30,10)`. **There is no 03:07 PricesAPI monitoring job.** `fn_pricesapi_monitor_trial_tick` (mig_441) exists but is **not scheduled** by any cron and is gated on an active trial + active budget (both inactive).
- **Distinct, non-overlapping responsibilities:** the 03:17 sweep is **non-chargeable** — it re-checks already-persisted evidence (`fn_saved_product_evidence_snapshot`), applies alerts (`fn_monitor_apply`), and runs autonomous premium re-eval (`fn_be674_premium_reeval_sweep`, mig_564/565); it makes **no provider call**. The trial tick is the **chargeable acquirer** (live PricesAPI `search`, mig_441/547), unscheduled.
- **No duplicate provider calls / observations / alerts** are possible today (only the non-chargeable sweep runs on schedule). **Recommendation (no code needed):** keep the chargeable acquirer unscheduled, or if ever scheduled, run it at a distinct cadence that *feeds* the sweep (acquire → sweep re-evaluates), with the single existing alert path (`fn_monitor_apply`) to keep alerts idempotent. Existing infrastructure reused; nothing duplicated.

## §2 Product-ID-based snapshot monitoring — verified absent; selector prepared
**Verified:** the chargeable acquirer refreshes by **term SEARCH (2 credits)**, not by product-id **snapshot (1 credit)**, even though the `pricesapi-execute` edge supports snapshot-by-id. So id-based snapshot monitoring is genuinely missing from the monitor.
**Implemented (mig_576):** `fn_pricesapi_monitor_refresh_plan(tenant,product,market)` — the reusable, non-chargeable selector: it plans a **1-credit snapshot** when a product carries an **exact** PricesAPI id, else the existing **2-credit term search**; a COMPARABLE-only catalogue id is intentionally not used for exact monitoring. Includes a synthetic-fixture selftest (snapshot/1cr with an exact id; search/2cr without).
**Status:** mig_576 is **PENDING re-apply** — the `apply_migration` MCP call **timed out with an unanswered server confirmation prompt**, so it is not yet in the database (verified: functions absent, not recorded). The file is committed and will be applied next turn; no behaviour change today (no product has an exact PricesAPI id bound).

## §3 AU projector — closed, not repeated
The AU projector CJ supplier resolution remains **closed** as an unsuccessful exact-match search (prior turn: CJ has only comparable generic galaxy/star projectors, no shared identifier). **PAYG monitoring was not activated** for it, and the resolution was **not repeated**.

## §4 Supplier-first exact-variant qualification — COMPLETED (extends BE387/388; no rebuild)
Two genuine defects fixed, with tests:
- **Latent trigger bug (mig_575):** `fn_stamp_commerce_visibility` (attached to both `commerce_products` and `commerce_signals`) read `NEW.signal_type` directly → errored on `commerce_products` rows owned by the global-intelligence uid (the exact-variant selftest fixtures, and any global-catalogue product). Fixed by reading `to_jsonb(NEW)->>'signal_type'` (null-safe). The exact-variant selftest now **passes 11/11** (was fully broken).
- **Exact-variant → cq01 wiring (mig_575):** the exact-variant engine already returns `exact:true` for supplier-first (CJ-native) generics **without a GTIN** (via `CJ_NATIVE_NAMESPACE`/`AUTHORITATIVE_SUPPLIER_REF` + fresh probed variant + designated/single variant + compatible attributes), but that verdict was never materialised onto `commerce_cross_supplier_identity.variant_verified`/`identity_tier`, so cq01 couldn't see it. `fn_cross_supplier_exact_variant_upgrade_sweep` re-runs the check at **production freshness (max_age 30)** and upgrades genuinely-exact bound CJ-native rows to `EXACT_VARIANT_VERIFIED`; the existing auto-materialize trigger then projects a bound `CONCRETE_RESOLVED` supplier resolution. Non-chargeable; no GTIN required; no fabrication (only exact:true rows upgrade).

**Verified end-to-end (live data):**
- Phone Camera Clip `4f6ea36a` (US, non-branded, supplier-first) → upgraded to **EXACT_VARIANT_VERIFIED** (variant CJSY287601001AZ, CJ_NATIVE_NAMESPACE, fresh 18.4d) → concrete resolution bound → **cq01 flipped FALSE → TRUE** (now 2/13). **A generic reaching exact identity without a GTIN** — directly validating "absence of a shared GTIN does not make generics impossible."
- Leather Patch `2f6f6101` (GB) → correctly **not** upgraded: `stale_variant_evidence` (31.7d > 30-day freshness). Honest; needs a fresh CJ variant re-probe (not performed — zero-spend).

## §5 Non-branded, in-stock candidates across US/GB/DE/AU/SG
Supplier-first (CJ-native authoritative identity) products total **3**: phone clip (US, **cq01 now true**, 2/13, no demand), leather patch (GB, stale, 1/13, no demand), and one unprobed (534d98bc). The demand-bearing founder products (ski mask GB, Krippen DE, etc.) are **Kalodata-first** (no CJ-native identity) so cq01 correctly remains false. **No candidate reaches premium:** the exact-identity capability now works, but no single product yet combines supplier-first exact identity **and** demand **and** fresh in-stock supplier evidence. Branded candidates (Shark/EcoFlow) remain IP-held-out.

## §6 13-requirement + GOLD reconciliation
- **13-req:** best demand-bearing candidates remain **4/13** (cq02/cq04/cq05 or cq10/cq12); supplier-first exact candidates are **2/13** (cq01 + cq12). cq01 is now genuinely achievable for supplier-first generics; cq06 still requires fresh in-stock + shipping evidence (a separate, correct gate).
- **GOLD: 11/22, unchanged** — the cq01 capability fix flips no GOLD unit, because no product reaches premium. Nothing fabricated; the tracker is accurate.

## Remaining genuine external blockers
1. **A demand-bearing supplier-first candidate** — premium needs a product that is discovered/anchored supplier-first (CJ-native identity) **and** carries demand **and** fresh in-stock variant evidence. Producing one is a **CJ acquisition** (supplier-first discovery + variant probe), which needs the CJ live switch + a bounded CJ budget — a founder spend/authorisation decision, out of this zero-spend scope.
2. **Leather patch** variant evidence is >30 days stale → a fresh CJ variant re-probe (free CJ point read, gated on CJ enablement) would let it upgrade too.
3. **mig_576 re-apply** — pending (apply_migration timed out this turn); re-apply next turn, then run its selftest.
4. **id-based snapshot monitoring** fully activates once an exact PricesAPI id is bound to a monitored product (none currently).

**Engineering delivered + verified:** mig_575 (trigger fix + exact-variant upgrade sweep) applied; exact-variant selftest 11/11; phone clip cq01 true via the non-GTIN supplier-first path. mig_576 (id-snapshot selector) prepared + committed, pending re-apply. No spend; 2,423 credits preserved; PAL, rights, country isolation, tenant security intact; GOLD 11/22.
