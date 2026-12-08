# BE389 — Positive Supplier Evidence, Candidate Ranking & Trial Reconciliation (no-spend)

**Date:** 2026-12-08 · Continues from commit `efbf136`, edge v5, Addendum 196.
**Spend this turn:** $0 cash · $0 Lovable · **0 CJ calls** · 0 Kalodata calls. CJ master switch **OFF**; both temporary budgets **closed** (unchanged). **BE389 remains OPEN. AWD.01 pinned.**
Accepted as verified technical progress: live CJ authentication, corrected catalogue search, strict identity rejection, country-specific budget enforcement.

---

## 1. Trial-records correction (chargeable requests + four-way separation)

**Correction:** the trial made **4 chargeable catalogue requests, not 3.** `cj_execution_audit` for 2026-12-08 shows four authorized `product.list` calls (+ one refused, no CJ call):

| time (UTC) | net | market | outcome | note |
|---|---|---|---|---|
| 20:37 | — | US | refused `no_budget` | no CJ call, 0 pts |
| 20:54 | 286 | US | authorized | **defective params** (default catalogue) |
| 20:55 | 287 | US | authorized | **defective params** (default catalogue) |
| 21:05 | 289 | US | authorized | corrected (puffy-paint) |
| 21:11 | 290 | IT | authorized | corrected (heated lunch box) |

**Four separate measures, kept distinct (do not conflate):**

| Measure | Value | Meaning |
|---|---|---|
| **Daily free-pool points used** (`pointsInfo.usedToday`) | **200** | consumption counter; **100 of these were the two defective-parameter searches (286/287)** |
| **Remaining provider balance** (`pointsInfo.remaining` / `total`) | **50,000 / 50,000** | the point pool itself is untouched |
| **Internal budget units** (gate `consumed_calls`) | **4** = US 3/9 + IT 1/4 | call-count authorization units, not points |
| **Actual cash expenditure** | **$0.00** | free quota, non-sandbox; no order placed |

So: 4 chargeable catalogue requests (≤15 cap) · 200 daily points (≤ the +50-authorized 200) · 50,000 pool untouched · $0 cash. Addendum 196 and `BE389-P3-LIVE-TRIAL-COMPLETE.md` are corrected to "4 chargeable".

---

## 2. Stronger supplier-match candidates (no spend) — ranked for a positive live trial

All **37** four-market discovered products reviewed (GB 8 / IT 9 / SG 10 / US 10) against the ~1,317 cached CJ catalogue via the existing Unified Supplier Architecture (`fn_supplier_candidate_lookup_stored`, `provider_calls:0`).

**Excluded (not generic-sourceable):** branded (North Face, Bosch, Maybelline, Samsung, Sony, Lenovo, Jacquemus, Vera Bradley, Kinder's, P.Louise, Labello, Legami, CIRCLIO, MoneyMax, Aurawell, epii, Angeline, The Beard Struggle, The Fragrance Shop, JIANHAO); aggregate/PR/bundle boxes ("Christmas Present", "Lady Christmas Box", "Super Surprise Bundle", "Advent Calendar PR Box", "Bundle: Mask+Glow"); ingestibles (Prebio Tea, seasoning set); high-value electronics/jewellery (phones, laptops, headphones, gold bracelet). Already tested → SUPPLIER_UNKNOWN: US puffy-paint, US wine-topper, IT heated-USB-meal (IT puffy-paint is the same product as US).

**Free cached lookups on the strongest untested generics → all 0 candidates, 0 points** (the cache is too small; the live full catalogue is needed). A real defect surfaced: the stored lookup's head-noun heuristic is **polluted by marketing prefixes** — the GB massager yielded head_noun `"shipping"` (from "【Live Deal Free Shipping】"), and `"practical"` / `"stainless"` elsewhere. **Normalized English search terms (strip 【…】, "Black Friday", "Free Shipping", "Live Deal", leading adjectives) are required for a fair live search** — improvement identified, not built (no authorization/no duplicate build).

**The 3 strongest candidates for a positive live supplier-verification trial** (ranked by generic identity · distinctive verifiable specs · CJ-category prevalence · market evidence · exact-variant potential · destination feasibility):

| Rank | Candidate | Market | Normalized English keyword | Why | Variant axis | Price (discovered) |
|---|---|---|---|---|---|---|
| **1** | **Heated Neck & Shoulder Massager (4D)** `96734b78` | GB | `heated neck shoulder massager` | Staple CJ dropship category → highest chance of a genuine exact/close match; strongest positive-path proof | mode/colour | live-deal (GB) |
| **2** | **40-piece Gold Stainless-Steel Tableware Set** `d7d97435` | US | `gold stainless steel flatware set` | Common CJ category; piece-count + colour are clean exact-variant axes | piece-count/colour | $159 (US) |
| **3** | **Indoor Arcade Game Kit (2 motion controllers)** `31caadaa` | US | `motion controller arcade game console` | Niche but present; higher price → better margin headroom if verified | model/bundle | $83.20 (US) |

(Weaker, excluded from top-3: satin pillowcase "in kittens" — print is licence-specific, rarely exact; apparel — size/colour variants make exact-variant unreliable.) **No cached candidate is classified as a verified supplier match** — all remain CANDIDATE_REQUIRES_VERIFICATION / SUPPLIER_UNKNOWN.

---

## 3. Existing positive supplier evidence — supplier-first journey from stored evidence

Reviewed previously supplier-verified CJ products (stored `commerce_supplier_products`, no new call):

| Product | CJ pid | Supplier evidence (stored) | Independent market-demand evidence | Verdict |
|---|---|---|---|---|
| **52mm Phone Camera Clip + Macro Lens** | 2053309935553925122 | **Supplier-VERIFIED** (BE388-LIVE: exact identity + `AVAILABLE_PROBED` + variant + $7.00) | research record `4f6ea36a` has **market=null** → **none** | Supplier✓ / Demand UNKNOWN / Profit UNKNOWN |
| **USB Star / Galaxy Projector** | 2610010255571606100 | `AVAILABLE_PROBED`, 15 variants, $6.08–10.76 — but identity **CANDIDATE_REQUIRES_VERIFICATION, NOT accepted** (BE352) | independent **merchant-listing** evidence exists (SG/AU/US galaxy-projector concept) | Supplier UNVERIFIED / Demand present / Profit UNKNOWN |

**Determination (three dimensions kept strictly separate):** **no single existing product has BOTH an accepted supplier identity AND independent country-isolated market-demand evidence.** The macro-lens clip can complete the supplier-first journey up to *"verified supplier → projected research candidate"* from stored evidence with **no new call**, but its **market demand is NOT established** (record market=null) and **profitability is UNKNOWN** (no retail price / destination shipping / ad cost). The projector has demand evidence but an **unaccepted** supplier identity, so it cannot be claimed supplier-verified. Supplier availability ≠ market demand ≠ commercial profitability — each remains independently evidenced or UNKNOWN.

---

## 4. Remaining free trial activities

- **Problem-to-Product journey — architecturally decoupled from monitoring/save (verified by contract).** `fn_problem_cluster_link_product(cluster_id, product_id)` accepts **any `commerce_products` research candidate** — it does **not** require a saved product. P2P (`fn_problem_cluster_upsert` → `link_product` → `fn_problem_clusters_read`) is therefore completable in a **normal signed-in founder session**, independent of the monitoring prerequisite. These RPCs are correctly gated on the founder's own `auth.uid()` (tenant isolation), so they are **not drivable from this service-role backend** (that is security, not the save blocker). **Exact founder action to complete live P2P now:** signed in, create/ensure a problem cluster for a trial candidate's problem and link the candidate (no Save, no provider call, $0).
- **Monitoring** — the only genuinely save-dependent step (`fn_monitor_saved_products` operates on `saved_product`). Completes once the founder Saves ≥1 product. Unchanged.
- **Frontend honesty** — reuse of BE352 (GPD.19 signed-in journey) + BE388 (Supplier Discovery FE) + the Supplier-Unknown 4-state feature: the surface renders `SUPPLIER_UNKNOWN` / `CANDIDATE_REQUIRES_VERIFICATION`, `PROFITABILITY_UNKNOWN`, and "LOW OBSERVED MARKET PRESENCE" honestly (never "not sold in market"). No Lovable spend this turn.
- **Commercial cost/value (actual trial consumption, incl. failed searches):**
  - **Cost:** $0 cash; 200 free-pool points (of which **100 wasted** on the two defective-parameter searches — a one-time cost of the now-fixed bug); 4 chargeable catalogue requests; 2 bounded budgets (closed).
  - **Value:** the automated supplier-verification pathway subscribers rely on is live and correct — a research request runs the same server-authorized, budget-gated, strictly-resolved CJ search without the founder hand-calling APIs or exposing credentials; country isolation is enforced at the budget layer.
  - **Limit:** keyword-only CJ search is weak for niche/promo-noisy titles; raising the positive-match rate needs (a) keyword normalization (identified above) and/or (b) CJ image-search (gate-blocked today) or a sourcing ticket (needs a non-CJ external URL).

---

## 5. Exact minimum additional live request (ONLY if the founder authorizes)

Not executed — presented per instruction. To attempt a **positive** live verification of the three §2 candidates:

- **Requests:** 3 × `product/listV2` (one per candidate, normalized English keyword) + up to 6 × `product/query` + `product/stock/queryByVid` for any exact candidate (identity + variant + stock).
- **Free-pool points:** **~150** (3 × ~50 for `listV2`; `product.query`/`stock` are quota endpoints and consumed **0** points in this trial). Takes `usedToday` ~200 → ~350; **$0 cash**; pool 50,000 essentially untouched.
- **Budget units:** reopen bounded **GB** budget (max ~4) + **US** budget (max ~8); country-isolated; switch ON only for the run, then OFF.
- **Within caps:** ≤ ~9 requests (≤15); the only point-costing calls are the 3 searches.
- **Optional (tiny, no duplicate):** add promo-prefix normalization to the keyword builder before the run to lift match quality.

---

## 6. Controls & records

- CJ master switch **OFF**; budgets US `f5db6387` (3/9) + IT `1d43a4cc` (1/4) **inactive**. No budget opened this turn. mig_415/416/417 gate intact.
- Records: this report + **Addendum 197** + Build Evidence row **BE389-POSITIVE** + corrections to Addendum 196 / BE389-P3-LIVE ("3 chargeable" → "4 chargeable"). GOLD 11/22 unchanged; Built 38/49, Done 19/49. **BE389 OPEN; AWD.01 pinned.**
