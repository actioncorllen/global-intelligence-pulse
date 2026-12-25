# Consolidated Provider Permission Utilisation, Commercial Intelligence & GOLD Blocker Resolution

**Date:** 2026-12-25 · **Mode:** reconcile the preceding assignment (do not repeat it) + complete genuinely-new items. **Outcome:** no new code warranted — every remaining lever is already done, documentation/reconciliation, or an escalation (external rights / founder spend / a provider identifier that does not exist in our data). **No paid calls, no Lovable spend, no new providers, no duplicate enquiries, no unauthorised activation.** CLI.01, LEAN.08, BE674, PAL, country/tenant isolation, and all 13 premium requirements across US/GB/DE/AU/SG preserved. **GOLD remains 11/22.**

## 1. Previously completed work — reconciled (not repeated)
From the preceding assignment (`docs/PROVIDER-PERMISSION-UTILISATION-BLOCKER-RESOLUTION.md`, `docs/GOLD-RECONCILIATION-FINAL-FOUNDER-ACCEPTANCE.md`): PricesAPI commercial reconciled to mig_543 (tracker row added, GOLD report corrected); DataForSEO 19-Dec Clickstream verified + GPD.06 release path prepared (not activated); Kalodata social engine mapped + FE flag left deferred; CJ inventory-webhook absent + freight-usage audited COMPLIANT + independent-landed-cost estimator proposed; reporting-period monthly-vs-7-day fixed (mig_571) and verified consistent. All re-confirmed; none re-run.

## 2. Newly implemented functionality
**None.** No genuinely-missing functionality could be completed safely within existing authorization without an external dependency or spend decision (see §6). The one correction applied this round is documentation only: the 30-day census is **dormant** (budgets inactive), corrected in the GOLD report. Two new read-only analyses were produced (capability inventory §3; 13-requirement candidate run §7).

## 3. Verified provider permissions & capabilities
- **PricesAPI** — commercial live (`commercial_display_active=TRUE`; PAYG + subscription; Developer plan optional). Credit model (from `pricesapi-execute`): `limits`/`schedules` = **0 cr**; `search` = **2 cr**; `snapshot` = **1 cr**; `history` = **1 cr/day** (atomic reserve→reconcile, single-flight, 24h cache). Capability utilisation: exact-URL matching (implemented, **exhausted** — 0 EXACT), identity-bind, seller counts, competitor offers + local pricing, saturation (honest LIMITED_COVERAGE), history, availability/stock, comparable prices, snapshot/live/schedules — **all implemented**; monitoring alerts **PARTIAL** (no active schedule); **zero-credit catalogue lookup — not found/unverified** (no free catalog endpoint is wired; escalated rather than fabricate one). EXACT / CLOSE_COMPARABLE / CATEGORY_CONTEXT distinctions preserved.
- **DataForSEO** — Clickstream derived-display authority (19 Dec, Gmail `1a28e4b757673729`); Google/Merchant upstream-blocked (withheld). Clickstream data fails the quality bar (0 volume / 0 history).
- **Kalodata** — research + social-attention `display_derived_cleared=TRUE`; social FE release founder-deferred; 5 stored social-attention products (identity-exact, country-isolated).
- **CJ** — freight permitted as an independently-calculated, approximate research estimate only (audited compliant); no inventory-change webhook.

## 4. API credit balances & projected test costs
- **PricesAPI:** last-known **2,424 free credits** (ledger `limits` probe, 2026-12-22, read non-chargeably). The live 0-credit probe could **not** be run — **all PRICESAPI budgets are `active=false`**, so neither the probe nor any call can be authorized right now (and the 30-day census is not accumulating). Re-activation = founder spend decision.
- **Prepared bounded live test (NOT executed):** EXACT `search` on the BE674 GB ski-mask = **2 credits** worst-case (0 on no-offers / <24h cache), governed by `provider_call_budget` reserve→reconcile; pass = an `EXACT_PRODUCT_MATCH` with ≥1 GB seller + GBP price. **Recommendation: hold** — a TikTok-Shop-native generic is unlikely to be in PricesAPI's retail index, so 0 EXACT is the probable outcome; the credits are better spent only on a candidate with a strong retail identifier, after the identity-bound-source decision.

## 5. Genuine GOLD blockers resolved this round
- **cq12 commercial_rights now PASSES** for both GB candidates (CJ + PricesAPI both `analyse_cleared`) — a direct effect of the mig_543 PricesAPI commercial reconciliation.
- **PricesAPI commercial-subscription precondition** confirmed obsolete (reconciled in the tracker's Launch Acceptance Decisions tab).
- **Reporting-period integrity** confirmed consistent across all subscriber surfaces (last-7-days window, Kalodata attribution, per-row currency, observation dates).
- These resolve *gates within* units; **no whole GOLD unit flips** (the decisive gates cq01/05/06/07/08/11/13 remain external-dependency-blocked). **GOLD 11/22 unchanged.**

## 6. Remaining technical, legal & external dependencies
- **Exact-product identity binding (the dominant blocker):** **no GTIN/ASIN/UPC/EAN identifier exists in our data** — 0 of 1,162 `commerce_products` carry one, and no such column exists on any table. Identity today is phrase/fingerprint + native-provider id only. Exact-variant verification (cq01) and exact-product seller/price/saturation (cq05/06/07, GPD.08/10/11/16) require **both** (a) a UPC-class identifier field **and** (b) an **identity-bound marketplace source** with commercial-display rights (eBay Browse / DataForSEO Amazon). Building the field now would create an unpopulated scaffold (no source to fill it) → **escalated** (external rights decision first).
- **PRICESAPI budget re-activation** — founder spend decision; resumes the census + enables the live probe.
- **DataForSEO Clickstream** upstream-provenance confirmation + volume calibration/history; Google/Merchant upstream legal determination; **EU IP Helpdesk EUIP-26680** case file (not on repo — founder to supply).
- **CJ** inventory-change webhook (external account config + an inbound-receiver build); a founder-approved carrier zone-rate table + a decision on using `freight.calculate` as an internal input (for the independent landed-cost estimator → GPD.17).
- **Kalodata** — a deferred metered Product Detail call to extend social attention to the premium leads; the social-attention FE release flag (founder-deferred).
- **CRO certificate** — business registration gating TikTok activation and some live commercial outcomes.

## 7. Candidate qualification against all 13 premium requirements
Engine: `fn_be674_premium_qualify` → `fn_be674_premium_gate` (contract `pulse_be674_premium_qualify_v3_commercial_window`). Retained evidence only — **screening, not commercial validation**; nothing fabricated. Both candidates **FAIL** premium qualification.

| CQ | Requirement | GB footwear `28a6f4a2` | Source `de943fc4` |
|----|-------------|------------------------|-------------------|
| 01 | Exact identity (EXACT_VARIANT_VERIFIED) | FAIL | FAIL |
| 02 | Demand signal | **PASS** | **PASS** |
| 03 | Social proof (COMMUNITY_*) | FAIL | FAIL |
| 04 | Country isolated | **PASS** | **PASS** |
| 05 | Competition/saturation | FAIL (UNKNOWN) | FAIL |
| 06 | Supplier stock/shipping | FAIL | FAIL |
| 07 | Local price (cleared obs + gate) | FAIL | FAIL |
| 08 | Conservative profit (contribution>0) | FAIL (PROFITABILITY_UNKNOWN) | FAIL |
| 09 | Compliance/fulfilment risk | FAIL | FAIL |
| 10 | Active monitoring | **PASS** | FAIL |
| 11 | Commercial predictions | FAIL | FAIL |
| 12 | Commercial rights (CJ+PricesAPI) | **PASS** | **PASS** |
| 13 | Early-opportunity lifecycle | FAIL | FAIL |
| | **Total** | **4 / 13** | **3 / 13** |

Decisive missing cluster (cq01/05/06/07/08/11/13) is gated on exact-identity binding + supplier/freight evidence + a commercial-prediction snapshot — the external dependencies in §6, not a code gap.

## 8. Eight-step economical qualification sequence (existing functions; chargeable flags)
1. Kalodata discovery `fn_kalodata_run_discovery` — **chargeable** (metered). 2. Free PricesAPI catalogue lookup — **non-chargeable** (endpoint unverified; §3). 3. Authorized demand/competition screen `fn_stage1_commerce_evidence`/`fn_ecommerce_product_intelligence_core`/`fn_product_explorer` — **non-chargeable**. 4. Targeted PricesAPI research `fn_pricesapi_targeted_research_dispatch` — **chargeable**. 5. CJ supplier/variant `cj-execute` — **chargeable**. 6. Estimated net profit `fn_product_profitability_*`/`fn_supplier_economics` — **non-chargeable**. 7. 13-requirement engine `fn_be674_premium_qualify` — **non-chargeable**. 8. Monitoring + outcome capture `fn_monitor_saved_products` + CLI.01 `fn_record_commercial_test_outcome` — **non-chargeable**. A re-eval sweep exists (`fn_be674_premium_reeval_sweep`, mig_564); the full chain is **deliberately not a single auto-run orchestrator** (chargeable steps 1/4/5 stay founder-gated — anti-waste). No orchestrator should be built.

## 9. Next highest-priority commercial validation action
**Not** the 2-credit PricesAPI test (hold — 0 EXACT likely). The highest-leverage action is the **exact-product identity-binding decision**: secure commercial-display rights for one identity-bound marketplace source (eBay Browse API or DataForSEO Amazon Labs) **and** add a GTIN/ASIN identifier field — together these unblock the dominant cluster (cq01/05/06/07 → GPD.08/10/11/16) and feed cq08/GPD.17. This is a **founder permission/external decision**; the field + resolver scaffold (behind a disabled flag) is then buildable with no spend. Secondary, independently: re-activate a PRICESAPI budget (resumes the census + live probe) and/or supply the founder-approved carrier rate table (enables the GPD.17 independent landed-cost estimator). **No requirement was newly satisfied or lowered; GOLD remains 11/22.**
