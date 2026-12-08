# BE389 — Permanent Search Normalization + Positive Supplier Trial (execution to completion)

**Date:** 2026-12-08 · Continues from commit `974f6fc`, edge v5, Addendum 197.
**Spend:** **$0 cash · $0 Lovable · 0 new Kalodata/DataForSEO/Bright Data.** CJ switch restored **OFF**; all temporary budgets **closed**. **BE389 OPEN. AWD.01 pinned.**

---

## 1. Permanent supplier-search normalization (defect fixed, shared, no duplicate engine) — mig_418

**Root cause:** `fn_derive_concrete_product_identity` tokenised the raw title via `fn_text_tokens` and called `fn_product_search_identity(cp.title)`; neither strips promotional brackets/phrases, so promo tokens became the head noun (GB massager head noun was `"shipping"` from "【Live Deal Free Shipping】").

**Fix (smallest safe correction):** ONE shared `fn_strip_promo_noise()` helper wired into the 3 title→token/phrase seams of the single shared `fn_derive_concrete_product_identity`. Because the **live retrieval plan** (`fn_stage2_cj_retrieval_plan → fn_stage2_supplier_search_queries`) **and** the **stored cached lookup** (`fn_supplier_candidate_lookup_stored`) both consume that function, the one change fixes both paths for **CJ + AliExpress + any future supplier**. No duplicate normalization engine created.

- **Removes:** bracketed promo blocks (`【…】`, `［…］`, ASCII `[ … ]`) + curated marketing/shipping/discount phrases (black friday, free shipping, live deal, flash/hot sale, clearance, buy N get N, N% off, preorder, exclusive, …) + standalone promo tokens.
- **Preserves:** product type, specs, dimensions, quantities, material, power source, brand, variant tokens, parenthetical spec blocks `(...)`, and the **original market-specific evidence** (`cp.title` is never mutated; `identity_fingerprint` + `evidence_sources` unchanged).

**Tested against the 37 (no provider calls):** promo-heavy titles cleaned; specs kept. Examples (product_noun after fix):
- GB 4D massager → `["heated","massager","neck","shoulder"]` (was head noun `"shipping"`)
- US tableware → `["gold","piece","stainless","steel","tableware"]`
- US arcade → `["arcade","game","indoor"]`

**Known limitation (honest):** full cross-language translation (e.g. Italian titles) is a separate **paid** capability (translation budget) — out of scope for this $0 turn; the promo-strip + existing canonicalization is the smallest correct step.

---

## 2. Positive supplier trial — tested in founder order, points-disciplined

Normalized English keywords; corrected `listV2`; strict identity engine (`fn_market_supplier_match`) before any detail call.

### #1 GB — 4D Heated Neck & Shoulder Massager (`96734b78`) — **strongest result; one complete journey**
- `listV2` "heated neck shoulder massager" (net 291) → 20 genuinely relevant heated/electric neck-&-shoulder massagers (normalization working).
- Strict engine: pid **`1565182475423461376`** = **STRONG_SAME_PRODUCT** (others only CLOSE_COMPARABLE) → the one genuinely plausible candidate → authorised a detail call.
- `product.query` (net 292): **"Heated Electric Pulse Shoulder And Neck Mini Folding Massager"**, SKU **CJJT1554007**, supplier price **$4.35–5.07**, **2 variants** (vid **`1565224232207003648`**, "White-Hot Compress-USB", barcode **1598452505741**).
- `stock.query_by_vid` (net 293): **CJ-ready inventory 0, factory inventory 10,145** (China Warehouse, CN origin) → **FACTORY_AVAILABLE** (sourceable from factory; not immediate CJ-warehouse stock).
- **Verdict — SUPPLIER TYPE VERIFIED (positive), EXACT "4D" NOT CONFIRMED.** It is a genuine CJ heated/USB/folding neck-&-shoulder massager with real variants, barcode, price and factory availability — but its mechanism is **pulse + hot-compress**, not the "**4D** kneading" the discovered title claims. Per "no similar-as-exact", this is `STRONG_SAME_PRODUCT` / `CANDIDATE_REQUIRES_VERIFICATION`, not `EXACT_VARIANT_VERIFIED`.

### #2 US — 40-piece Gold Stainless-Steel Tableware Set (`d7d97435`)
- `listV2` "gold stainless steel cutlery set" (net 294) → results dominated by **jewellery** ("gold stainless steel" is a jewellery material phrase on CJ) + a "**Four**-piece stainless steel cutlery". **No 40-piece gold flatware/tableware set.**
- **Verdict — SUPPLIER_UNKNOWN** (no genuinely plausible exact candidate; `similar ≠ exact`). Per the rule, **no detail call spent** (and points reserved).

### #3 US — Indoor Arcade Game Kit — **NOT RUN** (points discipline)
- After #1 (70 pts) + #2 search (50 pts) = 120 of 150 used, only 30 pts remained (< the 50 a `listV2` costs). Per "prioritize one complete journey over incomplete searches", #3 was **not** started. Reserved rather than spent on an unfinishable search.

---

## 3. Spending reconciliation (four measures separate; costs MEASURED, not assumed)

| Endpoint | Measured CJ point cost | Calls this turn |
|---|---|---|
| `product/listV2` | **50** | 2 (GB, US) |
| `product/query` | **10** | 1 (GB) |
| `product/stock/queryByVid` | **10** | 1 (GB) |

- **Daily free-pool points used:** `usedToday` 200 → **320** (+120 this turn: GB 50+10+10=70; US 50). **Within +150 additional and ≤350 cumulative caps.**
- **Remaining provider balance:** `pointsInfo.remaining` **50,000 / 50,000** (pool untouched).
- **Internal budget units:** this turn GB `a7b3fe4c` 3/5 + US `28dd568c` 1/4 = **4**; cumulative chargeable **8 of 15**.
- **Actual cash:** **$0.00.** $0 Lovable. 0 Kalodata/DataForSEO/Bright Data.

---

## 4. Remaining founder-acceptance items

**Problem-to-Product — exact frontend navigation (independent of Save, verified by contract):**
`fn_problem_cluster_link_product(cluster_id, product_id)` accepts **any research-candidate** `commerce_products` row — **no Save required.** The RPCs are `auth.uid()`-gated (tenant isolation), so the founder runs them signed-in:
1. Sign in (founder) → **Product Research / Explorer**.
2. Open a discovered product (e.g. the GB 4D massager card) → the **Problem-to-Product / Problem Research** panel.
3. Create/ensure a problem cluster and **Link product** → it calls `fn_problem_cluster_upsert` then `fn_problem_cluster_link_product` on the research candidate.
4. View in the **Problem Clusters** list (`fn_problem_clusters_read`, entitled users) — corroboration + evidence_summary render there.
No provider call, no Save, $0. (Menu labels should be confirmed in-app; the backend path above is verified.)

**Monitoring — the only Save-dependent step:**
Sign in → Product Research → open product → **Save** (→ Saved Products) → **Monitoring** (`fn_monitor_saved_products` shows score/stock deltas). Completes once the founder Saves ≥1 product.

**Frontend honesty (reuse, no Lovable spend):** the Supplier Research surface renders `SUPPLIER_UNKNOWN` / `CANDIDATE_REQUIRES_VERIFICATION`, `PROFITABILITY_UNKNOWN`, and "LOW OBSERVED MARKET PRESENCE" (BE352/BE388 + Supplier-Unknown 4-state). The GB massager would display as a **candidate requiring verification**, never as a confirmed exact supplier.

**Technical supplier availability vs commercially validated opportunity (kept distinct):**
- **Technical supplier availability (GB massager): YES** — exact CJ product + variant + barcode + supplier price ($4.35–5.07) + factory availability (10,145).
- **Commercially validated opportunity: NO / UNKNOWN** — market demand is a single Kalodata live-deal observation (no independent retail price); exact "4D" identity unconfirmed; **shipping/delivery/landed cost not obtained** (the cj-execute edge has no `freight.calculate` handler); therefore **PROFITABILITY_UNKNOWN**. A verified supplier product is **not** a validated commercial opportunity.

---

## 5. Commercial cost/value (actual consumption incl. unsuccessful searches)

- **Cost to date (whole BE389 CJ trial):** **$0 cash**, **$0 Lovable**; **320 free-pool points** of a 50,000 pool (0.64%), of which **100 were the original defective-param searches** (now permanently fixed) and the rest genuine; **8 chargeable catalogue/detail requests**.
- **Value delivered:** (a) the permanent normalization fix raises automated match quality for every future subscriber search across all suppliers; (b) the pipeline now demonstrably reaches a **positive** result — a live-verified CJ supplier product with variants, barcode, price and factory stock (GB massager) — proving the supplier-verification path end-to-end, not just `SUPPLIER_UNKNOWN`.
- **Honest limits:** exact-variant confirmation needs richer signals than a keyword title (image-search is gate-blocked; "4D" vs "pulse" shows why); full economics needs a `freight.calculate` edge handler (not built — non-exact candidate + no retail price make profitability UNKNOWN regardless this turn).

---

## 6. Controls & records

- CJ `cj_live_calls_enabled` **OFF**; budgets `f5db6387`(US), `1d43a4cc`(IT), `a7b3fe4c`(GB), `28dd568c`(US) all **inactive**; emergency-stop normal; mig_415/416/417 gate intact.
- **mig_418** applied (fn_strip_promo_noise + patched fn_derive_concrete_product_identity). Report + Addendum 198 + Build Evidence row **BE389-POS-TRIAL**. No edge change, no Lovable. GOLD 11/22 unchanged; Built 38/49, Done 19/49. **BE389 OPEN; AWD.01 pinned.**
