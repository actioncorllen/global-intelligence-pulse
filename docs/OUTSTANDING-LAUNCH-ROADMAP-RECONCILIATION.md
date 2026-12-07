# Final Outstanding Launch Roadmap — Reconciliation & Execution Sequence

**Executed:** 2026-12-07 · Reconciliation of all outstanding launch units against the authoritative "1-4 Launch Unit Tracker" + Build Evidence register. **No new engineering, no Lovable spend, no provider spend, no Stripe writes/activation, no duplicate enquiries, no new tracking infra, no GOLD weakening, no duplicate records.** Current totals: **Built 38/49, Done 19/49, GOLD 11/22.** Counts reconcile exactly: **11 BUILT=FALSE, 30 DONE=FALSE, 11 outstanding GPD.** Nothing started beyond this reconciliation.

**Classification key:** `ENG` engineering genuinely outstanding · `LA` built, awaiting live acceptance · `EXT` external permission/legal · `FD` founder decision · `DEF` formally deferred · `OPT` optional / non-launch-critical.

**Headline:** **`ENG` = 0.** No net-new engineering build is launch-blocking — the research platform, country-isolated market intelligence, Unified Supplier Architecture, founder-only Creative Studio, billing engine and deployed FE are built. Every outstanding item is live acceptance, external dependency, founder decision, deferred, or optional.

---

## 1. Outstanding GOLD acceptance criteria (11 of 22 open)

Accepted (11): GPD.02, 03, 04, 05, 12, 13, 14, 15, 18, 20, 21. **Outstanding (11):**

| GPD | Unit | Requirement | Existing impl | Remaining / dependency | Class |
|---|---|---|---|---|---|
| GPD.01 | 4.01 | Source rights/attribution/legal matrix | Fail-closed rights registry; images reference-only | DataForSEO derived-data + Google upstream + CJ terms acceptance | **EXT** |
| GPD.06 | 1.08 | Local search demand / growth or UNKNOWN | Backend QA pass; category SV estimates | Signed-in UI render; display under GPD.01 rights | **LA**/EXT |
| GPD.07 | 1.09 | Country-local + optional social interest | Backend QA pass; social NOT_SEARCHED | Social licensing (optional); signed-in UI | **OPT**/LA |
| GPD.08 | 1.10 | Exact-product observed seller floor | Bright Data technical accepted; IE=1 exact | 18-mkt exact evidence + **cleared publication right** | **EXT** |
| GPD.09 | 1.11 | Optional licensed advertiser observation | advertisers UNKNOWN; Meta restricted | Licensed Meta/TikTok (optional, not launch-required) | **OPT** |
| GPD.10 | 1.12 | Exact competing offers + local prices | competitor_intel; IE €10.07 only | Exact local-price evidence + **cleared publication right** | **EXT** |
| GPD.11 | 1.13 | Country-local saturation/maturity | 3 markets WATCH; UNKNOWN-not-low | Adequate-confidence saturation + **publication right** | **EXT** |
| GPD.16 | 2.01 | CJ exact-product/variant resolver | Resolver 3/3 + 13/13; revised supplier-independent research accepted | Official CJ URL + exact-variant evidence (external); image search NOT mandatory | **EXT**/OPT |
| GPD.17 | 2.03 | Landed-cost / margin / UNKNOWN calc | Economics resolver + UNKNOWN fallbacks tested | Exact variant cost/delivery/tax — **founder removed from launch prereq; preserve UNKNOWN** | **DEF**/EXT |
| GPD.19 | 3.05 | Decision→supplier research→Save/Monitor | Revised research journey accepted (founder 6/6, 24 Nov); FE gate 3.09 now accepted | Non-founder member E2E of supplier-positive path (after rights/SKU evidence) | **LA**/EXT |
| GPD.22 | 4.03 | 10×6 independent-country benchmark | Harness built; revised 2×5 technical benchmark accepted | 60 licensed independently-sourced decisions (original) | **EXT**/DEF |

**No GPD criterion is weakened or newly accepted by this reconciliation.**

## 2. Units BUILT=FALSE (11)

| Unit | Title | State | Remaining / dependency | Class |
|---|---|---|---|---|
| 2.02 | Source/resolve 4 GB shortlist products | PARTIAL | 0 verified exact-SKU supplier matches; needs CJ live evidence | **EXT** |
| 2.04 | Destination stock / shipping / ETA | PARTIAL | Real warehouse + destination ETA/fee checks (CJ live) | **EXT** |
| 2.06 | Customer-visible CJ data/link permissions | PARTIAL | CJ data-link/image/retention/derived-use rights signoff | **EXT** |
| 2.07 | 18-market supplier availability + economics | PARTIAL | Proven destination shipping/landed margin (economics not a launch prereq) | **EXT**/DEF |
| 3.05 | Decision→supplier research→Save/Monitor (GPD.19) | Revised journey accepted | Non-founder member E2E of supplier-positive path | **LA**/EXT |
| 3.12 | Five-member research journey + mobile | PARTIAL | 5 genuine founding-member E2E + mobile/a11y (FE dep cleared by BE371) | **LA** |
| 4.04 | GOLD.01–11 formal acceptance | PARTIAL | Founder signoff on every mandatory GOLD gate (aggregates all GPD) | **FD** |
| 4.05 | Phase 10A comparative outcomes | PARTIAL | Live decisions/economics/10×6 (revised scope; original open) | **DEF**/EXT |
| 4.10 | Irish Revenue/CRO trading + subscription tax | NOT BUILT | CRO RBN1 in progress (ID blocker resolved 7 Dec); Revenue/VAT/OSS pending | **EXT** |
| 4.12 | Founder final GOLD/legal/security go/no-go | NOT BUILT | Signed founder go/no-go package | **FD** |
| 4.13 | First authorised LIVE paid member onboarding | NOT BUILT | Live charge + founder auth + 4.07 pricing + legal/tax | **FD**/DEF |

## 3. Additional DONE=FALSE units (BUILT=TRUE, 19) — not already above

| Unit | Title | Remaining / dependency | Class |
|---|---|---|---|
| 1.08–1.13 | GPD.06–11 market-intelligence | See §1 (UI acceptance + publication rights) | LA/EXT/OPT |
| 2.01 / 2.03 | GPD.16 resolver / GPD.17 economics | See §1 | EXT/DEF |
| 3.08 | Founding-member invite/access/permissions | 5 genuine member access/feedback cases | **LA** |
| 3.10 | Tenant-safe paid deep-research metering | Real member paid/failed/retried E2E + allowance UI | **LA** |
| 3.11 | Rights-gated shared catalogue + revocation | Legal media/source clearance + live member revocation view | **EXT**/LA |
| 4.01 | GPD.01 rights matrix | DataForSEO + CJ rights/legal acceptance | **EXT** |
| 4.03 | GPD.22 benchmark | Licensed 10×6 evidence | **EXT**/DEF |
| 4.06 | Five pain→product→supplier cases | 5 source-backed cases (produced by the founder trial) | **LA**/B |
| 4.07 | Stripe SaaS subscriptions | **Pricing DEFERRED to founder trial** (Addendum 180) | **DEF**/FD |
| 4.08 | Security/backups/restore/release | Confirm archive freshness + final operational signoff | **LA**/FD |
| 4.09 | SaaS terms/privacy/cancellation/processors | Final legal approval + refund/cancel + disclosures | **EXT**/FD |
| 4.11 | Rights-cleared publication + revocation | Legally cleared catalogue + member revocation view | **EXT**/LA |
| 4.14 | Founder-led evidence-first marketing | Rights-safe examples + scheduled releases + founder approval | **FD**/LA |

**Tally:** ENG 0 · LA ≈9 · EXT ≈13 · FD ≈6 · DEF ≈4 · OPT ≈2 (several units carry a secondary class). **Engineering genuinely outstanding: none.**

## 4. CRO / tax evidence update (point 2)

**CRO identification-document blocker RESOLVED.** 2026-12-07 14:46 IST, Jasmine Snoddy (CRO Business Names) confirmed the founder's **TRC + LMAU permission letter are acceptable** and the **LMAU number may be entered instead of the GNIB number**. Enquiry ref **24674**; filing ref **SR10514212**. **RBN1 (draft 10850668) is IN PROGRESS.** Business-name registration, Revenue registration and tax readiness are **NOT** marked complete. Unit 4.10 updated (no BUILT/DONE flip); GPD/GOLD unchanged.

## 5. Final execution roadmap — four sequential groups

### Group A — Remaining engineering + non-chargeable acceptance
- **Net-new engineering: NONE.**
- Non-chargeable live acceptance of already-built units (founder-created founding-member test accounts + browser; no spend): **3.08** (invite/access/5 cases), **3.10** (paid metering E2E in test), **3.11** (member revocation view — once rights cleared), **3.12** (five-member journey + mobile/a11y), **4.08** (security/restore posture confirmation), and signed-in UI sightings of the built research surfaces (GPD.05/06 demand/UNKNOWN labels) viewable internally.
- Claude role on approval: read-only acceptance scripts + instrumentation; **no new build.**

### Group B — Founder-led operational trial + practical research validation *(startable NOW)*
- Founder's genuine use: product discovery → supplier research → market comparison → profitability analysis → monitoring.
- Produces: **4.06** (5 real pain→product→supplier cases), the **research-cost + commercial-value dataset** that sets the deferred pricing (Group D), and exercises **GPD.19/3.05** and **3.12**.
- Claude role on approval: read-only operating-cost & evidence reconciliation over existing ledgers (Addendum 180; reuse `provider_call_ledger`/`feature_usage_counter`/`discovery_credit_ledger`/`research_spend_month`/`translation_spend_ledger`; founder-only spend kept separate in `media_job_costs`/`marketing_spend_authority`/`conversion_dispatch_ledger`). **No new infra.**

### Group C — External licensing, business registration, legal & tax *(founder/external; proceeds in parallel)*
- **Data/source + publication rights:** GPD.01/4.01 (DataForSEO derived-data + Google upstream), GPD.08/10/11 publication rights, CJ (2.01/2.06/GPD.16), eBay (BE383 — counsel), Bright Data (#764233), catalogue publication (3.11/4.11).
- **Business/legal/tax:** CRO RBN1 (in progress; ID blocker resolved), Revenue/VAT/OSS (4.10), SaaS terms/privacy/cancellation (4.09).
- No duplicate enquiries; await existing threads.

### Group D — Final pricing, controlled payment acceptance, commercial launch *(last)*
- **4.07** final pricing (post-trial, from Group B data) → **4.13** first authorised live charge + BE369 §6 ten-step E2E → **4.12** founder GOLD/legal/security go/no-go → commercial activation → **4.14** marketing.
- Depends on B (pricing data) + C (legal/tax/rights) + 4.12 signoff.

### Startable immediately (no external response required)
- **Group B founder trial** (platform is built).
- **Group A** non-chargeable acceptance (founder test members + browser).
- **CRO RBN1 completion** with the LMAU number (ID blocker resolved).
- Internal signed-in GPD UI sightings.

### Genuine launch blockers, prioritised
1. **Founder operational trial → final pricing** (B → D) — the near-term critical path the founder chose.
2. **External rights/legal/tax** (C) — the long poles: GPD.01 data rights, GPD.08/10/11 publication rights, CRO/Revenue/VAT, SaaS legal.
3. **Founder go/no-go + first live charge** (D).

All country isolation, tenant isolation, rights restrictions and founder-only protections are preserved throughout; nothing here weakens them.

## 6. Exact next assignment recommended for founder approval (NOT started)

**"Founder Operational Trial Instrumentation & Evidence Reconciliation" (Group B enabler; read-only; no engineering/spend/new infra).** On approval, Claude sets up and runs — reusing the existing ledgers — the read-only recording/reconciliation that, during the founder's genuine trial, captures per-action research provider cost, successful discoveries, supplier verification outcomes, profitability evidence (`fn_supplier_economics` or PROFITABILITY_UNKNOWN) and recurring monitoring cost, **separating subscriber-research cost from founder-only creative/ad spend**, and records the 5 real GPD.19/4.06 research cases. This is the highest-leverage, immediately-startable, no-external-wait, no-spend assignment: it directly produces the dataset for the deferred pricing (Group D) and the member-journey evidence (Group A), while Group C external items proceed in parallel. The pinned label **BE389 remains undefined** and must be scoped + authorised separately.

---

## Records & safety

- Records: this report + master Addendum 181 + Build Evidence row `LAUNCH-ROADMAP-RECON` + Launch Unit Tracker 4.10 CRO annotation (no BUILT/DONE flip; GOLD 11/22 preserved).
- **No engineering, no Lovable spend, no provider spend, no Stripe writes/activation, no duplicate enquiries, no new tracking infra, no GOLD weakening, no duplicate tracker/records.**
- **Do not start the next assignment until the founder authorizes it.** BE389 not started.
