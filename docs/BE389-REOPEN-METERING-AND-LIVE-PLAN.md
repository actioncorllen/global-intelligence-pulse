# BE389 (reopened) — Metering Investigation, Available Resources & Bounded Live-Research Plan

**Executed:** 2026-12-08 · BE389 reopened as a continuation (no BE390, no duplicate work). This is the **immediate deliverable**: metering finding, available provider resources, and a bounded execution plan with exact calls/credits/cash/config **for founder authorization before any execution**. **Read-only so far — no provider calls, no spend, no budgets opened, no infra, no Stripe, no activation.** GOLD 11/22 unchanged. BE389 stays OPEN until genuine live results + measurable costs are founder-reviewed.

---

## 1. Metering investigation — why `provider_call_ledger` is empty (NOT data loss)

| Record store | Rows | What it holds |
|---|---|---|
| `provider_call_ledger` | **0 ever** | intended *unified* cost ledger |
| `provider_call_budget.consumed_calls` | **80** (Kalodata 21 · CJ 8 · DataForSEO 41) | authoritative per-budget consumption |
| `cj_execution_audit` | 10 (last 2026-12-06) | every gated CJ call (BE387/BE388) |
| `dataforseo_merchant_dispatch` | 40 | DataForSEO dispatch records |
| `research_spend_month` | — | DataForSEO cash (historical $0.391) |
| `cj_sourcing_requests` | 2 | CJ sourcing lifecycle |
| n8n execution history | (external) | the live dispatch path for Kalodata/DataForSEO/CJ |

**Finding:** `provider_call_ledger` was introduced with the `cj-execute` edge (BE387, created Dec 2026) as a unified ledger, but the **active execution paths (n8n for Kalodata/DataForSEO, and the BE388 CJ runs via gated n8n reuse) do not write to it** — they record in `provider_call_budget` + the per-provider audit tables above. So historical provider acquisition is **fully recorded, just not in the unified ledger** — a **metering-coverage gap, not a defect that lost data.**

**Consequence for BE389:** the fresh run's cost is measurable from the authoritative existing records — `provider_call_budget.consumed_calls` deltas + `cj_execution_audit` + `kalodata-credit-balance` + `research_spend_month` — with **no new infrastructure**. (Optional smallest-safe correction, *deferred, engineering, not required for this trial*: append `provider_call_ledger` from the Kalodata/DataForSEO executors the way `cj-execute` already does — flagged for a future authorized change, not done here.)

## 2. Available provider resources & execution gates (verified)

- **Kalodata** — free balance reader edge `kalodata-credit-balance` **exists** (non-chargeable). Historical consumption **21 calls ≈ 2.1 credits** (1 page = 10 products = 0.1 credit). Confirmed working markets: **ES, FR, GB, IT, MY, PH, SG, US**. Discovery path: `kalodata-discovery` (+ `kalodata-product-detail`, `kalodata-product-images`). Exact **remaining balance** is live-only (not stored in DB) → confirmed by the free balance read at step 0.
- **CJdropshipping** — gated edge `cj-execute` (BE387; fail-closed `fn_cj_execute_gate`; writes `cj_execution_audit` + `provider_call_ledger`). Historical 8 calls / 10 audit rows. Free-pool points (BE388 used ~30 pts for 3 chargeable calls, **$0 cash**). **CJ live calls currently OFF** and all CJ budgets closed/expired → fresh supplier verification needs a founder-authorized re-enable + bounded free-pool budget. Exact remaining points = free `pointsInfo` read at step 0.
- **DataForSEO** — `dataforseo-execute` edge; `research_budget_config.enabled=false` (SG-scoped); historical cash $0.391, balance ~\$47 (last-known). **Not prioritized** (founder: prioritize Kalodata + CJ); kept disabled → $0.
- **Source permissions (`catalogue_source_rights`):** analyse cleared for Kalodata/CJ/Bright Data/DataForSEO; customer raw display cleared only Kalodata; CJ data-derived display OK (images not); **no source `reuse_creative_cleared`** (commercial creative stays rights-gated). Tenant + country isolation and founder-only gates intact.

## 3. Bounded execution plan (for authorization — NOT yet executed)

Prioritizes Kalodata (discovery) + CJ (supplier verification); reuses the Unified Supplier Architecture, canonical identity, monitoring and research infrastructure. **Proposed markets: GB + US** (strongest confirmed Kalodata coverage, English-language, high commercial relevance) **+ one of SG/IT** for breadth.

| # | Workflow | Path | Calls | Credit / points | Cash |
|---|---|---|---|---|---|
| A | **5 fresh product discovery actions** | `kalodata-discovery` | GB×2, US×2, SG(or IT)×1 = **5 pages** | **~0.5 Kalodata credit** | $0 (prepaid) |
| B | **3 supplier verification attempts** | `cj-execute` (product.query + stock + freight per candidate) | **≤12 CJ requests** (≤4×3) | **~30–90 free-pool points** | $0 (free pool) |
| C | **1 Problem-to-Product journey** | internal `commerce_problem_*` engine | 0–1 | ~0 | $0 |
| D | **1 product monitoring cycle** | monitor re-check on a saved product | 0–1 (≤1 Kalodata page if re-fetch) | ≤0.1 credit | $0 |
| E | **1 country comparison** | computed over A's GB vs US results | 0 | 0 | $0 |

**Maximums:** Kalodata **≤6 calls ≈ 0.6 credit** (prepaid); CJ **≤15 requests, ≤~150 free-pool points**; DataForSEO/Bright Data **0**. **Total cash exposure: $0.**

### Internal budget configuration required (opened only on authorization, time-boxed, closed after)
1. **Kalodata** `provider_call_budget` rows: KALODATA/GB max_calls=2, KALODATA/US max_calls=2, KALODATA/SG (or IT) max_calls=1, +1 reserve for monitoring — within **existing Kalodata authorization** (prepaid credits), ~0.6 credit total. Short expiry.
2. **CJ** — `cj_live_calls_enabled=true` (temporary) + `provider_call_budget` CJ row max_calls=15 scoped to free-pool ($0 cash), short expiry; `fn_cj_execute_gate` enforces per-call. Closed + re-disabled after the run (as BE388).
3. **`research_budget_config`** — leave **DISABLED** (no DataForSEO cash).
4. Emergency stop + fail-closed gates preserved throughout.

## 4. Authorization requested (point 7)

- **Kalodata (discovery/monitoring):** the founder's existing Kalodata authorization "remains applicable," so A/D proceed under it (≤0.6 credit); I will confirm remaining balance via the free read first and **stop + request more at half-budget** per your rule.
- **CJ (supplier verification) — NEW authorization required:** re-enable `cj_live_calls_enabled` + open a bounded CJ free-pool budget (**≤15 requests, ≤~150 free-pool points, $0 cash**, short-lived, closed after) — mirrors the BE388 controlled grant, which is now closed/expired.
- **Markets:** confirm **GB + US + SG (or IT)**, or specify alternatives from the Kalodata-covered set.
- **Step 0 (on go-ahead, $0):** free balance reads — `kalodata-credit-balance` + CJ `pointsInfo` — to return exact remaining credits/points before opening any budget.

## 5. Measurement (per research case) — reused records, no new infra

For each case: product identity + country · actual discovery source + acquisition timestamp · market demand/competition evidence + confidence · supplier identity/exact variant/availability/delivery · product + shipping cost · profitability evidence + missing inputs (or PROFITABILITY_UNKNOWN) · provider calls + credits/points consumed (from `provider_call_budget` delta + `cj_execution_audit` + `kalodata-credit-balance` delta) · actual operating cost · execution time · whether it supports a genuine commercial decision. **UNKNOWN preserved; supplier records alone ≠ commercially validated; founder trial ≠ non-founder acceptance.**

## 6. Founder-facing workflow verification (point 5, during the run)

Confirm fresh research actions initiated in the production workspace actually reach the authorized execution pathways (`kalodata-discovery` / `cj-execute` via the gate) and that genuinely newly-acquired results appear in the founder workspace. If a functional defect is demonstrated, diagnose it and identify the smallest safe correction (no rebuild of working functionality; escalate anything needing spend/access/permission/consequential change).

## 7. Restrictions honoured

No duplicate builds/enquiries · no new provider purchases · no unauthorized cash · no Lovable spend · no unauthorized publication/creative reuse · no Stripe writes/activation · no weakening of gates · country + tenant isolation preserved · founder-only preserved · GOLD acceptance unchanged.

---

**Awaiting founder authorization** (the CJ re-enable + bounded budget, Kalodata confirmation, and market selection) **before executing.** On go-ahead I run step 0 (free balance reads), configure the bounded budgets, execute the plan, measure actual costs from the existing records, and return per-case results for founder review. **BE389 remains OPEN.** Records: this report + master Addendum 184 + Build Evidence row `BE389-REOPEN`.
