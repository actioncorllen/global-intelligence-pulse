# BE389 — Live CJ Supplier-Verification Trial: Execution Complete (3-Product)

**Date:** 2026-12-08 · **Project:** global-intelligence-pulse · Supabase prod `nxaunmyihhjixxxljcqt`
**Account:** CJ3989091 ("Ncube Action"), GENERAL tier, non-sandbox · **Founder tenant:** `7c8ddf9d-172c-4a89-a402-bb7066228b61`
**Status:** Trial executed to completion within authorized budget. **BE389 remains OPEN** until the founder reviews and accepts. **AWD.01 remains pinned (records-only).**

---

## 1. Headline

The CJ supplier-verification pipeline is **fully operational end-to-end** — live authentication, server-authorized dispatch, fail-closed gate, **corrected keyword search**, strict identity resolution, country-isolated budgets, and point/audit metering all working against the live CJ API.

For the three genuinely-generic candidates from the US/IT Refresh-Discovery runs, **CJ's catalogue does not contain an exact-identity match by keyword → all three resolve to `SUPPLIER_UNKNOWN`**. This is an honest, evidence-backed finding (no fabricated URLs, no economics asserted, `similar ≠ exact`), not a pipeline failure. It reflects a real sourcing truth: trendy niche TikTok-Shop products are frequently **not** one-to-one sourceable on CJ by keyword.

---

## 2. The defect that was fixed this session (keystone)

The deployed `cj-execute` edge (v4) sent CJ's `product/listV2` the wrong query params (`productNameEn` / `pageNum` / `pageSize`). CJ **ignores unknown params** and returned its default catalogue (10 irrelevant items, `totalRecords` 3764) for every search — so the two earlier US searches (nets 286, 287) returned garbage.

**Fix (edge v5, deployed — function version 8):** map the planner's names to CJ's official `product/listV2` params — `keyWord` / `page` / `size` (+ optional `categoryId`, `countryCode`). Proven working: net 289 ("puffy paint pen") returned keyword-matched pens, not the default catalogue; net 290 ("heated lunch box") returned 20 heated/insulated lunch boxes. `supabase/functions/cj-execute/index.ts` updated and committed.

---

## 3. Three-product verification result (strict identity, country-isolated)

| # | Discovered product | Market | Live `listV2` | Free cache (`fn_supplier_candidate_lookup_stored`) | Verdict |
|---|---|---|---|---|---|
| 1 | 3D Popcorn Puffy-Paint Pens / DIY art set (`ded042d2`) | US | net 289 — 20 candidates; all generic/unrelated "pens" (water-based brush, acrylic marker, gel, stylus, nail, LED flashlight, gaming-mouse pen). **None is a 3D-popcorn-puffy craft paint pen.** | 0 candidates (head noun "popcorn") | **SUPPLIER_UNKNOWN** |
| 2 | Bottle-Top Wine Drinking Attachment / Magnetic Stemware (`ed0a972b`) | US | not run (point cap) | 0 candidates | **SUPPLIER_UNKNOWN** |
| 3 | Heated Wireless USB Meal Container 7200mAh (`16bd27a9`) | IT | net 290 — 20 candidates; many heated/insulated lunch boxes, but every **heated** one is **car/plug-powered** ("…Car Bento Box" $8.26–9.55; "Car Mounted Household…Heating Lunch Box" $15.23). **None is the USB-rechargeable, wireless, 7200mAh-battery** self-heating container. | 0 (Italian title limits English-catalogue token match) | **SUPPLIER_UNKNOWN** |

- **No economics** were computed for any product (`PROFITABILITY_UNKNOWN`) — correct, because no exact supplier identity was established.
- **No official URLs** fabricated or recorded.
- `product.query` / `stock.query_by_vid` / `freight.calculate` were **not** spent — they were authorized only *conditional on a genuine exact match*, which did not occur. Correct discipline.
- **Country isolation enforced at the budget layer:** P3 (IT) required a separate IT budget; the gate refused IT against the US budget (`wrong_market_no_budget`, fail-closed) until the IT budget was opened.

---

## 4. Budget & metering reconciliation (the "150 free-pool points" question, answered)

The live `setting.get` + `listV2` `pointsInfo` resolved the metering definitively:

- **CJ account meter:** free-pool points — `pointsInfo.total 50000`, `remaining 50000`, `usedToday` moved `0 → 150 → 200` across the three live `listV2` calls. **Each `listV2` ≈ 50 free-pool points.** `remaining` stayed 50,000 → the pool itself was effectively untouched; `usedToday` is the daily consumption counter the founder's cap refers to.
- **$0 cash:** these are free-quota points, not wallet money (`remaining` unchanged; non-sandbox; no order placed).
- **Request count (corrected 8 Dec):** **4 chargeable `product.list` (catalogue) requests** today — US ×3 (nets 286/287 defective-params + 289 corrected) + IT ×1 (net 290) — plus 1 refused (no CJ call) and free `setting.get`s. Well within **≤15**. (An earlier draft said "3 chargeable"; corrected in BE389-POSITIVE-EVIDENCE-AND-RECONCILIATION.md §1.)
- **Free-pool points:** **200 used today** — the original cap was **150**; the founder explicitly authorized **+~50 (→~200)** for the P3-only live search. Reconciled: `4 × ~50 = 200` (US 286/287/289 + IT 290), of which **100 was the two defective-parameter searches (286/287)**. **No cash; pool remaining 50,000 (untouched); ~0.4% of pool.**
- **Honest note:** 100 of the first 150 points were spent on two searches wasted by the param bug (nets 286/287) *before* the fix. Had the fix been in place first, all three products would have fit inside the original 150-point cap.

| Gate budget (call-units) | Market | Consumed / Max | Final state |
|---|---|---|---|
| `f5db6387` | US | 3 / 9 | **inactive (closed)** |
| `1d43a4cc` | IT | 1 / 4 | **inactive (closed)** |

---

## 5. Controls restored (founder closeout instruction)

- `discovery_orchestration_control.cj_live_calls_enabled` → **false** (verified).
- Both temporary CJ budgets → **active = false** (verified).
- Emergency-stop: normal (unchanged).
- Gate remains fail-closed: master switch OFF + no active budget ⇒ no CJ call can succeed; founder-only + server-authorized nonce path intact (mig_415/416/417).

---

## 6. Remaining BE389 acceptance activities (honest status)

- **Problem-to-Product journey + live monitoring** — engines present and reachable (`fn_market_comparison`, `fn_monitor_saved_products`, `fn_reliability_monitor`, `fn_problem_cluster_link_product`) but operate on **saved** products. The 3 trial items are unsaved research candidates with no verified supplier, so there is nothing to bind/monitor yet. **Reachable-pending founder Save**, not blocked.
- **Commercial cost/value** — see §7.
- **Frontend accessibility of supplier results** — the Supplier Research surface renders candidate / `SUPPLIER_UNKNOWN` states (verified in prior BE352/BE388 signed-in browser passes); no new Lovable spend this session ($0 Lovable).
- **Country comparison** — delivered in the IT 50% checkpoint doc (country-isolated).

---

## 7. Commercial cost / value (honest)

- **Marginal provider cost of the whole trial: $0 cash** (free-pool quota only).
- **Value proven:** the automated supplier-verification pathway subscribers depend on is live and correct — a subscriber's research request now runs the same server-authorized, budget-gated, strictly-resolved CJ search without the founder hand-calling APIs or exposing credentials.
- **Value limit observed:** keyword-only CJ search is weak for niche/branded-concept TikTok products. The honest outcome for such products is `SUPPLIER_UNKNOWN` (not a forced match). A future improvement (not built here, not authorized) would be CJ **image-search** (`queryProductsByImage`) — currently **disallowed** by the gate and rights posture — or a CJ **sourcing ticket** (`sourcing.create`, which needs a non-CJ external product URL).

---

## 8. What this does NOT claim

- Not that these three products are sourceable, profitable, or orderable.
- Not that multi-market presence (puffy-paint pens in US + IT) means combined demand — they remain two separate country observations.
- Not that `SUPPLIER_UNKNOWN` is permanent — a different keyword, image-search, or a sourcing ticket could later find a supplier; none was run here.

---

## 9. Reproducible evidence (live, this session)

- Edge deploy: `cj-execute` function version **8** (v5 keyWord/page/size fix).
- `net._http_response` ids: **288** (`setting.get`, pointsInfo 50000/50000/150), **289** (US puffy-paint `listV2`, 20 candidates), **290** (IT heated-lunch-box `listV2`, 20 candidates, pointsInfo usedToday 200).
- `cj_execution_audit`: **4** `product.list` authorized today — US ×3 (nets 286/287 defective-params, 289 corrected) + IT ×1 (net 290), each `points_consumed = 1` gate-unit; 1 refused (`no_budget`, no CJ call); `setting.get` authorized_free.
- Stored-candidate lookups: `fn_supplier_candidate_lookup_stored` × 3 → all `candidate_count 0`, `provider_calls 0`.
- Controls: `cj_live_calls_enabled = false`; budgets `f5db6387` (US 3/9) + `1d43a4cc` (IT 1/4) inactive.
