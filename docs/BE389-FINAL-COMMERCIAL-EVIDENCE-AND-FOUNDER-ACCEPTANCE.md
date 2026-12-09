# BE389 — Final Commercial Evidence & Founder Acceptance

**Status:** CJ freight integration + live supplier-first shipping verification ACCEPTED (technical). BE389 remains **OPEN** pending final commercial + founder live acceptance. AWD.01 pinned.
**Date:** 2026-12-09 · Repo `global-intelligence-pulse` · Supabase prod `nxaunmyihhjixxxljcqt` · Branch `claude/sharp-archimedes-n0l0tl` · Continues commit `0125dc0`, mig_421, edge v7, Addendum 200.
**This turn:** non-chargeable only. No provider calls, points, cash, or Lovable. No auth / catalogue / normalization / identity / variant / stock / freight-build repetition.

---

## 1. Actual consumption reconciliation (provider-verified)

**Provider points (CJ `pointsInfo.usedToday`, provider-reported).** Found stored in the data-bearing CJ responses at `result.pointsInfo` (a top-level sibling of `data`; Addendum 200 wrongly said "no points balance" because it read `result.data.pointsInfo` — **corrected here**). The provider's own ledger for the BE389 trial day (2026-12-08):

| Response | Method | `usedToday` | Δ |
|---|---|---|---|
| 285 | setting.get (baseline) | 0 | — |
| 286–291 | product.list ×5 | 50→100→150→200→250 | +50 each |
| 292 | product.query | 260 | +10 |
| 293 | stock.query_by_vid | 270 | +10 |
| 294 | product.list | 320 | +50 |
| 297 | setting.get | 320 | 0 (free) |
| **298** | **freight.calculate** | **330** | **+10** |
| 299 | setting.get | 330 | 0 (free) |

Provider-confirmed per-endpoint cost: listV2 **50**, product.query **10**, stock **10**, **freight.calculate 10**, setting.get **0**. Free pool `total 50000`. **Cumulative BE389 trial consumption = 330 points — provider-verified exactly** (the founder's expected 330 confirmed, not merely modelled). The freight call is the final +10 (320→330), carried in the freight response itself.

**Internal budget units (`provider_call_budget.consumed_calls`) — distinct from points.** The BE389 trial used 5 country/purpose budgets (12-08): US×9-cap (3), IT-meal (1), GB-massager (3), US-tableware (1), US-freight-single (1) = **9 internal budget units** = **9 chargeable requests** (6 listV2 + 1 query + 1 stock + 1 freight). One unit per authorized chargeable call, regardless of that call's point cost (so 9 units ≠ 330 points).

**Distinction:** provider points (330) measure CJ free-pool draw by endpoint; internal budget units (9) count authorized chargeable calls through the gate. They are not interchangeable.

**Cash:** **$0** — all within the CJ free pool (50,000/day; 330 = 0.66%); the CJ wallet/balance was never touched.

**Controls:** CJ master switch **OFF**; **0 active CJ budgets** (all temporary budgets closed, incl. `BE389-FREIGHT-US-SINGLE` consumed 1/1, deactivated); emergency-stop normal.

> Prior-assignment note (not BE389): the all-time CJ audit is 14 allowed chargeable / 380 points across two days; 12-06 belongs to **BE388-LIVE** (5 allowed-audited, 50 points; 8 budget units — an 8-vs-5 BE388-era discrepancy, out of BE389 scope). The BE389 trial day (12-08) reconciles cleanly: 9 = 9, 330 = 330.

## 2. Supplier-first commercial validation — 52mm Phone Camera Clip + Macro Lens

Reused existing verified evidence (no new calls): CJ PID `2053309935553925122`, VID `2053309935667171329`, supplier $7, US domestic shipping $0, 3–7 days, estimated product+shipping **$7**.

**Existing licensed US market evidence for this EXACT product — inspected:**
- `commerce_cross_supplier_identity`: one row for this PID → `EXACT_VARIANT_VERIFIED / US / variant_verified=true`, but its opportunity (`4f6ea36a…`) has `product_identity = candidate:pid:cjdropshipping:2053309935553925122`, `identity_basis = platform_id`, **`observed_price` null, `product_role` candidate, `source_run_id` null**. This is a **supplier-first** record bound to its **own** CJ variant (trivially exact) — **not** an independent market listing matched to a supplier.
- No Kalodata row (`kalodata_video_research` = 0 rows) and no market-discovery run produced this product.

**Determination (each kept separate):**

| Dimension | Established from existing evidence? | Basis |
|---|---|---|
| Product identity | **YES — supplier-side only** | CJ PID/VID/SKU/barcode; it is the CJ supplier variant itself |
| Independent demand | **NO** | no market-discovery origin, no demand signal for this exact item |
| Observed market selling price | **NO** | `observed_price` null; only the **supplier** $7 exists (CJ's suggested retail is **not** used as market evidence) |
| Competition / saturation | **NO** | none captured for this exact product |
| Commercial opportunity | **NO** | cannot be asserted without demand + market price |
| Evidence-backed net profitability | **NO** | no selling price, no CAC/ad cost, no demand → UNKNOWN |

**Conclusion:** existing evidence is **insufficient** for independent commercial validation of this exact product. What IS proven is the **supplier-first chain**: real supplier product + evidence-derived US origin + $0 / 3–7-day US shipping + **$7 US landed cost**. That is a verified supplier/shipping outcome, **not** a validated market opportunity.

**Minimum licensed research request to close the gap (NOT executed):**
- **Kalodata (US):** 1 product-search + 1 product-detail (≈1–2 prepaid call-units) → social-attention/sales demand + observed TikTok-Shop price. Display permission: **internal-only / DISPLAY_PENDING_RIGHTS** (GPD.07 narrow-signal; not cleared for customer display).
- **DataForSEO (US):** 1 search-volume + 1 merchant task (budget-gated) → search demand + retail price band. Display permission: **aggregate only, GPD.01 rights decision still open**.
- **Caveat (honest):** this is a generic accessory with no brand/GTIN, so market evidence is **category-level** and would likely resolve to **CLOSE_COMPARABLE**, not exact-identity, even after spend — matching market demand to this exact CJ item is not reliable without an authoritative shared identifier.

## 3. Market-first acceptance readiness (no further spend)

All `commerce_cross_supplier_identity` rows (4 total) are **supplier-first** (`candidate:pid:%`), **none** carry a market price; the 2 `EXACT_VARIANT_VERIFIED` are supplier-bound-to-self. **No market-first discovered product has an exact supplier identity establishable without further provider expenditure.** Market-first products (incl. the massager, tableware, paint-pen, meal-container searches — **not repeated**) remain honestly **SUPPLIER_UNKNOWN / CLOSE_COMPARABLE**; those classifications are preserved unchanged.

## 4. Founder live acceptance — consolidated checklist

Perform signed in as the founder (or a founding-member). After completion, tell me and I will independently verify the persisted rows, tenant isolation, country isolation and monitoring outcomes against the baseline captured today (founder tenant: **1** problem cluster, **6** saved products, **1** monitor-state, **2** monitor-events).

**A. Problem-to-Product (P2P) live journey — independent of Save**
1. Sign in → open **Product Discovery / Product Research**.
2. Open any discovered product's detail card.
3. In the **Problem-to-Product / Problem Clusters** panel, choose **Link to problem cluster** → select an existing cluster or create a new one (e.g. "Phone creators — better mobile photos"). *(Backend: `fn_problem_cluster_ensure` → `fn_problem_cluster_link_product`; it accepts any research candidate — no Save required.)*
4. **Promote** the cluster to a tracked problem. *(`fn_problem_cluster_promote`; list via `fn_problem_clusters_read`.)*

**B. Save + monitoring cycle**
5. On the product card, click **Save** (adds to Saved). *(`saved_products`.)*
6. Open **Saved / Monitoring** and **enable monitoring** on that saved item; trigger/await one monitoring refresh. *(`fn_monitor_saved_products` → `saved_product_monitor_state` / `saved_product_monitor_events`; this is the only Save-dependent step.)*

I will then verify: new `commerce_problem_clusters` + link rows for your tenant only; a new `saved_products` row; a new `saved_product_monitor_state` and ≥1 `saved_product_monitor_events`; all scoped to your `tenant_id`/`user_id` (tenant isolation); and that any supplier/market evidence shown stays country-scoped (country isolation). Contract tests and historical regression will **not** be substituted for this live acceptance.

## 5. Commercial cost / value assessment (actual trial data)

| Item | Actual | Cash |
|---|---|---|
| Live discovery markets | 4 | prepaid |
| Products retrieved | 40 | — |
| Products newly persisted | 37 | — |
| Duplicates (dedup working) | 3 | — |
| Kalodata consumption | prepaid credits (program cumulative ≈29 budget-units across 24 budgets; this wave = the 4-market discovery) | **$0 additional cash** (prepaid) |
| CJ chargeable requests (BE389) | **9** | **$0** (free pool) |
| CJ provider points (BE389) | **330** of 50,000/day free | **$0** |
| Supplier research — successful | macro lens (supplier + freight verified) | $0 |
| Supplier research — unsuccessful | massager / tableware / paint-pen / meal-container → SUPPLIER_UNKNOWN / CLOSE_COMPARABLE | $0 |
| Supplier-first freight outcome | US→US $0 shipping, 3–7 days, $7 landed — **verified** | $0 |
| Lovable | none this trial | **$0** |
| **Additional cash expenditure (whole trial)** | — | **$0.00** |

**Prepaid vs cash:** every consumption above is **prepaid resource** (CJ free pool; Kalodata prepaid credits) — **zero additional cash** was spent in the trial.

**Expected operating cost under realistic subscriber usage (illustrative, not a price):** per active research session a subscriber typically drives a few market-intelligence calls (Kalodata/DataForSEO prepaid units) + occasional supplier verification (CJ free-pool points, no cash). The dominant *variable cash* cost at scale is prepaid market-intelligence credit top-ups, not CJ (CJ supplier/freight verification is free-pool). **Subscription prices are NOT finalized** — there is not yet sufficient evidence (no live subscriber concurrency data, no finalized per-session credit draw) to set them; pricing remains a separate founder decision.

> **Flag (non-CJ, for founder awareness):** two non-CJ provider budgets remain **active** — KALODATA ×1 and BRIGHTDATA_ECOMMERCE ×1 (from other assignments). They do not spend on their own, but if you want the same "all budgets closed" posture beyond CJ, say so and I will deactivate them. I did not close them unilaterally (out of BE389 scope; may belong to active work).

## 6. Tracker reconciliation — BUILT / VERIFIED / DONE / external

| Unit | BUILT | VERIFIED | DONE | Note |
|---|---|---|---|---|
| CJ freight integration (mig_421 + edge v7) | ✅ | ✅ live US→US, provider 200 | ✅ (technical) | server-constructed, fail-closed |
| Supplier-first freight/landed-cost (macro lens) | ✅ | ✅ $0 US ship, $7 landed | ✅ (supplier-side) | shipping estimate ≠ delivery guarantee |
| Consumption metering & controls | ✅ | ✅ provider 330 / 9 units / $0 / switch OFF | ✅ | pointsInfo path corrected |
| Independent US market validation (macro lens) | — | ❌ insufficient evidence | ❌ | **external dependency**: licensed Kalodata/DataForSEO request (Section 2), display rights GPD.07/GPD.01 |
| Market-first exact identity (generic products) | engine ✅ | ❌ none without spend | ❌ | SUPPLIER_UNKNOWN / CLOSE_COMPARABLE preserved |
| Founder live acceptance (P2P + Save/Monitor) | ✅ FE+RPCs present | ⏳ pending founder live run | ❌ | checklist §4; verify after action |

**GOLD grid unchanged at 11/22.** No original GOLD acceptance criterion is closed merely because a technical pathway works: GPD.16/GPD.19 (supplier identity / signed-in journey) stay OPEN; commercial-opportunity validation for the macro lens stays OPEN (external dependency). No duplicate tracker units, migrations or builds were created. Built 38/49, Done 19/49 unchanged.

## 7. Honest closing distinction

The CJ freight integration and the live supplier-first shipping verification are **accepted as technically complete and provider-verified**. This establishes a verified **supplier + shipping + landed-cost** chain for the macro lens — it does **not** establish, and this report does not claim, independent demand, an observed market price, competition, a validated commercial opportunity, or evidence-backed net profitability for that product. Those remain OPEN with the specific, un-executed licensed-research dependency named in Section 2. **BE389 remains OPEN pending final commercial + founder live acceptance; AWD.01 pinned.**
