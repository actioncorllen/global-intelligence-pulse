# BE389 — Founder-Led Operational Trial: Readiness, Baseline & Workflow (initial deliverable)

**Executed:** 2026-12-07 · BE389 is founder-led operational validation — **not** a software development assignment. This initial deliverable confirms operational readiness, lists authorized budgets, records the pre-trial baseline, and gives the exact founder workflow; the founder then begins genuine usage and results are recorded as the trial progresses. **No engineering, no Lovable spend, no provider spend, no Stripe writes/activation, no new tracking infra, no new provider budgets opened.** GOLD 11/22 unchanged; Built 38/49, Done 19/49. **BE389 stays OPEN until the trial is completed and reviewed.**

Production: `https://pulse-implementation.lovable.app` · Supabase `nxaunmyihhjixxxljcqt` · founder tenant `7c8ddf9d-172c-4a89-a402-bb7066228b61` (`actioncorllen@gmail.com`).

---

## 1. Operational readiness confirmation (read-only; reuse of verified evidence)

| Area | State | Readiness |
|---|---|---|
| **Discovery sources** | DataForSEO (Merchant / Search Volume / Sellers), Bright Data ecommerce, Kalodata (product/social), CJ (supplier). FastMoss retired. | **READY (integrated)** — live dispatch gated (see budgets) |
| **Supported markets** | 18-market platform; representative multi-market proof accepted (GPD.04). | **READY** — country isolation enforced |
| **Provider balances / authorized budgets** | `research_budget_config.enabled=FALSE`, `authorized_market=SG`, monthly cap €0.526 / per-run €0.075. All `provider_call_budget` rows inactive or exhausted+expired; CJ live calls OFF. | **PAID DISPATCH DISABLED (fail-closed)** — no auto-spend; live fresh calls need per-case founder authorization |
| **Research cost/usage ledgers** | `provider_call_ledger`, `provider_call_budget`, `research_spend_month`, `feature_usage_counter`, `discovery_credit_ledger`, `translation_spend_ledger` | **READY (reuse; no new infra)** |
| **Supplier research** | Unified Supplier Architecture (mig_406–414); CJ `candidate_source_enabled=true`; founder has 1 bound supplier (lens clip EXACT_VARIANT_VERIFIED). Economics engine `fn_supplier_economics` present. | **READY** — fresh CJ verification needs a founder-authorized CJ budget |
| **Product monitoring** | `saved_product_monitor_state`/`_events` + readers; Save/Monitor deployed. | **READY** — recurring re-checks on paid providers gated by budget |
| **Founder-only Creative Studio / store / campaigns** | Server gate (BE368/mig_395, `fn_is_founder`, 10 mutators; matrix selftest all_pass) + FE (BE371, Unit 3.09 founder-accepted). Non-founder denied. | **READY (founder access; non-founder blocked)** |
| **Source licensing / commercial-asset restrictions** | See matrix below. | **Fail-closed; preserved** |

### Source-rights matrix (`catalogue_source_rights`)
| Source | analyse | display (raw) | display_derived | cache_images | **reuse_creative** |
|---|---|---|---|---|---|
| KALODATA | ✓ | ✓ | ✓ | ✓ | ✗ |
| CJ | ✓ | ✗ | ✓ | ✗ | ✗ |
| BRIGHTDATA | ✓ | ✗ | ✓ | ✗ | ✗ |
| DATAFORSEO(_MERCHANT) | ✓ | ✗ | ✗ | ✗ | ✗ |
| ALIEXPRESS | (candidate) ✗ | ✗ | ✗ | ✗ | ✗ |
| EBAY / META / TIKTOK / REDDIT / FASTMOSS | ✗ | ✗ | ✗ | ✗ | ✗ |

**Key restrictions (unchanged):** **no source has `reuse_creative_cleared`** → commercial creative generation stays rights-gated/fail-closed (no customer-owned/licensed reference → no generation), for the founder too. Customer *raw* display cleared only for Kalodata; DataForSEO derived-display not cleared (GPD.01 open); CJ data-derived display OK but images not. Internal analysis cleared for Kalodata/CJ/Bright Data/DataForSEO.

## 2. Trial baseline (pre-trial, founder tenant) — recorded, no new infra

**Subscriber-research lane (what a paying member would consume):**
- `feature_usage_counter` (founder): **0 rows** — COMP entitlement is auto-exempt from metering.
- `research_spend_month` (Dec 2026): **no row = €0** provider research spend this month.
- `discovery_credit_ledger` (founder): **net 0** credits (15 rows, grants balanced by consumes).
- `provider_call_budget` open & spendable: **0** (all inactive or exhausted+expired).

**Existing research records (founder tenant):** `commerce_products` **333**; bound supplier resolutions **1**.

**Monitoring state:** tracked products **1**; monitor events **2**.

**Founder-only lane (kept separate — NOT subscriber cost):** `media_job_costs` total **€1.32481** (historical Creative Studio generation); executable advertising authorities **0**; `marketing_spend_authority` executable spend **€0**.

**Entitlement:** `ecommerce_monthly` **COMP** (full research access, auto-exempt). Billing checkout CLOSED (pilot_active=true; all plans inactive).

> Baseline interpretation: founder subscriber-research operating cost recorded to date ≈ **€0** (COMP-exempt + paid dispatch disabled); founder-only creative spend **€1.32** historical. Trial deltas measure from here.

## 3. Two trial modes (choose per research case; both preserve all controls)

- **Mode A — zero-spend (default):** research over the **already-acquired** evidence (333 products + cached market/supplier/monitor observations). Genuine research quality + value + monitoring measured at **$0**. No authorization needed.
- **Mode B — live fresh (per-case founder authorization):** for a genuinely new discovery / fresh market signal / live CJ supplier verification, the founder authorizes a **specific bounded budget** (market + exact call count + cost ceiling). Claude opens only that budget; the fail-closed gated executor enforces it; actual cost is recorded in `provider_call_ledger`/`research_spend_month`. This is where real **cost-per-discovery / per-action / per-investigation** is measured. *(No budget is opened in this deliverable; each is a separate explicit authorization — restriction §7.)*

## 4. Exact founder workflow (signed in at the production URL)

Per research case, follow and record (do not cherry-pick successes; record unsuccessful cases too):

1. **Pick a country** (one of the 18) in the market selector — confirm isolation (results scoped to that market).
2. **Product discovery** — Products tab → source switch:
   - **My research** (market discovery / Product Explorer),
   - **Shared catalogue** (published research products),
   - **Supplier research** (supplier-first candidates incl. the leather-patch/lens-clip examples).
   For a genuinely new live discovery, request **Mode B** authorization first.
3. **Problem-to-Product research** — run a problem→product journey where relevant (premium read gate).
4. **Open the product** → intelligence drawer: read demand, competition/sellers, pricing, saturation — each with **confidence + source date**, and **UNKNOWN shown as UNKNOWN** (do not infer).
5. **Market comparison** — switch country / open the comparison view; confirm per-country independence (no cross-country bleed).
6. **Supplier research** — product identity & variant verification (EXACT_VARIANT_VERIFIED vs "Supplier Not Yet Verified"); supplier pricing / availability / delivery where verified (Mode B for a fresh CJ check).
7. **Profitability** — read the profitability panel: landed cost / margin where verified, else **PROFITABILITY_UNKNOWN** with the missing inputs named.
8. **Save & Monitor** — Save the product; confirm it appears in Saved; enable monitoring; note recurring-check behaviour.
9. **Founder-only Creative Studio** (optional, where authorized) — confirm it remains founder-only and generation stays rights-gated (no cleared reference → blocked). This spend is founder-only (media_job_costs), not subscriber research.

## 5. Operational evidence template — ≥5 genuine cases (incl. unsuccessful)

Record per case (UNKNOWN stays UNKNOWN; founder-only trials are **not** non-founder customer acceptance):

| Field | Source |
|---|---|
| Case # / date | — |
| Selected country | market selector |
| Product identity | product id / title / native id |
| Discovery source | DataForSEO / Bright Data / Kalodata / CJ / supplier-first |
| Market evidence + confidence | intelligence drawer (demand/sellers/price/saturation + confidence + date) |
| Observed seller / competition evidence | competitor intel (observed, not census) |
| Supplier verification | EXACT_VARIANT_VERIFIED / UNKNOWN (+ official URL state) |
| Product + shipping costs | `fn_supplier_economics` (or UNKNOWN) |
| Estimated net profitability + missing inputs | profitability panel (or PROFITABILITY_UNKNOWN) |
| Actual research expenditure | `provider_call_ledger` / `research_spend_month` delta (Mode B) or €0 (Mode A) |
| Research execution time | wall-clock per case |
| Founder usefulness assessment | founder note |
| Functional defects / limitations | founder note → §6 defect handling |

## 6. Defect handling (point 5)

If a genuine functional defect surfaces during the trial: Claude independently diagnoses the root cause and identifies the **smallest safe correction** — no rebuilding of working functionality. Anything needing additional spend, unavailable access, external permission or consequential production change is **escalated for founder authorization** before action.

## 7. Commercial validation metrics (point 6 — computed from §1 ledgers after the trial)

- **Cost per successful discovery** = Mode-B research spend ÷ successful discoveries.
- **Cost per research action** = `provider_call_ledger` cost ÷ research actions.
- **Cost per detailed product investigation** = spend for a full identity→supplier→economics pass.
- **Recurring monitoring cost** = per-tracked-product re-check cost × cadence (`saved_product_monitor_state`).
- **Sustainable subscriber allowances** = derived from the above vs `plan_feature_allowance`.
- **Customer value / potential pricing** = founder usefulness + evidence quality + cost basis → feeds the **deferred** pricing decision (final pricing remains founder-approved).

## 8. Restrictions honoured

No automatic new provider expenditure · existing authorized budgets preserved (none opened) · no new Lovable build · no new tracking infra · no Stripe writes/activation · no unauthorized source display or commercial asset generation (fail-closed) · tenant + country isolation + founder-only protections preserved · no duplicate provider enquiries · no premature GOLD acceptance.

## 9. Records & next

- Records: this report + master Addendum 182 + Build Evidence row `BE389-READINESS`. No tracker checkbox change; no duplicate records. GOLD 11/22 preserved.
- **The founder may now begin genuine platform usage.** Results will be recorded case-by-case as the trial progresses (§5), and the LIVE MASTER — GOLD tracker reconciled without duplication. **BE389 stays OPEN until the founder operational trial is completed and reviewed.** BE389 does not itself accept any GOLD criterion.
