# BE389 — Supplier Identity Integrity + Landed-Cost (Freight) Readiness

**Date:** 2026-12-08 · Continues from commit `0af61ac`, mig_418, Addendum 198.
**Spend:** **$0 cash · $0 Lovable · 0 provider calls · 0 points** (usedToday unchanged at 320; **30 authorized trial points preserved**). CJ switch **OFF**; all temporary budgets **closed**. **BE389 OPEN. AWD.01 pinned.**
The GB massager is **NOT** accepted as an exact supplier match and is **not** a completed commercial supplier journey.

---

## 1. Identity-resolution defect — corrected (mig_419 + mig_420)

**Why a pulse/hot-compress massager was classified STRONG_SAME_PRODUCT for a 4D kneading/shiatsu massager:** two compounding defects in the shared strict engine —
1. `fn_market_supplier_match` granted **STRONG** whenever the product noun matched and the spec carried **no distinguishing requirement** (empty `required_subtype_any`/`required_attr_all`, <2 canonical attrs). A bare noun match was over-promoted.
2. `fn_derive_concrete_product_identity`'s product-native branch **duplicated the generic noun phrase into `required_attr_all`** (`["heated","massager","neck","shoulder"]` = product_noun), manufacturing false "distinguishing evidence" that the pulse candidate satisfied.

**Fix (smallest, within the existing engine, no duplicate):**
- **mig_419** — STRONG (and the brand→EXACT title sub-branch) now **require genuine distinguishing evidence** (`v_has_distinguishing`: a matched subtype/attr or ≥2 canonical attrs). Without it, a noun match is **CLOSE_COMPARABLE** (candidate), never STRONG/EXACT. EXACT via an authoritative shared identifier is unchanged; a conflicting essential attr already fails `attr_ok` → comparable.
- **mig_420** — the product-native branch no longer copies the noun phrase into `required_attr_all` (set `[]`). A title-only product has **no confirmed distinguishing attributes**, so it stays CANDIDATE/COMPARABLE until genuine essentials are confirmed.

**Regression (no provider calls):**
| Case | Result |
|---|---|
| Massager (noun-only) vs pulse candidate | **CLOSE_COMPARABLE** (`TITLE_NOUN_ONLY_NO_DISTINGUISHING_SPEC_UNVERIFIED`) — was STRONG |
| Spec with real distinguishing attr (`galaxy`) vs matching candidate | **STRONG_SAME_PRODUCT** (retained) |
| Spec w/ distinguishing attr vs candidate missing it | **CLOSE_COMPARABLE** (correctly demoted) |
| Authoritative shared identifier | **EXACT_CONFIRMED** (retained) |
| Massager vs unrelated (wine glass) | **UNRELATED** |

**No inaccurate binding existed to correct:** `commerce_supplier_products` for CJ `1565182475423461376` = 0 rows; no `cj_sourcing_requests`; the GB massager's `product_identity` is only its own discovered candidate string (not a CJ supplier binding). The independently-verified CJ massager is retained as a **supplier catalogue product** (unbound), never as an accepted exact match for the discovered 4D product.

---

## 2. Freight / landed-cost readiness (connected + tested; no live call)

**Reconciliation of prior work:** `fn_cj_execute_gate` already gates+budgets+audits `freight.calculate` (mig_408, BE388); the unified economics resolver `fn_resolve_supplier_economics` exists. The genuine gap: the **current secure dispatcher + cj-execute edge had no freight handler** (the earlier BE388 freight call used an older path).

**Smallest connection (reuse, no duplicate engine):**
- **mig_419** adds `freight.calculate` to `fn_cj_execute_dispatch`'s method allowlist, so it routes through the EXISTING secure dispatcher (founder-only subject, service_role-only EXECUTE, single-use nonce bound to subject+market+method+pid/vid/url/source_id).
- **Edge v6 (function version 9)** adds a `freight.calculate` handler that POSTs to `/logistic/freightCalculate`. Because the official request schema is **not reliably verifiable** from public docs (conflicting `startCountryCode/endCountryCode` vs `srcAreaCode/destAreaCode/productProp/weight` — [CJ logistics docs](https://developers.cjdropshipping.com/en/api/api2/api/logistic.html)), the handler is a **pass-through**: the caller supplies the verified CJ body (`products:[{vid,quantity}]`, start/dest country, …) via `p_extra`; dispatch-injected control keys are stripped. This avoids a hardcoded/guessed schema (the exact mistake that caused the earlier listV2 param bug) and defers field-name confirmation to the authenticated CJ portal at the first authorized live call.
- Preserved: destination-country isolation (market-scoped budget), variant via `vid`, founder-only + server-authorized nonce, budget enforcement, payload binding, audit. Results feed `fn_resolve_supplier_economics` for landed cost.

**Non-chargeable test (fail-closed proof, no live freight):** dispatched `freight.calculate` (net 295) with the switch OFF → edge **refused**, `gate.reason = cj_live_calls_disabled`, audit `allowed=false, points_consumed=0`. The full path (dispatch → edge → gate) is wired and fail-closed. **No live freight request** was performed (no authorization + no confirmed exact variant), per instruction.

**Point cost:** UNVERIFIABLE without a live call (forbidden this turn). The gate meters it like any chargeable method; the exact CJ free-pool cost will be measured on the first authorized live freight call (as `listV2`=50 / `product.query`=10 / `stock`=10 were measured).

---

## 3. Commercial evidence states (kept strictly separate)

For the GB 4D massager candidate, the seven states are independently tracked — **none implies another**:

| Evidence state | GB massager status |
|---|---|
| Supplier catalogue product verified | **YES** — CJ `1565182475423461376`, SKU CJJT1554007, exists + orderable-type |
| Exact discovered-product identity verified | **NO** — pulse+hot-compress ≠ 4D kneading/shiatsu; CLOSE_COMPARABLE (candidate) |
| Factory inventory available | **YES** — 10,145 units (factory) |
| CJ warehouse inventory available | **NO** — cjInventory 0 (not in CJ's ready warehouse) |
| Destination shipping & delivery verified | **NO** — no freight call performed (capability now wired, not executed) |
| Independent market demand verified | **NO** — single Kalodata live-deal observation; no independent demand figure |
| Landed cost & net profitability verified | **NO / PROFITABILITY_UNKNOWN** — no shipping, no retail price |

**Factory inventory ≠ immediate CJ-warehouse availability ≠ guaranteed destination delivery.** The 10,145 factory units do not establish ready CJ stock or a delivery guarantee to GB.

---

## 4. Remaining free acceptance activities

**Problem-to-Product — exact signed-in frontend steps (independent of Save, verified by contract):** `fn_problem_cluster_link_product(cluster_id, product_id)` accepts any research-candidate `commerce_products` row; no Save required. RPCs are `auth.uid()`-gated (tenant isolation).
1. Sign in (founder) → **Product Research / Explorer**.
2. Open a discovered product card (e.g. the GB 4D massager).
3. In the **Problem-to-Product / Problem Research** panel, create/ensure a problem cluster and **Link product** → calls `fn_problem_cluster_upsert` then `fn_problem_cluster_link_product` on the candidate.
4. Open the **Problem Clusters** list (`fn_problem_clusters_read`, entitled users) — corroboration + evidence_summary render. (No provider call, no Save, $0.)

**Monitoring — the only Save-dependent step:** Sign in → Product Research → open product → **Save** (→ Saved Products) → **Monitoring** (`fn_monitor_saved_products` shows score/stock deltas). Completes once ≥1 product is Saved.

**Frontend honesty (reuse, no Lovable spend):** the Supplier Research surface renders `CLOSE_COMPARABLE` / `CANDIDATE_REQUIRES_VERIFICATION`, `SUPPLIER_UNKNOWN`, `PROFITABILITY_UNKNOWN`, and "LOW OBSERVED MARKET PRESENCE" honestly (BE352/BE388 + Supplier-Unknown 4-state). With mig_419/420 the GB massager now surfaces as a **comparable / candidate requiring verification**, never a confirmed exact supplier — matching the backend truth.

**Commercial cost/value (actual consumption incl. unsuccessful work):**
- **Cost (whole BE389 CJ trial):** $0 cash, $0 Lovable; **320 free-pool points** of 50,000 (0.64%), of which 100 were the now-fixed defective-param searches; 8 chargeable catalogue/detail requests; this turn 0 points.
- **Value:** permanent normalization (mig_418) + identity-integrity fix (mig_419/420) raise automated match quality and prevent false STRONG/EXACT across all suppliers; the supplier-verification + freight paths are now fully wired and fail-closed, ready for an authorized exact-match economics run.
- **Limit:** a title matcher cannot distinguish mechanisms (4D vs pulse) without authoritative identifiers or richer signals; exact economics await a confirmed exact variant + an authorized freight call.

---

## 5. Controls & records

- CJ `cj_live_calls_enabled` **OFF** (verified); **0 active CJ budgets**; emergency-stop normal; mig_415/416/417 gate + full-payload nonce binding intact.
- **mig_419** (matcher distinguishing gate + freight dispatch allowlist) + **mig_420** (product-native no-noun-as-attr) applied; **edge v6 (function version 9)** deployed (freight pass-through). No Lovable; 0 provider calls.
- Report + Addendum 199 + Build Evidence row **BE389-IDENTITY-FREIGHT**. GOLD 11/22 unchanged; Built 38/49, Done 19/49. **BE389 OPEN pending founder acceptance; AWD.01 pinned.**
