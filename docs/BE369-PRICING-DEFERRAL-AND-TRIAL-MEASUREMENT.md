# BE369 — Founder-Led Operational Trial & Pricing Deferral

**Executed:** 2026-12-07 · Founder decision: final subscription pricing + usage allowances are **deferred** until the founder has practically used Strateloq (genuine product discovery, supplier research, market comparison, profitability analysis, monitoring). Actual operating costs, research quality and commercial value will inform the final pricing decision. **Records/closeout only — no engineering, no new Lovable build, no duplicate billing work, no Stripe writes, no subscription activation, no additional provider expenditure, no price/allowance change.** GOLD 11/22 unchanged; Built 38/49, Done 19/49. BE389 not started.

---

## 1. BE369 billing engineering & configuration — COMPLETE

- **Engine deployed & verified** (Addendum 141): tables/functions/edges; `fn_billing_selftest` 36/36, `fn_paid_access_selftest` 17/17, `fn_founding_access_control_selftest` 12/12, `fn_billing_checkout_gate_selftest` 6/6 (mig_396).
- **Plans & Subscription FE + checkout/portal/payment states** deployed (Lovable), fail-closed.
- **Founder-only restrictions** deployed + founder-accepted (BE371; Unit 3.09 DONE 7 Dec).
- **Configuration reconciled** (Addendum 179 / BE369-COMMERCIAL): plans, allowances, Stripe mappings, pilot, entitlements, discrepancies all identified.

**No billing engineering or interface build remains.** The only backend action that would follow pricing approval is a config update (allowances + `provider_price_id_live` + `active`/`checkout_open`).

## 2. Final subscription pricing — DEFERRED (founder decision)

Final pricing + usage allowances are **deferred pending founder operational validation**. No pricing is approved or activated. The trial's measured costs + research value will set the final figures.

## 3. Preserved state (unchanged)

- **Draft prices preserved, NOT approved/activated:** `strateloq_starter` €29, `strateloq_growth` €59, `strateloq_pro` €119 (+ `ecommerce_monthly` €0 COMP). All `active=false`.
- **Live Stripe Growth preserved:** product `prod_VckhPLCZ1nrUq1` / price `price_1UbVC0PpGrdXlAmDDL3doMLV` (€59/mo, active). No Stripe writes.
- **Public checkout + paid activation CLOSED:** `billing_pilot_state.pilot_active=true`; all plans `active=false`; checkout gate fail-closed.
- **Allowances unchanged** (the three flagged config fixes remain recommendations for the post-trial pricing decision, not applied).

## 4. Founder-trial cost & value measurement — REUSE existing infrastructure (no new tracking)

All measurement reuses deployed ledgers/budgets/monitoring. **No new tracking infrastructure is introduced** — no essential measurement gap is demonstrated; attribution is already enforced by schema separation (research lanes vs founder-only lanes are different tables). If a genuine gap emerges mid-trial, it will be raised for separate authorization before any build.

### Subscriber-research cost lane (keyed per `user_id` / `tenant_id`)
| Source table | Measures |
|---|---|
| `provider_call_ledger` (provider, user_id, market, budget_id, detail, created_at) | Every provider API call, attributed per user + provider + market |
| `provider_call_budget` (provider, user_id, market, max_calls, consumed_calls, active) | Per-user/market call budgets + consumption |
| `research_spend_month` (month, cap_micro, spent_micro, reserved_micro) | Monthly research provider spend rollup (micro = €/1e6) |
| `research_budget_config` (enabled, caps, authorized_product/market) | Global research spend gate (currently disabled/scoped) |
| `feature_usage_counter` (auth_user_id, feature, reserved, consumed, limit) | Per-user research_actions / tracked_products / problem_journeys metering |
| `discovery_credit_ledger` (tenant_id, entry_type, credits, reason) + `discovery_credit_allowance`/`_price` | Deep-research credit metering + pricing |
| `translation_spend_ledger` (month, worst_case/actual micro) | Translation provider spend (research pipeline) |

### Founder-only expenditure lanes — DISTINCT (not subscriber research cost)
| Source table | Measures |
|---|---|
| `media_job_costs` (tenant_id, job_id, operation_type, provider, estimated_cost, actual_cost, currency) | Creative Studio image/video generation cost (founder-only, BE346/350/368) |
| `marketing_spend_authority` (tenant_id, platform, authorized_total, spent, reserved, remaining) | Advertising spend authority + consumption (founder-only) |
| `conversion_dispatch_ledger` (tenant_id, provider, event, state) | Ad/conversion dispatch (founder-only) |

### Recurring monitoring (ongoing cost driver)
| Source table | Measures |
|---|---|
| `saved_product_monitor_state` (user_id, product_id, market, last_checked_at) | Tracked products + re-check cadence (each re-check → `provider_call_ledger`) |
| `saved_product_monitor_events` (user_id, product_id, market, dimension, confidence) | Genuine change alerts raised |

**Attribution rule:** subscriber-research cost = the founder's rows in the research lane (`provider_call_ledger` + `feature_usage_counter` + `discovery_credit_ledger` + `translation_spend_ledger`); founder-only spend = `media_job_costs` + `marketing_spend_authority` + `conversion_dispatch_ledger`. The two never share a table, so the point-7 distinction is already structural.

## 5. Trial evidence to record (from the above, no new infra)

During the founder trial, record from existing ledgers/readers: actual **research provider cost** per discovery/comparison action; **successful discoveries** (qualified opportunities); **supplier verification** outcomes (EXACT_VARIANT_VERIFIED vs UNKNOWN, via the Unified Supplier Architecture); **profitability evidence** (`fn_supplier_economics` landed cost/margin where verified, else PROFITABILITY_UNKNOWN); and **recurring monitoring cost** (re-check frequency × per-call cost for tracked products). These feed the deferred pricing decision.

## 6. Preserved open gates (NOT closed by this deferral)

Commercial activation, legal/tax readiness and first live payment acceptance remain **OPEN**:
- Legal/tax (units 4.09/4.10): CRO, Revenue/VAT/OSS, SaaS terms/refund/disclosure.
- Source/supplier publication rights: DataForSEO (GPD.01), CJ, eBay (BE383), Bright Data (#764233).
- First authorised live charge (unit 4.13).
- GOLD/GPD evidence gates unchanged.

## 7. PIN — final pricing approval after founder operational trial

**Pinned:** final subscription pricing + usage allowances are approved **only after** the founder operational trial yields measured research costs, discovery/supplier/profitability evidence and recurring monitoring costs. Until then: draft prices preserved, checkout closed, no activation. Recorded on Launch Unit Tracker 4.07 (BUILT; DONE pending founder pricing/activation + legal/tax + first charge — no flip).

## 8. Next outstanding launch-critical engineering assignment (identified; NOT started)

A tracker-wide scan shows **no net-new engineering build is launch-blocking** — the research platform (Discovery, country-isolated market intelligence, Unified Supplier Architecture, Creative Studio founder-only, billing engine, deployed FE + founder-only restrictions) is built. Every remaining mandatory gate is **founder-decision or external** (pricing-after-trial, legal/tax, source/publication rights, first live charge), or **acceptance/QA** of already-built units (3.08 five founding members; 3.10 real paid metering E2E; 3.11 live catalogue revocation view; 3.12 five-member research journey + mobile; 4.03 10×6 benchmark needs licensed evidence).

**Identified next launch-critical engineering-adjacent assignment (awaiting founder approval to start):** a **founder-trial operating-cost & evidence reconciliation** — read-only analysis that consumes the §4 ledgers to produce the research-vs-founder-only cost separation and the discovery/supplier/profitability/monitoring evidence that sets the deferred pricing. It reuses existing infrastructure (no new build) and does not itself unblock launch; it informs the pricing pin.

The pinned forward label **BE389** is **undefined** in the current tracker/roadmap and must be scoped + authorised by the founder before any work. **Not started.**

---

## Records & safety

- Records: this report + master Addendum 180 + Build Evidence row `BE369-DEFER` + Launch Unit Tracker 4.07 annotation (pricing deferred + pin; no DONE flip; GOLD 11/22 preserved).
- **No Lovable credits, no frontend build, no duplicate billing engineering, no Stripe writes, no subscription activation, no additional provider expenditure, no price/allowance change, no new tracking infrastructure.**
- BE369 pricing-reconciliation assignment CLOSED with founder-approved pricing deferral. Commercial activation, legal/tax readiness and first live payment acceptance remain OPEN. BE389 / unrelated development not started.
