# BE389 — Founder Operational Trial: Evidence Reconciliation & Closeout

**Executed:** 2026-12-07 · Final reconciliation of the founder operational trial against the pre-trial baseline (Addendum 182, commit 4855b55). **Read-only; no engineering, no Lovable spend, no provider calls/spend, no Stripe writes, no activation, no new infra.** GOLD 11/22 unchanged; Built 38/49, Done 19/49. Tenant + country isolation and founder-only protections preserved.

---

## 1. Verified actual production results (vs baseline)

The founder confirms all eight workflows were exercised. **Production ledgers show no persisted trial artifacts and no fresh provider acquisition** — the workflows ran as reads/navigation over existing cached evidence, which is exactly what the disabled paid-dispatch + no-open-budget + COMP-exempt state produces.

| Metric (founder tenant) | Baseline (Add. 182) | Now | Trial delta |
|---|---|---|---|
| `provider_call_ledger` rows (trial window ≥7 Dec) | n/a | **0** (table empty; `max(created_at)=null` ever) | **0 fresh provider calls** |
| `research_spend_month` Dec 2026 | €0 (no row) | €0 (no row) | **€0 fresh research spend** |
| `provider_call_budget` opened/consumed today | none | none | **0** (paid dispatch still DISABLED; `research_budget_config.enabled=false`, SG, unchanged 20 Nov) |
| `commerce_products` (founder) | 333 | 333 | **0 new** (the 1 created today = leather-patch research projection `7e6ac322` @14:27 from earlier BE371 work, not a trial discovery) |
| Bound supplier resolutions | 1 | 1 | **0 new verified suppliers** |
| Supplier availability/pricing/delivery evidence | lens clip (BE388) + leather patch | same | **0 new** (no live CJ verification — CJ live calls OFF) |
| Products with credible profitability evidence | lens clip (RESEARCH_FREIGHT_ESTIMATE) | same | **0 new** |
| Saved products / monitoring events | 1 / 2 | 1 / 2 | **0 new**; `monitor_last_checked = 2026-11-20` (no re-check) |
| Problem-to-Product runs | 2 | 2 | **0 new P2P runs** |
| Founder-only creative (`media_job_costs`) | €1.32481 | €1.32481 | **€0** (no generation — rights-gated, no cleared reference) |
| Founder-only store/campaign (`marketing_spend_authority`/`conversion_dispatch_ledger`) | 0 | 0 | **0 activity** |

**Fresh vs cached:** fresh provider acquisition = **none**; all workflow activity was over already-acquired/cached research. **Workflow completion ≠ successful commercial outcome** — the trial validated that the surfaces are navigable and present evidence honestly, but produced no new discoveries, verifications, or persisted outcomes.

## 2. Actual operating costs (existing infrastructure only)

**How "fresh discovery" was performed (investigated per directive):** it was **not** performed as paid acquisition. `research_budget_config.enabled=false` (scoped SG, unchanged since 20 Nov), every `provider_call_budget` row inactive/exhausted+expired, CJ live calls OFF, and no budget was opened for the trial. The gated executor therefore fails closed on any paid dispatch; the "fresh product discovery" workflow surfaced existing candidates/cached signals. `provider_call_ledger` is empty (no paid call has ever been logged there; historical provider spend was tracked via `provider_call_budget.consumed_calls` + ledgers, none touched in-window).

| Cost metric | Trial value | Basis |
|---|---|---|
| Total subscriber-equivalent research expenditure | **€0 (measured)** | no provider_call_ledger rows; no research_spend_month delta |
| Cost per fresh discovery | **NOT MEASURED** | 0 fresh discoveries |
| Cost per successful discovery | **NOT MEASURED** | 0 |
| Cost per detailed product investigation | **NOT MEASURED** | 0 live investigations |
| Cost per supplier verification | **NOT MEASURED** | 0 live CJ verifications |
| Recurring product monitoring cost | **NOT MEASURED** | 0 re-checks in-window |
| Provider credit consumption | **0** cash / **0** prepaid / **0** free this trial | budgets untouched |
| Average research execution time | **NOT CAPTURED** | reads only; no instrumented live run |
| Founder-only creative/advertising spend | **€0 this trial** (€1.32 historical) | separate lanes; fully isolated from subscriber research |

**COMP caveat (honest):** the founder account is COMP, so `feature_usage_counter` is auto-exempt and would **not** record metered usage even if paid actions had run — zero counters do **not** prove zero operating cost in general. The authoritative cost tables (`provider_call_ledger`, `research_spend_month`, `provider_call_budget`) are the ones that show €0 here, and they are not COMP-exempt. So €0 is a true statement **about this trial** (no paid action ran), not a cost model for a real subscriber.

## 3. Commercial usefulness — 5 genuine cases (founder trial; NOT non-founder customer acceptance)

Drawn from the genuine evidence the workflows surfaced; no fabrication; UNKNOWN kept UNKNOWN. None of the trial cases added new data.

| # | Case | Evidence surfaced | Commercially sufficient? | Limitation for paying subscribers |
|---|---|---|---|---|
| 1 | Phone Camera Macro Lens Clip (US, supplier-first) | EXACT_VARIANT_VERIFIED, in-stock, landed $7, margin ~73% at CJ **reference** retail (RESEARCH_FREIGHT_ESTIMATE) | **Partial** | Market demand UNKNOWN (no US-authorized validation); CJ reference price not market-validated; official URL pending |
| 2 | Leather Patch (GB, supplier-first) | 20 variants, CJ supplier identified, EXACT at supplier level | **No** (unsuccessful) | OUT_OF_STOCK; no GB market signal; image rights not cleared |
| 3 | GB DataForSEO shortlist (e.g. star projector / cold brew) | listing price + category demand; WATCH, confidence NONE/LOW, ~25% coverage | **No** | 0 exact CJ SKU; sales/GMV UNKNOWN; no verified economics |
| 4 | Kalodata market-discovered product (GB/US) | social-attention/demand signal present | **Partial** | supplier UNKNOWN; no verified economics; social display rights narrow |
| 5 | Ski-mask `56a6af36` (supplier verification) | "Supplier Not Yet Verified" honest state | **No** (unsuccessful) | no accepted exact-variant supplier identity; external evidence needed |

**Honest read:** the platform surfaces genuine, country-isolated evidence with correct UNKNOWN/WATCH handling, but **no case reaches a full "verified winner" decision** (demand + verified supplier + verified economics + cleared publication rights together). That gap is driven by external dependencies (rights, live supplier verification, market validation), not by missing software.

## 4. Subscription pricing analysis — insufficient trial cost evidence; exact measurement specified

Per the directive, because the trial produced **no fresh-cost evidence**, pricing is **not** derived from invented estimates. What can be stated factually:

- **Historical provider unit costs (reuse, not new):** DataForSEO Merchant ~$0.001/task, Search Volume ~$0.06/task, Sellers ~$0.001/task (BE192/209); Kalodata ~0.1 credit per 10-product page; Bright Data free-credit tier; CJ free-pool points. These are measured unit costs, not a per-subscriber model.
- **Illustrative upper-bound provider cost** (worst case: every research action = a $0.06 Search Volume task — deliberately pessimistic; most actions are far cheaper):

| Tier | Draft price | Research actions/mo | Worst-case provider cost (≈) | Gross headroom (provider-only) |
|---|---|---|---|---|
| Starter | €29 | 30 | ~$1.80 (≈€1.7) | ~94% |
| Growth | €59 | 100 | ~$6.00 (≈€5.6) | ~91% |
| Pro | €119 | 250 | ~$15.0 (≈€13.9) | ~88% |

- **Read:** even at a deliberately pessimistic upper bound, provider cost is a **small fraction** of the draft prices — provider cost is **not** the binding pricing constraint. The binding constraints are **customer value**, **external rights/evidence completeness**, and **overhead not in this table** (Stripe fees, infrastructure, support, and heavier per-investigation costs when Kalodata/Bright Data/CJ are used). These figures are an upper bound from historical unit costs, **not** trial-validated, and must not be used to set price.
- **Light / moderate / heavy scenarios** cannot be validated without a measured usage mix (which action types, how often). Not invented here.

**Exact additional measurement required** (to replace the bound with real figures): a **founder-authorized, bounded Mode-B measured run** — e.g. 5 fresh discoveries + 3 live supplier verifications + a monitoring re-check cycle — each under a specific `provider_call_budget` with the gated executor recording actual `provider_call_ledger` cost, action type, and wall-clock time. That yields real cost-per-discovery / per-investigation / per-verification / recurring-monitoring and a validated usage mix → an evidence-based pricing model. **No budget is opened here; this is a recommendation for founder authorization.** Final pricing remains founder-approved and deferred.

## 5. Tracker reconciliation

- **BE389 operational trial:** the required evidence (trial results) has been **verified and reviewed** — the honest, verified outcome is: all 8 workflows exercised over existing evidence; **0 fresh artifacts, €0 measured cost**; readiness + isolation + founder-only controls intact. On that basis **BE389 is CLOSED** as reviewed. BE389 **accepts no GOLD criterion** and produced the finding that pricing-input cost evidence is insufficient (follow-up measured run specified in §4).
- **Unit 4.06** ("Five real pain→product→supplier research cases") — assessed against original acceptance: **NOT met.** The trial added **0** new source-backed exact-sourceable cases; the §3 cases are existing evidence, mostly WATCH/UNKNOWN/unsuccessful, and founder-trial (not non-founder acceptance). **4.06 stays BUILT ✓ / DONE ✗ — no flip.**
- **No GOLD/GPD criterion changed.** Totals unchanged: Built 38/49, Done 19/49, GOLD 11/22.
- Records: this report + master Addendum 183 + Build Evidence row `BE389-CLOSEOUT`. No duplicate records.

## 6. Remaining blockers (preserved)

- **Pricing cost evidence:** insufficient → the §4 measured Mode-B run (founder-authorized budget) is the precise next input.
- **External/rights:** GPD.01 (DataForSEO/Google/CJ rights), GPD.08/10/11 publication rights, CJ official URL / live supplier verification (GPD.16/19), eBay (BE383), Bright Data (#764233).
- **Legal/tax:** CRO RBN1 in progress (ID blocker resolved, enq 24674 / SR10514212); Revenue/VAT/OSS; SaaS terms (4.09/4.10).
- **Commercial activation + first live charge (4.13), founder go/no-go (4.12)** — all OPEN. Final pricing deferred, founder-approved.

## 7. Restrictions honoured

No new engineering/infra · no repeated operational tests · no Lovable spend · no new provider calls/spend · no Stripe writes · no subscription activation · no duplicate provider enquiries · country + tenant isolation preserved · founder-only commercial permissions preserved · no premature GOLD acceptance.

---

**Awaiting founder approval before starting another assignment.** The recommended next input is the §4 founder-authorized bounded measured run to generate real cost evidence for the deferred pricing decision.
