# Strateloq Technologies — Post-Redesign Launch Readiness Reconciliation

**Type:** Free read-only reconciliation (no Lovable build, no provider calls, no production/billing change).
**Continues from:** commit `0ddb24c`, Build Evidence row 527 (Package D closed).
**Authoritative source:** LIVE MASTER — GOLD tracker + 📌 PINNED — Product Discovery + Launch Acceptance Decisions + 1-4 Launch Unit Tracker (spreadsheet `1FY0Um8eYAdlTR_SlehTFtjID7vx_QU-lhqE1jO9rHAo`).
**GOLD state preserved: 11/22 ACCEPTED — no unit flipped.** Date: 2026-12-11. Target: 18 Dec 2026 (research-only customer launch).

> **⚠️ PARTIALLY SUPERSEDED — read §V2 (bottom) first.** Founder corrections (2026-12-11, commit after `8a40b80`) replace several conclusions below: GPD.01 is **not** a universal blocker (per-provider permissions stand alone); **5 representative markets** suffice for initial acceptance (not an 18-market run); **GPD.16 supplier matching is important, not optional**; **GPD.17 evidence-backed profitability remains required** (not out of scope); **GPD.19** distinguishes a working interface from an evidence-backed journey; VAT/SaaS tax is a **legal obligation, not a dev task**; AWD.01 assessed against the intended subscriber experience. The corrected critical path and the consolidated Package 5 execution plan are in **§V2**.

---

## 1. Current GOLD acceptance (11/22)

**ACCEPTED (11):** GPD.02 (identity + image lock), GPD.03 (fresh acquisition/provenance), GPD.04 (18-country isolated discovery), GPD.05 (sales/GMV or UNKNOWN), GPD.12 (opportunity score + confidence), GPD.13 (rank/filter/compare), GPD.14 (TEST/WATCH/AVOID/INSUFFICIENT), GPD.15 (rights-safe PI detail), GPD.18 (save/retrieve/shortlist/monitor), GPD.20 (research card + workspace UX), GPD.21 (country comparison / change-of-verdict).

**OPEN (11):** GPD.01, 06, 07, 08, 09, 10, 11, 16, 17, 19, 22.

**Key structural finding:** the 11 open units are **not 11 independent engineering tasks**. They collapse to a small number of real dependencies:
- **One keystone rights decision** (GPD.01 → Google Shopping/Merchant upstream display terms) gates the whole "shared evidence gap" group (GPD.06/08/10/11 + search half of 07). The *engineering* for these is already VERIFIED (CX.05/06/07/08).
- **Three units are already accepted under a founder-approved REVISED launch scope** (GPD.16, 19, 22 — see §Launch Acceptance Decisions, 24 Nov) — their *original* criteria stay open but are **optional** for the research-only launch.
- **Two are explicitly optional / out-of-scope** (GPD.09 optional advertising; GPD.17 landed cost/profitability = customer responsibility).

---

## 2. Remaining GOLD requirements — individually

### GPD.01 — Provider and rights matrix  🔑 **KEYSTONE, LAUNCH-CRITICAL**
- **Original criterion:** every displayed source/asset has documented SaaS analyse + display rights.
- **Existing implementation:** `catalogue_source_rights` matrix; fail-closed display gates; rights-aware readers (mig_334/336/337/338/350).
- **Verified evidence:** provider replies RECEIVED & substantive — Kalodata resolved (BE233); DataForSEO analyse/storage/resale-to-clients **cleared** (Gmail 20 Nov); CJ supplier-data/SKU/variant/stock display + page links to authenticated customers **cleared** (Gmail 22 Nov; images NOT auto-licensed).
- **Remaining technical work:** none — the gates already enforce fail-closed display.
- **Remaining frontend work:** none (display already gated; shows UNKNOWN when not cleared).
- **External / provider dependency:** **the Google Shopping / Merchant UPSTREAM display-compliance assessment (founder/legal).** DataForSEO ToS §7.2 keeps upstream compliance on Strateloq; provider permission is necessary-not-sufficient. Secondary sources (eBay/Meta/TikTok/Reddit) to-confirm but not customer-display-critical under research-only scope.
- **PricesAPI contributes?** No — separate source with its own cleared contract.
- **Exact evidence for acceptance:** a documented founder/legal determination that displaying Google-Shopping-derived comparable/seller/price data to authenticated SaaS subscribers complies with Google's upstream terms (or a decision to display only Strateloq-controlled/PricesAPI-sourced data and hold Google-derived figures as UNKNOWN/internal).
- **Launch-critical?** **YES** — this single decision unblocks GPD.06/08/10/11 display.

### GPD.06 — Comparable country search demand & growth (or UNKNOWN)  **LAUNCH-CRITICAL (display) — gated on GPD.01**
- **Original criterion:** per-country search demand/growth shown, or honest UNKNOWN.
- **Existing implementation + evidence:** DataForSEO Search Volume adapter live; mechanism ENGINEERING VERIFIED (CX.07) on stored US evidence (3 products SEARCH_DEMAND, analyse_cleared=TRUE); ESTIMATED/INFERRED labelling; country-isolated; UNKNOWN-never-0.
- **Remaining technical work:** none (mechanism proven). **Remaining FE work:** none new (surfaces exist).
- **External dependency:** GPD.01 upstream rights (display); then a bounded 18-market acquisition run to populate evidence.
- **PricesAPI contributes?** No (search demand is DataForSEO Search Volume).
- **Exact evidence for acceptance:** GPD.01 cleared + per-market Search Volume ingested for the launch product set with visible UNKNOWN where uncovered.
- **Launch-critical?** YES for displayed demand; otherwise honest UNKNOWN.

### GPD.07 — Search and social demand  **PARTIAL — search gated on GPD.01; social OPTIONAL**
- **Original criterion:** country-local search + optional social interest.
- **Existing implementation + evidence:** search = same DataForSEO path as GPD.06. Social = Kalodata social-attention preview **founder-accepted as visual preview only** (BE314, 26 Nov; DE Shark 109/220/124; US Insignia 424/341/1223) — production/GOLD OPEN; GPD.07 panel currently hidden in production (BE319).
- **Remaining technical work:** none for search; social preview exists behind a flag.
- **External dependency:** search → GPD.01; social → optional (not a launch gate).
- **PricesAPI contributes?** No.
- **Exact evidence for acceptance:** search demand displayed (GPD.01) + (optional) founder decision to release the social-attention panel to production.
- **Launch-critical?** Search: yes (via GPD.06). Social: **optional**.

### GPD.08 — Country seller counts  **LAUNCH-CRITICAL (display) — gated on GPD.01**
- **Original criterion:** per-country observed distinct-seller counts (honest UNKNOWN where identity not captured).
- **Existing implementation + evidence:** ENGINEERING VERIFIED (CX.06/CX.08) on 180 US competitor observations; seller-dedup HONEST (identity not captured → distinct sellers = UNKNOWN, never = listing count).
- **Remaining technical work:** none. **FE:** none new.
- **External dependency:** GPD.01 + 18-market Google Shopping Sellers acquisition.
- **PricesAPI contributes?** **Partially** — PricesAPI gives distinct *marketplace seller domains* (deduped) as **comparable-product** sellers; this is NOT exact-product seller count. Keep separate; keep UNKNOWN for exact.
- **Exact evidence for acceptance:** GPD.01 cleared + observed distinct-seller floors per market with UNKNOWN where identity absent.
- **Launch-critical?** YES for displayed seller evidence.

### GPD.09 — Optional authorised advertiser observations  **OPTIONAL (founder-approved 28 Nov)**
- **Original criterion:** per-product advertiser/ad observations (presence, not sales).
- **Existing implementation + evidence:** BUILT + VERIFIED (CX.05; 17 US META_AD_LIBRARY observations; provider-independent selftest). GPD.09 approved as **OPTIONAL** advertising intelligence (UNKNOWN/NOT_OBSERVED permitted; Meta restricted; panel OFF).
- **Remaining technical work:** none. **External dependency:** Meta/advertising display rights (unresolved) — but optional.
- **PricesAPI contributes?** No.
- **Launch-critical?** **NO — optional.** Original GOLD stays open; revised scope treats it as optional.

### GPD.10 — Observed competitor retailers/offers + local pricing  **LAUNCH-CRITICAL (display) — gated on GPD.01; PricesAPI-supported**
- **Original criterion:** observed competitor offers + local-currency prices per country.
- **Existing implementation + evidence:** ENGINEERING VERIFIED (CX.06/CX.08); country-scoped USD/local handling; rights-gated to analyse_cleared sources (coaxial US leak FIXED mig_336/337). **PricesAPI integrated** (Packages A/B/C; mig_442/443/444): humidifier US 2 comparable products / 14 sellers / 14 offers, GB 3/13/20; comparable≠exact; local currency; freshness.
- **Remaining technical work:** none. **FE:** done (comparable-pricing block live).
- **External dependency:** GPD.01 for Google-derived offers; PricesAPI path is independently cleared.
- **PricesAPI contributes?** **YES — primary contributor** (comparable retail prices + distinct sellers + offers), **but only as comparable-product evidence, never exact-product competition.**
- **Exact evidence for acceptance:** GPD.01 cleared for Google-derived offers (or display PricesAPI comparable + hold Google-exact as UNKNOWN), across the launch markets.
- **Launch-critical?** YES — and the most advanced (PricesAPI already live).

### GPD.11 — Country-specific saturation and maturity  **LAUNCH-CRITICAL (display) — gated on GPD.01**
- **Original criterion:** per-country saturation/maturity, or honest UNKNOWN.
- **Existing implementation + evidence:** ENGINEERING VERIFIED (CX.08); saturation currently **UNKNOWN** (comparable retail competition alone does not establish saturation — correct guardrail); coverage/freshness disclosed.
- **Remaining technical work:** none. **FE:** done (saturation shows UNKNOWN with note).
- **External dependency:** GPD.01 + sufficient exact-product seller coverage to *ever* move off UNKNOWN (likely stays UNKNOWN without exhaustive coverage — acceptable).
- **PricesAPI contributes?** **No** — PricesAPI comparable evidence must **not** be treated as complete saturation evidence; UNKNOWN preserved.
- **Exact evidence for acceptance:** GPD.01 cleared; saturation shown honestly (UNKNOWN unless genuine exact coverage exists).
- **Launch-critical?** YES (the honest-UNKNOWN display is already correct; acceptance is the rights gate).

### GPD.16 — Exact-SKU supplier, stock, variants  **ACCEPTED under REVISED research scope (24 Nov) — original OPTIONAL**
- **Original criterion:** exact-SKU supplier identity + stock + variants bound to the product.
- **Existing implementation:** full Unified Supplier Architecture (mig_404–410): fail-closed CJ executor (`cj-execute` + `fn_cj_execute_gate`, 9 controls), strict BE246 identity engine, 4-state supplier badge, supplier-first binding + tenant-projection, canonical economics convergence. **Engineering CLOSED (BE388-CLOSEOUT).**
- **Verified evidence:** live CJ verifications executed ($0 free quota) — leather patch + lens clip reached genuine EXACT_VARIANT_VERIFIED; CJ exposes no universal GTIN (barcode fails EAN-13 check digit) → identity stays CJ-native namespace.
- **Remaining technical work:** none (engineering closed). **FE:** supplier badge + Supplier Discovery surface live.
- **External dependency:** founder-recorded official CJ URL (recorder READY, never fabricated) + independent market validation of a customer-discovered exact-verifiable product + CJ Developer Support clarification of dashboard-ID err 1600300.
- **PricesAPI contributes?** No.
- **Launch-critical? CORRECTED (V2): supplier matching is an IMPORTANT requirement, not optional.** The 24 Nov revised technical acceptance is a *separate* record; it did not remove supplier matching. CJ supplier display is independently cleared. Remaining = exact-variant verification + founder-recorded URL (external). Original criterion stays OPEN. See §V2.

### GPD.17 — Landed cost, shipping, margin  **CORRECTED (V2): EVIDENCE-BACKED PROFITABILITY REMAINS REQUIRED**
- The earlier "customer responsibility / fixed $25–30 target" framing is superseded: the fixed profit target was **replaced by evidence-backed profitability criteria**, not by removing profitability. Compute/display margin **only** where a real landed cost (CJ supplier price + real freight) and a real retail reference exist; otherwise **PROFITABILITY_UNKNOWN** — never a fabricated estimate. Economics engine (`fn_supplier_economics`) exists. Original criterion stays OPEN. See §V2.

### GPD.19 — Decision → supplier research → Save/Monitor continuity  **ACCEPTED under REVISED launch scope (24 Nov) — original OPTIONAL**
- **Revised acceptance:** founder 6/6 signed-in production-browser checks (sign-in; eligible US generic discovery; Supplier Unknown + Product Research; save; retrieve/reopen; monitoring without supplier URL). BE388-ROOTCAUSE: founder sighted the honest unverified-candidate journey live.
- **Remaining (original supplier-POSITIVE path):** needs a verified supplier (external CJ dependency) — OPTIONAL.
- **Outstanding verification:** the **five-member** research journey + mobile acceptance (unit 3.12, BUILT=FALSE) — a founder/test-member browser acceptance, $0 provider.
- **Launch-critical?** Revised journey accepted; five-member acceptance is the one genuine remaining research-journey verification (not a build).

### GPD.22 — 10-product × 6-country GOLD benchmark  **ACCEPTED under REVISED technical benchmark (24 Nov) — original OPTIONAL**
- **Revised acceptance:** 2 GENERIC_OK products × GB/DE/IE/IT/US = 10 cells (BE295) accepted as technical/market-isolation proof.
- **Remaining (original 60-cell):** 10 products × 6 countries of fresh country-specific evidence → depends on GPD.01 + a bounded acquisition run.
- **Launch-critical?** NO under revised scope; original benchmark is an evidence-sufficiency exercise dependent on GPD.01 + spend.

---

## 3. Existing capabilities reusable (no rebuild)

| Capability | State | Reuse for |
|---|---|---|
| DataForSEO budget-enforcing edge executor + `provider_call_budget` + ledger | Deployed, fail-closed | GPD.06/08/10/11 18-market acquisition |
| Rights gates (`catalogue_source_rights`, mig_334/336/337/338/350) | Deployed, fail-closed | GPD.01 display release |
| PricesAPI integration (`pricesapi-execute`, mig_442/443/444, 7 FE surfaces) | Live; comparable-product evidence | GPD.10 (primary); GPD.08 partial |
| Unified Supplier Architecture (mig_404–410, `cj-execute`, 4-state badge) | Engineering closed | GPD.16/19 (optional) |
| Country decision engine + opportunity/score/verdict | Accepted (GPD.12/13/14) | all research units |
| Catalogue publish→browse→adopt (tenant-isolated) | Deployed | AWD.01, Package 5 journey |
| Scheduling infra (`discovery_dispatch_schedule/suppression`, `fn_discovery_refresh_*`) | Present | AWD.01 (reuse-first) |
| Creative pipeline (`fn_media_*`, `commercial-concept-generate`, consistency engine, ORIGINAL_CONCEPT, founder-only gate mig_395/BE346) | Prepared | PIA.01–11 |
| Stripe subscription engine + entitlements (unit 4.07 BUILT) | Built | Package 6 |
| Security/backups/restore + SaaS Terms/privacy (units 4.08/4.09 BUILT) | Built | Package 6 |

---

## 4. Genuine blockers

**External / legal / founder (cannot be closed by engineering):**
1. **GPD.01 — Google Shopping/Merchant upstream display-compliance decision** (founder/legal). 🔑 The single keystone for GPD.06/08/10/11 display.
2. **Package 6 — founder pricing approval** (no price has ever been invented) + **Stripe LIVE price objects** + **Irish Revenue/CRO trading & subscription-tax obligations** (unit 4.10 BUILT=FALSE — external/legal).
3. **GPD.16/19 original** — founder-recorded official CJ URL + independent market validation + CJ Dev Support err 1600300 (OPTIONAL under revised scope).

**Spend-dependent (need founder budget authorization, not new engineering):**
4. **18-market evidence population** for GPD.06/08/10/11 (bounded DataForSEO acquisition).
5. **Original 60-cell GPD.22 benchmark** (fresh evidence × spend) — optional.

**Pure technical (no external dependency):** essentially none for the research-only launch — the market-intelligence and research-journey engineering is verified/closed. AWD.01 and PIA.01–11 are net-new build, but neither blocks the research-only customer launch.

---

## 5. Recommended build sequence (dependency-aware)

**Phase 0 — $0 founder/legal decisions (unblock everything; do first):**
- **A. GPD.01 Google upstream display decision** (founder/legal). Determines whether market intelligence is displayed or held as UNKNOWN.
- **B. Package 6 pricing approval** (founder) + begin Irish tax/CRO + Stripe live-price setup (external/legal).

**Phase 1 — Package 5 research acceptance (after A):**
- **C. Controlled production release of GPD.06/08/10/11 display** (reuse rights gates; backend flags; runbook already prepared BE349 P2). Then a **bounded 18-market DataForSEO acquisition run** for the launch product set (budget-capped). Verify country isolation + UNKNOWN + PricesAPI-comparable-vs-exact distinction.
- **D. Five-member research-journey + mobile acceptance** (unit 3.12; founder + test members; $0 provider).

**Phase 2 — Package 6 commercial activation (after B):**
- **E. Stripe live subscription go-live** (Discovery-only plan, founder-approved price, entitlement mapping, tax, checkout) + a controlled pilot payment verification. Gated on Irish tax/CRO readiness.

**Phase 3 — Post-launch / parallel founder capabilities (NOT customer-launch blockers):**
- **F. AWD.01** — Automated Workspace Product Discovery. Start with reuse-first backend inspection (schedule/suppression/refresh/budget/catalogue/monitoring) → minimal scheduler wiring + "latest intelligence on login" FE. BE389 prerequisite is DONE.
- **G. PIA.01–PIA.11** — founder-only commercial creative (Product-in-Action + original AI imagery). Reuse `fn_media_*`/concept edge/consistency engine; honour the non-negotiable PIA.11 quality benchmark. Founder-only — not a research-launch gate.
- **H. GPD.16/19 original supplier-positive path** (optional) — when a founder-verified CJ URL + market-validated exact-verifiable product exists.

**Consolidation opportunities (avoid duplication):**
- C bundles GPD.06+08+10+11 into **one** rights-release + acquisition assignment (they share the gate and the executor).
- D + the original GPD.19 browser sighting are **one** founder browser-acceptance session.
- F (AWD.01) reuses the same scheduler/budget/catalogue the acquisition run in C uses — sequence F after C to reuse the proven acquisition path.

---

## 6. Estimated expenditure per remaining assignment

| Assignment | Lovable | Provider calls | External/legal | Notes |
|---|---|---|---|---|
| A. GPD.01 decision | $0 | $0 | Founder/legal time | No build |
| B. Pricing approval | $0 | $0 | Founder + Irish tax/CRO | No build |
| C. GPD.06/08/10/11 release + 18-mkt run | $0–low (minor if a defect) | **DataForSEO acquisition** — GB pilot was ~$0.066; per market ≈ Search Volume $0.05–0.075 + Sellers ~$0.004 + Merchant small. Order of **single dollars to low tens** depending on product count × 18 markets; budget-capped per the executor | — | Needs a precise per-market budget authorization |
| D. 5-member journey | $0–low | $0 | Founder + test members | Browser acceptance |
| E. Package 6 go-live | low (pricing display) | $0 | Stripe live + Irish tax | Engine built |
| F. AWD.01 | few credits (FE + scheduler) | Scheduled DataForSEO under cap (ongoing) | — | Reuse-first; backend-centric |
| G. PIA.01–11 | **several credits** (multi-build) | **Gemini image/video generation (paid, per-asset)** | — | Founder-only; defer post-launch |
| H. GPD.16/19 optional | $0–low | CJ free-quota ($0) + any market validation | Founder-verified URL + CJ Dev Support | Optional |

---

## 7. Work completable with NO additional expenditure (available now)

- **GPD.01** Google-upstream display decision (founder/legal) — $0.
- **Package 6** pricing-table finalization for founder approval (prepared) — $0.
- **GPD.06/08/10/11** production-release runbook finalization (already prepared BE349 P2) — $0.
- **AWD.01** reuse-first backend inspection + design (no build) — $0.
- **Five-member journey** test-script packaging (reuse BE352/BE388 scripts) — $0.
- All of §2's "remaining technical work: none" items confirm the engineering is already done at $0.

---

## 8. Realistic 18 December readiness

**The research-only customer workspace is engineering-complete and production-accepted.** The UI is live and founder-accepted 7/7 (BE319, production strateloq.com); Package D deployed and closed; discover/research/compare/save/monitor all accepted (GPD.02/03/04/05/12/13/14/15/18/20/21 + revised 16/19/22).

**Two genuine gates decide an 18 Dec research-only launch — both are founder/legal, not engineering:**
1. **GPD.01 Google Shopping/Merchant upstream display decision.** If cleared → GPD.06/08/10/11 release + a bounded 18-market run populates displayed market intelligence. If *not* cleared by 18 Dec → the launch can still proceed with market-intelligence shown as **honest UNKNOWN / Strateloq-controlled + PricesAPI-comparable only** (the engineering already fails closed to UNKNOWN), at the cost of a weaker value proposition.
2. **Package 6 commercial activation** — founder pricing approval + Stripe live price + **Irish tax/CRO** (the long-lead external item; start now).

**Not blockers for the research-only launch:** PIA.01–11 (founder-only creative), AWD.01 (automation enhancement), GPD.16/19 original supplier-positive path, GPD.17 (out of scope), GPD.09 (optional).

**Assessment:** An **18 Dec research-only launch is realistic** *if* (a) the GPD.01 upstream decision is made (or the UNKNOWN-fallback is accepted) and (b) pricing + Stripe-live + Irish tax are set in time. The engineering critical path is effectively clear; the critical path is **founder/legal decisions + one budget-capped acquisition run**, not new development. PIA.01–11 and AWD.01 should be scheduled **after** launch (or in parallel as founder-only), not as 18 Dec blockers.

---

*GOLD 11/22 preserved (no unit flipped). PricesAPI monitoring trial unchanged. Package 6, AWD.01, PIA.01–PIA.11 pinned. Reconciliation only — no build, no provider calls, no production/billing change.*

---

# §V2 — Corrections + Package 5 execution plan (founder, 2026-12-11)

Free correction pass. Authoritative permission source re-read: `catalogue_source_rights` (prod). **GOLD 11/22 preserved — no unit flipped.**

## V2.1 — GPD.01 is provider-specific, not a universal blocker

Strateloq does **not** resell raw provider data or offer third-party API access; authorized use = **permitted research intelligence displayed inside the authenticated SaaS workspace**. Each provider's granted permission stands on its own. Live `catalogue_source_rights`:

| Provider | analyse | display_derived | Capability for the research launch | Status |
|---|---|---|---|---|
| **PRICESAPI** | ✅ | ✅ | Comparable retail prices + distinct sellers + offers to paying subscribers (PA.02 approved) | **CLEARED — proceed** |
| **KALODATA** | ✅ | ✅ | Social-attention research display (raw resale prohibited) | **CLEARED — proceed** |
| **CJ** | ✅ | ✅ | Supplier catalogue/variant/price/inventory display (not images) | **CLEARED — proceed** (images disabled) |
| **BRIGHTDATA** | ✅ | ✅ | Additional market-intel display | **CLEARED — proceed** |
| **DATAFORSEO** (Search Volume / demand) | ✅ | ❌ | Country search demand/growth | analyse cleared; **derived-display flag not yet set** — a small founder release-gate decision (the 20 Nov provider reply supports derived display to SaaS clients; distinct from Merchant) |
| **DATAFORSEO_MERCHANT** (Google Shopping sellers/offers) | ✅ | ❌ | Exact Google-Shopping seller counts + offers | **GENUINELY RESTRICTED** — "reference-only, never shown in customer workspace" until the Google Shopping/Merchant upstream assessment. Comparable dimension served by PricesAPI; exact stays UNKNOWN |
| EBAY / META / TIKTOK / REDDIT / FASTMOSS / ALIEXPRESS(display) | ❌ | ❌ | — | Keep disabled (fail-closed) |

**Consequence:** the Google Shopping/Merchant question blocks **only** `DATAFORSEO_MERCHANT` exact seller/offer *display*. It does **not** block demand (DataForSEO Search Volume, pending its own small derived-display release), pricing/sellers (PricesAPI, cleared), social (Kalodata), supplier (CJ), or complementary intel (BrightData). **No new Google enquiry; no repeated correspondence.** Keep specifically-uncleared capabilities disabled; do not disable the independently-cleared ones.

## V2.2 — Scope corrections
- **5 representative markets** (GB/IE/DE/US/AU/SG set already tested) are sufficient to demonstrate system functionality for initial acceptance; **no 18-market acquisition run is required for acceptance.** Preserve all 18 configured markets + strict country isolation.
- **GPD.16 supplier matching = IMPORTANT, not optional.** Revised technical acceptance is a separate record.
- **GPD.17 evidence-backed profitability = REQUIRED** (replaces the old fixed target; never fabricate estimates; UNKNOWN when inputs insufficient).
- **GPD.19** — keep original (commercially-useful, evidence-backed journey) and revised (interface works, 6/6) records **separate**; the evidence-backed journey is still outstanding.
- **Commercial activation** — VAT / international SaaS tax is a **legal obligation tracked separately**, NOT an engineering/dev task. No assumption that prices or activation are founder-approved. Stripe restrictions + founding-member access preserved.

## V2.3 — Package 5 execution plan (one consolidated, dependency-aware assignment)

For each requirement: existing provider + implemented pathway + smallest remaining work + free/chargeable + acceptance test. **UNKNOWN is never treated as completion.**

| # | Requirement | Provider + pathway (reuse) | Smallest remaining work | Spend | Acceptance test |
|---|---|---|---|---|---|
| 1 | Country-specific demand | **DataForSEO Search Volume** adapter + ingest (stored: US 3 + GB) | Founder releases DataForSEO derived-display flag (or hold internal); render across 5 markets | **Chargeable** (Search Volume for 5-market set where unstored; single $) | 5 markets show demand or visible UNKNOWN; country-isolated; not treated as sales |
| 2 | Distinct observed seller competition | **PricesAPI** (comparable distinct sellers, deduped) + DATAFORSEO_MERCHANT (exact = reference-only) | None new; reuse stored; keep exact = UNKNOWN | **Free** (reuse stored; no new PricesAPI calls) | Comparable distinct sellers shown deduped; exact-seller UNKNOWN, never = listing count |
| 3 | Exact vs comparable pricing | **PricesAPI** comparable-pricing block (live, mig_442/443/444) | **Authenticated real-evidence rendering verification** (deferred from Pkg D) | **Free** (reuse stored humidifier; no new calls) | Signed-in: comparable prices render; exact labelled separately or UNKNOWN; local currency + freshness |
| 4 | Advertising competition (where available) | GPD.09 observation path (CX.05; internal) | None — optional; stays UNKNOWN/NOT_OBSERVED unless a source authorized | **Free** | Presence-only (not sales); UNKNOWN where unobserved; no Meta display without rights |
| 5 | Evidence-backed saturation | CX.08 mechanism (derived from seller/offer coverage) | Keep honest UNKNOWN unless genuine exact coverage; never infer saturation from partial PricesAPI | **Free** | Saturation = UNKNOWN with coverage note; not claimed from comparable retail |
| 6 | Authoritative product identity | DataForSEO discovery identifiers + **BE246 engine** + CJ (GPD.02 accepted) | None (accepted); supplier cross-identity stays CJ-native (no GTIN) | **Free** | Identity resolved or CANDIDATE_REQUIRES_VERIFICATION; resemblance never = EXACT |
| 7 | Independent supplier matching | **CJ** via Unified Supplier Architecture (mig_404–410), 4-state badge | Founder opens CJ gate + master switch; free-quota verify of acceptance candidate(s) | **CJ free quota ($0 cash)** | Bound EXACT_VARIANT_VERIFIED or honest Supplier Unknown; strict gates |
| 8 | Supplier variant verification | **CJ** product/query + stock/queryByVid (mig_404–410) | Founder-authorized CJ free-quota calls for candidate | **CJ free quota ($0 cash)** | Designated variant SKU/vid confirmed or UNKNOWN |
| 9 | Supplier availability + shipping | **CJ** stock + freight edge (mig_421) | CJ free-quota stock/freight for candidate | **CJ free quota ($0 cash)** | Real stock state + real freight, or UNKNOWN |
| 10 | Evidence-backed net profitability | **`fn_supplier_economics`** (landed = CJ price + real freight) vs real retail (PricesAPI comparable/cleared) | Compute margin only where real landed + real retail exist | **Free** (reuse) + CJ free-quota freight | Margin shown only with real inputs; else PROFITABILITY_UNKNOWN; no fabricated estimate |
| 11 | Subscriber research acceptance | Signed-in journey (GPD.19) | Founder + test-member signed-in acceptance of the **evidence-backed** journey on a product with real demand+pricing+supplier evidence | **Free** (browser; founder/members) | Interface works AND the journey surfaces genuine evidence (distinguish from bare interface) |

## V2.4 — Free vs chargeable separation
- **Free technical corrections / reuse (no chargeable calls):** #2, #3 (authenticated rendering verification), #4, #5, #6, #10 (compute), #11 — plus the DataForSEO derived-display flag release (founder gate, $0).
- **CJ free quota ($0 cash; founder opens the gate + switch, then closes):** #7, #8, #9 (feeds #10).
- **Genuinely chargeable (founder budget authorization):** #1 DataForSEO Search Volume (+ Merchant only if/when the upstream leg is cleared) across the 5-market acceptance set — order of single dollars, budget-capped via the existing executor. **No additional PricesAPI calls** (reuse the trial/stored data; trial active to 18 Dec).

## V2.5 — Corrected critical path
1. **Founder provider-display decisions ($0, no new enquiry):** (a) release the DataForSEO *derived-display* flag for Search-Volume demand; (b) keep `DATAFORSEO_MERCHANT` (Google Shopping exact) reference-only/UNKNOWN until the upstream assessment — PricesAPI serves the comparable dimension meanwhile.
2. **Package 5 (one consolidated assignment):** render stored + 5-market acceptance evidence; CJ free-quota supplier/variant/stock/freight → evidence-backed profitability (or UNKNOWN); authenticated real-evidence rendering verification; founder/5-member signed-in evidence-backed journey acceptance.
3. **Package 6 commercial activation:** engineering ready; gated on **founder pricing approval + Stripe live price** (founder decisions). VAT/SaaS tax tracked separately as a legal obligation, not dev.
4. **AWD.01 + PIA.01–PIA.11:** pinned, assessed (below), **not started here**.

## V2.6 — AWD.01 & PIA.01–11 (assessed, not started)
- **AWD.01** — assessed against the intended subscriber experience (login → latest personalized DB intelligence). Reuse `discovery_dispatch_schedule/suppression`, `fn_discovery_refresh_*`, `provider_call_budget`, shared catalogue (`fn_catalogue_*`), monitoring. It materially shapes the subscriber experience (fresh, personalized workspace on login) and carries a **commercial acquisition-cost** dimension (scheduled DataForSEO/Kalodata under budget) — **assess as part of the launch subscriber experience, not pre-classified as unnecessary.** Reuse-first; BE389 prerequisite DONE.
- **PIA.01–PIA.11** — all requirements preserved: the **mandatory commercial-quality benchmark (PIA.11)**, original Strateloq-generated imagery, visual consistency, realistic Product-in-Action. Founder-only. Reuse `fn_media_*`, `commercial-concept-generate`, consistency engine, ORIGINAL_CONCEPT, founder-only gate (mig_395/BE346). Expenditure: Lovable builds + Gemini paid generation. Not started in this assignment.

*V2 corrections only; no GOLD unit flipped (11/22). PricesAPI integration/migrations/FE/trial preserved (trial active to 18 Dec; no new chargeable calls). Stripe restrictions + founding-member access preserved. No build, no provider calls, no production/billing change.*

---

# §V3 — Package 5 execution results (2026-12-11)

Authorized free execution. **GOLD 11/22 preserved — no unit flipped** (backend demonstrated; authenticated-frontend sighting is the remaining acceptance step for display units). No Lovable build, no chargeable provider call, no billing change.

## §1 DataForSEO derived-demand display — ACTIVATED + VERIFIED ✅ (production rights config)
- Verified the 20 Nov written approval (Kate, DataForSEO; Gmail 1a1fb5da11e1432d) point (2) "data received may be resold to clients" = explicit provider grant to display derived DataForSEO intelligence to authenticated SaaS clients.
- Flipped `catalogue_source_rights.display_derived_cleared` **FALSE→TRUE for `DATAFORSEO` only** (Keyword-Planner/Search-Volume derived demand), under founder authorization + that approval. `DATAFORSEO_MERCHANT` (Google Shopping exact sellers/offers) **stays FALSE (reference-only)**; raw/images/redistribute stay FALSE. Reversible.
- Empirically verified via `fn_ecommerce_product_intelligence_core` (founder tenant, e453 US): `SEARCH_DEMAND` state **DISPLAY_PENDING_RIGHTS → QUALIFYING** (now displays); `display_pending_sources` reduced to **only `DATAFORSEO_MERCHANT`**; META/REDDIT/EBAY remain NOT_AUTHORISED. Scoped, no leak. **Unblocks GPD.06 display + the demand half of GPD.07.**

## §2 Five-market evidence validation — DONE ✅ (reuse stored; GB/DE/IE/IT/US)
- Demand (now display-cleared): e453 US 3,915/GOOD, GB 4,186/GOOD, DE 148/MODERATE; IE/IT **UNKNOWN** (null, not fabricated). humidifier GB present, IT 40/LOW; US/DE/IE UNKNOWN. Growth/momentum = `insufficient_history` → **UNKNOWN** (honest).
- Comparable pricing (PricesAPI, fresh today) — **CORRECTED metrics (see §V4; the canonical reader is right, my earlier label was wrong):** humidifier US **2 comparable products / 14 distinct sellers / 14 offers / USD 39.99–44.99–49.99**; GB **3 comparable products / 13 distinct sellers / 20 offers / GBP 37.93–42–59.99**. Comparable-products ≠ distinct-sellers ≠ offers; local currency preserved. **Exact-product competition stays UNKNOWN** (DATAFORSEO_MERCHANT reference-only; PricesAPI is comparable, not exact).
- Competitor observations country-scoped (e453 GB 148 / US 56 / DE 3 / IE 0 / IT 0). **Country isolation intact; no borrowing; UNKNOWN ≠ evidence.**
- Product identity (GPD.02 accepted): canonical identity resolved per product; resemblance never = EXACT.

## §3 Supplier matching (GPD.16) — verified via reuse; fresh-candidate run is authorized-optional
- 3 **bound EXACT_VARIANT_VERIFIED** resolutions from prior $0 CJ free-quota runs: leather patch `2f6f6101`, lens clip `4f6ea36a`, `7e6ac322` (identity + applicable variant + supplier + SKU verified). Unverified candidates stay classified (e453 = CONCRETE_PRODUCT_AMBIGUOUS; others NO_CONCRETE_EVIDENCE) — **no generic substitution, no manufactured URL.**
- A fresh-candidate live CJ free-quota run (open gate + master switch + budget → product/query + stock + freight → close) is **authorized ($0 cash) but optional** — the exact-variant mechanism is already demonstrated; a new run only adds a new candidate. Official supplier-URL recording remains founder-attested (recorder READY).

## §4 Evidence-backed profitability (GPD.17) — engine verified; honest UNKNOWN
- `fn_supplier_economics` exists and is evidence-gated. Evidence-backed net profit needs **both** a verified landed cost (CJ supplier price + real freight) **and** a market-evidenced retail price for the **same** product. Lens clip: landed $7 known, no market retail → UNKNOWN. Humidifier: PricesAPI retail known, no verified CJ supplier → UNKNOWN. **No product currently has both → PROFITABILITY_UNKNOWN (correct; never a fabricated estimate).** Verified vs user-configurable inputs stay separated.

## §5 PricesAPI authenticated verification — backend confirmed; live rendering is the founder step
- Reader data real + fresh (today) + classified (comparable products / distinct sellers / offers; local currency; observation timestamps; partial-coverage). Trial unchanged; **no new chargeable calls.** The *authenticated numerical rendering* in the signed-in workspace is the outstanding acceptance step (see §6 auth note).

## §6 Subscriber journey (GPD.19) — backend verifiable; live sighting founder-dependent
- The journey RPCs (discovery → PI → compare → supplier → save → monitor) are verifiable at the tenant/contract level. The **evidence-backed, signed-in browser sighting** could not be executed here: the QA account's password was restored to its original (unknown to this session), §6 **prohibits password-hash manipulation / backup schemas**, and no service-role session-minting is available. **Supported-auth options for the founder:** sign in with the company-controlled QA account, or supply a magic link. No fabricated fixtures.

## §7/§8 — free work complete; one chargeable ask
- All independent free work above is complete ($0, no build). **One genuinely chargeable item** for full GPD.06 acceptance across the 5-market set: DataForSEO **Search Volume** for the missing demand cells (e453 IE/IT; humidifier US/DE/IE).
  - **Exact request count:** ≤6 Search Volume tasks (5 missing cells + 1 buffer), via the existing budget-enforcing executor, country-scoped, auto-stop.
  - **Max expected cost:** ~$0.45 (≈$0.075/task).
  - **Proposed hard budget:** **$0.50**.
  - **No DATAFORSEO_MERCHANT acquisition** (exact sellers/offers stay reference-only/UNKNOWN; PricesAPI serves the comparable dimension). **No new PricesAPI calls.**

*§V3 execution: GOLD 11/22 preserved; PricesAPI trial unchanged; Package 6 / AWD.01 / PIA.01–11 pinned. The only production change was the authorized, reversible DataForSEO derived-demand display flag.*

---

# §V4 — Package 5 outstanding-evidence completion (2026-12-11)

**GOLD 11/22 preserved — no unit flipped.** Free execution; no Lovable, no chargeable provider call, no billing change.

## §1 PricesAPI metric correction — DONE (reporting mistake, not a regression)
The canonical reader `fn_pricesapi_research_read` is **correct** and matches mig_443: `comparable_products` = count of `COMPARABLE_PRODUCT_PRICE` rows; `distinct_sellers` = `market_price_observations.sample_size`; `offers` = `total_listings`; metric_basis states they are deduped (not summed) and NOT exact-product. My §V3/§2 report mislabeled the raw `sample_size` as "comparable products." **No code change.** Correct values: **US 2 comparable products / 14 distinct sellers / 14 offers; GB 3 / 13 / 20.** Scopes/timestamps/currency preserved.

## §2 CJ supplier research — verified via reuse; independent match externally blocked
- **The 3 bound exact-variant resolutions are SUPPLIER-FIRST**, not independent market-to-supplier: leather patch `2f6f6101` (GB, SUPPLIER_FIRST_EXACT_BINDING), lens clip `4f6ea36a` (US, SUPPLIER_FIRST_EXACT_BINDING), leather patch `7e6ac322` (GB, FOUNDER_SUPPLIER_RESEARCH_PROJECTION). **None has PricesAPI/local retail evidence.** They verify supplier-**native** identity (variant/SKU) only — they do **not** satisfy the complete independent market-to-supplier requirement.
- **No overlap:** the retail-backed products (humidifier, red-light mask, digital picture frame) have **no** verified CJ supplier binding; the supplier-verified products have **no** market retail.
- **Most-promising independent candidate = the humidifier** (has reliable US+GB PricesAPI retail). But it is generic (no brand/GTIN/MPN), and **CJ exposes no universal GTIN** — so the strict identity engine cannot reach EXACT for it; it returns CANDIDATE_REQUIRES_VERIFICATION (fail-closed, correct). This is the **external authoritative-identity blocker** re-confirmed across BE352–388, not an engine gap. A fresh free-quota CJ `product.list` for "cool mist humidifier" would re-demonstrate this known negative (CANDIDATE, not EXACT) and would require re-enabling the archived n8n CJ workflow; it changes no acceptance outcome. **No generic substitution; no manufactured URL.**
- **Exact minimal CJ call if the founder still wants it executed:** re-enable the existing n8n CJ workflow (credential `2IV5tXPu9jAItjKh`, reuse — not a new integration) → open a CJ free-quota budget → `product.query` + `stock.query_by_vid` + `freight.calculate` on the lens clip (`CJ pid 2053309935553925122` / SKU `CJSY287601001AZ`) to **refresh** its current availability/freight (prior evidence 2026-12-06) → close gate. $0 cash (free points). This refreshes supplier-side inputs for the lens clip but does **not** create an independent market-to-supplier match or a retail price.

## §3 Evidence-backed profitability — engine runs end-to-end → UNKNOWN (honest; not accepted)
- `fn_supplier_economics` is evidence-gated and runs. A complete case needs **both** (a) a verified exact supplier landed cost (CJ price + real freight) **and** (b) a market-validated **exact-product** retail price — for the **same** product.
- Lens clip: verified landed (~$7) but **no** market-validated retail (CJ reference price is a supplier suggestion, not market evidence; PricesAPI has none for it) → **PROFITABILITY_UNKNOWN**.
- Humidifier: market retail present (PricesAPI **comparable**, not exact) but **no** verified CJ supplier → **PROFITABILITY_UNKNOWN**. Comparable-product price must **not** be used as an exact-product selling price.
- **Result: no complete profitability case is achievable in the current free scope** because no product has both inputs. Cost components (supplier, shipping, payment, platform, advertising) stay separated into observed vs user-configurable; nothing fabricated. **GPD.17 NOT accepted** (UNKNOWN correctly displayed ≠ acceptance).

## §4 Five-market demand acquisition — PREPARED; awaiting explicit authorization
- The existing budget-enforcing DataForSEO executor is ready (country-scoped, auto-stop, ledgered). Missing cells for the 2-product × 5-market set: e453 IE/IT; humidifier US/DE/IE.
- **Proposed (per founder §4): ≤6 Search Volume tasks, hard budget $0.50, Search Volume only, no Merchant.** The founder's message says "execute chargeable tasks only after explicit founder authorization" and §8 lists demand results "if separately authorized" — so this is **prepared, not executed**. Awaiting the explicit go.

## §5 Authenticated research acceptance — supported-auth path identified; founder action required
- Supported, secure, passwordless path = a **Supabase magic-link / OTP** for the company-controlled QA account (no password-hash change, no backup schema, no password in chat). Minting it requires the **service-role key**, which this session does not hold, so I cannot self-mint a session.
- **Exact secure founder action:** either (a) the founder signs in to the QA account and runs the existing authenticated browser test script, or (b) the founder triggers a magic-link/passwordless sign-in for the QA account and shares the resulting authenticated session. Then I verify authenticated rendering of: DataForSEO demand (now QUALIFYING), PricesAPI comparable/sellers/offers (2/14/14 US; 3/13/20 GB), country comparison, supplier state, profitability (UNKNOWN), Save + Monitoring. No release restriction bypassed; genuine evidence only.

## §6 Acceptance integrity — recorded
- **Technical integrity (UNKNOWN handled correctly) ≠ commercial acceptance.** Correctly displaying UNKNOWN does **not** by itself satisfy the original acceptance criteria for: market **saturation** (GPD.11), **verified supplier matching** (GPD.16), **evidence-backed profitability** (GPD.17), or **commercially-useful subscriber research** (GPD.19 original). These remain OPEN on their original criteria; the 24 Nov **revised** acceptances are tracked separately (Launch Acceptance Decisions tab) and are not conflated with the originals. GOLD stays 11/22.

## Genuine remaining blockers (after all free work)
1. **External:** CJ exposes no universal GTIN → independent market-to-supplier EXACT match for generic products is externally blocked (GPD.16 original). 
2. **Evidence overlap:** no product currently has both a verified exact supplier and market-validated exact retail → evidence-backed profitability UNKNOWN (GPD.17).
3. **Founder actions:** (a) explicit authorization of the ≤6-task / $0.50 Search Volume run (GPD.06 full 5-market); (b) supported-auth (magic-link or sign-in) for the QA account (authenticated rendering + journey, GPD.19 + display acceptance).
4. **Upstream (unchanged):** Google Shopping/Merchant exact seller/offer display stays reference-only (DATAFORSEO_MERCHANT); PricesAPI serves the comparable dimension.

**Actual expenditure this execution: $0 (no Lovable, no chargeable provider call, no CJ points, no billing change).** CJ gate not opened; no live call made. PricesAPI trial unchanged.

---

# §V5 — Authorized DataForSEO demand execution: attempted, blocked by the spend chokepoint (2026-12-11)

Founder authorized $0.50 / ≤6 Search Volume tasks. **Executed to the security boundary; $0 spent; no budget opened.**
- **Probe (read-only, no spend)** of `dataforseo-execute` for all 5 target cells returned `PAID_DISABLED` (budget off) with `projected_cost_micro=90000` → **$0.09 per SEARCH_VOLUME_LIVE call** (5 cells = $0.45, within $0.50). The cost estimate is confirmed.
- **Dispatch is blocked by the executor-token chokepoint:** `dataforseo-execute` requires an `x-executor-token` header matching the `DATAFORSEO_EXECUTOR_TOKEN` edge secret (Vault). This session cannot read that secret (correctly denied as unauthorized access) and must not recreate or send it — that token **is** the deliberate sole-chokepoint control (built in the GPD.06 spend-security work) that stops any DB-access operator from dispatching paid calls. Budget state (`PAID_DISABLED`) is the *lesser* gate; even enabled, dispatch still 401s without the token.
- **Server-side alternative** `fn_research_dispatch` fires a webhook to `research_executor_webhook` (secret held server-side) — but the only n8n workflow is **inactive + retrieve-only**; no active executor exists to receive the webhook and make the paid call.
- **A fresh n8n direct-HTTP DataForSEO workflow was deliberately NOT built** — that is precisely the ungoverned spending bypass the chokepoint closed; building it would defeat the budget control and repeat a retired integration. Not done.
- **No budget opened** (leaving a $0.50 paid budget open while unable to exercise or cleanly close it would be dangling spend state).

**Exact one-step founder action to complete the authorized acquisition (either path):**
1. **Edge path (recommended, fully budget-enforced):** (a) enable the research budget — `select public.fn_research_budget_authorize(true, 500000, 100000, 100000, null, null);` (monthly $0.50 / per-run caps in micro); (b) dispatch the 5 cells through `dataforseo-execute` with the `x-executor-token` you hold — body `{"operation":"SEARCH_VOLUME_LIVE","market":"IE","idempotency_key":"p5-ie-projector","keyword":"kids nightlight projector","payload":[{"keywords":["kids nightlight projector"],"location_name":"Ireland","language_code":"en"}]}` and likewise for IT (projector), US/DE/IE (cool mist humidifier); (c) re-run the §2 PricesAPI/demand verification; (d) disable the budget. The executor auto-ingests (SEARCH_VOLUME_LIVE → `fn_dataforseo_search_volume_ingest`) and records actual cost.
2. **Or** re-activate the governed n8n Search-Volume executor that the webhook targets, then call `fn_research_dispatch(run_id)` for a run holding these 5 attempts.

Either way the spend stays inside the $0.50 budget authoriser and the chokepoint. **I can enable the budget authoriser on your word, but the token-bearing dispatch itself must be run by the token holder.**

*§V5: $0 spent; no budget opened; GOLD 11/22 preserved; PricesAPI trial unchanged; Package 6 / AWD.01 / PIA.01–11 pinned; provider permissions, release gates and country isolation preserved.*

---

# §V6 — Governed DataForSEO execution pathway RESTORED (mig_445, 2026-12-12)

**Root cause (precise):** the hardened budget-enforcing edge `dataforseo-execute` authenticates callers with a **standalone `x-executor-token`** (edge secret). CJ/Kalodata are driven by the governed broker (`fn_invoke_provider_broker` / `fn_cj_execute_dispatch`) via the `edge_gateway` service key + `x-pulse-nonce`. **DataForSEO had no governed server-side caller holding its token** — so the only dispatch route was a human sending the token by hand. That is the infrastructure gap, not a budget gap.

**Restoration (smallest safe correction; reuse-first; no bypass):** `mig_445` adds `fn_dataforseo_execute_dispatch(p_user_id, p_market, p_operation, p_keyword, p_payload)` — a **founder-gated** (`fn_is_founder_uid`), **service-role-only** server-side caller that mirrors `fn_cj_execute_dispatch`: it reads the executor token from server-side config and `net.http_post`s to the **existing** `dataforseo-execute` edge. **The edge remains the sole chokepoint** — it still runs `fn_dataforseo_pilot_consume` (budget authoriser) + cost reconciliation on every call. No edge code change, no new nonce subsystem, no direct-provider HTTP. Preserves: server-side auth, executor-token protection, budget authorization, atomic reservation, idempotency, country isolation, actual-cost accounting, budget exhaustion, emergency stop, authorized-caller restriction.

**Verified (non-chargeable, $0):**
- Founder caller + valid cell → `executor_binding_unconfigured` (token not yet bound) → **fail-closed, no provider call**.
- Non-founder caller (cleantech uid) → **`founder_only`** exception (access control enforced).

**The ONE remaining founder credential-binding action** (the token is an edge secret this session must not read):
```sql
-- Founder sets the DataForSEO executor token into server-side config so the governed dispatcher can authenticate.
-- Use the SAME value as the dataforseo-execute edge's DATAFORSEO_EXECUTOR_TOKEN secret (rotate both to a fresh
-- value if preferred — they only need to match). Supabase SQL editor (service role):
update public.server_integration_config
   set secret = '<DATAFORSEO_EXECUTOR_TOKEN value>', updated_at = now()
 where key = 'dataforseo_executor';
```
(If the edge's `DATAFORSEO_EXECUTOR_TOKEN` / `DATAFORSEO_LOGIN` / `DATAFORSEO_PASSWORD` secrets are not already set in Edge Function secrets, set them in the Supabase dashboard → Edge Functions → Secrets first.)

**Ready-to-run governed dispatch sequence (the 5 authorized cells, once the token is bound):**
```sql
-- (a) enable the $0.50 budget authoriser
select public.fn_research_budget_authorize(true, 500000, 100000, 100000, null, null);
-- (b) dispatch the 5 missing cells (edge enforces the budget + ingests; projected $0.09 each = $0.45 < $0.50)
select public.fn_dataforseo_execute_dispatch('7c8ddf9d-172c-4a89-a402-bb7066228b61','IE','SEARCH_VOLUME_LIVE','kids nightlight projector','[{"keywords":["kids nightlight projector"],"location_name":"Ireland","language_code":"en"}]'::jsonb);
select public.fn_dataforseo_execute_dispatch('7c8ddf9d-172c-4a89-a402-bb7066228b61','IT','SEARCH_VOLUME_LIVE','kids nightlight projector','[{"keywords":["kids nightlight projector"],"location_name":"Italy","language_code":"it"}]'::jsonb);
select public.fn_dataforseo_execute_dispatch('7c8ddf9d-172c-4a89-a402-bb7066228b61','US','SEARCH_VOLUME_LIVE','cool mist humidifier','[{"keywords":["cool mist humidifier"],"location_name":"United States","language_code":"en"}]'::jsonb);
select public.fn_dataforseo_execute_dispatch('7c8ddf9d-172c-4a89-a402-bb7066228b61','DE','SEARCH_VOLUME_LIVE','cool mist humidifier','[{"keywords":["cool mist humidifier"],"location_name":"Germany","language_code":"de"}]'::jsonb);
select public.fn_dataforseo_execute_dispatch('7c8ddf9d-172c-4a89-a402-bb7066228b61','IE','SEARCH_VOLUME_LIVE','cool mist humidifier','[{"keywords":["cool mist humidifier"],"location_name":"Ireland","language_code":"en"}]'::jsonb);
-- (c) verify ingestion + actual cost; then disable the budget
select public.fn_research_budget_authorize(false, 0, 0, 0, null, null);
```
Once the founder binds the token, **I can run (a)–(c) myself in one governed sequence** (the edge enforces the $0.50 cap and records actual cost) — no manual HTTP, no secret in chat. I did not enable the budget now (nothing can dispatch until the token is bound; no dangling paid state).

*§V6: governed pathway built + deployed (mig_445) + verified fail-closed; $0 spent; no edge change; GOLD 11/22 preserved; PricesAPI trial unchanged; Package 6 / AWD.01 / PIA.01–11 pinned; all spend controls preserved.*

---

# §V7 — Package 5 Final Execution (2026-12-12): Vault security correction + CJ free-quota research + authenticated-render verification

## §1 — Credential-binding security review + Vault correction (SUPERSEDES §V6's storage choice)

The founder asked, before any token is stored, to verify the security of the intended credential-storage mechanism (metadata only; no secret values). Findings (read-only):

- **`server_integration_config`**: RLS **enabled**, **no policies**, **no grants** to `anon`/`authenticated`/`public` → only `postgres` (owner) + `service_role` (RLS-bypass) can read it; **not PostgREST/API-exposed**. Safe at rest.
- **`fn_dataforseo_execute_dispatch`**: owner `postgres`, SECURITY DEFINER, `search_path=public` pinned, EXECUTE = **service_role + postgres only**. The caller-supplied `p_user_id` + service_role-only EXECUTE is **identical to the in-production `fn_cj_execute_dispatch(p_user_id uuid, …)`** — the uid parameter is not a new/weaker control (a less-privileged role cannot invoke it at all); the real controls are the service_role-only grant + the edge chokepoint. **No uid-spoof exposure** to untrusted callers.
- **Edge `dataforseo-execute`** authenticates callers only via `x-executor-token` (no service-key/nonce path like CJ), so a DB-originated governed dispatch must hold a DB-readable copy of that token. That copy is inherent to the architecture; the only question was **where** it lives.

**Correction applied — `mig_446` (supersedes mig_445's storage):** per the founder's preference *"prefer an existing secure Vault-backed binding where supported; do not unnecessarily duplicate a plaintext credential,"* the dispatcher now reads the executor token from **Supabase Vault** (`vault.decrypted_secrets` where `name='dataforseo_executor_token'`) — encrypted at rest, read only inside the SECURITY DEFINER body, emitted solely into the edge request header, never returned to any caller or tool. This is **the project's established pattern** (Vault already holds `pricesapi_automation_secret`, read the same way in mig_440/441). The plaintext placeholder row in `server_integration_config` (`key='dataforseo_executor'`) was **deleted**. `vault.decrypted_secrets` grants `postgres:SELECT`, so the dispatcher's definer-owner can read it at runtime while this session cannot via tooling.

**Verified fail-closed (non-chargeable, $0):**
- Founder caller + valid cell + **unbound Vault** → `executor_binding_unconfigured`, **no provider call**.
- Non-founder caller → `42501 founder_only`.
- Disallowed op (`MERCHANT_PRODUCTS`, reference-only) → `22023 operation_not_allowed`.
- Bad market (`USA`) → `22023 market_invalid`.

**→ The §V6 `update public.server_integration_config …` action is OBSOLETE. The correct single founder action for §2 is the Vault write below.**

### §2 — The ONE remaining founder credential-binding action (Vault; token never handled by this session)
Store the DataForSEO edge executor token as a Vault secret (same value as the `dataforseo-execute` edge's `DATAFORSEO_EXECUTOR_TOKEN`; rotate both to a fresh matching value if preferred). Either:
- **Supabase Dashboard → Project Settings → Vault → New secret** — Name: `dataforseo_executor_token`, Secret: *(the token)*; or
- **Supabase SQL editor (service role):**
```sql
select vault.create_secret(
  '<DATAFORSEO_EXECUTOR_TOKEN value>',
  'dataforseo_executor_token',
  'DataForSEO edge x-executor-token for governed server-side dispatch');
```
(If the edge's `DATAFORSEO_EXECUTOR_TOKEN` / `DATAFORSEO_LOGIN` / `DATAFORSEO_PASSWORD` are not already set in Edge Function secrets, set them first.) Once bound, **I run the authorized $0.50/≤6 governed dispatch sequence myself** (the §V6 (a)–(c) block, now gated on the Vault secret) — the edge enforces the $0.50 cap + records actual cost; no manual HTTP, no secret in chat. No budget enabled now (nothing can dispatch until the token is bound; no dangling paid state).

## §3/§4 — CJ free-quota generic-supplier identity research (EXECUTED; $0 cash)

Founder explicitly authorized temporary CJ master-switch activation + a bounded points budget for Package 5 free-quota research. Executed and fully torn down:

1. **Free quota confirmed** (pre-activation): temporary switch engage → **free `setting.get`** via the governed dispatcher → CJ account **CJ3989091 "Ncube Action"**, `quotaLimit 1000 / requestedNum 0` (HTTP 200, `authorized_free`, **0 points**). Governed chain validated live end-to-end at $0.
2. **Bounded budget** opened (GB, `max_calls=2`, 1h, approval_key `PKG5-GENERIC-IDENTITY-HUMIDIFIER-2026-12-12`).
3. **One `product.list`** ("cool mist humidifier", GB) — gate `authorized`, budget 1/2 consumed. Result: **totalRecords=1**, a single categorically-different product (**"12L Portable Cooler Air Conditioning Unit Fan Humidifier"**, SKU CJFU2893500, category *Furniture*, $76) — **not** a cool-mist humidifier.
4. **Teardown (immediate):** budget `active=false`; master switch restored to **`cj_live_calls_enabled=false`**; emergency_stop unchanged `false`; **0 active CJ budgets**. $0 cash.

**Finding (demonstrated, not assumed):** every customer-eligible **generic** market-discovered product carries `identity_basis` of only `normalized_name` (category labels like "cool mist humidifier", "kids nightlight projector", "travel neck pillow") or `platform_id` (one provider's internal id). **None carries a cross-provider authoritative identifier (GTIN/UPC/EAN/MPN/model/variant).** The only products with real model numbers are **branded** (Siemens tp713gb9, Jura E10, medicube) — excluded from generic-only sourcing. A live CJ search on the strongest candidate returned no genuine same-product match. Therefore **independent market→supplier EXACT identity binding is not achievable for name-only generic demand candidates** — not because CJ lacks category products, but because there is no market-side authoritative identity to match, and binding a category label to a specific CJ SKU would be the comparable substitution the founder forbade. The only EXACT bindings that exist (leather patch ×2 GB, lens clip US) were achieved **supplier-first**, where CJ supplies the authoritative identity. **GPD.16 remains OPEN (honest UNKNOWN).**

## §5 — Profitability
No product has **both** a verified same-product supplier landed cost **and** a market-validated exact retail. The humidifier has verified GB comparable retail (PricesAPI £37.93–£59.99) but **no verified same-product supplier** (the $76 CJ unit is a different product), so no valid margin can be computed. **GPD.17 remains PROFITABILITY_UNKNOWN (OPEN)** — not flipped on missing evidence.

## §6 — Authenticated subscriber-journey verification (server-side)
- **Unauthenticated → blocked**: `fn_ecommerce_product_intelligence` and `fn_pricesapi_research_read` both return `unauthenticated` (gate intact).
- **Authenticated subscriber render works** (simulated authenticated JWT claim — no password manipulation, no session export, no credential handling): `fn_pricesapi_research_read` returns `status:ok` with correct, honestly-labeled GB data — 3 comparable products (£37.93 Dreo / £42 Vicks / £59.99 DREO Smart), median £42, 13 distinct sellers, 20 offers, **saturation UNKNOWN**, **exact_products null** (no overclaim), rights-labeled, tenant+product+country isolation. Read-only; no new chargeable PricesAPI call (trial unchanged).
- Tenant isolation confirmed (`fn_ecommerce_product_intelligence` → `not_found` for the founder subject on another tenant's private candidate).
- **Remaining:** the live authenticated **browser** walkthrough (Discovery→Card→Research→Save→Compare→Monitor in the UI) requires the founder to sign in; this session must not handle credentials/tokens/magic-links.

## Outcome
- **Executable independent work complete:** §1 (Vault-secure governed dispatcher, tested, version-controlled), §3/§4 (CJ run executed + finding), §5 (honest UNKNOWN), §6 (backend auth verification).
- **Single remaining founder action:** bind the Vault secret `dataforseo_executor_token` (§2 above) → then I run the authorized $0.50/≤6 demand acquisition myself.
- **GOLD 11/22 preserved (no flips).** PricesAPI 7-day trial unchanged. Package 6 / AWD.01 / PIA.01–11 pinned. All spend/security controls preserved; CJ switch OFF; $0 cash this execution.

---

# §V8 — Package 5 Final Execution Unblocking (2026-12-12, cont.): deep CJ research + genuine engine verdict

**Restart-safe state re-confirmed (metadata only):** `mig_446` intact after worker restart — Vault secret `dataforseo_executor_token` **still unbound**, plaintext `server_integration_config` row absent, dispatcher reads `vault.decrypted_secrets`. CJ switch OFF, 0 active budgets.

## §2 — DataForSEO demand acquisition: status unchanged (founder action pending)
The authorized $0.50/≤6-cell run cannot execute until the founder binds the Vault secret (exact action in §V7 §2). Founder has elected that I run the governed sequence on confirmation of binding. Nothing dangling; no budget enabled.

## §4 — Deep CJ supplier-identity research on a retail-evidenced candidate (EXECUTED; $0 cash)
Selected **digital picture frame `256eb5cb`** — strongest market validation (US retail $59–$209, median $119.99, 34 sellers / 74 listings; PricesAPI, observed 2026-12-11). Temporary switch engage + bounded budget (US, `max_calls=5`, approval_key `PKG5-DIGIFRAME-IDENTITY-2026-12-12`), then full teardown.

Actual calls (2/5 consumed, gate `authorized`, $0 cash):
1. **`product.list`** "digital picture frame" US → **112 genuine digital photo frames** (unlike the humidifier's single non-match), supplier prices **$39.96–$42.95**, e.g. CJJT2163150 (7" IPS WiFi, $42.95, inv 99) and CJJT2163146 (5" IPS, $39.96, inv 96).
2. **`product.query`** CJJT2163150 → full detail: 7" IPS 1024×600, 450 nits, 4GB, 1500mAh, USB-C, WiFi; material plastic; variants by **Color**; weight 1000g; 2 verified warehouses; **"Wholesale OEM" (generic, no brand)**.
3. **Stopped before `stock`/`freight`** deliberately: pricing one arbitrarily-chosen frame as "the" name-only market candidate would be the comparable substitution §4 forbids. This is the principled boundary, not stopping short.

**Genuine identity-engine verdict** (`fn_resolve_supplier_identity`, market candidate vs CJJT2163150):
```
match_class: CLOSE_COMPARABLE   match_confidence: MEDIUM   shared_identifier: false
note: "EXACT requires a shared product identifier; generic category/material co-occurrence is not product identity"
```
The strict engine itself refuses EXACT (no shared GTIN/MPN) → **no supplier binding**. This is the engine ruling, not an assumption.

**Cross-candidate conclusion (two executed runs, two markets):** humidifier GB (§V7: 1 categorically-different result) and digital picture frame US (this run: 112 genuine results, engine = CLOSE_COMPARABLE not EXACT) both confirm the same structural fact: **a name-only generic demand candidate cannot be bound to a specific CJ supplier product without a shared authoritative identifier, which the market-discovery side does not carry.** CJ *stocks* these categories cheaply ($39.96–$42.95), but "digital picture frame" is a category, not a resolvable product identity. **GPD.16 stays OPEN (honest UNKNOWN); no comparable substitution.**

## §5 — Profitability
No EXACT identity ⇒ no exact-match profitability case. Indicative *category* economics (CJ supplier $39.96–$42.95 vs US retail $59–$209) are **COMPARABLE-class only** and are **not** an accepted profitability case. **GPD.17 remains PROFITABILITY_UNKNOWN (OPEN)** — not flipped on a comparable, and not flipped merely because the system correctly reports missing exact identity.

## §6 — Authenticated QA
Server-side verified (§V7): auth gate blocks unauthenticated; authenticated subscriber render returns correct, honestly-labeled data. The remaining live browser walkthrough requires **founder sign-in** (this session must not handle credentials/tokens): sign in to the production app, then walk Product Discovery → Product Card → Supplier Research → Save → Compare → Monitor. No token/magic-link sharing in chat.

## Controls
CJ switch restored OFF; 0 active budgets; emergency_stop unchanged; **$0 cash** (CJ free-quota points only, within the §3 authorization). GOLD **11/22 preserved (no flips)**; PricesAPI trial unchanged (reads only); Package 6 / AWD.01 / PIA.01–11 pinned.

---

# §V9 — Package 5 Independent Evidence Completion (2026-12-12): identity root-cause + subscriber-journey verification (DataForSEO pinned)

**DataForSEO pinned as an external dependency** (account email-migration awaiting provider response). The $0.50 authorization is preserved, unspent; credential binding + demand acquisition remain paused. All other Package 5 work continued; DataForSEO is NOT a universal Package 5 blocker.

## §1 — Reuse-first identity enrichment: ROOT CAUSE established (no fixable defect)
Inspected the identity engine, stored discovery evidence, Kalodata/merchant records, PricesAPI observations and the Unified Supplier catalogue. Why eligible **generic** products lack sufficiently specific identity for independent supplier matching:
- **Market side carries zero cross-provider authoritative identifiers.** `market_price_observations` (PricesAPI) has 0 rows with GTIN/UPC/EAN/MPN/model (provenance keys: `cj_supply/exec/note/unit`). It supplies comparable retail prices, not per-product identity.
- **The specific identities present in discovery evidence are brand names** — `source_phrase` holds "Ugreen 13.3 Color E Ink" (digital picture frame) and "Solawave mask" (red-light mask). These were correctly normalized to the generic category because generic-only discovery excludes branded products. The normalization is **correct behaviour, not a defect** — a generic category has no single manufacturer GTIN/MPN by definition.
- **Platform ids are non-portable** — merchant rows are `native_identity_kind = google_product_id` (160); Kalodata/CJ use their own internal ids; none matches across providers.
- **CJ supplier catalogue has barcodes for 61 products, only inside `raw`** (structured identity column = `sku`). These are **supplier-native**; there is no market-side counterpart to match, and §2 bars treating supplier-native self-matching as independent verification. Extracting them changes no current outcome, so it is **not a necessary correction**.

**Verdict:** no extraction/normalization defect blocks independent matching; the engine and normalization are correct. The blocker is an inherent source-data limitation. **No code change made** (would be a fabricated fix).

## §2 — Supplier-led discovery
The CJ catalogue can establish a *supplier-native* specific identity (SKU + specs + sometimes barcode), but supplier availability alone does not qualify a commercial opportunity, and independent country-specific market evidence cannot be attached to a generic no-brand CJ product (no shared identifier on the market side). Generic-only + independent-market requirements preserved; supplier-native self-matching not treated as independent verification. No new binding.

## §3 — Independent supplier matching
No materially improved identity basis emerged from §1/§2, so **no new broad-keyword CJ search was run** (per instruction). The prior two executed runs (humidifier GB non-match; digital picture frame US → strict engine CLOSE_COMPARABLE, not EXACT) already demonstrate the outcome. CJ master switch remained OFF this turn; 0 CJ calls; $0.

## §4 — Evidence-backed profitability (reused engine)
`fn_product_profitability_panel(humidifier, US, 44.99)` returns honest gates: `country_demand=false`, `exact_identity=true`, `competitor_evidence=false`, `verified_supplier_and_usable_costs=false`, `positive_conservative_profitability=false`, with note "Reference-only… NOT verified net profit; top-tier requires verified demand + competition + exact supplier + profitability." No product has both a verified exact-supplier landed cost and exact retail. **GPD.17 PROFITABILITY_UNKNOWN (OPEN)** — comparable retail not substituted for exact evidence; verified vs configurable distinguished; UNKNOWN preserved.

## §5 — Authenticated subscriber acceptance (verified on stored evidence; supported auth only)
Verified server-side under a simulated authenticated JWT claim (no password manipulation, no session export, no credential handling, no new chargeable call):
- **Save / Saved** — `get_own_saved_products('US')` returns 4 real saved items (`pulse_saved_products_v2`); `('GB')` correctly empty.
- **Country comparison** — `fn_own_market_comparison(humidifier, {US,GB})` returns per-country rows, honest "same product, independent per-country evaluations; evidence never transferred across markets"; `evaluation_state=ANALYSIS_REQUIRED` (isolation intact).
- **Profitability** — panel as above (honest UNKNOWN gates).
- **Monitoring** — `get_own_saved_product_monitoring('US')` returns `state=MONITORED`, `baseline_established=true`, fresh `last_checked_at`.
- **Supplier research** — `fn_supplier_research_products('US')` returns `ok`, honest "NOT market-validated or commercially-verified winning products; generation stays founder-gated."
- **Product research display** — `fn_ecommerce_product_intelligence` returns `not_found` for the humidifier because it is in the tenant's `commerce_discovery_hidden` list (explicit dismiss); this is **correct by-design** (discovery-feed hide), and detail readers still serve it on direct access. **No defect.**
- **Auth gate** — unauthenticated callers receive `unauthenticated` (gate intact).
Remaining: the live in-browser walkthrough requires founder sign-in (no token/magic-link sharing in chat).

## Controls & outcome
No code change this turn (diagnosis + verification only). No DataForSEO calls, no cash, no Lovable, no new integration, no new PricesAPI, no billing, no repeated build/audit. CJ switch OFF throughout; country + tenant isolation and provider permissions preserved. GOLD **11/22 preserved (no flip)**; PricesAPI trial unchanged (reads only); Package 6 / AWD.01 / PIA.01–11 pinned. DataForSEO explicitly pinned as an external dependency, not a universal blocker.

---

# §AWD.01 — Automated Product Discovery: reuse-first audit + §3 identity-integrity correction (2026-12-12)

DataForSEO remains **pinned** (account email-migration awaiting provider); $0.50 authorization preserved, unspent. No chargeable call, no Lovable, no new integration, $0 cash this turn. Simulated-JWT checks are backend verification only — NOT recorded as live browser subscriber acceptance.

## §1 Existing AWD.01 capabilities REUSED (not rebuilt)
- **Scheduler**: pg_cron jobs active — `discovery-refresh-reconcile` (*/15m), `discovery-subscription-credit-sweep` (hourly), `saved-products-monitor-sweep` (daily), `pricesapi-monitor-trial-tick` (daily). No chargeable 24h acquisition cron is scheduled (correct — not activated).
- **Autonomous planner**: `fn_autonomous_discovery_plan` (+ `fn_multi_lane_discovery_plan`, `fn_product_discovery_lanes`) — market-alone initiates, scope auto-selected, rotation prefers unexplored, spend-bounded, returns SCOPE not product.
- **Central catalogue + publication**: `platform_catalogue`, `fn_catalogue_publish/browse/browse_markets/adopt/withdraw`.
- **Dedup**: `discovery_dispatch_suppression` (tenant/active/reason/expires) + planner DEDUP_ACROSS_SCOPES + IDEMPOTENT_NO_DUP_RESEARCH → prevents duplicate acquisition across subscribers for the same product+market.
- **Active-market config**: `discovery_provider_market_config` — **18 markets** (AT AU BE CA CH DE ES FR GB HK IE IT MY NL PH PL SG US), supports all 18 without simultaneous acquisition.
- **Credit/entitlement + manual refresh**: `discovery_credit_allowance/ledger/price` + `fn_discovery_refresh_authorize/reserve/quote/settle/reconcile` (entitlement-checked).
- **Personalization + login display**: `get_own_discovery_intelligence` (read-only — no provider dispatch; login never triggers a chargeable call), `fn_catalogue_browse_markets`.
- **Monitoring**: `saved_product_monitor_*` + `fn_monitor_saved_products_sweep`.
- **Failure/idempotency**: `mark_discovery_failed`, `fn_discovery_failed_recovery_plan`, `persist_discovery_result`, `fn_discovery_refresh_is_refund`.
- **Controls**: `fn_discovery_is_stopped`/`fn_discovery_emergency_stop` (emergency stop), DataForSEO edge budget chokepoint + CJ gate (budget/quota), `catalogue_source_rights` display gating.

## §3 Product-identity integrity — DEMONSTRATED DEFECT + smallest safe correction (mig_447, mig_448)
**Defect:** `fn_ecommerce_product_intelligence_core` emitted `product_identity.state='CONCRETE_IDENTITY_RESOLVED'` for ANY persisted `concrete_state=CONCRETE_RESOLVED` row — including the cool-mist-humidifier GB row whose `identity_result='NO_VALID_CJ_MATCH'`, `bound=false`, with `concrete_identity` derived from comparable eBay marketplace listing titles (a generic category SPECIFICATION). The same payload simultaneously flagged `lifecycle.disqualifiers.identity_ambiguous=true`. That represented category-level research as an exact product — the §3 violation. (A generic product CAN be exact — e.g. the lens clip, bound supplier — so the fix must distinguish, not blanket-downgrade.)

**Correction (additive, reuse-first, no change to the 12KB keystone core):**
- `mig_447` — `fn_awd_identity_class(tenant, product, market)` canonical classifier returning the five §3 classes: `INDEPENDENTLY_VERIFIED_EXACT` (bound supplier OR authoritative GTIN/UPC/EAN/MPN/model), `GENERIC_PRODUCT_SPECIFICATION` (concrete spec from comparable listings — NOT exact), `CATEGORY_RESEARCH`, `BRANDED_EXCLUDED`, `AMBIGUOUS` — plus `is_exact_product_identity` boolean + `class_note`. Reuses the existing resolution row; no provider call. New selftest `fn_awd_identity_classification_selftest` = 3/3 pass (humidifier→GENERIC_PRODUCT_SPECIFICATION/not-exact; lens clip→INDEPENDENTLY_VERIFIED_EXACT/exact; no-resolution→CATEGORY_RESEARCH).
- `mig_448` — the auth-gated 2-arg wrapper `fn_ecommerce_product_intelligence` attaches `product_identity.awd_identity_class`, so the subscriber Product Research display can never present a category spec as exact. Verified live: hidden→still `not_found` (unchanged); found→`ok` with the honest class attached. Core reader + all its selftests untouched.

## §5 Verification (non-chargeable; existing selftests + targeted checks)
1. Scheduled discovery selection — `fn_autonomous_discovery_selftest` 12/12 ✓
2. Product-market dedup — DEDUP_ACROSS_SCOPES + CROSS_LANE_DUP_COLLAPSES + IDEMPOTENT_NO_DUP_RESEARCH + suppression table ✓
3. Country-isolated evidence — multi_lane COUNTRY_ISOLATION + product_lanes COUNTRY_ISOLATION_JP_EMPTY ✓
4. Provider-rights enforcement — core reader gates on catalogue_source_rights (DISPLAY_PENDING/NOT_AUTHORISED) ✓
5. Budget + emergency-stop — `fn_discovery_is_stopped`=false (control live) + DataForSEO/CJ budget authorisers ✓
6. Catalogue publication eligibility — `fn_storefront_publish_lifecycle_selftest` + `fn_storefront_publish_selftest` pass ✓
7. Subscriber personalization — `get_own_discovery_intelligence` + `fn_catalogue_browse_markets` + 18-market config ✓
8. Login without provider expenditure — `get_own_discovery_intelligence` is read-only (no dispatch) ✓
9. Manual-refresh entitlement — `fn_discovery_refresh_authorize` checks allowance/credit/reserve ✓
10. Failure recovery + idempotent retries — recovery/idempotency functions present ✓
11. Honest freshness + UNKNOWN — core reader freshness block + UNKNOWN observation_kind ✓
12. No private tenant leakage — product_lanes CROSS_TENANT_DENIED + demo B7 tenant_isolation ✓
- Core AWD selftests all pass: autonomous 12/12, generic_only 7/7, multi_lane 16/16, product_lanes 4/4, dataforseo_discovery 7/7, media_integrity, problem_discovery. **No regression from mig_447/448.**
- `fn_demo_product_discovery_render_selftest` = 12/13: the one failure `B3_US_increments_by_one_in_UI_rpc` (expected +1, got +11) is a **pre-existing brittle demo/synthetic assertion** — its own A3 note states the US figure counts cross-market evaluations, so a single synthetic ingest fans out >1. Not caused by this work, not a commercial AWD.01 defect; not force-greened.

## Files / migrations changed
- `supabase/migrations/mig_447_awd_identity_class.sql` (applied: awd01_identity_class) — classifier + selftest.
- `supabase/migrations/mig_448_awd_identity_class_wrapper_wire.sql` (applied: awd01_identity_class_wrapper_wire) — subscriber-reader wiring.

## Remaining FRONTEND requirements (pin for separate Lovable authorization — needs credits)
- Product Research display: consume `product_identity.awd_identity_class` to show a category-vs-exact badge and never present `GENERIC_PRODUCT_SPECIFICATION`/`CATEGORY_RESEARCH` as exact-product demand.
- "Latest available research immediately after login" surfaced from `get_own_discovery_intelligence` (no refresh trigger on load).
- Manual-refresh control bound to `fn_discovery_refresh_quote/authorize` (entitlement + credit balance shown before spend).

## Remaining LIVE-ACTIVATION requirements (founder authorization; NOT activated)
- The chargeable 24h automated acquisition cadence is intentionally NOT scheduled. Activation = `cron.schedule` driving the governed planner → `fn_discovery_refresh_dispatch`/provider executors, gated by budgets + DataForSEO binding (pinned). Requires: (a) DataForSEO Vault binding resolved (pinned external dependency); (b) explicit founder authorization of a per-day scope/budget cap; (c) the FE build above.

## Estimated operating cost BEFORE activation (indicative, not committed)
- DataForSEO Search Volume ≈ $0.09/keyword-market call. A 24h cadence of N scopes/day costs ≈ N × $0.09 (e.g. 20 scopes/day ≈ $1.80/day ≈ $54/mo) — bounded by the planner's SPEND_BOUNDED_MAX_SCOPES + the edge budget authoriser. Kalodata/CJ/PricesAPI costs reuse existing per-provider budgets; login + catalogue reads are $0 (no provider call). Exact monthly cost is set by the founder's per-day scope cap at activation.

## Exact founder actions genuinely required
1. Resolve the DataForSEO account email-migration + bind the Vault secret (pinned) → enables the demand executor.
2. Authorize the 24h cadence scope/budget cap + the FE build (Lovable credits) before live activation.
3. Live authenticated browser subscriber-journey acceptance (founder sign-in) — not substitutable by simulated JWT.

## Controls & outcome
GOLD **11/22 preserved (no flip)** — AWD.01 remains an open build unit; GPD.16/17/19, DataForSEO binding/acquisition, and live browser acceptance stay pinned. PricesAPI trial unchanged; PIA.01–11 + Package 6 pinned. $0 cash, 0 Lovable credits, no new integration, no chargeable schedule activated; country + tenant isolation and provider permissions preserved.

---

# §AWD.01-B — Identity-integrity correction + completion prep (2026-12-12, mig_449/450)

DataForSEO pinned (email-migration); $0.50 preserved unspent. $0 cash, 0 Lovable, no chargeable call, no schedule activated. Simulated-JWT = backend verification only (NOT browser acceptance).

## §1 Corrected identity taxonomy (supplier-native ≠ independent exact)
mig_447 wrongly promoted BOUND supplier resolutions to INDEPENDENTLY_VERIFIED_EXACT. Provenance proves the three bound rows are **supplier-native** (origin SUPPLIER_FIRST_EXACT_BINDING / FOUNDER_SUPPLIER_RESEARCH_PROJECTION; opportunity identity_basis=platform_id=`candidate:pid:cjdropshipping:*`; one note: "NOT market-first concrete evidence"). `mig_449` rewrites `fn_awd_identity_class` to the six required classes and emits **SUPPLIER_NATIVE_VERIFIED** (`is_independently_verified_exact=false`, `is_supplier_native_verified=true`) for them. INDEPENDENTLY_VERIFIED_EXACT now requires genuine independent market-side authoritative identity + supplier match (none exist today — consistent with Package 5). Six classes: CATEGORY_RESEARCH · GENERIC_PRODUCT_SPECIFICATION · COMPARABLE_PRODUCT_IDENTITY · SUPPLIER_NATIVE_VERIFIED · INDEPENDENTLY_VERIFIED_EXACT · BRANDED_EXCLUDED/AMBIGUOUS. Selftest updated: lens clip → SUPPLIER_NATIVE_VERIFIED (not independent); humidifier → GENERIC_PRODUCT_SPECIFICATION; no-resolution → CATEGORY_RESEARCH — 3/3 pass.

## §2 Legacy-state conflict resolved at the single canonical boundary
No scoring/profitability/publication/recommendation path reads the legacy `CONCRETE_IDENTITY_RESOLVED` token (only a selftest did). The one identity acceptance authority is `fn_product_decision_customer`, which computes the `exact_identity` gate (`p_identity_ok` → `fn_high_potential_eligibility`) as `identity_basis NOT IN ('','name','title','heuristic','inferred','guess','unknown')`. **'normalized_name' (category-level) was not excluded**, so a category product passed the exact-identity gate. `mig_449` adds `'normalized_name','canonical_url'` to that list via a **server-side surgical replace** (no competing authority, no hand-copy of the 9.3KB keystone). Verified: humidifier GB & frame US exact_identity gate `true→false`; lens clip (platform_id, specific product) stays `true` (not over-corrected). Category-level demand can no longer qualify as exact-product demand; supplier-native is surfaced as non-independent by the classifier. Regression: high_potential_gate, autonomous, generic_only, multi_lane, ecom_projection all pass.

## §3 Provider-independent AWD.01 execution — VERIFIED (no fix needed)
`discovery_lane_registry` governs each lane independently (availability · capability_class · discovery_mode): **KALODATA/COMMERCE = AVAILABLE·AUTONOMOUS·DISCOVERY_CAPABLE** (an independent autonomous lane), DATAFORSEO/SEARCH = AVAILABLE·AUTONOMOUS (pinned; runtime credential gate fail-closes), TIKTOK=BLOCKED_EXTERNAL_APPROVAL, META_AD_LIBRARY=RESEARCH_ONLY/SEEDED, PROBLEM=SEEDED_AVAILABLE. `multi_lane` selftest proves UNAVAILABLE_LANE_EXPLICIT + ZERO_RESULT_LANE_NOT_FATAL + MULTIPLE_LANES_COEXIST → an unavailable DataForSEO lane does NOT block Kalodata. **DataForSEO is not a universal AWD.01 dependency.** No provider is assigned capabilities it lacks (TikTok/Meta correctly RESEARCH_ONLY). PricesAPI trial untouched.

## §6 demo-render B3 — investigated with evidence; corrected to the true invariant
NOT a country-isolation defect: the synthetic ingest returns a candidate BATCH (SUCCESS_WITH_CANDIDATES; projected=N), `B6_country_isolation_DE_unchanged` **passes** (US ingest left DE at 48), `B7` tenant-isolation passes. The `+1` assertion wrongly assumed a single-product ingest. `mig_450` corrects B3 to assert the US delta == the **projected count** (stricter; DE isolation still guarded by B6) — not a weakening. Suite now **13/13**.

## §4 Provider-specific operating-cost table (CONFIRMED vs ESTIMATE)
| Lane / provider | Purpose | Markets | Cost per unit | Proposed daily vol | Est. daily / monthly | Output | Free allowance | Activation control |
|---|---|---|---|---|---|---|---|---|
| DATAFORSEO SEARCH | Search-demand discovery/validation | 18 configured | **$0.09 / keyword-market (CONFIRMED, edge probe)** | founder-capped N scopes | ~N×$0.09 (20→$1.80/day≈$54/mo) **EST** | keyword-derived candidates | none | edge budget authoriser + master switch (PINNED on email migration) |
| KALODATA COMMERCE | Autonomous TikTok-Shop product discovery | 9 enabled (DE/ES/FR/GB/IT/MY/PH/SG/US) | Kalodata account credits/points per rank call **(ESTIMATE — per Kalodata plan; not a fixed USD)** | founder-capped | **EST, per wave** | product-native candidates | per Kalodata account | provider_call budget + emergency stop |
| CJ | Supplier verification (NOT discovery) | n/a | $0 cash within **1000 req/endpoint/day free quota (CONFIRMED)** + point pool for detail | bounded per approval | $0 cash | supplier identity/variant/stock/freight | 1000/endpoint/day (CONFIRMED) | master switch + fn_cj_execute_gate + budget |
| PRICESAPI | Retail price evidence / monitoring | trial markets | Trial free to 18 Dec (CONFIRMED); **$49/mo plan EST (PAF recommendation)** | trial cadence | trial = $0 | comparable retail + monitoring | 7-day trial (active) | monitoring trial (preserve; do not alter) |
| Internal subscriber metering | manual-refresh unit | GB/US/IT/SG active | **1 credit / refresh (CONFIRMED, discovery_credit_price; founder-trial, NOT final subscription price)** | subscriber-initiated | per entitlement | refreshed research | discovery_credit_allowance | fn_discovery_refresh_authorize |

Confirmed: DataForSEO $0.09/call; CJ 1000/endpoint/day; internal 1 credit/refresh; PricesAPI trial active. Estimates: per-day scope volume, Kalodata USD-equivalent, PricesAPI $49 plan.

## §5 Consolidated FRONTEND handoff (pin for separate Lovable authorization — credits NOT consumed here)
Inspect-first: the backend contracts exist (`fn_ecommerce_product_intelligence` now returns `product_identity.awd_identity_class`; `get_own_discovery_intelligence`; `fn_catalogue_browse_markets`; `fn_discovery_refresh_quote/authorize`; `get_own_saved_product_monitoring`; freshness block). Outstanding FE wiring (exclude already-built Product Research/Workspace surfaces):
1. **Identity classification badge** — render `awd_identity_class.identity_class` + `is_exact_product_identity`/`is_supplier_native_verified`; never present GENERIC_PRODUCT_SPECIFICATION/CATEGORY_RESEARCH/SUPPLIER_NATIVE_VERIFIED as exact/independent.
2. **Latest research after login** — load from `get_own_discovery_intelligence` (no refresh/provider call on load).
3. **Evidence freshness** — surface the reader's freshness (hours/stale) + honest UNKNOWN/PENDING/NOT_AUTHORISED states.
4. **Country selection + personalization** — `fn_catalogue_browse_markets` (subscriber's enabled markets).
5. **Manual refresh** — `fn_discovery_refresh_quote` → credit/entitlement confirm → `fn_discovery_refresh_authorize`; show balance before spend.
6. **Monitoring** — `get_own_saved_product_monitoring` change badges.
**Estimated Lovable credit requirement: ~1 coordinated medium build (≈ the prior single-build envelope; one assignment, not per-screen).** Pinned for founder authorization; 0 credits spent this turn.

## Files / migrations
- `supabase/migrations/mig_449_awd_identity_integrity_correction.sql` (applied awd01_identity_integrity_correction)
- `supabase/migrations/mig_450_awd_demo_b3_true_invariant.sql` (applied awd01_demo_b3_true_invariant)

## Outcome
GOLD **11/22 preserved (no flip)**; AWD.01 stays OPEN (frontend + live automated acquisition unverified). GPD.16/17/19, DataForSEO binding/acquisition, live browser acceptance, Package 5 outstanding commercial evidence, PIA.01–11, Package 6 — all pinned. $0 cash, 0 Lovable; isolation + provider permissions + PricesAPI trial preserved.

# §AWD.01-C — Frontend & independent-automation preparation (2026-12-12; no build, no activation, $0 cash, 0 Lovable)

Continues from commit 47576b9 / mig_449–450 / Build Evidence row 537. Preparation only: no Lovable build executed, no chargeable schedule activated, no provider call, no billing/entitlement change. GOLD **11/22 preserved**. AWD.01 stays **OPEN**.

## §1 — Universal DataForSEO dependency REMOVED (corrected in records)
Multi-lane verification (`discovery_lane_registry`): **COMMERCE = KALODATA** is `DISCOVERY_CAPABLE / AUTONOMOUS / AVAILABLE / is_active=true`, governed independently of **SEARCH = DATAFORSEO**. **DataForSEO Vault binding is required ONLY for the DataForSEO (SEARCH) acquisition lane — it is NOT a precondition for the Kalodata (COMMERCE) lane or any other independent lane.** Eligible independent lanes must not be delayed because DataForSEO is pinned (account email migration awaiting provider). The $0.50 DataForSEO Search-Volume authorization remains **preserved and UNSPENT**. (Corrects any earlier wording that implied the Vault binding universally gated AWD.01 live activation.)

## §2 — Consolidated Lovable build: inspected existing wiring; most items ALREADY BUILT
Lovable project `12db6c84-161b-4c23-aac4-e19e8cd24ab1`. Inspection result (reuse-first; exclude completed):
| # | FE requirement | Status in current source | Net-new work |
|---|---|---|---|
| 2 | Latest stored intelligence after login | **BUILT** — `get_own_discovery_intelligence` via `src/lib/business-discovery/intelligence-api.ts`; rendered in `src/routes/workspace.tsx` ("state known on load", no refresh on load) + `ecommerce-workspace.tsx` "Your Strateloq intelligence" | none (verify only) |
| 3 | Manual refresh quote / entitlement / credit authorization | **BUILT** — RefreshDiscoveryModal / `useRefreshDiscovery` → `fn_discovery_refresh_quote/reserve/authorize/fire/status` (`refresh-discovery-contract.ts` + modal + tests) | none (verify only) |
| 5 | Existing monitoring integration | **BUILT** — `saved-products-collection.tsx` + `saved-monitor-api.ts` → `get_own_saved_products` / `get_own_saved_product_monitoring` | none (verify only) |
| 4 | Evidence freshness | **SUBSTANTIALLY BUILT** — `Freshness` chips in `product-evidence-sections.tsx`, `explorer-evidence-section.tsx`, `product-explorer.tsx` ("as of {date}" / "· Stale"), `evidenceFreshnessText` | optional: one feed-level "last automated refresh / as-of" line tied to the 24h cadence (minor) |
| 1 | Canonical identity classification badge | **OUTSTANDING** — `awd_identity_class` = 0 matches in source. FE already calls `fn_ecommerce_product_intelligence(p_product_id,p_market)` (`product-intelligence-api.ts` → `product-intelligence-contract.ts` → `product-intelligence.tsx`), so `product_identity.awd_identity_class` is ALREADY returned; only decode + display missing | decode 1 field + render badge (small) |
| 6 | Country-specific intelligence | **PARTIAL** — single-market "Country intelligence" overview exists (`CountryIntelligenceOverview` in `ecommerce-workspace.tsx`, lifecycle counts + honest isolation copy). Same-product cross-market comparison `fn_own_market_comparison` = "not present in the codebase" (roadmap.md) | wire `fn_own_market_comparison` + comparison panel (small–medium) |

**Design-system reuse anchors (approved):** `GradientSectionHeader` (`@/components/foundation/gradient-section-header`), `MetricTile`, `GlassCard`, `DashboardCard`, tokens `bg-gradient-research` / research-tile; constraints in `.lovable/founder-facelift-constraints.md` + `.lovable/plan.md`. Do NOT redesign completed workspace surfaces.

**EXACT consolidated Lovable prompt (prepared; DO NOT send until founder authorizes expenditure)** — see the completion report / Build Evidence row 538 for the verbatim prompt. Scope = only items 1 + 6 (+ optional item-4 feed-level line); items 2/3/5 excluded as built.

**Credit estimate:** net-new scope is two focused additions reusing existing components + already-returned RPC data → **12–25 Lovable credits** estimated (calibrated against prior coordinated builds BE316–319 / BE371 in this workspace, ~20–40 for a full medium build; this is smaller). **Recommended hard ceiling: 30 credits.** Actual depends on iteration rounds. **No credits consumed in this turn.**

## §3 — Eligibility-engine independent-evidence requirement VERIFIED (no defect; no mig_449 repeat)
Live run of `fn_product_decision_customer(4f6ea36a… lens clip, 'US', …)` (supplier-native EXACT; `exact_identity` gate = **true**): overall `classification = WATCH`, `high_potential_eligibility.eligible = false`, `recommended_class = INSUFFICIENT_EVIDENCE`; `profitability_state = PROFITABILITY_UNKNOWN` (`high_potential_eligible=false`). Failed gates: `country_demand_not_established`, `competitor_evidence_insufficient`, `supplier_or_costs_unverified`, `conservative_profit_not_positive`, `base_margin_below_configured_target`. **Supplier-native verification alone cannot satisfy independent market-to-supplier acceptance, a HIGH-POTENTIAL recommendation, or evidence-backed profitability** — all require the independent market-side gates (demand + competitor + verified-supplier-and-costs + positive conservative profitability). No code change; mig_449 not repeated.

## §4 — Kalodata autonomous daily-acquisition PILOT (smallest safe; prepared, not activated)
Reuses the existing governed path: `fn_provider_budget_open('KALODATA',founder,<mkt>,max_calls,…)` → `fn_kalodata_run_discovery(founder,<mkt>,10,<anon>,<page>)` (→ `kalodata-discovery` edge). Dispatch persists tenant research candidates (`COMMERCE_PRODUCT_NATIVE`, Explorer-visible); it does **NOT** publish to `platform_catalogue` — publication as a verified opportunity is a separate eligibility+rights-gated step. Generic-only eligibility gate keeps branded/category concepts out of qualified recommendations (genuine eligible generic products prioritized).
- **Markets (representative set, NOT all 18, NOT all 9):** GB, US, SG (reuse the BE389 trial set).
- **Volume:** 1 page/market/day = **3 Kalodata Product Rank calls/day** (candidate_limit 10 ⇒ ~10 products/page).
- **Per-market budget:** `max_calls=1` opened just before each day's dispatch (atomic `fn_provider_budget_try_consume` ⇒ hard overrun guard: approved N can never become N+1); short TTL.
- **Daily credit:** ~0.3 credit/day · **Monthly:** ~9 credits/month · **Cash:** $0 additional (prepaid balance).
- **Preserved:** country isolation (market-scoped), commercial permissions (catalogue_source_rights; no auto-publish), dedup (`discovery_dispatch_suppression`), product identity (ingestion mappings), publication eligibility (separate gate), evidence freshness (observed_at timestamps + FE chips).

## §5 — Kalodata operating-cost assessment (actual figures where known)
| Figure | Value | Source |
|---|---|---|
| Available provider credits | **~13.4 (estimate)** = 13.8 last provider-confirmed (free `kalodata-credit-balance` read, 2026-11-26) − ~0.4 (4 settled discovery dispatches since) | BE313 broker read + `provider_call_ledger`. Exact current figure is server-owned/live-only (free balance read; not reachable from this container) |
| Cost per Product **Rank** request | **0.1 credit / page** (~10 products/page) | provider-confirmed BE360/BE389 |
| Cost per Product **Detail** request | **0.1 credit / request** | Andrew Lin written confirmation 2026-11-26 (Detail = social-attention op, not the discovery acquisition lane) |
| Products returned per acquisition | **~10 / page** (8–10 new + duplicates) | `provider_call_ledger` observed |
| Supported+enabled markets (9) | DE, ES, FR, GB, IT, MY, PH, SG, US (IE supported=false) | `discovery_provider_market_config` |
| Proposed daily volume (pilot) | 3 pages/day (GB, US, SG) | this plan |
| Est. daily / monthly credit | **~0.3 / day · ~9 / month** | 3 × 0.1 |
| Cash-equivalent | **$0 additional (prepaid)**; true $/credit = founder's Kalodata plan invoice (not in records) | founder spending policy: existing credits only, no purchase/upgrade |
| Balance duration (est.) | pilot ~0.3/day ⇒ **~44 days**; full 9-market 1 page/day ~0.9/day ⇒ ~15 days | off ~13.4 est. balance |

Respects founder Kalodata policy: **existing prepaid credits only; no purchases/upgrades/key regeneration; per-call budget-gated.**

## §6 — Scheduler safety for independent-provider activation (verified; NOT activated)
Current `cron.job`: `discovery-refresh-reconcile` (*/15m), `discovery-subscription-credit-sweep` (hourly), `saved-products-monitor-sweep` (daily), `pricesapi-monitor-trial-tick` (daily). **No chargeable 24h acquisition cron exists.** The 9 required controls are all enforced in the governed dispatch path (`fn_kalodata_run_discovery` + `fn_provider_budget_try_consume`):
1. Per-provider budget limits — `provider_call_budget` + atomic consume (market-scoped). 2. Emergency stop — `fn_discovery_is_stopped()` checked first (→ EMERGENCY_STOP, no outbound call). 3. Idempotency — single-use `kalodata_invoke_nonce` + idempotent `persist_discovery_result`. 4. Country isolation — market-scoped consume + market-partitioned persistence. 5. Commercial display permissions — publication separate/gated; dispatch only persists research candidates. 6. Duplicate-acquisition prevention — `discovery_dispatch_suppression`. 7. Failure recovery — `mark_discovery_failed` + `fn_discovery_failed_recovery_plan` + refresh refund. 8. Automatic budget exhaustion — atomic `budget_exceeded` ("approved N can never become N+1; retries+concurrency safe"). 9. Honest evidence freshness — observed_at timestamps + FE Freshness chips.
**Prepared activation (run ONLY on founder authorization; NOT applied now):** a small governed daily wrapper `fn_awd_kalodata_daily_pilot()` (loops pilot markets → opens `max_calls=1` KALODATA budget/market → `fn_kalodata_run_discovery`), then `select cron.schedule('awd-kalodata-daily-acquisition','23 2 * * *', $$select public.fn_awd_kalodata_daily_pilot()$$);` (jittered minute, off-peak UTC). **PricesAPI monitoring trial preserved** (only active chargeable budget: PRICESAPI/AUTOMATION, expires 2026-12-18; its cron `pricesapi-monitor-trial-tick` untouched).

## Outcome
No Lovable build, no schedule activated, no provider call, $0 cash, 0 Lovable, no billing/entitlement change. GOLD **11/22 preserved**. AWD.01 stays OPEN pending: (a) founder-authorized Lovable build of items 1 + 6 (≤30-credit ceiling); (b) founder-authorized Kalodata daily pilot activation (prepared wrapper + cron); (c) live authenticated browser subscriber-journey acceptance. DataForSEO Vault binding pinned to the DataForSEO lane only (not universal). Package 5 outstanding evidence, PIA.01–11, Package 6 pinned.

# §DFS-EXEC — DataForSEO executor blocker resolved + authorized $0.50 demand acquisition (2026-12-12)

Blocker (DataForSEO executor auth) resolved to completion; the authorized ≤$0.50 / ≤6-cell Search-Volume acquisition executed, verified, and torn down. **$0.45 spent; GOLD 11/22 preserved; PricesAPI trial preserved.**

## Root cause (independent diagnosis)
Executor chain: `fn_dataforseo_execute_dispatch` (reads Vault `dataforseo_executor_token`) → `x-executor-token` → edge `dataforseo-execute` (compares to `DATAFORSEO_EXECUTOR_TOKEN`; also needs `DATAFORSEO_LOGIN`/`PASSWORD`). A temporary header-echo diagnostic edge proved **pg_net delivers the header correctly** (len 64, matches Vault) and the Vault value + `edge_gateway` URL are correct — but the **production edge environment had none of the 3 DataForSEO secrets** (all len 0; built-in `SUPABASE_URL` present, so env injection works). The chokepoint was built but never run end-to-end, so its provider credentials were never configured on prod, and the founder's earlier `EXECUTOR_TOKEN` saves had landed on `strateloq-billing-staging` (wrong project).

## Fix (secure; no secret in chat/logs/source/tracker)
- Generated the executor token **server-side into Vault** (`gen_random_bytes`, never printed).
- Founder set all **3 edge secrets on the correct prod project** (`nxaunmyihhjixxxljcqt`): `DATAFORSEO_EXECUTOR_TOKEN` = the decrypted Vault value; `DATAFORSEO_LOGIN`/`PASSWORD` unchanged. **DataForSEO API login/password NOT reset.**
- Edge redeployed from the **version-controlled repo source** (identical logic; `verify_jwt=false` preserved) to reload env.
- Non-chargeable auth verify: dispatcher with paid gate closed → edge `402 PAID_DISABLED` (token + creds pass, $0).

## Acquisition results (5 calls, $0.45, country-isolated)
| Market | Keyword | Search volume | Competition | CPC |
|---|---|---|---|---|
| US | cool mist humidifier | 40,500 | HIGH | $1.17 |
| IE | cool mist humidifier | 480 | HIGH | $0.38 |
| DE | cool mist humidifier | 140 | HIGH | $0.26 |
| IT | kids nightlight projector | null (no measurable volume) | — | — |
| IE | kids nightlight projector | null (no measurable volume) | — | — |

Each HTTP 200 / provider status 20000 / $0.09. Per-market `provider_call_budget` keyed to the **global tenant** (the tenant the edge authorises under). Demand persisted durably via the existing `fn_dataforseo_search_volume_ingest` (humidifier `cda3f71a…`, projector `e453eed4…`), honest claim_safety ("CATEGORY search demand ESTIMATED; NOT product-specific sales").

## Teardown + verification
`research_budget_config` restored to original (enabled=false, monthly 526000, per_run 75000, worstcase 75000, market SG); **0 active DataForSEO budgets**; emergency-stop false; CJ/BrightData switches false; **PricesAPI trial preserved**. Temp diagnostic `dfs-hdr-diag` decommissioned (410, reads no env; never persisted a secret value; founder may delete it). **billing-staging unaffected** (its 6 edge functions are billing-only; none references `DATAFORSEO_*`). Regression green (dfs_spend_control/bypass/dispatch/wiring, autonomous, multi_lane, product_lanes, generic_only, awd_identity_class, high_potential_gate, demo_render 13/13 — all_pass, 0 failures). Vault executor binding persisted for future authorized runs. Build Evidence row 539.

# §AWD.01-OPS — Autonomous Discovery & Operational Completion (2026-12-12)

Continues AWD.01 from Build Evidence row 539 / commit 4f3803e. Non-chargeable backend + consolidated FE/pilot preparation. **$0 cash · 0 Lovable · no new integration · no billing/entitlement change · GOLD 11/22 preserved · PricesAPI trial preserved.**

## A — DataForSEO acquisition→ingestion made automatic (mig_447, applied)
The governed executor dispatches the edge asynchronously (`net.http_post` → `net._http_response`); nothing linked that async response to a product→keyword map, so ingestion had been a manual step. **mig_447** closes this WITHOUT new ingestion logic:
- **Queue** `dataforseo_execute_ingest_queue` (RLS-enabled, no public policies) links each dispatch's `net_request_id` → `product_keyword_map` + market + user.
- **Dispatcher** `fn_dataforseo_execute_dispatch` extended with trailing `p_product_keyword_map jsonb DEFAULT NULL` (backward compatible; service_role-only; founder-gated); enqueues `SEARCH_VOLUME_LIVE` dispatches and opportunistically drains prior ones.
- **Reaper** `fn_dataforseo_search_volume_reap()` reads completed `net._http_response`, unwraps the edge body's `->'result'`, and runs the **existing** `fn_dataforseo_search_volume_ingest(..., dry_run=false)` — inheriting all claim-safety unchanged: null/absent volume → NULL (UNKNOWN, never 0) [A.4]; `demand_basis` PRODUCT/PRODUCT_NO_VOLUME/CATEGORY_ONLY with category demand ×0.35 and "NOT product-specific searches/sales" [A.4]; Google-Ads competition stored as `advertiser_competition`/`competition_index_avg`, never seller saturation [A.3].
- **Automatic drain** via the existing pg_cron scheduler: `dataforseo-ingest-drain` every 5 min (reads already-paid responses only; **never calls a provider; spends nothing**). Plus drain at the next dispatch.
- **Preserved:** atomic cost controls (edge remains sole chokepoint; this touches no budget), idempotency (queue keyed by net_request_id; ingest upserts on (user_id,dedup_key); FOR UPDATE SKIP LOCKED), country isolation (market per row → dedup_key includes market), product→keyword mapping (per row), tenant security (RLS + SECURITY DEFINER only). Recovery: FAILED / NO_RESPONSE rows retain `last_error` (`fn_dataforseo_ingest_queue_health`); re-dispatch re-enters the gate (no silent re-spend).
- **Proof (synthetic fixtures, fake market ZZ, cleaned up, $0):** ingest→INGESTED (ZZ signal written, advertiser-competition label + claim_safety intact), edge-error→FAILED, no-map→SKIPPED, replay/no-result→SKIPPED, re-run→seen=0 (idempotent). Queue pristine after cleanup.
- **A.5 readers:** the 3 real humidifier acquisitions are persisted and **country-isolated** (`fn_product_decision_customer` buyer_intent US 35 / IE 26 / DE 24, all `OBSERVED`). Projector IT/IE recorded honestly as no-measurable-volume (not fabricated).
- **A.6 diagnostic:** `dfs-hdr-diag` v9 is an inert stub (`return 410 "decommissioned"`, reads no env). **Founder delete location:** Supabase Dashboard → Project **Strateloq Technologies** (`nxaunmyihhjixxxljcqt`) → **Edge Functions** → `dfs-hdr-diag` → **Delete function**. (Optional; it is inert and holds no secret.)

## B — Autonomous-discovery capabilities VERIFIED (no rebuild; no defect)
| Capability | Status | Evidence |
|---|---|---|
| Independent daily discovery via authorized providers | SUPPORTED (machinery), **not scheduled-active** | `discovery_lane_registry`: SEARCH=DATAFORSEO + COMMERCE=KALODATA both `DISCOVERY_CAPABLE/AUTONOMOUS/AVAILABLE`; planners `fn_autonomous_discovery_plan`/`fn_multi_lane_discovery_plan`/`fn_product_discovery_lanes`; budget gates. Active `discovery_dispatch_schedule` rows are REFRESH-only (max_calls=0); legacy FASTMOSS NEW_DISCOVERY rows inactive. Daily Kalodata activation = Section C founder decision. |
| Kalodata without DataForSEO dependency | VERIFIED | COMMERCE lane independent (`/product/rank`, market config data-driven); DataForSEO Vault binding pinned to SEARCH lane only. |
| Country-isolated research + evidence | VERIFIED | Everything market-keyed; demand signals country-isolated (A.5); comparison note "evidence never transferred across markets". |
| Latest research on login, no unnecessary provider calls | VERIFIED | `fn_research_request_core` → `CACHE_REUSED` within `freshness_hours` (`metered:false`, "no new provider dispatch, no paid calls"). |
| Governed manual refresh on subscriber credits | VERIFIED | `trigger='on_demand_user_request'` reserves `research_actions` via `fn_feature_reserve` (reserve→settle/refund); `ALLOWANCE_BLOCKED` when exhausted. |
| Monitoring reuse + truthful freshness | VERIFIED | `fn_monitor_saved_products_sweep` (daily cron) + freshness window + truthful per-source states. |
| Automatic persistence, dedup, recovery | VERIFIED | Dedup: advisory xact lock + in-flight reuse + `discovery_dispatch_suppression` + new DFS queue. Recovery: 15-min `fn_discovery_refresh_reconcile` (refunds stuck reserved/executing) + reservation refund + new DFS reaper. Persistence: research_run + signals + new DFS auto-ingest. |

## C — Kalodata daily pilot reconciliation (prepared; NOT activated)
| Item | Figure | Source / basis |
|---|---|---|
| Supported+enabled markets (9) | DE, ES, FR, GB, IT, MY, PH, SG, US (IE not enabled) | `discovery_provider_market_config` (all `/product/rank`) |
| Product **Rank** cost | **0.1 credit / page** (~10 products/page) | provider-confirmed BE360/BE389 |
| Product **Detail** enrichment cost | **0.1 credit / request** | Andrew Lin 2026-11-26 |
| Available credits | **~13.1–13.4 (est.)**; **13.8 last provider-confirmed (26-Nov)** | BE313 free `kalodata-credit-balance` read + `provider_call_ledger` (8 dispatches since; exact current is live/server-owned — a **free** balance re-check can confirm) |
| Recommended pilot scope | **3 markets rotating (GB, US, SG) × 1 page/day** | smallest safe; reuse BE389 trial set; generic-product priority |
| Expected discovery output | ~10 raw candidates/page → ~30/day; net-new declining as catalogue saturates (ledger: 3–10 new/page) | `provider_call_ledger` observed |
| Daily / monthly credit | Discovery-only **~0.3 / day (~9/mo)**; with ≤3 detail enrich/day **~0.6 / day (~18/mo)** | 3×0.1 (+3×0.1) |
| Pilot duration | **14 days** (discovery-only ≈4.2 cr; +enrichment ≈8.4 cr — both inside ~13 balance with reserve) | balance math |
| Stopping conditions | (1) per-market `provider_call_budget` cap (atomic; N can't become N+1); (2) balance floor ≥3 cr reserve; (3) `emergency_stop`; (4) net-new yield below threshold (diminishing returns); (5) end of 14-day window; (6) master switch off | governed path controls |
| Commercial $ operating cost | **UNKNOWN** — $/credit rate is the founder's Kalodata plan invoice, **not in records**; credit consumption is known (above) | honest limitation |

Current gating (safe): **no active Kalodata budget** (only PRICESAPI trial active), `emergency_stop=false`. The pilot cannot dispatch a paid call until a budget is opened. Respects founder Kalodata policy: **existing prepaid credits only; no purchase/upgrade/key-regeneration; per-call budget-gated; bounded, not unbounded/recurring-unapproved.** Prepared activation wrapper `fn_awd_kalodata_daily_pilot()` + cron `awd-kalodata-daily-acquisition` from §6 remain **NOT applied**.

## D — Consolidated Lovable FE execution prompt (reconciled; DO NOT send until founder authorizes)
Reconciled against current deployed Lovable source (`12db6c84…`): items **2/3/5 BUILT**, item **4 substantially built**; the two genuinely-outstanding **net-new** items are **1 + 6**. Backends for BOTH now exist and are customer-safe:
- **Item 1 — Canonical identity badge:** `fn_ecommerce_product_intelligence(product_id, market)` already returns `product_identity.awd_identity_class` (wired via `product-intelligence-api.ts` → `product-intelligence-contract.ts` → `product-intelligence.tsx`); `awd_identity_class` has **0 matches in src** → decode + render only.
- **Item 6 — Cross-market comparison:** backend RPC `fn_own_market_comparison(product_id, countries[])` **now exists** (auth.uid()+`fn__own_tenant()`; returns `{rows:[{country,score,decision,confidence,stock_state,buyer_intent,evaluation_state,research_evidence_state,…}], note, countries}`; honest `ANALYSIS_REQUIRED` when a country has no evaluation; "evidence never transferred across markets"). FE has **0 matches in src** (only a now-stale `roadmap.md` note) → add hook + contract + panel that consumes it.

**EXACT prompt (verbatim; two focused additions only; reuse the approved Strateloq design system; no backend changes):**

> Strateloq workspace — two small, additive subscriber-facing enhancements. Reuse the existing Strateloq design system (`GradientSectionHeader` from `@/components/foundation/gradient-section-header`, `MetricTile`, `GlassCard`, `DashboardCard`, tokens `bg-gradient-research` / research-tile) and the constraints in `.lovable/founder-facelift-constraints.md` + `.lovable/plan.md`. **Do NOT redesign or touch** the already-built surfaces: login "latest intelligence" (`intelligence-api.ts`/`workspace.tsx`/`ecommerce-workspace.tsx`), the Refresh modal (`RefreshDiscoveryModal`/`useRefreshDiscovery`), saved/monitoring (`saved-products-collection.tsx`/`saved-monitor-api.ts`), or the existing Freshness chips. **Do NOT** add, expose, or link any founder-only feature (stores, campaigns, Creative Studio, ad creation) — these are subscriber research surfaces only. **No new backend**; call only the existing RPCs below.
>
> **(1) Product identity badge.** On the product-intelligence surface (`product-intelligence.tsx`, via `product-intelligence-contract.ts`), the `fn_ecommerce_product_intelligence(product_id, market)` response already includes `product_identity.awd_identity_class`. Decode that class to a friendly label + short tooltip (map the known AWD identity classes; for any unmapped/empty value render "Unclassified" — never guess) and render it as a small badge in the product header using `MetricTile`/`GlassCard` styling. Read-only; no new fetch if the contract already returns it.
>
> **(2) Cross-market comparison panel.** Add a "Cross-market comparison" panel on the product detail / ecommerce-workspace product view. Create a hook + contract that call the existing RPC `fn_own_market_comparison(product_id, countries[])` (pass the markets the user already has evidence for). Render one row per country from `rows[]`: country, opportunity `score` (+ `confidence`), `decision`, `buyer_intent`, `stock_state`. **Honesty rules:** when a row's `evaluation_state` is `ANALYSIS_REQUIRED` (or score is null), show that state explicitly — do NOT show a fabricated score or 0. Show the RPC's `note` ("same product, independent per-country evaluations; evidence never transferred across markets") as helper copy. Handle `status` values `unauthenticated`/`not_found`/`temporary_failure` with a graceful empty/error state. Wrap in `GradientSectionHeader` + `GlassCard`.
>
> Keep it minimal and mobile-friendly; no horizontal scroll at phone width. Also update the stale `roadmap.md` line that says "fn_own_market_comparison not present in the codebase" — it now exists and is consumed here.

**Credit estimate:** two focused additions that reuse existing components and consume already-live RPCs (no backend, no new data plumbing) → **12–25 Lovable credits** (calibrated vs prior coordinated builds BE316–319 / BE371 in this workspace, ~20–40 for a full medium build; this is strictly smaller). **Justified hard ceiling: 30 credits** (≈1.2–2.5× the low estimate, covering 2–3 iteration rounds; stop and report if exceeded). **No Lovable credits consumed in this preparation.**

## E — Outcome
mig_447 applied + proven; autonomous capabilities verified (no rebuild, no defect); Kalodata pilot reconciled (prepared, not activated); consolidated FE prompt reconciled & ready. **No Lovable build run, no schedule activated, no provider call, $0 cash, GOLD 11/22 preserved.** AWD.01 stays **OPEN** pending the three founder decisions below.

### Exact remaining founder decisions (AWD.01)
1. **Lovable FE build** of items 1 + 6 (§D prompt) — authorize ≤**30-credit** ceiling.
2. **Kalodata daily pilot activation** (§C: GB/US/SG, 1 page/day, 14-day bounded, hard stops) — apply the prepared `fn_awd_kalodata_daily_pilot()` + cron. (Credit consumption known; $/credit rate not in records.)
3. **Live authenticated browser subscriber-journey acceptance** (discovery → identity badge → cross-market comparison → refresh → save → monitor) once (1) deploys.

Optional: delete inert `dfs-hdr-diag` (§A.6 location). Pins unchanged: Package 5 outstanding, PIA.01–11, Package 6.

# §AWD.01-ACT — Final Activation Readiness & Build Consolidation (2026-12-12)

Continues from commit cc3890d / Build Evidence row 540. Non-chargeable activation readiness. **$0 cash · 0 Lovable · no new integration · no billing/entitlement change · no recurring expenditure activated · GOLD 11/22 preserved · PricesAPI trial preserved.**

## 1 — Kalodata activation readiness
- **Live provider-confirmed balance (non-chargeable):** `kalodata-credit-balance` broker (GET /credit/balance, free) via a single-use nonce → **totalRemain = 12.7 credits** (mainRemain 12.7; HTTP 200). No credits consumed.
- **Authorization reconciliation (50% rule):** the 14-day discovery-only pilot = **4.2 credits = 33% of 12.7**, below the 50% escalation threshold (**6.35 cr**). **No additional-spending escalation is required now.** Escalation fires only when cumulative consumption reaches 6.35 cr.
- **Bounded pilot PREPARED (mig_454, applied INACTIVE; NOT scheduled):** `kalodata_pilot_state` (singleton, RLS, `active=false` default) + `fn_awd_kalodata_daily_pilot(anon_key, dry_run)` + `fn_awd_kalodata_pilot_sync_balance(balance)`. Reuses `fn_provider_budget_open`/atomic `fn_provider_budget_try_consume` + `fn_kalodata_run_discovery` (→ edge; dedup via `discovery_dispatch_suppression`; idempotency nonce; failure recovery + refund). Config: GB/US/SG, 1 rank page/market/day, candidate_limit 10 ⇒ **0.3 cr/day · 4.2 cr/14 days**. **Discovery-only — no detail enrichment in the wrapper** (enrichment is a separate justified step; "dedup before enrichment" holds by construction).
- **Controls VERIFIED non-chargeably (all gates dry-run, dispatch path never reached, $0):** INACTIVE→`PILOT_INACTIVE`; valid→`WOULD_DISPATCH` (est 0.3 cr/run); past end-date→`PILOT_EXPIRED` (14-day expiry); actual balance ≤ 6.35→`BALANCE_FLOOR_ESCALATE`; est-spend ≥ 6.35→`BALANCE_FLOOR_ESCALATE`. Emergency stop reuses `fn_discovery_is_stopped`. State reset to safe (active=false, est=0, no dates/balances).
- **Kalodata NOT gated on DataForSEO** (independent COMMERCE lane). **No recurring expenditure activated** — the cron is not scheduled; founder activation = set active=true + pilot dates + `pilot_start_balance` (from a fresh free balance read) + schedule the cron, plus a daily free `fn_awd_kalodata_pilot_sync_balance` tick for the actual-balance floor.

## 2 — DataForSEO operational integrity
- **Migration-number collision RESOLVED:** the repo had two `mig_447_*.sql` (pre-existing `mig_447_awd_identity_class.sql` + the new auto-ingest). The auto-ingest file is renumbered to **`mig_451_dataforseo_auto_ingest.sql`** (next free after 450) with a header note. **No deployment-history conflict:** the applied records are `awd01_identity_class` (identity) vs `mig_447_dataforseo_auto_ingest` (auto-ingest) — distinct timestamp-versioned names; the only "447" entry in `supabase_migrations.schema_migrations` is the auto-ingest one.
- **Product→keyword map enforcement:** the sole production writer of product-level `SEARCH_DEMAND` is `fn_ingest_search_demand_for_product`, reached for products only via `fn_dataforseo_search_volume_ingest` (map-required) and the reaper (map from queue). Without a map → `SKIPPED` (honest, never mis-attributed). Response→product identity is verified by keyword match; product existence + market binding enforced in the ingest; tenant via founder-gated dispatch.
- **Async responses cannot expire before ingestion:** no `net._http_response` cleanup cron exists; observed retention is hours (oldest 214 min). The `dataforseo-ingest-drain` cron drains every 5 min (~40× inside the window); the `NO_RESPONSE`-after-20min branch is the safety net.
- **Failed-ingestion recovery without a re-paid call — HARDENED (mig_453, applied + tested):** the reaper now isolates each row in its own exception block with an attempt cap. A transient ingest error keeps the row `DISPATCHED` so the NEXT drain re-ingests from the response STILL held in `net._http_response` (a FREE re-read — NO new provider call); a poison row is parked `FAILED` after 5 attempts without blocking the batch. Proven with synthetic fixtures (good row→INGESTED committed; poison invalid-UUID map→DISPATCHED retryable, `ingest_error (… no re-paid call)`), $0, cleaned up.

## 3 — Daily freshness reconciliation (no global change)
Four distinct, intentional freshness dimensions — the 168h and 24h are **orthogonal**:
| Dimension | Mechanism | Cadence/window | Verdict |
|---|---|---|---|
| Shared catalogue freshness | autonomous discovery cadence → `fn_catalogue_browse` (read-only, $0) | the **24h objective** = daily autonomous discovery (met by activating §1 pilot) | activation decision, not a number change |
| Individual evidence freshness | `commerce_signals.observed_at` + FE Freshness chips ("as of {date}" / "· Stale") | display-dating, not a refresh trigger | no change |
| Monitoring freshness | `fn_monitor_saved_products_sweep` daily cron (3:17) | already daily ≈ 24h | no change |
| Manual research-cache reuse | `fn_research_request_core` / `fn_own_request_product_market_research` default **168h** (+ `fn_research_reuse_source` 336h) | 7-day subscriber COST-PROTECTION reuse window | **keep** |
- **Subscribers get latest country-specific discoveries on login with $0:** `get_own_discovery_intelligence` + `fn_catalogue_browse` are read-only (no `net.http_post`/dispatch) — verified.
- **Cost of a hypothetical global 168h→24h change (evaluated, rejected):** every explicit re-research of a product/market last researched 1–7 days ago would re-dispatch PAID provider calls (DataForSEO ~$0.09/kw-market + Kalodata credits + CJ) and burn a subscriber `research_action` credit — a large spend + credit-burn increase with **no freshness benefit** (the autonomous cadence already supplies daily-fresh catalogue). **No global freshness change made.**

## 4 — Frontend consolidation (reuse-first; item 6 already built)
- **Compare Countries is ALREADY BUILT, WIRED and BACKED — do NOT duplicate.** Route `src/routes/workspace_.product-markets.$productId.tsx` → `useProductCountryExplorer` → `fetchProductCountryExplorer` → RPC **`fn_product_country_explorer(p_product_id)`** (auth-gated; core 3-arg verified to return a **35-market country-isolated comparison** with honest `UNKNOWN`/`WATCH`/`ANALYSIS_REQUIRED` states, `country_isolation`, `recommended_best_market`, supplier-identity risk caveats). Rendered by `ProductCountryExplorerView`; linked from `product-explorer.tsx` + `saved-products-collection.tsx`. (The prior estimate wrongly treated comparison as unbuilt because it searched for `fn_own_market_comparison` — an unused parallel RPC; the live feature uses `fn_product_country_explorer`.)
- **Only genuinely-outstanding net-new FE item = the identity classification badge (item 1).** `identity_class`/`awd_identity_class` = **0 matches** in Lovable src; backend `fn_ecommerce_product_intelligence(product_id, market)` already returns `product_identity.awd_identity_class` (wired through `product-intelligence-contract.ts`). Build = decode + render only.
- **Inert note (non-blocking):** `requestCountryAnalysis` adapter calls `fn_market_candidacy_screen` with a 2-arg shape (`p_product_id,p_country_code`) that does not match the deployed 4-arg function; but `onRequestAnalysis` is **not passed on any production subscriber surface** (only the component prop + a `dev.market-explorer.tsx` route with a local setter), so it is inert in production. A 1-line arg correction can ride a future build if that button is ever surfaced to subscribers — not required for AWD.01.
- **Itemized credit estimate (ONE item; minimized):**
  | Item | Work | Credits |
  |---|---|---|
  | Decode map | `awd_identity_class` 6-class → label + short tooltip; "Unclassified" fallback | 1–3 |
  | Badge component | reuse `MetricTile`/`GlassCard`; mobile-safe | 2–3 |
  | Wire into `product-intelligence.tsx` | add contract field + render in header (data already fetched) | 2–4 |
  | i18n | de/en labels for the classes | 1 |
  | Mobile check + 1–2 iteration rounds | | 2–4 |
  | **Total** | | **~6–12** |
  **Revised justified hard ceiling: 15 credits** (down from 12–25 / 30, because the comparison panel is already built). Stop and report if exceeded.

**REVISED consolidated Lovable prompt (ONE item; DO NOT send until founder authorizes; 0 credits consumed):**
> Strateloq — add ONE small subscriber-facing element: a Product **identity classification badge**. Reuse the approved design system (`MetricTile`/`GlassCard`, `GradientSectionHeader`, `bg-gradient-research` tokens) and `.lovable/founder-facelift-constraints.md`. The `fn_ecommerce_product_intelligence(product_id, market)` response consumed by `product-intelligence.tsx` (via `product-intelligence-contract.ts`) already includes `product_identity.awd_identity_class`. Add a typed field for it in the contract, decode the class to a friendly label + one-line tooltip (map the known AWD classes: CATEGORY_RESEARCH, GENERIC_PRODUCT_SPECIFICATION, COMPARABLE_PRODUCT_IDENTITY, SUPPLIER_NATIVE_VERIFIED, INDEPENDENTLY_VERIFIED_EXACT, BRANDED_EXCLUDED/AMBIGUOUS; any unmapped/empty → "Unclassified" — never guess), and render it as a small badge in the product-intelligence header. **Never present category/supplier-native identity as independent exact-product demand.** Read-only; **do NOT** add a new fetch (data already present), **do NOT** build or alter the Compare Countries page (already live via `fn_product_country_explorer`), **do NOT** touch login-intelligence / refresh modal / saved-monitoring / freshness chips, and **do NOT** expose any founder-only feature. Add de/en i18n labels; keep it mobile-safe (no horizontal scroll at phone width).

## 5 — Final authenticated subscriber browser acceptance sequence (run after the §4 build deploys)
Sign in as a real subscriber (founder or a founding-member tenant), not a simulated JWT. Preserve rights restrictions, country isolation and Product Asset Lock throughout.
1. **Latest country-specific discoveries** — on login, workspace shows latest stored discoveries per country with **no spinner-triggered paid call** (network: no provider dispatch); "as of" freshness visible.
2. **Product identity classification** — open a product; the new identity badge shows the correct class (e.g. humidifier → GENERIC_PRODUCT_SPECIFICATION; lens clip → SUPPLIER_NATIVE_VERIFIED), never presenting category as exact-product demand.
3. **Demand & competitor evidence** — demand shown as buyer-intent/ESTIMATED search interest (not sales); competitor/advertising labelled as advertiser competition, country-specific; UNKNOWN where absent.
4. **Compare Countries** — from the product (or saved list) open Compare Countries; confirm per-country rows with honest `ANALYSIS_REQUIRED`/`WATCH`/economics `UNKNOWN`, the country-isolation note, and that one country's evidence is never shown for another.
5. **Supplier & profitability truthfulness** — supplier status honest (Supplier Unknown / supplier-native vs independently-verified-exact distinct); profitability `PROFITABILITY_UNKNOWN` where unverified; no fabricated margin.
6. **Save & monitoring** — save a product; it appears in Saved; monitoring state shows with truthful freshness.
7. **Manual refresh & credit controls** — trigger a manual refresh; confirm the entitlement/credit quote + reuse-vs-dispatch behaviour (fresh cached → no charge; stale → metered against allowance; `ALLOWANCE_BLOCKED` when exhausted).
8. **Founder-only restrictions** — confirm a non-founder subscriber sees NO stores/campaigns/Creative Studio/Create-Ad entry points (server-side founder-only gates hold).
9. **Desktop & mobile usability** — repeat the badge + Compare Countries + Save at phone width; no horizontal scroll, controls reachable.

## Outcome & exact remaining activation decisions (AWD.01 stays OPEN)
mig_451 renumbered; mig_453 (reaper recovery) + mig_454 (pilot, inactive) applied + tested; live balance 12.7 reconciled (no escalation); freshness reconciled (no global change); FE reduced to ONE item (badge; 6–12 cr, ≤15 ceiling); acceptance sequence prepared. GOLD **11/22 preserved** (no unit flipped). Package 5 outstanding, Package 6, PIA.01–11 and service extensions remain tracked without duplication.
1. **Authorize the FE build** of the identity badge (§4 prompt) — ≤**15-credit** ceiling. (Compare Countries + login-latest + refresh + monitoring are already built.)
2. **Authorize Kalodata daily-pilot activation** (§1: GB/US/SG, 1 page/day, 14-day, hard stops) — I set `active=true` + pilot dates + `pilot_start_balance` (fresh free balance read) and schedule the cron + daily balance-sync tick. Within existing prepaid credits (12.7; 4.2 cr/14d = 33%); escalation only at 50% (6.35 cr). **No new spend commitment beyond existing authorization.**
3. **Run the §5 authenticated browser acceptance sequence** once (1) deploys.
Optional: delete inert `dfs-hdr-diag`.

# §AWD.01-MKT — Market Correction & Final Activation Preparation (2026-12-12)

Continues from commit 881fd91 / Build Evidence row 541. Corrective + verification only. **$0 cash · 0 Lovable · no new integration · no recurring expenditure activated · GOLD 11/22 preserved.** This section SUPERSEDES the earlier GB/US/SG pilot-market references in §AWD.01-C / §AWD.01-OPS / §AWD.01-ACT.

## 1 — Kalodata pilot markets corrected to GB / US / DE (SG replaced per founder)
- **Final pilot markets: GB (United Kingdom), US (United States), DE (Germany).** SG removed from the **pilot only**; **SG remains a supported Kalodata market** (`discovery_provider_market_config` SG enabled=true, unchanged). DE is Kalodata-enabled (verified) — the swap was guarded on DE being enabled+supported.
- **Updated in place (no infra rebuild):** `kalodata_pilot_state.pilot_markets = {GB,US,DE}` (applied, active=false); `mig_454_awd_kalodata_daily_pilot.sql` table-default + insert note + header updated to GB/US/DE.
- **Preserved exactly:** 1 rank page/market/day · **0.3 Kalodata credits/day** · **14-day** maximum · **4.2-credit** discovery-only ceiling · provider-confirmed starting balance (12.7, to be set as `pilot_start_balance` at activation) · emergency stop (`fn_discovery_is_stopped`) · expiry (`pilot_end_date`) · balance floor / **50% escalation** (6.35 cr) · dedup (`discovery_dispatch_suppression`) · **no automatic detail enrichment** in the initial pilot · **no new credit purchases / no cash**. The wrapper's gate logic is market-list-agnostic, so the 3-market swap required only the config value — all controls carry over unchanged.

## 2 — Frontend credit efficiency (accepted)
Reconciliation accepted: **Compare Countries is already built** (route `workspace_.product-markets.$productId.tsx` → `fn_product_country_explorer`, 35-market country-isolated) — not modified, not duplicated. The **only** outstanding AWD.01 FE item is the **product identity classification badge**, reusing the existing backend contract (`fn_ecommerce_product_intelligence` → `product_identity.awd_identity_class`), approved design components, and the product-intelligence header. **Credit target: 6 Lovable credits; proposed maximum: 12.** Await explicit founder approval before consuming any Lovable credits.

## 3 — Final technical safeguards (verified against ACTUAL settings)
- **DataForSEO auto-ingest recovery — secure + idempotent:** reaper v2 (`mig_453`) is SECURITY DEFINER, service_role-only, reads already-paid `net._http_response` (never calls a provider), processes only `DISPATCHED` rows under `FOR UPDATE SKIP LOCKED`, ingests via the existing map-required `fn_dataforseo_search_volume_ingest` (upsert on (user_id,dedup_key)), and isolates each row so a transient ingest error retries from the stored response (free) while a poison row is parked `FAILED` after 5 attempts. Re-runs are no-ops. Proven earlier with synthetic fixtures.
- **ACTUAL response retention (not assumed):** `pg_net` **v0.20.3**, GUC **`pg_net.ttl = 6 hours`**, `batch_size=200`. Responses in `net._http_response` are pruned by the **pg_net background worker**, which is **independent of pg_cron** (no cron cleanup job exists; observed oldest row 229.8 min, consistent with the 6h TTL). 
- **Honest recovery behaviour during scheduler downtime (NOT "never expires"):** the `*/5` `dataforseo-ingest-drain` and the dispatcher-start drain both recover responses well inside the 6h window in normal operation. **If pg_cron is down longer than ~6h while the pg_net worker keeps pruning, an un-drained response is lost** → the reaper's `NO_RESPONSE` branch (no response found after ≥20 min) flags it (surfaced by `fn_dataforseo_ingest_queue_health.needs_recovery`); recovery is a **governed re-dispatch** (re-enters the edge spend gate — idempotent, no silent spend, no corruption/duplication). For the operator-initiated DataForSEO acquisition cadence this window is not reached in practice. **Optional founder-decision hardening (NOT applied — it is a global pg_net setting):** raise `pg_net.ttl` to 24h to quadruple the recovery headroom; cost is behaviour-neutral (responses are read within seconds-to-minutes regardless) and storage is trivial at this volume. Offered, not taken unilaterally.
- **Kalodata pilot uses the existing authorized execution architecture — no bypass, no duplicate scheduling:** `fn_awd_kalodata_daily_pilot` body calls ONLY `fn_discovery_is_stopped` + `fn_provider_budget_open` (atomic `fn_provider_budget_try_consume`) + `fn_kalodata_run_discovery` (→ `kalodata-discovery` edge; single-use nonce; dedup; failure-recovery/refund). Verified: **no direct provider `http_post`, no new nonce-insert path, no new edge.** `cron.job` contains **no** `kalodata`/`awd` job (no duplicate schedule). The pilot cron is scheduled only on founder activation.

## 4 — Authenticated subscriber browser acceptance (real QA account; no simulated auth)
- **QA identity:** the **company-controlled account `actioncorllen@gmail.com`** (`member.is_company`, links via `member.auth_user_id` → `auth.users`), signed in through the app's **standard Supabase Auth `/auth` flow** — a real session JWT, **not** a minted/simulated token. For the founder-only restriction check, sign in as a **founding-member subscriber** account (one of the non-company member tenants) to confirm a genuine subscriber sees no founder-only surfaces.
- **Run after the §2 badge deploys** (steps 1,3,4,5,6,7,8,9 are already live and may be pre-checked now; step 2 needs the badge). Preserve rights restrictions, country isolation and Product Asset Lock throughout. Sequence (same 9 areas as §AWD.01-ACT §5): (1) latest country-specific discoveries on login with no paid call; (2) product identity classification badge correct; (3) demand + competitor evidence honest/country-specific; (4) Compare Countries per-country honest states + isolation; (5) supplier + profitability truthfulness; (6) save + monitoring; (7) manual refresh + credit controls; (8) founder-only restrictions (as a subscriber); (9) desktop + mobile usability.
- **Not run as simulated authentication.** Final acceptance is gated on a real signed-in session via the supported flow.

## Corrected pilot configuration & final activation readiness
`kalodata_pilot_state`: markets **{GB,US,DE}**, pages_per_market 1, credit_per_page 0.1, escalate_fraction 0.5, **active=false**, est_credits_spent 0, no dates/balance set (set at activation). Daily 0.3 cr · 14-day 4.2 cr ceiling · start balance 12.7 (33% of which is the pilot; escalate at 6.35). No cron scheduled. GOLD 11/22 preserved; Package 5 / Package 6 / PIA.01–11 / service extensions tracked without duplication.

### Exact remaining activation decisions (AWD.01 stays OPEN; nothing activated)
1. **Authorize the identity-badge FE build** — target **6** credits, max **12**.
2. **Authorize Kalodata daily-pilot activation** — **GB/US/DE**, 1 page/day, 14-day bounded, hard stops; within existing 12.7 prepaid (4.2 cr = 33%); escalate only at 50% (6.35 cr). On your go I set `active=true` + dates + `pilot_start_balance` (fresh free read) and schedule the cron + daily balance-sync.
3. **Run the §4 authenticated QA browser acceptance** once (1) deploys.
Optional: raise `pg_net.ttl` 6h→24h (recovery headroom); delete inert `dfs-hdr-diag`.

# §AWD.01-GO — Final Production Activation & Subscriber Acceptance (2026-12-12)

Founder-authorized bounded execution (Lovable ≤12 cr, Kalodata ≤4.2 prepaid cr, $0 cash). Continues from fcd18cd / Build Evidence row 542.

## A — Identity classification badge: BUILT + DEPLOYED (3.2 Lovable credits)
Single-item Lovable build (project 12db6c84, commit **9502adfb**, cost **3.2 credits** — under the 6 target). Adds a Product-identity badge to the existing Product Intelligence header, consuming the existing `fn_ecommerce_product_intelligence` → `product_identity.awd_identity_class` (no new fetch). Decode map covers all classes; **honesty enforced**: only `INDEPENDENTLY_VERIFIED_EXACT` renders green/"exact"; `SUPPLIER_NATIVE_VERIFIED`, `CATEGORY_RESEARCH`, `COMPARABLE_PRODUCT_IDENTITY`, `GENERIC_PRODUCT_SPECIFICATION` render amber and never say "exact"; branded/ambiguous grey; unknown/empty → "Unclassified" (never guessed). Reused design system (Tooltip/`cn`/Badge styling), de/en i18n added, focused unit test added. **Regression: all 688 tests pass.** Compare Countries and all other workspace functions untouched. **Deployed/published** to pulse-implementation.lovable.app (`is_published=true`). Mobile: badge wraps (`max-w-full`/`break-words`); full signed-in visual capture is part of §C.

## B — Kalodata daily discovery pilot: ACTIVATED + first cycle verified
- **Starting balance (free broker, pre-activation):** 12.7 credits.
- **Activated:** `kalodata_pilot_state` active=true, markets **GB/US/DE**, 1 page/market/day, `pilot_start_date=2026-12-12`, `pilot_end_date=2026-12-25` (14-day), `pilot_credit_ceiling=4.2`, `escalate_fraction=0.5`. Hardening `mig_455` added the hard 4.2-cr ceiling + once-per-day guard.
- **First cycle executed + verified (counts toward ceiling):** `fn_awd_kalodata_daily_pilot` → DISPATCHED GB/US/DE page 1; 3 edge dispatches returned **HTTP 200**; 3 atomic per-market budgets each `consumed 1/1` (cap held, no duplicate calls). **Actual provider consumption: balance 12.7 → 12.4 = 0.3 credits** (3 Product Rank pages × 0.1). **Candidates acquired + persisted: 24 products today — DE 10, GB 6, US 8** (country-isolated; DE fresh market full page, GB/US fewer = dedup vs existing catalogue → genuine new-vs-duplicate). Customer-visible: persisted to the research/discovery catalogue (Explorer-visible); no auto-publish to `platform_catalogue` (publication is a separate gated step). Balance synced into state (12.4).
- **Recurring schedule:** cron `awd-kalodata-daily-acquisition` active, daily 02:23 UTC (next fire tomorrow; today covered; once-per-day guard prevents same-day double).
- **Auto-stop guaranteed:** deactivates at `pilot_end_date` (2026-12-25) OR when `est_credits_spent + run_cost > 4.2` (CEILING_REACHED) OR 50% balance floor (6.35) OR emergency stop — whichever first. No detail enrichment in the pilot. Not gated on DataForSEO.

## C — Authenticated subscriber acceptance: BLOCKED on QA credentials (no simulated auth)
The nine acceptance areas' **backend behaviours are verified** this session (country isolation, demand/competitor honesty, Compare Countries 35-market country-isolated RPC, supplier/profitability truthfulness, freshness reuse $0-on-login, refresh metering, server-side founder-only gates), and the identity badge is deployed + unit-tested. **However, the live signed-in browser capture (desktop + mobile screenshots as the company QA *subscriber*) cannot be completed from this environment:** it requires the company-controlled QA account's login credentials through the standard Supabase Auth `/auth` flow, which this session does not hold — and the assignment correctly forbids simulated authentication and any modification of passwords/sessions/auth records. **This is a genuine external dependency**, not an incomplete build. **To close C**, the founder either (a) runs the prepared 9-area sequence signed in as the QA subscriber (and a founding-member subscriber for the founder-only-restriction check) capturing desktop+mobile evidence, or (b) provides QA access through a secure channel for a session that can drive the authenticated browser. Sequence + account identity are specified in §AWD.01-MKT §4 / §AWD.01-ACT §5.

## D — Operational safeguards: preserved
`pg_net.ttl` **unchanged (6h)** — no global change. DataForSEO governed executor + Vault binding intact; auto-ingest reaper **v2_perrow** preserved; `dataforseo-ingest-drain` cron active; queue health pending 0 / needs_recovery 0. A paid acquisition is **never silently repeated on response expiry** (NO_RESPONSE → governed re-dispatch only). **PricesAPI trial preserved** (budget + `pricesapi-monitor-trial-tick` cron). Research master switch off; emergency-stop false; all provider commercial-rights gates unchanged.

## E — Lifecycle status (separated) + credits
| Stage | Status | Evidence |
|---|---|---|
| Technical completion | **DONE** | badge built+deployed (9502adfb, 688 tests); pilot infra activated; backend verified |
| Production activation | **DONE** | badge published (lovable.app); pilot active + cron `awd-kalodata-daily-acquisition` |
| First successful live discovery cycle | **DONE** | 0.3 cr consumed; 24 candidates DE10/GB6/US8; persisted; country-isolated; no dup calls |
| Authenticated subscriber acceptance | **BLOCKED (external)** | needs QA login via supported flow; no simulated auth — founder to run/provide access |
| Full pilot completion | **IN PROGRESS** | day 1 of 14; auto-stops 2026-12-25 or 4.2-cr ceiling; daily cron |
| Commercial operating-cost validation | **IN PROGRESS** | measured 0.3 cr/day (≤4.2/14d); $/credit rate not in records → $ cost UNKNOWN pending Kalodata invoice + pilot completion |

**Credits consumed:** Lovable **3.2** (of ≤12); Kalodata **0.3** (of ≤4.2). **Cash: $0.** **Remaining balances:** Kalodata **12.4** credits; Lovable pilot headroom ~8.8 (of the 12 cap, unused). GOLD **11/22 preserved** — no unit closed on partial evidence (AWD.01 remains a net-new OPEN unit; subscriber acceptance + full-pilot-completion + commercial-cost pending). Package 5 outstanding, Package 6, PIA.01–11, service extensions tracked. Repo: `mig_455` + this section (commit below).

### Outstanding blockers / remaining
1. **Authenticated subscriber browser acceptance (C)** — founder runs the 9-area sequence as the QA subscriber (desktop+mobile capture), or provides QA access securely.
2. **Full 14-day pilot completion** — auto-runs daily to 2026-12-25 (≤4.2 cr); no action needed; monitor.
3. **Commercial $/credit rate** — supply the Kalodata plan invoice rate to convert 0.3 cr/day into $ operating cost.

# §AWD.01-CA — Pre-launch Commercial Acceptance & AWD.01 Closeout (2026-12-12)

Non-chargeable reconciliation + preparation. Continues from 212fd02 / FE 9502adfb / Build Evidence row 543. Accepts the completed technical implementation + first Kalodata cycle (not repeated). **$0 cash · 0 Lovable · no provider purchases · no new markets · no pilot-budget increase.**

## A — Autonomous discovery operational validation (pilot preserved; not re-triggered)
Pilot preserved exactly: GB/US/DE, 1 page/market/day, **4.2-credit ceiling unchanged**, no markets added. Verified cycle 1 against the evidence ledger (no manual re-trigger; the daily cron's first auto-fire is 2026-12-13 02:23 UTC; `cron.job_run_details` last_run = null, so no duplicate):
| Ledger check | Cycle-1 result |
|---|---|
| Actual provider consumption | **0.3 credit** (free-broker balance 12.7 → 12.4); matches est |
| Successful / failed acquisitions | 3/3 dispatches HTTP 200; 0 failed; `provider_call_ledger` 3 budget_consume rows (honest `dispatch_proven=false` = budget event) |
| Net-new vs duplicate | 24 persisted: DE 10 (fresh market, full page), GB 6 + US 8 (fewer = dedup vs existing catalogue via `discovery_dispatch_suppression`) |
| Country isolation | per-market persistence DE/GB/US distinct; per-market atomic budgets |
| Durable catalogue persistence | 24 rows in `commerce_products` (Explorer-visible; no auto-publish to `platform_catalogue`) |
| Evidence freshness | `observed_at`/`created_at` dated today; FE Freshness chips |
| Automatic stopping controls | expiry 2026-12-25; hard 4.2-cr ceiling (mig_455); 50% floor (6.35); emergency stop; once-per-day guard — all armed, verified by dry-run earlier |
**Pre-launch operational assessment (before 18 Dec, pilot NOT prematurely declared complete):** monitor daily via `provider_call_ledger` (KALODATA) + `kalodata_pilot_state.est_credits_spent` + a free `kalodata-credit-balance` read. Expected trajectory: ~0.3 cr/day → day-14 cumulative ≈ 4.2 cr (ceiling); balance ≈ 8.5 remaining. Pilot auto-stops at the earlier of 2026-12-25 or 4.2 cr. **Full 14-day completion = IN PROGRESS (day 1).**

## B — Authenticated subscriber browser acceptance (founder-executed; QA *subscriber*, not founder)
**Commercial domain verified:** www.strateloq.com serves the Strateloq production app (HTTP 200, `<title>Strateloq — Global Intelligence for What's Next</title>`); its entry bundle `/assets/index-DJvRXld_.js` **contains the identity-badge literals** ("Category research", "Independently verified exact", "Supplier-native verified", "Unclassified") — **the badge is live on www.strateloq.com, not merely the Lovable domain.** Base URL for all steps: **https://www.strateloq.com**. Sign in with the existing authorized **QA subscriber** account via the standard /auth flow (real session; no simulated auth, no password/session changes). The founder account may confirm founder-only visibility but must NOT stand in for subscriber acceptance (esp. step 8).

| # | Area | URL | Action | Expected result | Evidence |
|---|---|---|---|---|---|
| 0 | Sign in | /auth | Log in as QA subscriber (standard flow) | Authenticated session; lands on /workspace | — |
| 1 | Latest country-specific discoveries | /workspace then /workspace/discovery | Load the page (do not refresh) | Latest stored discoveries render on load, with "as of" freshness; **no provider call fired on load** (Network tab shows no discovery/provider dispatch) | Desktop screenshot + Network panel |
| 2 | Product identity classification | /workspace/discovery → open a product → Product Intelligence | Read the identity badge + hover/tap tooltip | Badge present; **green only for "Independently verified exact"**; amber for supplier-native/category/comparable/generic (none say "exact"); "Unclassified" if none | Screenshot of badge + tooltip |
| 3 | Demand & competitor evidence | same Product Intelligence panel | Read demand + competitor sections | Demand = buyer-intent / ESTIMATED search interest (not sales), country-specific; competitor shown as advertiser competition or NOT_OBSERVED/UNKNOWN where absent | Screenshot |
| 4 | Compare Countries | /workspace/product-markets/<productId> (or the "Compare countries" link on the card) | Open for a product with ≥2 markets | Per-country rows with honest ANALYSIS_REQUIRED / WATCH / economics UNKNOWN; isolation note "evidence never transferred across markets"; one country's evidence never shown for another | Screenshot |
| 5 | Supplier & profitability truthfulness | Product Intelligence panel | Read supplier + profitability | Supplier Unknown / supplier-native distinct from independently-verified; **PROFITABILITY_UNKNOWN** where unverified; no fabricated margin/net-profit | Screenshot |
| 6 | Save & monitoring | product → Save; then /workspace/saved; then /workspace/monitoring | Save a product, open Saved, open Monitoring | Product appears in Saved; Monitoring shows state + truthful freshness | Screenshots (3) |
| 7 | Manual refresh & credit controls | product or saved item → Refresh | Trigger a manual refresh | Entitlement/credit quote shown; fresh-cached → no charge; stale → metered against allowance; ALLOWANCE_BLOCKED when exhausted | Screenshot of refresh modal/quote |
| 8 | Founder-only restrictions (as subscriber) | /workspace/creative, /workspace/my-campaigns, /workspace/store | Try to reach each as the subscriber | **No access / not shown / denied** (no stores, campaigns, Creative Studio, Create-Ad entry points for a non-founder subscriber) | Screenshot showing absence/denial |
| 9 | Desktop & mobile usability | repeat 2, 4, 6 at phone width | Use browser responsive/device mode | No horizontal scroll; controls reachable; badge wraps onto its own line | Mobile screenshots |
Backend behaviours for all nine are already verified this session; this sequence captures the **live signed-in subscriber evidence** that only a real authorized session can produce.

## C — Package 5 commercial validation reconciliation (reuse-only; honest verified-vs-UNKNOWN)
Reconciled against the richest customer-eligible product (cool-mist humidifier `cda3f71a`, US) via `fn_product_decision_customer` over EXISTING DataForSEO/Kalodata/PricesAPI/CJ evidence — no new chargeable calls; nothing unknown converted to verified:
| Priority area | Current verified state | Honest status |
|---|---|---|
| Country-specific demand | `buyer_intent` US 35 **OBSERVED** (IE/DE/GB also persisted, country-isolated) | **VERIFIED (present)** |
| Distinct seller observations | `marketplace_validation` NOT_OBSERVED | **UNKNOWN** (no distinct-seller evidence for this product/market) |
| Comparable vs exact-product pricing | `local_price.source_class` UNKNOWN; PricesAPI gives comparable references for covered products, not exact-product price here | **COMPARABLE where present; exact UNKNOWN** |
| Seller saturation | `no_verified_excessive_saturation`=true but competition_risk UNKNOWN | **UNKNOWN (never treated as LOW)** |
| Independent product identity | `exact_identity` gate=false (badge: GENERIC_PRODUCT_SPECIFICATION) | **NOT independently-verified-exact (honest)** |
| Verified supplier matching | `SUPPLIER_EXECUTION_INSUFFICIENT`, BLOCKED_NO_BINDING | **NOT verified (no binding)** |
| Evidence-backed net profitability | `PROFITABILITY_UNKNOWN`, NO_SUPPLIER_BINDING, is_net_profit=false | **UNKNOWN (fail-closed)** |
| Actual subscriber research journey | readers/engine verified country-isolated + honest; live sighting = §B | **mechanism VERIFIED; live capture pending §B** |
**Finding:** the engine correctly represents every area (verified where evidence exists, UNKNOWN otherwise) and **never converts unknown → verified** — this is GOLD-grade behaviour and is preserved. The outstanding Package-5 item is that **no single customer-eligible product yet has the full 8-gate HIGH_POTENTIAL evidence chain genuinely satisfied** (humidifier fails 5 gates: identity/competitor/supplier/profit/margin). Closing that requires further **authorized** provider acquisition (not done here). **No GOLD closed on partial evidence.** Package 5 remains OUTSTANDING (as tracked).

## D — Commercial operating-cost model (measured / prepaid-credit / unknown-rate separated)
**Measured unit costs:** Kalodata Product Rank **0.1 credit/page** (confirmed: cycle-1 3 pages = 0.3 cr, balance 12.7→12.4); Kalodata Product Detail enrichment **0.1 credit/request** (not used in pilot; on-demand); DataForSEO Search-Volume **$0.09/keyword-market cash** (founder-curated, authorized only); PricesAPI within fixed trial (no per-call cash during trial).
| Cost lane | Measured rate | Billing | Per-subscriber? |
|---|---|---|---|
| Shared daily discovery (pilot) | 0.3 cr/day (3 pages GB/US/DE) ≈ 9 cr/mo | prepaid Kalodata credits | **SHARED** across all subscribers |
| Research enrichment (Kalodata Detail) | 0.1 cr/request | prepaid Kalodata credits | per request (on-demand, allowance-gated) |
| Monitoring (saved-products sweep) | $0 provider (reuse/stored); dispatch only if governed | — | shared sweep |
| Subscriber manual refresh | reuse within 168h = **$0 / no provider call**; stale → lane cost (DataForSEO $0.09/kw-mkt, Kalodata cr, CJ free-quota), metered vs plan `research_actions` | mixed | per subscriber, allowance-capped |
| DataForSEO demand | $0.09/kw-market | cash (authorized) | founder-curated → SHARED |
**Per-subscriber cost at volume (credits; $ where known):** shared discovery amortizes — 0.3 cr/day ÷ N subscribers = **10 subs → 0.03 cr/sub/day; 100 → 0.003; 1000 → 0.0003**. Marginal per-subscriber cost ≈ their stale manual refreshes + enrichment, which the 168h reuse cache + plan allowance bound toward near-zero. **UNKNOWN commercial rate (do NOT invent):** Kalodata **$/credit** = the founder's Kalodata plan invoice rate, **not in records** → the $ value of Kalodata credit consumption is UNKNOWN until supplied. With it, $ operating cost = (credits consumed) × ($/credit).

## E — Tracker reconciliation & launch readiness
GOLD **11/22 preserved** — no unit closed on partial evidence. AWD.01 technical implementation + first discovery cycle **ACCEPTED**; remaining AWD.01 items are activation-lifecycle + commercial, tracked without duplication (Build Evidence 540–544). Package 6, PIA.01–11, service extensions remain tracked.
**Launch-critical blockers (research-only launch):**
1. **Authenticated subscriber browser acceptance** (§B) — founder runs the 9-area sequence as the QA subscriber; this is the one true gate for commercial acceptance sign-off.
**Ongoing (not launch-blocking):**
2. **Kalodata 14-day pilot** — auto-runs to 2026-12-25 (≤4.2 cr); monitor only.
3. **Package 5 full commercial validation** — a fully-evidenced HIGH_POTENTIAL product; needs further authorized acquisition; the research-only launch does NOT depend on any single product being HIGH_POTENTIAL (the honest verified-vs-UNKNOWN engine IS the product).
**Optional enhancements:** supply Kalodata $/credit rate (for §D $ costing); raise `pg_net.ttl` 6h→24h; delete inert `dfs-hdr-diag`.
**Credits to date:** Lovable 3.2 (of ≤12); Kalodata 0.3 (of ≤4.2); cash $0. Balances: Kalodata 12.4; Lovable cap headroom unused.

# §P5C — Package 5 Commercial Evidence Completion & Subscriber Acceptance (2026-12-12)

Continues 5fc2934 / FE 9502adfb / Build Evidence 544. **$0 cash · 0 Lovable · 0 provider purchases · no new integrations/subscriptions/credit purchases · no pilot-budget increase · no new markets.** Safety verified live: `discovery_orchestration_control` emergency_stop=false, cj_live_calls_enabled=false, brightdata_live_calls_enabled=false; CJ/Bright Data budgets CLOSED; Kalodata pilot active (0.3/4.2). GOLD **11/22 preserved — nothing closed on partial evidence.**

## §1 Scope correction (supersedes §AWD.01-CA §E framing)
Two prior framings are **withdrawn** per founder direction: (a) there is **no authorized downgrade to a "research-only" launch** that excludes supplier matching + evidence-backed profitability — the **original GOLD criteria and full commercial objectives stand**; (b) authenticated subscriber acceptance is **not the only** outstanding commercial-acceptance requirement — **commercial-evidence acceptance** (a fully-evidenced product chain) is a separate, still-outstanding requirement. Both are reflected below and in the tracker.

## §2 Market-evidence reconciliation — PricesAPI seller evidence IS present and consumed (corrects §AWD.01-CA §C)
The prior "distinct sellers UNKNOWN" was about the *decision* reader's eBay `MARKETPLACE_ACTIVITY` signal (exact-product) and **omitted the COMPARABLE seller evidence**, which is genuinely stored, classified, and consumed. Confirmed in `market_price_observations` + `product_market_competitors` (founder-tenant), humidifier `cda3f71a`:
| Market | Comparable products | Distinct sellers | Offers | Comparable price band | Class |
|---|---|---|---|---|---|
| US | 2 | **14** | 14 | $39.99–49.99 (median 44.99) | COMPARABLE_RETAIL_PRICING_PRICESAPI_DERIVED, is_exact=false |
| GB | 3 | **13** | 20 | £37.93–59.99 (median 42.00) | COMPARABLE_RETAIL_PRICING_PRICESAPI_DERIVED, is_exact=false |

**Consumed by the customer reader** `fn_pricesapi_research_read` (auth+entitlement gated; tenant+product+country scoped; owner-gated for the seller/offer counts — correct isolation for founder-owned research products) and **wired to the FE** via `src/lib/business-discovery/pricesapi-research-contract.ts` ("comparable retail pricing reads only fn_pricesapi_research_read"). The reader separates all evidence types honestly: `comparable_products / distinct_sellers / offers / comparable_price_min|median|max` populated; `exact_product_sellers / exact_product_offers` = UNKNOWN unless authoritative exact identity observed; `saturation` = UNKNOWN with the note *"comparable retail competition alone does not establish overall market saturation."* **Eight-type distinction (authoritative mapping):**
1. **Keyword search demand** → `commerce_signals SEARCH_DEMAND` (DataForSEO/Google-Ads), ESTIMATED search interest — **OBSERVED** (humidifier US band present, country-isolated).
2. **Exact-product demand** → not separately measured → **UNKNOWN** (demand is keyword/category level, honestly labelled).
3. **Advertiser competition** → `advertiser_competition` / `competition_index` (Google-Ads) — stored as advertiser signal, **never** relabelled as seller saturation.
4. **Comparable seller observations** → PricesAPI `distinct_seller_count` (US 14 / GB 13) — **OBSERVED (comparable, deduped within one snapshot; per-product counts not summed).**
5. **Exact-product seller observations** → **NOT_OBSERVED** (no exact-product listing census).
6. **Seller saturation** → **UNKNOWN** (never inferred LOW from comparable counts).
7. **Comparable pricing** → `product_market_competitors COMPARABLE_PRODUCT_PRICE` + observation price band — **OBSERVED.**
8. **Exact-product pricing** → `EXACT_PRODUCT_PRICE` — **UNKNOWN** unless authoritative exact identity observed.
All available authorized evidence is correctly consumed; nothing unknown is converted to verified.

## §3 Strongest commercial candidates (evidence-completeness ranking across the whole catalogue)
Ranked by breadth of stored country-isolated evidence (signal types × markets × comparable/pricesapi coverage). The candidates closest to the full chain are **generic, multi-market** products:
| Rank | Product (generic) | Signal types | Markets w/ signals | PricesAPI obs | Competitor rows / markets | Gap to full chain |
|---|---|---|---|---|---|---|
| 1 | over door shoe organizer `efca8b59` | ADV+COMMUNITY+MARKET+DEMAND (4) | 8 | 0 | 419 / 7 | identity(generic), supplier binding, profitability, PricesAPI |
| 2 | **cool mist humidifier `cda3f71a`** | ADV+MARKET+DEMAND (3) | 7 | **2 (GB,US)** | 456 / 5 | identity(generic), supplier binding, profitability |
| 3 | red light therapy led mask `275266ba` | 4 | 5 | 1 (US) | 380 / 5 | identity, supplier binding, profitability |
| 4 | digital picture frame `256eb5cb` | 4 | 5 | 1 (US) | 283 / 5 | identity, supplier binding, profitability (CJ stocks genuine frames but market candidate name-only → no bind) |
| 5 | kids nightlight projector `e453eed4` | 4 | 8 | 0 | 260 / 5 | identity, supplier binding (CJ AMBIGUOUS candidate), profitability |

**24 first-cycle Kalodata candidates (DE10/GB6/US8):** TikTok-Shop listings, **overwhelmingly BRANDED** (More Nutrition, Ninja, Nintendo Switch 2, Shark, NYX, North Face, Apple/iPad, Au Vodka, Bluey…) → **not eligible as generic sourcing candidates** (branded-excluded, founder-only). The few generic ones (e.g. dog-toy flying-saucer `US`, drawstring trash bags `US`) currently carry only a single TikTok-Shop social+price observation → **early-stage, far from the full chain.** **Market-relative rule preserved:** a product's competition/opportunity is evaluated per country (humidifier: 14 comparable sellers US vs 13 GB are distinct market contexts); a product saturated in one market may remain an opportunity in another.

## §4 Supplier & profitability outcomes (reuse-only; $0; honest)
Reused every stored CJ/PricesAPI/DataForSEO/Kalodata record. Binding state across the catalogue: `commerce_concrete_supplier_resolution` 20 real resolutions / **3 bound**; `commerce_cross_supplier_identity` 3 bound / **2 EXACT_VARIANT_VERIFIED**. The three bound products are prior-run CJ items, **none with a complete economics chain**:
| Product | Market | Identity tier | Bound | Variant verified | Economics | Blocker |
|---|---|---|---|---|---|---|
| Leather patch (sofa) `2f6f6101` | GB | EXACT_VARIANT_VERIFIED | yes | yes | **{} empty** | no stock/freight captured; product_form_match=false |
| Macro lens clip `4f6ea36a` | US | EXACT_VARIANT_VERIFIED | yes | yes | **{} empty** | no stock/freight captured |
| Ski mask `56a6af36` | GB | SAME_PRODUCT (not exact) | yes | no | landed **$5.34** (cost $1.83 + GB freight $3.51) | **OUT_OF_STOCK** (CJ 0 / factory 5299); variant unverified |
The **evidence-rich** candidates (§3) have **no bound supplier** (humidifier GB = CONCRETE_RESOLVED-unbound; projector GB = CONCRETE_PRODUCT_AMBIGUOUS, candidate CJ `2608250310481611400`/CJYD3093228, unbound). **Conclusion: no single product closes the full commercial chain** (exact identity + in-stock + freight + landed + ≥20–30% net margin). **PROFITABILITY_UNKNOWN stands for all** — honest, not a want of the engine (which runs end-to-end and fails closed), but of a bound in-stock exact variant. No forced generic-name matches; no fabricated availability/cost/margin.

**Consolidated itemized acquisition plan (the genuinely-necessary paid work; NOT executed — awaiting explicit authorization):** target the strongest generic candidate **cool mist humidifier (US)** to produce the first fully-evidenced chain.
| # | Provider · endpoint | Product · country | Calls | Expected consumption | Evidence gap addressed | GOLD contribution |
|---|---|---|---|---|---|---|
| 1 | CJ `product/list` (cj-execute) | humidifier · US | 1 | 0 cash (free quota) | authoritative supplier candidates for the generic | GPD.16 input |
| 2 | CJ `product/query` on best PID | humidifier · US | 1 | 0 cash (free quota) | exact identity/variant → strict engine bind-or-refuse | GPD.16 (bind only if engine accepts) |
| 3 | CJ `stock/queryByVid` + server freight | humidifier · US | 2 | 0 cash (free quota) | in-stock + freight → landed cost | GPD.17 profitability input |
| 4 | PricesAPI exact-product observation | humidifier · US | 1 | within existing trial/plan | exact-product sellers + exact pricing (vs comparable) | types 5 & 8 → OBSERVED |
| 5 | DataForSEO demand | — | 0 | $0 | already present (US demand OBSERVED) | — |
**Total new cash: $0** (CJ free quota ≤4 calls; PricesAPI within trial). Only CJ master switch re-enable + a bounded US CJ budget is needed, then restore OFF. Bind only if the strict identity engine accepts (no comparable substitution). If it refuses, Supplier Unknown + PROFITABILITY_UNKNOWN stay honest.

## §5 Authenticated subscriber browser acceptance — Claude-owned; harness live; one founder credential outstanding
Built a real Playwright acceptance harness (`acceptance_harness.cjs`) that drives **https://www.strateloq.com** through the standard `/auth` email+password flow (no simulated auth, no password reset, no token export) and runs all nine areas (desktop deviceScaleFactor 2 + iPhone-13 mobile), capturing screenshots, Network provider-call counts, and console errors. **Executed the unauthenticated baseline live (PASS):**
| Area 1 (route-guard, signed-out) | Result |
|---|---|
| `/workspace` → redirect | **PASS** → `/auth?next=/workspace` |
| `/workspace/creative`, `/workspace/my-campaigns`, `/workspace/store` | **PASS** — all redirect to `/auth` when signed out |
| Supported auth methods on `/auth` | email+password only (Google "coming soon"; no magic-link/OTP) |

**The nine authenticated areas = BLOCKED_NO_CREDENTIAL (single external dependency).** Exhausted every legitimate credential source: Vault (no UI password), Supabase edge secrets (not readable; none is a UI password), tracker Sheet (no credentials/QA tab), Google Drive (no QA/credential doc), prior reconciliation docs (explicitly: *"this session cannot obtain a founder user JWT — no founder password/session"*). Because the only supported method is email+password and password-reset/token-minting are forbidden, the harness genuinely requires the **one founder action §5A anticipates**: a QA **subscriber** credential (recommended account `support+demo@globalintelligenceactions.com` "Pulse Demo", or a founder-designated QA subscriber). On receipt it is used only transiently (env var → automated login; never written to disk/repo/tracker), and the full 9-area run completes autonomously. Backend behaviour for all nine is already verified; this captures the live signed-in evidence that only a real session can produce. **Backend/JS-string/simulated auth explicitly do NOT count** — hence BLOCKED, not PASS.

## §6 Commercial operating-cost model — corrects "near-zero marginal cost" (measured / prepaid / assumption / unknown separated)
The earlier "near-zero" framing is **corrected**: total operating cost is **not** near-zero. There is a real **fixed shared floor** (daily discovery credits + DataForSEO curation + a PricesAPI plan + infra) that exists regardless of subscriber count, plus **per-subscriber variable** cost that is bounded (168h reuse cache + plan allowance) but **grows with engaged subscribers** and is not free.
**Measured:** Kalodata Rank **0.1 cr/page**, Detail **0.1 cr/request**; DataForSEO **$0.09/keyword-market** (cash); CJ free quota **1000 req/endpoint/day = $0** within quota. **Prepaid/subscription (assumption):** PricesAPI recommended **$49/mo** plan (per PA.12); Kalodata credit pack (prepaid). **AI processing:** subscriber research engine is **deterministic SQL (no per-request LLM) → $0**; AI generation (Gemini) is **founder-only Creative Studio**, excluded from subscriber cost. **UNKNOWN (not invented):** Kalodata **$/credit** (founder's plan invoice rate — not in records); Bright Data (account not funded); exact Supabase/Lovable/domain invoice (infra).
| Cost lane | Basis | Type |
|---|---|---|
| Shared daily discovery | 0.3 cr/day ≈ 9 cr/mo | prepaid Kalodata (shared) |
| DataForSEO demand curation | ~25 kw-mkt/mo × $0.09 ≈ **$2.25/mo** (ASSUMPTION: 5 products × 5 markets) | cash (shared) |
| PricesAPI plan | ~$49/mo if adopted | prepaid subscription (shared) |
| Infra/storage | Supabase + Lovable + domain, fixed floor; steps up ~500–1000 subs | UNKNOWN exact (ASSUMPTION ~$25–75/mo at launch) |
| Monitoring sweeps | reuse/stored → ~$0 provider | shared |
| Subscriber manual research | reuse <168h = $0; stale → 0.1 cr or $0.09/kw-mkt, allowance-capped | variable per subscriber |
| AI processing (subscriber) | deterministic SQL | $0 |
**Monthly cost at scale** (ASSUMPTION: each paying sub makes ~10 research actions/mo, ~30% cache-miss = ~3 provider-billed, ≈0.3 cr + ≈$0.27/sub/mo variable; Kalodata $/credit UNKNOWN so credit totals shown, cash where known):
| Subs | Fixed shared (cash known) | + Kalodata credits (shared 9/mo + variable 0.3/sub) | Variable cash (DataForSEO stale) | Total cash known (ex-Kalodata-$, ex-infra-exact) | Per-sub cash |
|---|---|---|---|---|---|
| 10 | ~$51.25 ($49 PA + $2.25 DFS) + infra | 9 + 3 = **12 cr/mo** | ~$2.70 | **~$54 + infra** | ~$5.40 |
| 50 | ~$51.25 + infra | 9 + 15 = **24 cr/mo** | ~$13.50 | **~$65 + infra** | ~$1.30 |
| 100 | ~$51.25 + infra | 9 + 30 = **39 cr/mo** | ~$27 | **~$78 + infra** | ~$0.78 |
| 500 | ~$51.25 + infra(step-up) | 9 + 150 = **159 cr/mo** | ~$135 | **~$186 + infra** | ~$0.37 |
| 1000 | ~$51.25 + infra(step-up) | 9 + 300 = **309 cr/mo** | ~$270 | **~$321 + infra** | ~$0.64* |
Per-sub cost **falls with scale** (fixed floor amortizes) but **never reaches zero**; total **rises** with engaged subscribers; (*)1000-row per-sub reflects infra step-up assumption. **To finalise $ figures the founder supplies: Kalodata $/credit, the chosen PricesAPI plan, and the Supabase/Lovable/domain invoice.**

## §7 Autonomous pilot preservation + pre-launch operational assessment
Pilot untouched: GB/US/DE, 1 page/market/day, 4.2-cr ceiling, no markets added, **not manually re-triggered.** Verified against the ledger: KALODATA budgets DE/GB/US each **1/1 consumed = 0.3 cr** (balance 12.7→12.4); first-cycle **24 products DE10/GB6/US8** persisted, country-isolated, durable, dated today; auto-stop armed (expiry 2026-12-25, 4.2 ceiling, 50% floor, once-per-day guard). Daily cron `awd-kalodata-daily-acquisition` (02:23 UTC) is active with **no run in `cron.job_run_details`** → **no duplicate acquisition**; first auto-fire 2026-12-13 02:23 UTC. Ingest-drain cron healthy (succeeded every 5 min). **Full 14-day pilot = IN PROGRESS (day 1); NOT declared complete.** Monitor daily via `provider_call_ledger`/`kalodata_pilot_state` + free balance read; expected ~0.3 cr/day → ~4.2 cr by day 14.

## §8 Tracker reconciliation & launch readiness (7 distinct states; original GOLD preserved)
No duplication; GOLD **11/22 unchanged**; 18 supported markets + country isolation preserved; 5-market validation remains sufficient to prove the system. Package 6, PIA.01–11, service extensions pinned (not started).
| Dimension | State |
|---|---|
| Technical implementation | **COMPLETE** (discovery, identity badge, readers, pilot infra, metering, isolation) |
| Production deployment | **VERIFIED** (www.strateloq.com serves app + badge; route-guards enforced) |
| Authenticated subscriber acceptance | **OUTSTANDING — harness ready; blocked on one QA credential** (external dependency) |
| Commercial-evidence acceptance (original GOLD) | **OUTSTANDING** — no product yet closes the full chain; needs authorized acquisition (§4 plan) |
| External dependencies | QA credential (§5); authorized CJ/PricesAPI acquisition (§4); Kalodata $/credit + PricesAPI plan + infra invoice (§6) |
| Ongoing operational monitoring | Kalodata 14-day pilot (day 1→25 Dec); saved-product monitoring; ingest-drain |
| Optional enhancements | pg_net.ttl 6h→24h; delete inert `dfs-hdr-diag` |
**Launch-critical blockers:** (1) authenticated subscriber acceptance (§5), (2) commercial-evidence acceptance — a fully-evidenced product chain (§4). Both must clear for full commercial GOLD; neither is downgraded.

# §P5C-EXEC — Package 5 Targeted Commercial Evidence & Subscriber Acceptance Closeout (2026-12-12)

Continues b20968c / Build Evidence 545. **Founder-authorized bounded acquisition executed. $0 cash · 0 Lovable · 0 provider purchases · prepaid/free-quota only · GOLD 11/22 preserved.** CJ master switch restored OFF; budget closed.

## §1 Authorized bounded acquisition — EXECUTED ($0; 3/≤4 CJ calls; PricesAPI preserved)
**Selection (before dispatch):** inspected the evidence-rich candidates and the two exact-variant-"bound" products. Both bound products (leather patch, macro lens) carry **contradictory legacy identity evidence** (`identity_tier=EXACT_VARIANT_VERIFIED` but evidence `claim=Insufficient`, `product_form_match=false`, class STRONG_SAME_PRODUCT) → NOT genuine exact matches. Macro lens has **zero** stored market signals; the leather patch (CJ `2608261145001630400`) has **US** demand+marketplace signals → selected **leather patch, US** as most likely to complete a chain without forcing identity. (Humidifier not selected: no supplier bind and a prior GB bind probe found a categorically-different product — forcing it is forbidden.)
**Governed execution** via `fn_cj_execute_dispatch` (founder-gated; CJ free quota, $0 cash; pointsInfo total 50000 / usedToday 80 / remaining 50000):
| CJ call | Result |
|---|---|
| product.query (1) | 20-variant catalog ingested; shipping lines ["CN","CN_US"]; cost $0.95; bound vid `2608261145001631600` (Black-50X68CM, 730g) |
| stock.query_by_vid (1) | CJ warehouse **0**, **factory 8631** → FACTORY_REPLENISHABLE_ONLY |
| freight.calculate US (1) | **$25.53** (CJPacket Ordinary **Over Length**), 7–11 days, CN→US |
**Verified economics:** landed = $0.95 + $25.53 = **$26.48/unit** (fresh); the decision engine, reading a prior freight observation ($23.91, 2026-09-01), shows landed **$24.86** — both **freight-dominated** (bulky 50×68cm patch). **Verdict (engine, honest): AVOID** — `economics_state=NEGATIVE`, `execution_gate=SUPPLIER_EXECUTION_FAIL`, opportunity 45; demand OBSERVED (buyer-intent 82/HIGH), marketplace OBSERVED (24 eBay $4.99–130), advertising SOURCE_UNSUPPORTED, competition UNKNOWN, `profitability=PROFITABILITY_UNKNOWN` (NO_SUPPLIER_BINDING, fail-closed). **Approved threshold used** (after-ad contribution-margin target 0.20 / strong 0.30, BE363 — the existing configured threshold, NOT an arbitrary 20–30%). **PricesAPI call NOT spent:** no clean one-off research path (acquisition runs only through the monitoring-trial tick on the assigned set); verdict already decisively UNVIABLE from verified freight; pricing kept an explicit honest gap → trial allowance preserved.
**Claim-safety data correction (truthfulness):** both legacy `EXACT_VARIANT_VERIFIED` overclaims (leather patch + macro lens) **downgraded to `SAME_PRODUCT_IDENTITY` / variant_verified=false** (own evidence said insufficient) — prevents a false green "independently verified exact" badge. Non-destructive (evidence + provenance preserved).

## §2 Autonomous discovery relevance — determination + safe default-OFF correction (mig_456)
First cycle was branded-dominated because `fn_kalodata_discovery_request` builds a **category-agnostic** Product Rank request (`sort=revenue_growth_rate DESC` + `launch_date<30` → top-growth branded TikTok-Shop hits). Capability determination:
- **Generic/sourceable + emerging + demand prioritization:** the Kalodata Product Rank endpoint **supports a category filter** (unused) and already sorts by emerging-growth. A validated generic-category bias would improve relevance — but an **unvalidated** category param must not hit the live paid daily pilot (risk of a wasted page). 
- **Brand exclusion:** NOT a native Kalodata filter → enforced post-ingest. The subscriber **shared catalogue is ownership-gated** (`fn_stamp_commerce_visibility`: GLOBAL_SAFE only for the global tenant) → branded pilot candidates (founder-owned, TENANT_PRIVATE) **never auto-reach subscribers**. So branded products are already NOT surfaced as generic sourcing opportunities; brand/generic eligibility belongs at the (currently manual, gated) promotion step.
- **Resolvable specs / supplier availability:** evaluated post-fetch by the existing eligibility + supplier-sourceable gates.
**Safe non-chargeable correction (mig_456):** added `discovery_provider_market_config.kalodata_request_overrides` (jsonb, nullable) merged into the request body; **NULL ⇒ byte-for-byte unchanged** (verified: GB request_body identical, `relevance_overrides_applied=false`). The founder sets VALIDATED Kalodata params only (e.g. a generic-sourceable category id) to enable the bias — no credit spend, no schedule/markets/ceiling change, reversible. Pilot schedule/markets/ceiling untouched; no Kalodata credits consumed to test.

## §3 Secure subscriber authentication — determination (reused acceptance_harness.cjs; no new harness)
`list_computer_folders` is **empty** → no computer is attached or shareable via Remote Control, and the Playwright harness is **headless** in this cloud container. Therefore **a secure interactive browser the founder can type into and Claude then operates is NOT available in the current session** (no attached machine; no interactive surface). Supported secure alternatives (password never in chat; no auth-record manipulation; founder account not a substitute):
1. **Preferred — attach a computer:** founder opens the Claude desktop app → Settings → Claude Code → **Remote Control**, shares a folder/session, and signs into Strateloq as the QA subscriber in a browser tab there; Claude then drives that authenticated tab via the browser tools (built-in / Claude-in-Chrome) to run the 9 areas. The credential stays on the founder's machine.
2. **Fallback — environment secret:** founder sets `STRATELOQ_QA_EMAIL` / `STRATELOQ_QA_PASSWORD` as environment variables on this cloud environment (the harness already reads them); acceptable for the low-sensitivity demo account (note: env values are shown in the environment's approval UI).
The 9-area harness remains ready; execution is unblocked the moment either path is established. (Backend/JS-string/simulated auth do not count — area status stays BLOCKED until a real session exists.)

## §4 Shared-catalogue intelligence — verified; isolation correct; no RLS change
The subscriber shared catalogue = **2 GLOBAL_SAFE products** (the leather patch + macro lens, global-tenant-owned). Projection is **ownership-based** (`fn_stamp_commerce_visibility`): GLOBAL_SAFE iff `user_id = fn_global_intelligence_uid()`, else TENANT_PRIVATE. All 394 founder research products (humidifier, mask, frame, projector, the 24 pilot candidates) are **TENANT_PRIVATE** → correctly isolated; the founder's PricesAPI comparable seller evidence is **not leaked** to subscribers (the `v_owns` gate + TENANT_PRIVATE are correct, not a defect). Shared-catalogue readers (`get_global_market_intelligence`, `fn_resolve_product_gallery/_image`) expose only commercially-permitted derived intelligence for GLOBAL_SAFE rows. **No defect requiring an RLS/projection change; no RLS weakened.** The honest gap: the shared catalogue is **sparse (2 products)** because the pilot deliberately does **not** auto-publish — enriching it requires a **founder-gated promotion** of eligible generic candidates from TENANT_PRIVATE to the global tenant (where brand/generic eligibility should be enforced). That promotion step is the deliberate next commercial action, not a bug.

## §5 Commercial profitability & acceptance — honest 9-dimension separation (leather patch US)
| Dimension | State |
|---|---|
| Independently verified product identity | **NO** (corrected from overclaim; cross-source exact-variant not established) |
| Supplier-native exact-variant identity | **SAME_PRODUCT** (variant_verified=false) |
| Country-specific demand | **OBSERVED** (buyer-intent 82 / HIGH, US) |
| Comparable & exact-product pricing | **UNKNOWN** (PricesAPI not spent; verdict already determined) |
| Seller observations & saturation | marketplace **OBSERVED** (24 eBay listings $4.99–130); saturation **UNKNOWN** |
| Supplier stock | **OBSERVED** — CJ 0 / factory 8631 (FACTORY_REPLENISHABLE_ONLY) |
| Supplier freight | **OBSERVED** — $25.53 (US, CJPacket Ordinary Over Length, 7–11d) |
| Landed cost | **OBSERVED** — $26.48 (fresh) / $24.86 (engine, prior obs) |
| Advertising & other selling costs | advertising **SOURCE_UNSUPPORTED** (UNKNOWN) |
| Evidence-backed net profitability | **NEGATIVE economics → AVOID**; profitability gate PROFITABILITY_UNKNOWN (fail-closed) |
**Strongest achievable commercial chain today = the leather patch, and it is an honest AVOID** (freight-dominated economics). This is a genuine, fully-evidenced NEGATIVE: the pipeline completes the economics end-to-end and fails closed truthfully. UI truthfulness ≠ commercial acceptance — correctly, no gate is accepted on this.

## §6 Operating-cost reconciliation — assumptions + math (measured vs assumed, explicit)
The earlier Kalodata-credit figures (10→**12**, 50→**24**, 100→**39**, 500→**159**, 1000→**309** cr/mo) decompose as **shared fixed + per-subscriber variable**:
- **Shared daily discovery (FIXED, independent of sub count):** MEASURED rate 0.1 cr/page (cycle-1 proof) × 3 pages/day (GB/US/DE) = 0.3 cr/day × 30 = **9 cr/mo**. *(Measured rate; assumes the pilot's 3-page/day cadence continues.)*
- **Per-subscriber research (VARIABLE):** enrichment via Kalodata Product Detail = MEASURED **0.1 cr/request**; usage is an **ASSUMPTION** — ~10 research actions/sub/mo × ~30% cache-miss (168h reuse) ≈ **3 billable detail requests/sub/mo = 0.3 cr/sub/mo**.
- **Formula:** monthly Kalodata credits = 9 (shared) + 0.3 × N. → 10→12, 50→24, 100→39, 500→159, 1000→309. **Exact match.**
**Explicit separation (not presented as measured):** shared acquisition **9 cr/mo = measured rate × assumed cadence**; individual subscriber research **0.3 cr/sub/mo = UNVERIFIED usage assumption** (the 10-actions/30%-miss figures are assumptions, not observed telemetry); cache reuse within 168h = **0 billable** (the mechanism that bounds the variable term); enrichment unit = measured 0.1 cr/detail; monitoring (saved-products sweep) = **$0 provider** (reuse/stored, no Kalodata call). **Kalodata $/credit remains UNKNOWN** → these are credit quantities, not dollar operating costs; the $ figure needs the founder's plan invoice rate. The per-subscriber variable is bounded but **not zero**, and total rises with engaged subscribers — the "near-zero marginal" framing stays corrected.

## §P5C-EXEC safeguards & state
CJ master switch **restored OFF** (`cj_live_calls_enabled=false`); CJ budget `0fb26928` **closed** (consumed 3/3); emergency_stop false; Bright Data OFF; Kalodata pilot untouched (GB/US/DE, 0.3/4.2, cron 02:23 UTC, no manual trigger, no duplicate); PricesAPI monitoring trial preserved. Country isolation, founder-only restrictions, Product Asset Lock, billing/membership, invitation-only access, provider rights — all preserved. GOLD **11/22** unchanged (no unit closed on partial/negative evidence). Package 6, PIA.01–11, extensions pinned. Repo mig_456 + doc §P5C-EXEC.

# §P5D — Commercial Catalogue Readiness & Supplier-Led Discovery Completion (2026-12-12)

Continues b376904 / mig_456 / Build Evidence 546. **$0 cash · 0 Lovable · 0 provider purchases · no new integrations/subscriptions · pilot preserved · GOLD 11/22 preserved.**

## §1 Shared-catalogue publication pathway — governed pathway EXISTS; branded gate added (mig_457)
**Two distinct shared surfaces, reconciled:** (a) `commerce_products.visibility` is ownership-stamped (`fn_stamp_commerce_visibility`: GLOBAL_SAFE iff global-tenant-owned) — 2 GLOBAL_SAFE / 394 TENANT_PRIVATE; (b) the **governed subscriber catalogue** is table `platform_catalogue`, written by **`fn_catalogue_publish`** and read by `fn_catalogue_browse`/`_markets`, adopted via `fn_catalogue_adopt`, withdrawn per-product via `fn_catalogue_withdraw`. **`platform_catalogue` currently holds just 1 live product** — the material commercial-readiness gap.
**The intended pathway (reuse-first, governed, per-product, founder-approved):** `fn_catalogue_publish(source_product_id, market, published_by)` gates fail-closed on: market ecommerce-eligible → product exists → **source display-rights cleared** (`catalogue_source_rights.display_derived_cleared`) → writes rights-gated derived evidence (opportunity band/decision/confidence) with `rights_basis=DISPLAY_DERIVED_CLEARED`; images only if `display_cache_images_cleared` + publishable rights present, else `PENDING_AUTHORIZED_MEDIA`. It does **not** bulk-promote and does not move founder-private research wholesale — it publishes derived intelligence per product. Source-rights posture: **KALODATA display_derived + cache_images BOTH cleared** (so pilot generic discoveries' derived evidence + images are permitted); CJ / DataForSEO / BrightData / PricesAPI display_derived cleared (images not); eBay / Meta / TikTok / Reddit / FastMoss / AliExpress NOT cleared.
**Smallest safe correction (mig_457):** `fn_catalogue_publish` previously had **no brand/IP gate** — a branded Kalodata product (source rights cleared) could reach the subscriber catalogue. Added a **fail-closed brand/IP screen** (reuse `fn_is_branded_or_ip_sensitive`) before any write → `BRANDED_OR_IP_BLOCKED`. Verified: Nintendo title → BRANDED_OR_IP (would block); leather patch / mirror → GENERIC_OK (pass); `platform_catalogue` unchanged (nothing published; no bulk-promote). **Residual coverage gap (honest):** the brand screen depends on `commerce_product_brand_registry`, which under-covers — e.g. **"Ninja CRISPi" → GENERIC_OK** (Ninja/Shark/Apple/NYX/North Face not registered). The registry needs a reviewed expansion (observed branded Kalodata candidates: Nintendo, Ninja, Shark, NYX, North Face, Au Vodka, More Nutrition, P.Louise, Apple/MacBook/iPad) before relying on the gate alone; do not bulk-add tokens blind (short tokens like "apple" would false-block generics). **Minimum safe pathway to populate the catalogue:** founder-reviewed, per-product `fn_catalogue_publish` of rights-cleared generic (GENERIC_OK) discoveries with an opportunity decision; products may display honest WATCH / INSUFFICIENT_EVIDENCE bands (not required to be profitable). Isolation preserved; no RLS change.

## §2 Supplier-led discovery — `fn_supplier_backed_scan` exists; two demonstrated gaps
Ran `fn_supplier_backed_scan(300)` (read-only, $0): 300 scanned, 239 pre-filtered survivors (usable image + supplier cost + active sale_status), **39 "market_validated"** (CLOSE_COMPARABLE vs stored eBay demand queries via the canonical identity resolver). **Gap 1 — loose matching:** many CLOSE_COMPARABLE rows are **spurious** (e.g. "Electric EMS Neck Massager" ↔ demand "cordless tire inflator"; "Selfie Stick" ↔ "portable photo printer"), so 39 overstates genuine matches; the genuinely category-aligned subset (projector↔mini-projector, dash-cam↔dash-cam, record-player↔turntable, aroma-diffuser↔diffuser, photo-frame↔wifi-frame, compact-mirror↔makeup-mirror, eye-mask↔sleep-mask) is a smaller real set. **Gap 2 — no weight/dimension prioritization:** the scan filters on image+cost+active+demand but never on weight/dimensions, which is precisely the freight-viability driver that sank the leather patch. The CJ catalogue has a healthy **lightweight pool: 416 active products ≤300 g, 249 ≤150 g** (of 1,060 active-usable / 1,318 total). It does NOT create a duplicate pipeline; recommended safe enhancement (documented, not applied to avoid untested behaviour change): surface `weight_grams` + prioritize lightweight, and tighten CLOSE_COMPARABLE acceptance. **Strongest genuine lightweight, freight-friendly candidates** (active, cheap, low-weight; demand only CLOSE_COMPARABLE so per-product demand not yet firm): Folding Compact Mirror `2096806965319327745` (180 g, $0.58, GB), Salmon Eye Mask `2609041127051631100` (150 g, $1.83, GB), Handheld Nail-Art Strip Light `2609271217511631100` (50 g, $1.72, GB), Ambient-Light Projection Alarm Clock `2609190113211625100` (300 g, $7.29, US). Contrast: Vinyl Record Player `2412170349071602700` (3300 g) — freight-unfriendly like the leather patch.

## §3 Kalodata discovery relevance — determination + validated-config requirement
`fn_kalodata_discovery_request` builds the Product Rank request with `sort=revenue_growth_rate DESC` + `launch_date<30` and **no category filter** (branded-dominated raw pull). The endpoint supports `category`; brand exclusion is not native. Observed generic-friendly TikTok-Shop category names in the data: Mirrors, Face Skin Care Tools, Nail Art Kits, Massage & Relaxation, Kitchen Appliances, Home Audio & Video, Garden/Hand Tools, Camera & Photo Accessories, Furniture/diffusers — vs branded-heavy Gaming/Phones/named-FMCG. **I cannot fetch the official Kalodata Product Rank category-id list** (`www.kalodata.com` is not on this environment's network allowlist), and per instruction I will not introduce arbitrary/guessed API params. **Validated-config requirement:** the founder supplies the exact Kalodata `category` param name + identifier(s) for the generic-friendly categories above (from the Kalodata API docs / account category list); these go into the **mig_456** default-OFF `kalodata_request_overrides` per market (NULL today = unchanged). Post-ingest brand control already exists (`fn_is_branded_or_ip_sensitive` + `fn_generic_only_discovery_selftest`); the gate (§1, mig_457) now enforces it at publication. Expected improvement once a validated category is set: the daily single-page pull skews toward generic/sourceable categories, raising the generic candidate share without extra spend, markets or schedule change.

## §4 Commercial-evidence & identity integrity
Leather-patch acquisition accepted as **negative-path validation** (honest AVOID), not a verified positive. **Identity propagation verified:** `commerce_cross_supplier_identity` now has **0 EXACT_VARIANT_VERIFIED** rows (the 2 corrected → SAME_PRODUCT_IDENTITY/variant_verified=false; the only remaining SAME_PRODUCT rows are correctly labelled, not over-claiming); the engine's exact-identity gate reads `commerce_products.identity_basis` (platform_id = resolvable basis, a separate axis), and the customer badge (`awd_identity_class`) is green only for INDEPENDENTLY_VERIFIED_EXACT — so corrected tiers do not surface a false "exact" badge. **No other record carries the specific contradictory pattern** (tier EXACT_VARIANT_VERIFIED + evidence "Insufficient"/form-mismatch). **Cost distinction enforced in records:** product+freight (e.g. leather patch $0.95 + $25.53 = $26.48) is the **landed cost**, which is necessary but NOT sufficient for **evidence-backed net profitability** — net profit additionally requires selling price, platform/payment fees, returns and **advertising cost**, none of which is verified → profitability stays PROFITABILITY_UNKNOWN / after-ad screen (BE363 0.20/0.30). **Minimum targeted acquisition plan for lighter-weight candidates** (use free quota / trial; authorize before dispatch):
| # | Provider · endpoint | Candidate · market | Calls | Consumption | Gap closed |
|---|---|---|---|---|---|
| 1 | DataForSEO Search-Volume | each shortlisted generic (mirror / eye-mask / nail-light / alarm-projector) · US+GB | ≤8 kw-market | ~$0.72 cash (authorized) | firm country-specific demand (replaces loose CLOSE_COMPARABLE) |
| 2 | CJ product.query + stock + freight | best 1–2 of the above · US or GB | ≤4/product (free quota) | $0 cash | in-stock + freight → landed on a LOW-weight item (freight-viable) |
| 3 | PricesAPI exact-product | same · same market | ≤1 within trial | $0 cash | exact-product pricing + sellers → margin |
Only then can a genuinely positive chain exist; bind only if the strict engine accepts (no forcing). **Not executed — awaiting authorization** (DataForSEO cash is the only non-free item).

## §5 Subscriber browser acceptance — supported-procedure verified
Verified the actual connection options in this session before asking the founder to configure anything: `list_computer_folders` is **empty** (no computer attached/attachable), and the harness is **headless** → there is no interactive browser the founder can log into and Claude then drives, here and now. **The concrete supported procedure that works in this (headless cloud) session is the environment-variable path:** founder sets `STRATELOQ_QA_EMAIL` + `STRATELOQ_QA_PASSWORD` for this cloud environment; `acceptance_harness.cjs` reads them and runs all nine areas autonomously (no password in chat). The **Remote Control** path is available only after the founder attaches a computer in the Claude desktop app (Settings → Claude Code → Remote Control); once attached, the folder appears in `list_computer_folders` and Claude can drive a founder-authenticated Strateloq tab. **9-area acceptance remains BLOCKED** on one of these being established; it will specifically verify that authorized subscribers receive the approved shared catalogue (`platform_catalogue` via `fn_catalogue_browse`) and its permitted country-specific research evidence.

## §6 Operating-cost reconciliation — measured vs forecast, plan limits, drivers (no universal zeros)
**Provider plan limits (facts):** Kalodata — prepaid credit pack, balance **12.4** (no $/credit in records → $ UNKNOWN); DataForSEO — pay-as-you-go **$0.09/keyword-market** cash; PricesAPI — monitoring trial **168 credits / 7 days** (60 consumed), commercial plan ~$49/mo if adopted (PA.12); CJ — **free quota 1000 req/endpoint/day** ($0 within quota); Supabase + Lovable + domain — fixed platform subscriptions (exact invoice UNKNOWN to this session).
**Measured consumption (actual):** Kalodata pilot cycle-1 = **0.3 credit** (3 pages × 0.1, balance 12.7→12.4); CJ this session = 3 free-quota calls ($0); DataForSEO authorized auth spend $0.50 historically; PricesAPI trial 60/168.
**Forecast model (explicitly assumptions, NOT measured):** monthly Kalodata credits = **9 shared** (0.1 cr/page MEASURED × 3 pages/day × 30 — fixed, assumes pilot cadence) **+ 0.3 × N** per-subscriber (ASSUMPTION: ~10 research actions/sub/mo × ~30% cache-miss × 0.1 cr/detail). → 10/50/100/500/1000 subs = 12/24/39/159/309 cr/mo. **Non-zero cost drivers that must not be assumed zero:** (1) **AI processing** — subscriber research engine is deterministic SQL = $0 per request, BUT any future LLM summarization/enrichment would add per-request LLM cost (founder Creative Studio Gemini is excluded/founder-only); (2) **infrastructure/storage** — Supabase compute + bandwidth + storage + edge invocations + Lovable hosting + domain are a real **fixed floor** that steps up with DB size, image storage and edge traffic (~hundreds of edge calls/day from crons + subscriber reads), not zero; (3) **enrichment** — Kalodata Detail 0.1 cr/request + CJ free-quota (0 cash until the 1000/day cap, then blocked not billed); (4) **monitoring/scheduled refresh** — saved-product sweeps reuse stored evidence ($0 provider) but consume DB/edge compute, and any stale-refresh beyond the 168 h cache draws a provider lane (Kalodata cr or DataForSEO cash). **Bottom line:** per-subscriber marginal cost is **low but not zero** and the fixed shared floor (PricesAPI plan + DataForSEO curation + Kalodata shared discovery + infra) dominates at small N. Dollar totals require the founder's Kalodata $/credit + chosen PricesAPI plan + Supabase/Lovable invoice.

## §P5D safeguards & state
mig_456 (default-OFF Kalodata overrides) + mig_457 (publish brand gate) applied; both fail-safe. CJ switch OFF; no CJ/Kalodata/PricesAPI calls this section ($0); pilot GB/US/DE untouched (0.3/4.2, cron 02:23 UTC). Identity overclaims = 0 remaining. 18 markets + country isolation, founder-only, PAL, billing, invitation-only, provider rights — preserved. GOLD **11/22** unchanged. Package 6, PIA.01–11, extensions pinned. Shared-catalogue population recorded as an OUTSTANDING commercial-readiness requirement. Repo mig_456 + mig_457 + doc §P5D.

# §P5D-C — Supplier-Led Discovery Correction & Commercial Catalogue Activation (2026-12-13)

Continues 0aa5421 / mig_457 / Build Evidence 547. Fix-to-completion. **$0 cash · 0 Lovable · 0 provider purchases · no new integrations/subscriptions · pilot preserved · GOLD 11/22 preserved.** Migrations mig_458–460 applied + version-controlled.

## §1 — fn_supplier_backed_scan false CLOSE_COMPARABLE matches: ROOT-CAUSED, FIXED, REGRESSION-LOCKED (mig_458)
**Empirically root-caused (not assumed): the defect was INSIDE the canonical resolver `fn_resolve_supplier_identity`, not the scan's selection.** Two causes, both proven on the real demonstrated pairs:
- **(a) `generic_arr` omitted power/connectivity attribute words.** The demonstrated "neck massager ↔ cordless tire inflator" shared `{cordless, portable}`; `cordless` was treated as a product-discriminating (non-generic) token, so overlap 0.5 + 2 shared + 1 non-generic → CLOSE_COMPARABLE. Same mechanism for "grass trimmer ↔ electric spin scrubber" (`{electric, cordless}`).
- **(b) the CLOSE bar accepted a SINGLE non-generic shared token at overlap≥0.5.** Because the scan passes the short demand query as the candidate, overlap = shared/query-length hits 0.5 trivially; one incidental noun ("water") then validated "electric kettle ↔ pet water fountain".
**Smallest safe correction (mig_458), reusing the canonical resolver (no parallel matcher):** (1) extended `generic_arr` with power/connectivity/operation attributes (`cordless, corded, wireless, wired, rechargeable, electric, electrical, electronic, battery, bluetooth, wifi, solar, automatic, digital, smart, waterproof, dustproof, handheld`); (2) a single non-generic shared token (ngshared=1) must now clear a HIGHER overlap (≥0.67); ngshared≥2 keeps ≥0.5. Direction is strictly MORE conservative (fewer CLOSE, never more) — aligned with "never force a match; uncertain→review". EXACT (shared-identifier) and CATEGORY paths unchanged.
**Regression selftest `fn_resolve_supplier_identity_selftest()` — 9/9 PASS (`failures:0`):** the 4 demonstrated bad pairs (massager↔tire-inflator, trimmer↔scrubber, kettle↔pet-fountain, selfie-stick↔photo-printer) → NOT CLOSE; the genuine pairs (record-player↔turntable ng=2/0.75, wireless-earbuds ng=1/1.0, electric-kettle↔electric-kettle ng=1/1.0, compact↔makeup-mirror ng=3/1.0) → CLOSE; shared-identifier → EXACT. **End-to-end re-run of the live scan** (`fn_supplier_backed_scan(1400)`): market_validated **140 → 110** (30 false positives removed); all four demonstrated bad pids absent from validated candidates.

## §2 — Freight-aware supplier prioritization + a second identity correction (mig_459)
Rewrote `fn_supplier_backed_scan` (contract v2): **(a) identity-correctness** — it previously fed the broad supplier CATEGORY into the resolver; "Extendable Selfie Stick" in category "Camera & Photo Accessories" matched demand "thermal imaging camera for phone" purely because the CATEGORY (not the title) supplied "camera". Now identity is matched against the supplier TITLE only (category omitted) → that selfie-stick becomes UNRELATED (verified with_category=CLOSE vs title_only=UNRELATED). Resolver is now called ONCE per pair (was 4×) and surfaces `nongeneric_shared_tokens`+`token_overlap`. **(b) §2 freight** — surfaces `weight_grams`/`supplier_cost`/`is_free_shipping` and a `freight_risk` tier: NULL→**UNKNOWN** (never treated as light), ≤300g→**LIGHT**, 301–1000g→**MODERATE**, >1000g→**HEAVY_REVIEW** (flagged, **not excluded**); ordering prioritizes lightweight within demand-class without excluding any band; documented that low weight is a freight-FRIENDLINESS indicator, **not** a verified freight cost (that needs a CJ freight.calculate). **(c) advisory `accessory_suspected`** — set when the title has an accessory head-word (screen/mount/bracket/tripod/cable/adapter/pouch/lanyard/sleeve) the demand didn't ask for (projector SCREEN vs projector), surfaced for review, never auto-dropped. Live counts: 110 validated, freight light 42 / moderate 42 / heavy 25 / unknown 1; 17 accessory-suspected (the real projector-screen / movie-screen / tripod / dash-cam-adapter set).

## §3 — Brand/IP classifier coverage expansion (mig_460)
There is **no stored Kalodata product catalogue yet** (GB/US/DE pilot configured 2026-12-12, no product rows produced; discovery demand is EBAY_BROWSE 119 + PRICESAPI 4; supplier rows are CJ). **[CORRECTED 2026-12-13 — this sentence was WRONG; see §P5D-D §1. A Kalodata catalogue DOES exist: 164 candidates in `commerce_products` tagged in `extended` (`provider_product_native='KALODATA'`), not in `provenance`. The error was a reconciliation-query defect (queried `provenance ~* 'kalodata'` → false zero), not a persistence failure. The mig_460 brand-registry work stands on its own merits regardless.]** So rather than claim "observed in a Kalodata catalogue", mig_460 adds **genuine, verifiable real trademarks the registry missed** (registry 68 → ~121 active). False-positive discipline per the matcher's rules (substring for ≥4-char/multi-word, word-boundary for short): ambiguous common words added only in multi-word forms (`prime hydration`, `beats by dre`, `celsius energy`, `alo yoga`, `elf cosmetics`, `rhode skin`); distinctive tokens as substrings (`kukirin, lyora, comfrt, cryoglow, laneige, medicube, cerave, olaplex, gymshark, nespresso, keurig, …`); Ninja added as product-line forms (`ninja creami/foodi/crispi/woodfire/slushi/blast/thirsti`) to avoid flagging "ninja costume". **Verified:** 10 real brands FLAG (Ninja CRISPi, NYX, North Face, Au Vodka, More Nutrition, P.Louise, KuKirin, CeraVe, Beats by Dre, Squishmallow); 10 generic/ambiguous titles stay GENERIC_OK with **zero false positives** ("Kitchen Whisk Beats Eggs", "Phone Ring Holder", "Prime Rib Rack", "Celsius Thermometer", "Elf on the Shelf", "Rhode Island Map", + the genuine generic candidates). **Publish gate verified** (mig_457 wires `fn_is_branded_or_ip_sensitive` fail-closed before any `platform_catalogue` write): branded → BRANDED_OR_IP_BLOCKED, generic → passes; brand screening is fail-safe (a false positive routes to review, never to auto-publish).

## §4 — Bounded acquisition EXECUTED (staged), $0 cash — genuine commercial-gate verdict
Selected the corrected scan's strongest LIGHT non-accessory genuine candidate: **USB Projection Lamp / kids star projector `2608250310481611400`** (US; demand "kids star projector night light" 3,967 eBay listings @ **$18.33** median; identity CLOSE_COMPARABLE ng=3/overlap 0.75; GENERIC_OK). Engaged CJ switch + a bounded US budget (4 calls, 60-min TTL), ran **2 chargeable CJ free-quota calls** (product.query net 332 + freight.calculate net 333, 1 point each, **$0 cash**):
- **Supply ✓** — SKU CJYD3093228, 8 variants; main projector variant 132g @ **$5.73** (160×140×40mm); ships CN/CN_US; 200 OK.
- **Freight ✓** — cheapest US line **CJPacket SP Sensitive $6.21** (7–13d). **Landed cost = $11.94.**
- **Profitability (approved BE363 basis, after_ad_contribution_margin ≥0.20 target / ≥0.30 strong)** — landed $11.94 vs resale $18.33 ⇒ ~35% gross, ~**32% pre-ad contribution**; after-ad it **clears the ≥20% target only under efficient (<~12%) advertising** and falls short at typical 15–20% ad cost. Verdict = **PROFITABILITY_MARGINAL / CONDITIONAL** — a 1.54× landed-to-resale ratio is thin for paid-acquisition dropshipping. This is NOT a decisive gate failure (demand strong, supply confirmed, identity clean, pre-ad margin positive), so the staged run completed; it demonstrates the corrected pipeline now surfaces a **genuine, actionable (if margin-sensitive) candidate** — the opposite of the pre-fix neck-massager↔tire-inflator garbage. Variant catalog + landed-cost evidence persisted to the supplier record (`supplier_enrichment.p5d_us_economics`).
- **DataForSEO search-demand (authorized ≤8 kw-market / $0.72) deliberately NOT executed.** Reason (stewardship, stated honestly): the governed DataForSEO paid path requires flipping the **global** `research_budget_config` master from `enabled=false` and changing `authorized_market` SG→US plus raising the per-run cap ($0.075<$0.09 live-op) — four mutations to a global spending control + teardown, for one Google search-volume figure that largely duplicates the strong stored eBay demand. Against the standing "preserve spending controls / $0 beyond explicit authorization" constraint, that blast-radius is disproportionate; the free, narrower, higher-commercial-value CJ path was taken instead. The DataForSEO call remains a ready-to-fire authorized increment (exact preconditions documented) if the founder wants the Google figure.
- **Teardown verified:** `cj_live_calls_enabled=false`, emergency_stop false (untouched), budget `f5e07bbc` inactive (2/4 consumed), audit shows exactly 2 authorized calls.

## §5 — Founder-reviewable publication batch (prepared, NOT bulk-published)
Per instruction, **no private research was bulk-promoted.** CJ catalogue rights posture: `display_derived_cleared=true`, `display_cache_images_cleared=false`, `commercial_redistribution_cleared=false` → the batch publishes **research-derived entries (specs/demand/economics) WITHOUT CJ images** (image gate fails closed to PENDING_AUTHORIZED_MEDIA). The curated, founder-approval batch (high-confidence only: non-accessory, GENERIC_OK, genuine identity, **positive** landed economics) — each to be published per-product via `fn_catalogue_publish(source_product_id, market, founder)` ONLY on the founder's go-ahead:
| Candidate (cj_pid) | Market | Demand (listings@median) | Supplier cost / weight | Freight | Note |
|---|---|---|---|---|---|
| Iridescent Projection Alarm Clock `2609190113211625100` | US | sunrise alarm/wake light · 2397@$36.89 | $7.29 / 300g | LIGHT | strong margin (cost ~20% of resale) |
| USB Kids Star Projector `2608250310481611400` | US | kids star projector · 3967@$18.33 | $5.73 / 132g | LIGHT | §4-validated; landed $11.94; margin-sensitive |
| Flame Humidifier/Diffuser `2609110259401611400` | US | smart flame humidifier · 55@$28.42 | $7.07 / 400g | MODERATE | strong margin; thinner demand |
| Aroma Diffuser 550ml `2107660565314351106` | GB | aroma diffuser wood grain · 421@£14.99 | $7.94 / 500g | MODERATE | ng=3/0.8 genuine |
| LED Red/Blue Light Therapy `2609180711001623700` | US | red light therapy · 16@$139 | $21.11 / 100g | LIGHT | huge margin BUT thin demand + health-claim review |
Excluded as negative-margin/heavy on real economics: LED neon sign (cost>resale), most projectors (cost $44–136 ≫ $31.99 resale), juicer/blender (cost≈resale), teleprompter & facial steamer (cost>resale), record players (3kg HEAVY), dash cams (positive margin but support-heavy — held for a separate category decision). Dash-cam set available on request.

## §6 — Kalodata category parameter: external dependency documented; lever stays safe-default-OFF
Retrieved independently (could not fetch `www.kalodata.com` — not allowlisted; used WebSearch + the stored request builder). **Finding:** Kalodata's official `openapi/v1/tiktok/product/rank` body is region/language/currency/date_range/page only — **no documented category field**; category ranking is a *separate* `/tiktok/category/rank` endpoint, and the only category IDs findable (`categoryId`/`cateIds`, e.g. `600138989`) come from the **session-cookie web app**, are region-specific, and are neither official-API-validated nor stable. Per mig_456's "founder sets VALIDATED params only" + default-OFF safety, I did **not** populate `kalodata_request_overrides` with a guessed param (that would risk the currently byte-identical request). Exact validation path for the founder: supply the official category field name + IDs from Kalodata Open Center docs or an observed live `product/rank` response; they drop into mig_456's per-market override (NULL today = unchanged).

## §7 — Authenticated subscriber acceptance: verified secure procedure (execution founder-credential-gated)
`acceptance_harness.cjs` confirmed present + syntactically valid + Playwright loads; standard email+password auth only (no auth-record manipulation / reset / token export); credentials read from env, never written to disk; no-credential run does the unauthenticated baseline and marks the 9 areas BLOCKED_NO_CREDENTIAL. **Two supported secure procedures (no password in chat):** (1) **env-var path** — founder sets `STRATELOQ_QA_EMAIL`/`STRATELOQ_QA_PASSWORD` on this cloud environment, then `node acceptance_harness.cjs` runs all 9 areas against www.strateloq.com; (2) **Remote Control path** — founder attaches a computer in the Claude desktop app (Settings → Claude Code → Remote Control), after which a founder-authenticated tab can be driven. `list_computer_folders` is empty (no computer attached), so execution is **BLOCKED pending one of these** — I will not self-provision a subscriber login.

## §8 — Operating-cost formulas: measured vs forecast + plan limits (this session's data folded in)
**Plan limits (facts):** Kalodata prepaid credits (balance 12.4; $/credit UNKNOWN → credit quantities, not $); DataForSEO PAYG **$0.09/kw-market** (live search-volume op = 90,000 micro) + global master currently OFF; PricesAPI trial 168cr/7d (60 used), commercial ~$49/mo if adopted; CJ **free quota 1000 req/endpoint/day** ($0 within quota — this session used 2); Supabase/Lovable/domain fixed floor (invoice UNKNOWN to session). **Measured this session:** CJ product.query + freight.calculate = **$0** (free quota). **Forecast (assumptions, explicit):** Kalodata monthly credits = **9 shared** (0.1cr/page MEASURED × 3 pages/day × 30, fixed) **+ 0.3 × N** per-sub (ASSUMED ~10 actions × ~30% cache-miss × 0.1cr) → 10/50/100/500/1000 subs = 12/24/39/159/309 cr/mo. **Non-zero drivers (not assumed zero):** deterministic-SQL research = $0/request but any future LLM enrichment adds per-request cost; Supabase/Lovable/domain fixed floor steps up with DB/storage/edge traffic; enrichment = Kalodata 0.1cr/detail + CJ free-until-cap; monitoring reuses stored evidence ($0 provider) but consumes DB/edge compute, and stale-refresh beyond 168h draws a provider lane. **Per-subscriber marginal cost is low but NOT zero; fixed shared floor dominates at small N.** $ totals need the founder's Kalodata $/credit + chosen PricesAPI plan + Supabase/Lovable invoice.

## §9 — Honest residual limitation (not a demonstrated defect)
The demonstrated-defect CLASS (attribute/category cross-category absurdities) is definitively fixed + regression-locked. A **pre-existing, inherent** lexical-matching residual remains at the CLOSE_COMPARABLE floor (ngshared=2, overlap=0.5): a product-type phrase can match while the demand's discriminating qualifier differs (e.g. a plain craft photo frame ↔ "wifi digital picture frame"; a sewing-machine light ↔ "red light therapy mask"). This is NOT introduced by the fix (it existed pre-change), is correctly labelled *comparable, not exact*, and is not over-tightened away because that would suppress genuine comparables (dash-cam↔dash-cam shares exactly 2 tokens at 0.5). It is mitigated by: the scan surfacing `nongeneric_shared_tokens`+`token_overlap`+`accessory_suspected` for triage, CLOSE being an advisory candidate signal, the **founder-review publication gate** (nothing mis-paired can auto-publish), and real commercial validation (CJ/DataForSEO) before any action. Eliminating it fully would require a product-type taxonomy (a larger change than the authorized smallest-correction scope).

## §P5D-C safeguards & state
mig_458 (resolver generic-attribute fix + selftest) + mig_459 (freight-aware title-driven scan v2) + mig_460 (brand coverage) applied; all fail-safe / more-conservative. CJ switch **OFF**, budget `f5e07bbc` inactive (2/4), emergency_stop false, Bright Data OFF — verified post-teardown. Kalodata GB/US/DE pilot untouched (balance 12.4, cron 02:23 UTC, no manual trigger, no duplicate). PricesAPI trial preserved (60/168). DataForSEO global paid master left **OFF/SG** (not flipped). $0 cash; 0 Lovable; no new integrations/subscriptions/credit purchases. 18 markets + country isolation, founder-only restrictions, Product Asset Lock, billing/membership, invitation-only access, provider rights, GOLD 11/22 (never closed on partial/negative evidence), Package 5/6, PIA.01–11, service extensions — all preserved. Repo mig_458 + mig_459 + mig_460 + doc §P5D-C.

# §P5D-D — Commercial Evidence Integrity & Catalogue Publication Closeout (2026-12-13)

Continues 307382d / mig_458–460 / Build Evidence 548. **$0 cash · 0 Lovable · pilot preserved · GOLD 11/22 preserved.** Migrations mig_461–463 applied + version-controlled. CJ live calls: 1 (stock, $0 free quota); DataForSEO: 1 attempt **blocked by monthly ceiling, $0**; PricesAPI: 0 (no clean one-off). All controls restored + verified.

## §1 — Kalodata persistence discrepancy: RESOLVED (it was a reporting-query defect, not data loss) — P0
**Verdict: the "24 persisted (DE10/GB6/US8), 0.3 credits, balance 12.4" report was CORRECT; the later "zero Kalodata product records" claim was WRONG.** Kalodata product-native candidates ARE persisted — `fn_kalodata_ingest_candidates` writes them into `public.commerce_products` (via `ingest_commerce_product`) tagged in the **`extended`** jsonb (`provider_product_native='KALODATA'`, `kalodata_product_id`, `identity_basis='platform_id'`); the `provenance` column is `'PLATFORM_REPORTED'` and does NOT contain the string "kalodata". The earlier reconciliation query filtered `provenance::text ~* 'kalodata'` + a `provenance->>'source'` coalesce → both miss the real tag → **false zero** (an incorrect query, the demonstrated defect; no persistence failure, no ingestion defect). **Verified true state (canonical reader `fn_kalodata_persistence_reconciliation`, mig_461):** **164** candidates across **9** markets (DE 33, US 28, GB 24, SG 20, IT 19, MY/FR/PH/ES 10), all founder-owned; **cycle-1 (2026-12-12 22:34) added exactly DE 10 + GB 6 + US 8 = 24**; `kalodata_pilot_state` `est_credits_spent=0.3`, `last_balance=12.4` (start 12.7), `last_dispatch_date=2026-12-12` — all match the prior report. Fix: mig_461 adds the read-only canonical reconciliation reader so future counts use the correct tag and the miscount cannot recur; the wrong sentence in §P5D-C §3 is corrected inline. Pilot + schedule untouched.

## §2 — Residual identity defects corrected (mig_462 + mig_463), regression-locked
The three named non-comparables are now excluded from demand-validated counts via a bounded guard (`fn_supplier_comparable_class`, mig_462) — reusing the resolver, NO new taxonomy platform. A token-level CLOSE match is downgraded to honest **RELATED_UNVERIFIED** (excluded from `market_validated`) when EITHER the supplier is accessory/complement-dominated OR the demand carries a functional/class discriminator (wifi/digital/smart/electric/bluetooth/therapy/…) the supplier entirely lacks. **Selftest `fn_supplier_comparable_selftest` = 9/9 pass:** craft-frame↔wifi-frame → EXCLUDE (functional_class_discriminator_absent: digital+wifi); sewing-light↔therapy-mask → EXCLUDE (…absent: therapy); projector-screen & slide-refill↔projector → EXCLUDE (accessory); genuine real projector / therapy **device** (shares "therapy") / wifi frame / dash-cam / star projector → KEEP. Scan v3 (mig_463) wires the guard: live **market_validated 110 → 70**, with **40** moved to `related_unverified_excluded` (surfaced separately, honestly classified). Genuine comparables intact.

## §3 — Star projector: canonical governed verdict (not manual), reusing CJ evidence
Reused the existing CJ evidence (no repeat product.query/freight). Added only the outstanding **stock** check (1 CJ call, $0 free quota): vid 2608250310481612300 = **9,112 factory units** (China warehouse; CJ-warehouse 0 → factory-fulfilled, consistent with 7–13d freight). **Variant identity:** 8 variants — projector variants (vids …612300-304, 79–159 g, $5.09–9.72) vs **12 g slide-refill variants** (vids …631400-402, $0.28–0.67) which are consumables, NOT the product. **Market-to-supplier identity (honest):** the CJ USB Projection Lamp was previously projected into `commerce_products` row **e453eed4** ("kids nightlight projector", GB) by **name** (`identity_basis='normalized_name'`, `extended.cj_source_product_id=2608…`) — a name-level association, **NOT an authoritative exact-ID binding**; the US demand is a CLOSE_COMPARABLE observation, not an exact match. **Listings-provenance:** "kids star projector night light" US = `EBAY_BROWSE`, `total_listings=3967`, `sample_size=100`, median $18.33, **`distinct_sellers=null`**, observed **2026-09-07** (~3 months stale) — i.e. **marketplace listings, NOT verified sales / distinct sellers / buyer demand**. **Canonical governed verdict** (`fn_product_decision_customer` on e453eed4): **WATCH** (opportunity 68–78), **PROFITABILITY_UNKNOWN** (`binding_state=BLOCKED_NO_BINDING`, `NO_SUPPLIER_BINDING`, fail-closed), `high_potential_eligible=false` (failed: exact_identity_unresolved, competitor_evidence_insufficient, supplier_or_costs_unverified, conservative_profit_not_positive, base_margin_below_target). The engine itself states *"148 eBay listings … listings, NOT sales"* and *"buyer intent ESTIMATED/INFERRED"*. **The manual $11.94-landed-vs-$18.33 figure is an ESTIMATE, explicitly NOT a canonical profitability assessment**; at $18.33 resale − $11.94 product+freight = $6.39 gross, the allowance for all other costs (ads, fees, duties, taxes, returns) at a 20% margin is ≈ **$2.72**, which is thin and unproven → profitability stays **UNKNOWN/MARGINAL**. No winner; WATCH only.

## §4 — Bounded acquisition: consumption reconciled; executed only what existing controls permit
**Reconciliation vs the standing authorization** (DataForSEO ≤8 kw-market/$0.72; CJ ≤8 calls/≤2 products; PricesAPI ≤1 trial; Lovable 0): CJ = **3 calls on 1 product** (product.query + freight + stock), $0 free quota — within ≤8/≤2; DataForSEO = **1 attempt, blocked, $0**; PricesAPI = **0**; Lovable = **0**. **DataForSEO search-demand complement BLOCKED by the existing monthly spend ceiling** — the governed edge returned `SPEND_CEILING_MONTH` (status 402, **$0 spent**): month spend already $0.45 of the $0.526 cap (prior activity), leaving $0.076 headroom < one $0.09 live call. Per the instruction to reuse remaining authorization *only if valid under existing budget controls*, I did **not** raise the cap to force it (that would defeat a spending control I must preserve); the global paid master was returned to OFF/SG/75000. **PricesAPI ≤1 not executable as a bounded one-off** — the only acquisition path is `fn_pricesapi_monitor_trial_tick()` (batch tick over the already-monitored EXACT set; the star projector is not monitored, and the tick would spend across other products without targeting it). No new provider pathway introduced. All temporary controls restored + verified (CJ switch OFF, budgets inactive, research_budget_config original).

## §5 — Individual publication records (prepared; NOT bulk-published) + consolidated approval request
**Publish-gate mechanics verified** (`fn_catalogue_publish` v3, read-only): input is a `commerce_products` UUID (a projected product), gates fail-closed on market-eligible → product exists → brand/IP (GENERIC_OK) → source `display_derived_cleared`; for CJ (`display_cache_images_cleared=false`) it sets `image_state=PENDING_AUTHORIZED_MEDIA` and **still PUBLISHES** → a **legitimate no-image research entry IS permitted** (founder §5 requirement confirmed). **Key finding:** only the star projector has a `commerce_products` projection (e453eed4, GB); the other 4 shortlisted CJ **supplier** products have **no projection** → not publishable until projected (publication operates on projected products, not raw supplier rows). **None are verified positive-margin.**

| # | Product (CJ pid) | Country | Source / display rights | Brand/IP | Market evidence (date) | Supplier status | Verified vs missing economics | Opportunity class | Image avail/rights | Safety/compliance | Publish-gate eligibility |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | USB Kids Star Projector `2608250310481611400` (→ proj. e453eed4) | US demand / GB projection | CJ: derived **cleared**, images **not** | GENERIC_OK | EBAY_BROWSE 3967 listings @ $18.33 (2026-09-07, stale; distinct_sellers n/a); GB stored WATCH 78.2 | CJ **in stock 9112**, cost $5.73/132g, US freight $6.21, landed $11.94 | Verified: cost+freight+stock. Missing: exact binding (name-only), verified sellers/sales, bound profitability | **WATCH** (canonical; PROFITABILITY_UNKNOWN) | Supplier image present; CJ images NOT rights-cleared → no-image entry | Low (children's night-light — CE/age-label check if ever sold) | **ELIGIBLE** (projected e453eed4; would publish GB WATCH, no-image) |
| 2 | Iridescent Projection Alarm Clock `2609190113211625100` | US | CJ derived cleared, images not | GENERIC_OK | EBAY_BROWSE "sunrise alarm clock wake up light" US 2397 @ $36.89 (2026-09-11, stale) | cost $7.29/300g; **no live stock/freight** | Missing freight/landed/binding → margin UNKNOWN | Needs projection → likely WATCH | no-image | Low | **NOT YET** — requires commerce_products projection first |
| 3 | Flame Humidifier/Diffuser `2609110259401611400` | US | CJ derived cleared, images not | GENERIC_OK | EBAY_BROWSE "smart flame humidifier" US 55 @ $28.42 (2026-09-11, stale, thin) | cost $7.07/400g; no live stock/freight | Missing freight/landed/binding → UNKNOWN | Needs projection → WATCH/INSUFFICIENT | no-image | Water+electric appliance — electrical-safety check if sold | **NOT YET** — projection required |
| 4 | Aroma Diffuser 550ml `2107660565314351106` | GB | CJ derived cleared, images not | GENERIC_OK | EBAY_BROWSE "aroma diffuser 500ml wood grain" GB 421 @ £14.99 (2026-09-11, stale) | cost $7.94/500g, free shipping flag; no live stock/freight | Missing freight/landed/binding → UNKNOWN | Needs projection → WATCH | no-image | Electrical + essential-oil (labelling) check if sold | **NOT YET** — projection required |
| 5 | LED Red/Blue Light Therapy Device `2609180711001623700` | US | CJ derived cleared, images not | GENERIC_OK | **PRICESAPI** "red light therapy led mask" US 16 @ $139 (2026-12-12, fresh but **thin**) | cost $21.11/100g; no live stock/freight | Missing freight/landed/binding → UNKNOWN | Needs projection → WATCH; **thin demand** | no-image | **Medical/therapeutic-claim risk** — compliance review required before any sale | **NOT YET** — projection required; compliance-gated |

**Consolidated founder approval request:** (a) approve publishing **#1 (star projector → e453eed4, GB, WATCH, no-image, GENERIC_OK)** to `platform_catalogue` as a research-derived entry; and/or (b) authorize projecting #2–#5 into `commerce_products` (governed supplier-first projection) so they can be published as WATCH/INSUFFICIENT_EVIDENCE research entries — **none may be presented as positive-margin** (all PROFITABILITY_UNKNOWN); #5 additionally needs a medical-claim compliance review. WATCH / INSUFFICIENT_EVIDENCE research display is acceptable; no rights/release gate is bypassed; images stay PENDING_AUTHORIZED_MEDIA (CJ images not cleared).

## §6 — Kalodata category configuration: enquiry prepared (no duplicate); override stays disabled
No validated official category-filter parameter exists (confirmed §P5D-C §6). mig_456 `kalodata_request_overrides` stays **disabled**. Checked `docs/` + correspondence: no prior Kalodata *category-filter* technical enquiry (existing docs cover auth/rights/discovery). Prepared ONE concise enquiry — `docs/KALODATA-CATEGORY-FILTER-TECHNICAL-ENQUIRY-P5DD.md` — requesting the supported `product/rank` category-filter field, valid market-specific category IDs (GB/US/DE first), and any brand-exclusion option. No guessing, no session-cookie endpoints.

## §7 — Subscriber authentication: actual secure interface (verified); Remote Control NOT available here
`acceptance_harness.cjs` present + syntactically valid + Playwright loads (headless, standard email+password only, env creds, no auth-record manipulation/reset/token-export). **Actual supported secure configuration interface for this cloud environment:** the founder sets `STRATELOQ_QA_EMAIL` + `STRATELOQ_QA_PASSWORD` as **environment variables in the cloud environment's settings** (environment menu in the session's title bar → Edit → environment variables / Network secrets), entered by the founder; a **new session picks them up** and the harness reads them from `process.env`. No password/token in chat. **Remote Control / interactive browser: NOT available from this session** — `list_computer_folders` returns empty with nothing attachable, so I do **not** claim Remote Control can provide interactive browser access here (correcting the earlier over-broad framing). **9-area acceptance remains BLOCKED** until the env vars are set; then a new session runs the harness autonomously across all nine areas.

## §8 — Operating-cost: transparent calculations (measured vs assumption), 10/50/100/500/1000 subscribers
**Kalodata credits/month = 9 (shared fixed) + 0.3 × N (per-subscriber variable).** Shared = 0.1 cr/page **MEASURED** × 3 pages/day (GB/US/DE) × 30 (assumes pilot cadence). Per-sub = **ASSUMPTION** ~10 research actions/sub/mo × ~30% cache-miss (168 h reuse) × 0.1 cr/detail = 0.3 cr/sub/mo.
| Subscribers (N) | Kalodata shared | Kalodata variable (0.3·N) | **Kalodata total cr/mo** | DataForSEO (PAYG, capped) | PricesAPI | CJ | AI (research) |
|---|---|---|---|---|---|---|---|
| 10 | 9 | 3 | **12 cr** | ≤ $0.526/mo cap (founder-curated, N-independent) | $0 trial / ~$49 if adopted (N-independent) | $0 (≤1000/endpoint/day free) | $0 (deterministic SQL) |
| 50 | 9 | 15 | **24 cr** | ≤ $0.526/mo | same | $0 | $0 |
| 100 | 9 | 30 | **39 cr** | ≤ $0.526/mo | same | $0 | $0 |
| 500 | 9 | 150 | **159 cr** | ≤ $0.526/mo | same | $0 | $0 |
| 1000 | 9 | 300 | **309 cr** | ≤ $0.526/mo | same | $0 | $0 |
**Measured this session:** CJ 3 calls = $0 (free quota, pointsInfo usedToday 30/50000); DataForSEO blocked at the $0.526 monthly cap ($0.45 already used); Kalodata pilot cycle = 0.3 cr. **Non-zero drivers not assumed zero:** (1) **infra fixed floor** — Supabase compute+storage+bandwidth+edge invocations + Lovable hosting + domain (steps up with DB/edge traffic; exact invoice UNKNOWN to session); (2) any future **LLM enrichment** would add per-request cost (current research engine is $0 deterministic SQL; founder Creative Studio Gemini is founder-only, excluded); (3) **enrichment** Kalodata 0.1 cr/detail + CJ free-until-cap; (4) **monitoring** reuses stored evidence ($0 provider) but consumes DB/edge compute, and stale-refresh beyond 168 h draws a provider lane. **Dollar total requires** the founder's Kalodata $/credit + chosen PricesAPI plan + Supabase/Lovable/domain invoice. **Per-subscriber marginal cost is low but NOT zero; the fixed floor dominates at small N.**

## §P5D-D safeguards & state
mig_461 (Kalodata reconciliation reader) + mig_462 (comparability guard + selftest) + mig_463 (scan v3) applied; all read-only or more-conservative. CJ switch **OFF**, budgets `f5e07bbc`/`153c6f07` inactive, DFS budget `7f77feb6` inactive, `research_budget_config` restored (enabled=false/SG/75000/526000), emergency_stop false. Kalodata GB/US/DE pilot untouched (164 persisted, balance 12.4, cron 02:23 UTC, no manual trigger, no duplicate). PricesAPI trial preserved. $0 cash; 0 Lovable; no new integrations/subscriptions/credit purchases. 18 markets + country isolation, founder-only restrictions, Product Asset Lock, billing/membership, invitation-only access, provider rights, GOLD 11/22, Package 5/6, PIA.01–11, extensions — all preserved. **Package 5 NOT marked complete — commercial acceptance remains outstanding** (see §9 below). Repo mig_461 + mig_462 + mig_463 + Kalodata enquiry doc + doc §P5D-D.

## §9 — Consolidated outcome + exact remaining blockers (Package 5 NOT complete)
1. **Kalodata persistence discrepancy RESOLVED** — 164 persisted (reporting-query defect corrected; canonical reader mig_461; pilot intact).
2. **Residual identity defects corrected + regression 9/9** (mig_462/463; market_validated 110→70; 40 RELATED_UNVERIFIED excluded).
3. **Remaining authorized acquisition consumption:** CJ 3/≤8 on 1/≤2 products ($0); DataForSEO 0 successful (1 blocked by $0.526 monthly cap, $0); PricesAPI 0 (no clean one-off); Lovable 0.
4. **Canonical commercial evaluation:** star projector = **WATCH / PROFITABILITY_UNKNOWN** (governed engine; listings≠sales; identity name-only; no supplier binding). Not a winner.
5. **Individual founder-reviewable publication records:** 5 provided; only #1 projected+eligible (GB WATCH, no-image); #2–#5 require projection; #5 compliance-gated; none positive-margin.
6. **Kalodata technical enquiry** drafted (no duplicate) — `docs/KALODATA-CATEGORY-FILTER-TECHNICAL-ENQUIRY-P5DD.md`.
7. **Secure subscriber authentication:** actual interface = cloud-environment env-var settings; Remote Control not available here; **9-area acceptance BLOCKED** pending founder-set `STRATELOQ_QA_*`.
8. **Operating-cost:** transparent table above (10/50/100/500/1000 = 12/24/39/159/309 Kalodata cr/mo + fixed floor; $/credit + plan + infra invoice UNKNOWN).
9. **Exact remaining blockers to commercial acceptance:** (a) founder sets QA creds (or approves a route) → run the 9-area authenticated browser acceptance; (b) founder approves the publication batch (publish #1; authorize projecting #2–#5) to populate `platform_catalogue`; (c) Kalodata returns a validated category field+IDs (external); (d) founder's Kalodata $/credit + PricesAPI plan + Supabase/Lovable invoice to convert operating-cost credits→dollars; (e) DataForSEO search-demand complement awaits either monthly-cap headroom or an explicit founder cap decision. **Package 5 stays OPEN.**

---

# §P5E — Governed Catalogue Activation and Commercial Validation (Assignment E, 2026-12-13, continues from 0dd38e6)

Accepted the completed Assignment-D work (Kalodata persistence reconciliation, supplier identity corrections mig_458–463, freight-aware scan, brand registry) as done — not repeated.

## E§1 — DataForSEO bounded spending authorization (founder-authorized $0.526→$1.17 this billing month)
Raised the current-billing-month ceiling to **$1.17** in `research_budget_config` (temporary), used the **existing governed execution architecture** (`fn_dataforseo_execute_dispatch` → `dataforseo-execute` edge; per-market authz, pilot-consume budget gate, monthly-cap, idempotency/replay, emergency-stop, audit all preserved). **Diagnosis** of the Assignment-D `no_budget_fail_closed`: the dispatcher sends no tenant_id so the edge consumes under `GLOBAL_TENANT`; opened the budget under GLOBAL tenant (`6732928f`, DATAFORSEO_SEARCH_VOLUME, max 8). **Acquired 2 keyword-market requests, $0.18 additional** (month spend $0.45→$0.63), well within ≤8 requests / ≤$0.72:
- **US** (net 337): `sunrise alarm clock wake up light` **390/mo HIGH comp, CPC $0.95** (Nov-26 spike 880); `kids star projector night light` **NULL** (no measurable Google demand); `smart flame humidifier` **NULL**.
- **GB** (net 338): `sunrise alarm clock` **110,000/mo HIGH**; `aroma diffuser` **74,000/mo HIGH**; `projection alarm clock` **5,400/mo HIGH, CPC £/$0.45**.
Keyword demand ≠ exact-product sales (explicit). **All controls restored:** `research_budget_config` → enabled=false / SG / 75000 / 526000 (no recurring higher ceiling); DFS budgets `6732928f` + diagnostic `a570b1a8` deactivated; emergency/suppress untouched.

## E§2 — Commercial research catalogue populated from existing pools → consolidated approval batch (nothing published)
Full batch in **`docs/E-CATALOGUE-PUBLICATION-APPROVAL-BATCH-P5E.md`**. Decisive gate: **`catalogue_source_rights.candidate_source_enabled` — KALODATA = FALSE**, so the **164 Kalodata records are NOT publication candidates** (display-derived market-attention evidence only; stay founder-private — this is the "not a blanket publication of founder-private research" line). **CJ = TRUE** → the supplier-backed/CJ pool is the eligible source. `fn_supplier_backed_scan(200)` → 200 scanned → 157 survivors → **10 market-validated** (143 no-demand-match + 43 prefilter + 4 related-unverified excluded). Batch = those 10 + Rain Cloud humidifier (BE253 reuse) = **11 candidates**, each with evidence / identity (all COMPARABLE_CLASS, not exact) / classification (WATCH / INSUFFICIENT / UNECONOMIC) / source-rights (CJ, images PENDING_AUTHORIZED_MEDIA → no-image) / gaps. Dedup noted (two compact mirrors); UNECONOMIC flagged (theater projector cost $49.99>mkt $31.99; gua-sha $12.19>£5.95; Christmas lamp $19.90>£8.38). Branded-leaker finding in Kalodata recorded for founder exclusion (registry **not** re-expanded). **Per-product release stays OFF pending founder line-by-line approval.**

## E§3 — Commercial evidence acquisition (strongest from BOTH pathways; canonical engine, not manual)
- **Iridescent Projection Alarm Clock** (CJ `2609190113211625100`, supplier `023e22c2`) — fresh both-pathways candidate (GB demand 5,400/mo ∩ CJ supplier). **2 CJ calls ($0 free quota):** product.query → identity VERIFIED (SKU CJYD3177413, HS 9105110000, 2 colour variants @ $7.29, 300g/320g packed, built-in battery); stock.query_by_vid → **6,931 factory units** (CN warehouse, 0 CJ-held). **freight.calculate → fail-closed** `cj_freight_no_verified_shipping_line_to_destination` (no verified CJ shipping line to GB in stored `shipping_country_codes`; product.query carries none) → **freight/landed GB = UNKNOWN (not fabricated)** → **PROFITABILITY_UNKNOWN**. Enrichment persisted on `023e22c2`.
- **Rain Cloud Humidifier** (`2103378852506546177`) — reused BE253 enrichment; ties aroma-diffuser 74k GB demand.
- **Canonical engine run** (not asserted): `fn_product_decision_customer(e453eed4,'GB',…)` → **WATCH**, opportunity 68, `profitability_state PROFITABILITY_UNKNOWN` (NO_SUPPLIER_BINDING), `high_potential_eligible false`; marketplace labelled "listings, NOT sales"; buyer intent ESTIMATED.
- CJ allowance cumulative: **5 of 8** across **1** additional product (alarm clock); CJ switch restored OFF, budget `f57ffd12` deactivated, 2 calls audited.

## E§4 — Targeted PricesAPI research dispatch (gap closed; smallest safe correction; tested non-paid then ≤1 real)
**Gap confirmed:** only orchestrated path to `pricesapi-execute` was the batch `fn_pricesapi_monitor_trial_tick()` (loops monitoring assignments); no one-off targeted dispatch, and enrolling a monitor assignment would be the prohibited "unrelated monitoring acquisition". **Smallest safe correction = `mig_464` `fn_pricesapi_targeted_research_dispatch`** — founder-only, reuses the existing edge (authz, emergency_stop, action allowlist, nonce replay, reserve→reconcile metering) and existing `fn_pricesapi_ingest_observations`; **does NOT create a monitoring assignment or touch `searches_dispatched`**. Preserves tenant isolation / trial limits / metering / provider rights / emergency stop / replay. **Non-paid probe first** (free `action:'limits'`, 0 credits → authorized=true). **1 real targeted request** (star projector GB): ingested GB competitor observations **£8–£15, 5 offers, 3 competitors persisted** (COMPARABLE_PRODUCT_PRICE / CATEGORY_COMPETITOR); **6 trial credits** (AUTOMATION ceiling 60→66, 102 remaining; provider free 2737→2731; $0 cash — prepaid trial). Monitoring loop unchanged (searches 10, assignments 4). No duplicate integration.

## E§5 — Star projector evidence integrity (preserved; no US→GB transfer)
Verified US CJ evidence preserved ($5.73 cost, $6.21 US freight, 9112 factory stock, $11.94 product+freight). The canonical engine already **enforces** E§5: GB verdict stays **WATCH / PROFITABILITY_UNKNOWN**; the GB delivery estimate it holds ($4.50/$7.90, observed 2026-09-05) is a **separate GB observation**, not the US figures transferred; marketplace = "listings, NOT sales"; all evidence timestamped (Sept-2026 observations not described as current). No code change required; integrity confirmed by the live engine output.

## E§6 — Kalodata category enquiry: verified recipient added (no duplicate)
`docs/KALODATA-CATEGORY-FILTER-TECHNICAL-ENQUIRY-P5DD.md` completed with **verified recipient Andrew Lin `andrew.lin@kalodata.com`** (provider contact of record; from the recovered 2026-11-11 Kalodata email, reconciled in BE231/BE233 + Active-Source Rights Matrix) + suggested subject. mig_456 overrides stay disabled until validated; GB/US/DE pilot + schedule + ceiling untouched.

## E§7 — 9-area subscriber acceptance: BLOCKED (env not configured; Remote Control not available)
`acceptance_harness.cjs` present + runnable (reused). `STRATELOQ_QA_EMAIL`/`PASSWORD` **unset** in this session → the 9 authenticated areas cannot run. Remote Control confirmed **not available** (`list_computer_folders` empty). On founder-set env vars (cloud-environment settings) + a new session, the harness runs all nine autonomously. No passwords in chat.

## E§8 — Operating-cost Low/Expected/High scenarios
Full model in **`docs/E-OPERATING-COST-SCENARIOS-P5E.md`**. Only subscriber-variable provider cost = Kalodata detail credits; cache-reuse band **0.05 / 0.3 / 0.8 per sub** (Expected = standing 0.3 assumption, not measured). Kalodata cr/mo = 9 shared + band×N (e.g. 100 subs = 14 / 39 / 89 cr). CJ $0 (free quota); DataForSEO pilot **excluded** as a permanent cost (experiment); PricesAPI trial→~$49/mo. Prepaid credits kept separate from cash. Genuinely-missing invoice figures flagged: Supabase, Lovable, domain/email, Kalodata plan $/credit, founder AI. Launch-scale economics dominated by the fixed infra floor, not credit scaling.

## E§9 — safeguards & preserved state
`mig_464` applied (PricesAPI targeted research dispatch; founder-only; reuses edge+ingestion). All temporary switches restored: DFS `research_budget_config` enabled=false/SG/75000/526000, DFS budgets `6732928f`+`a570b1a8` inactive; CJ switch OFF + budget `f57ffd12` inactive; emergency_stop false. Kalodata GB/US/DE pilot untouched (164 persisted, balance 12.4, no manual trigger, no duplicate schedule). PricesAPI trial preserved (monitoring loop untouched; 1 targeted research credit-6 spend within the prepaid trial). **$0 cash beyond the prepaid-trial PricesAPI credits; 0 Lovable; no new integrations/subscriptions/credit purchases.** Preserved: 18 markets + country isolation, founder-only restrictions, Product Asset Lock, billing/membership, invitation-only access, provider rights (DataForSEO/PricesAPI/CJ/Kalodata), GOLD 11/22, Package 5/6, PIA.01–11, service extensions. **Package 5 stays OPEN** — commercial acceptance (E§7 9-area) + publication approval (E§2) remain outstanding.

---

# §P5F — Official Kalodata API Documentation Reconciliation (Assignment F, 2026-12-13)

Full detail: `docs/KALODATA-OFFICIAL-DOCS-RECONCILIATION-P5F.md`. Non-chargeable reconciliation + inspection +
prepared config. (`www.kalodata.com` not allowlisted here; official params taken from the founder's research,
corroborated against Strateloq's own stored Product Detail blobs.)

- **§1 CORRECTION:** the earlier "category filtering undocumented" conclusion is **wrong** — `product/rank` documents
  `category_ids` (+ keyword/unit_price_range/revenue_range/launch_date/delivery_type/need_all/need_image 0|1|2/
  need_extra/page_size≤100), and `category/rank` returns the taxonomy (`category_id`/`category_name`/`category_level`
  1/2/3). The category filter is no longer an external enquiry blocker; the P5DD enquiry is marked SUPERSEDED (residual
  item = validated category-ID→name list only).
- **§2 reuse:** fn_kalodata_discovery_request, fn_kalodata_ingest_candidates, fn_persist_reference_image/
  fn_extract_cover_url, mig_456 overrides. No new integration.
- **§3–4 category evidence + DEFECT:** Kalodata hierarchy field names = **pri_cate_id/sec_cate_id/ter_cate_id** (L1/L2/
  L3; confirmed from stored kalodata_detail). Ingestion **hardcoded category='tiktok_shop' and discarded the hierarchy**
  → all 164 persisted discoveries lack a real category id; raw product/rank responses pruned. Stored evidence yields
  only **3 nameless category-ID rows** (DE 604579/871560/881928 Shark; DE 951432/810000/823952; US 600942/845064/600852
  Insignia), 2 on branded products → insufficient + nameless to build a validated generic map.
- **§5–6 image:** need_image=1 already set (official URL, not paid); fn_extract_cover_url already covers master_image_url;
  fn_persist_reference_image caches REFERENCE_ONLY. **145/164 (88%) already imaged** → pipeline sound, no image defect.
- **FIX (prepared, mig_465, NOT yet deployed — production apply gated for live-pilot functions):** additive capture of
  `extended.kalodata_category_hierarchy` {pri/sec/ter_cate_id + delivery_type + product_region} in ingestion (empty when
  absent; validated non-destructively), + base `page_size` 10→25. After founder deploy, every future **free** daily
  pilot page populates category IDs at $0.
- **§7 validated config (prepared, default-OFF):** mig_456 `kalodata_request_overrides` template with official param
  names (`category_ids`[], `delivery_type`, `need_all`, `page_size`); category_ids left empty pending validated IDs (not
  guessed). **§8 brand/IP screening PRESERVED** — no native brand-exclusion param exists; fn_is_branded_or_ip_sensitive
  at publish remains the control.
- **§9 estimates:** Kalodata sales/GMV reaffirmed as PLATFORM_REPORTED provider estimates, not verified transactions.
- **§10 page_size/yield:** credits are **per page** (credit_per_page 0.1), independent of page_size → larger page_size =
  free yield; 4.2 ceiling + schedule unaffected. page_size→25 applied in mig_465; candidate_limit 10→25 left as a
  founder-approvable, credit-neutral lever (auto-research budget-gated fail-closed).
- **Additional acquisition required (reported, not taken):** validated category-ID→name list via (a) $0 accumulation
  from the fixed free pilot, (b) one `category/rank` taxonomy call per market — **undetermined credit cost → needs
  founder spend authorization + pre-call /account/limits check**, or (c) founder-supplied IDs from the docs; plus
  **deploy authorization for mig_465**. No chargeable call, no hosted-image purchase, no new integration.
- **Preserved:** GB/US/DE pilot (bal 12.4, 0.3 spent, 4.2 ceiling, schedule), country isolation, GOLD 11/22, all prior.

---

# §P5G — Kalodata Deployment & Outstanding Commercial Catalogue Closeout (Assignment G, 2026-12-13, from commit 90caa73)

- **G1 mig_465 DEPLOYED (founder-authorized controlled production deploy).** Live-verified: `fn_kalodata_discovery_request` emits `page_size=25`, `need_image=1` (official URL, not paid), contract `v5_category_page25`; `fn_kalodata_ingest_candidates` carries the additive `kalodata_category_hierarchy` capture; migration recorded `20261213021618`. Compatibility: additive, signatures unchanged, country/tenant isolation + image-rights/PAL path (`fn_persist_reference_image` REFERENCE_ONLY) untouched, no unrelated discovery functionality altered.
- **G2 yield raised coherently:** `kalodata_pilot_state.candidate_limit` 10→25 (+ page_size 25 via mig_465). Preserved: GB/US/DE, 1 page/market/day, schedule, end 2026-12-25, **4.2-credit ceiling**, emergency stops, provider budgets, replay. No manual repeat of today's acquisition; no new scheduled job.
- **G2 credit-neutrality — NOW CONFIRMED BY ACTUAL CONSUMPTION (next scheduled cycle already ran):** the daily pilot's 2026-12-13 cycle fired at **02:23 UTC, after** the mig_465 deploy (02:16 UTC), so it ran under page_size=25 / candidate_limit=25. Authoritative `provider_call_budget` ledger for 2026-12-13 = **exactly 3 KALODATA calls (DE/GB/US, one each, `consumed_calls=1` per market)** = **0.3 credit** — identical to 2026-12-12's 3 calls / 0.3 credit under the old page_size=10. Product yield: **73 persisted on 2026-12-13** (candidate_limit 25) vs **24 on 2026-12-12** (candidate_limit 10) — ~3× products at the SAME credit cost (duplicates/rejects today ≈ 75 attempted − 73 = 2). Credit is charged per-provider-call (per-page), independent of page_size, so the change is **genuinely credit-neutral — confirmed, not merely by-design**. Running `est_credits_spent` 0.3→0.6 (2 days × 0.3). Caveat: the Kalodata-account *balance* API has not been resampled since 2026-12-12 (`last_balance` 12.4 / `last_balance_at` still day-1); the internal consumption ledger (call count = credit) is authoritative for the neutrality claim, and a balance resample at the next cycle will reconcile the external figure. 4.2 ceiling intact (0.6 of 4.2 spent). No revert needed — consumption was as expected.
- **G3 category mapping:** reuse the 3 stored Product Detail hierarchies (DE 604579/871560/881928; DE 951432/810000/823952; US 600942/845064/600852 — pri/sec/ter_cate_id). mig_465 adds defensive capture (empty when absent). Not assuming IDs identical across countries (region param retained). Overrides stay DISABLED until IDs+meanings validated. Andrew Lin already contacted by founder (brand-exclusion / country consistency / filter credit cost) — NO duplicate correspondence sent.
- **G3 EMPIRICAL FINDING — the free daily pilot does NOT self-populate category IDs (corrects an over-optimistic P5F "Next" note):** after the 2026-12-13 cycle, **0 of the 73 new rows** (and 0 of all 237 KALODATA rows) carry a captured `kalodata_category_hierarchy`. This confirms — not assumes — that the **product/rank discovery endpoint does not return `pri/sec/ter_cate_id`** in its row payload; only the (separate, chargeable) Product Detail endpoint does. mig_465's capture is live and correct, but it has nothing to extract from product/rank. **Consequence:** category IDs will accrue at $0 only when Product Detail is called on specific products (as in BE358/359, the source of the 3 stored hierarchies) — they will NOT flow from the free daily discovery pilot. A validated category-ID→name list therefore requires one of: (a) Product Detail calls on a sample (chargeable, needs authorization + pre-call `/account/limits`), (b) the `category/rank` taxonomy endpoint (chargeable), or (c) the Kalodata knowledge guide. The earlier "then self-populates pri/sec/ter_cate_id at $0" expectation is withdrawn.
- **G4 candidate_source_enabled=false root cause:** added in **mig_394 (BE367)**, DEFAULT false, set TRUE only for CJ+ALIEXPRESS. It gates the **supplier-sourcing** candidate lookup (deliberate SUPPLIER onboarding), explicitly SEPARATE from content-display rights. Kalodata is a market-intelligence provider, not a supplier → false is CORRECT and must stay false. **Resolution:** eligible generic Kalodata products ARE eligible for the governed publication pathway — `fn_catalogue_publish` gates on `display_derived_cleared` (TRUE for Kalodata) + brand/IP + opportunity decision, NOT on candidate_source_enabled. The earlier E§2 exclusion conflated the two; corrected. No config change; no separate authorization needed (changing the flag would be wrong).
- **G5 residual brand/IP corrections (mig_466 DEPLOYED):** the 3 named leakers classified GENERIC_OK; inventory scan found equivalents. Added 25 distinctive, low-false-positive tokens to `commerce_product_brand_registry` (grand theft auto / gta vi / gta 6 / playstation / ps5 / one piece tcg / dominance of god / ninja luxe / ninja crushboss / ninja crispi|foodi|creami|blast / lenovo / ideapad / honor magic / tefal / moulinex / cookeo / sodastream / maybelline / labello / vera bradley / jacquemus / bear brand). Deliberately NOT blanket 'ninja'/'honor'/'one piece'/'ulta'/'kinder' (false-positive risk). `fn_brand_g5_selftest` **all_pass=true** (14 positives flag; 8 generics incl. "One Piece Swimsuit"/"Ninja Costume"/"Honor Roll" stay GENERIC_OK). Kalodata pool 108→91 GENERIC_OK (17 more correctly flagged). Niche beauty/fragrance long-tail (d'Alba, Skintific, BPerfect, GRWM, blk cosmetics, Purelei, Harumiya, Rayhaan) flagged for FOUNDER REVIEW, not bulk-added.
- **G6 image eligibility reconciled (consistent, no defect):** all Kalodata image assets carry a `source_url` reference (146 rows) but **ZERO `storage_ref`**; rights_state PROVIDER_DISCOVERY_REFERENCE (REFERENCE_ONLY). "145/164 imaged" = availability; "0 cleared" = publication display-eligibility (`fn_catalogue_publish` selects `storage_ref … not null` → `image_state=PENDING_AUTHORIZED_MEDIA`). platform_catalogue holds 1 row (0 Kalodata), so no subscriber sees any Kalodata image. No data/mapping defect; nothing unlocked; REFERENCE_ONLY + attribution preserved. Surfacing rights-cleared Kalodata research images is a founder-gated FE decision (Lovable; out of scope; no hosted-image purchase).
- **G7 governed private projections — architecture blocker (no fabrication):** the 6 eligible CJ candidates (alarm clock, aroma diffuser 550ml, Rain Cloud humidifier, blue floral mirror, dual-lens dash cam, vinyl record player; excluded: coquette-mirror dup, hidden dash-cam compliance, theater-projector / gua-sha / Christmas-lamp UNECONOMIC) have **no commerce_products anchor** (supplier-catalog rows only). The existing governed functions can't project a raw supplier row: `fn_catalogue_adopt` reads the PUBLISHED platform_catalogue (publication forbidden pre-approval) and `fn_materialize_supplier_first_resolution` requires an existing commerce_products uuid. The canonical engine (`fn_product_decision_customer`) likewise needs a commerce_products + opportunity decision. **Genuine canonical record available:** star projector `e453eed4` (GB) = WATCH / PROFITABILITY_UNKNOWN (NO_SUPPLIER_BINDING). Alarm-clock supplier evidence captured (identity/2 variants/6931 stock; freight/landed GB UNKNOWN). The missing piece is a small **governed supplier-scan → founder-tenant commerce_products research-projection** path (+ baseline opportunity decision from stored CLOSE_COMPARABLE demand) — a bounded new build, flagged for authorization; NOT built here (not "reuse existing"; would risk malformed/ungoverned rows). No shared publication performed.
- **G8 shipping + consumption:** alarm clock stored `shipping_country_codes=["CN","CN_US"]` → verified CN→US line, **no GB/CN_GB line** → GB freight correctly fail-closes (freight/landed GB UNKNOWN; guard not bypassed; no fabricated codes). US freight calculable but not acquired (no new manual chargeable acquisition this assignment; CJ free-quota untouched). Consumption reconciled, no reset: DataForSEO $0.18 used / **$0.54 remaining** of the ≤$0.72 additional (config restored disabled/SG/526000); CJ **5/8 across 2 products**; PricesAPI **1** targeted request (6 trial cr); Lovable **0**.
- **G9 subscriber acceptance BLOCKED:** `STRATELOQ_QA_*` unset this session; 9 areas cannot run; harness reusable; Remote Control unavailable; no founder-auth substitution. Unblocks on founder env-var config + new session.
- **G10 records:** §P5G + Build Evidence row 552 + commit on claude/sharp-archimedes-n0l0tl; mig_465 + mig_466 deployed + recorded. No new integrations/subscriptions/credit purchases; 0 Lovable; no hosted-image purchase. Package 6, PIA.01–11, service extensions pinned; 18 markets + country isolation + GOLD 11/22 preserved. **Package 5 remains OPEN** (commercial acceptance: 9-area + publication approval + supplier-projection build outstanding).

---

## §P5H — Supplier-Led Research & Subscriber Catalogue Activation (Assignment H) — 2026-12-13

Continues from commits 0162cb1/e53bff5 (mig 465–466, Build Evidence 552). Keystone: the governed supplier-led research projection the G7 report flagged as a bounded new build.

- **H1 — Governed supplier-led research projection (mig_467, DEPLOYED):** new `fn_project_supplier_led_research(tenant, source, supplier_product_id, market, price_query, run_decision, persist)` — a thin GOVERNED WRAPPER over the existing architecture (mirrors the `fn_catalogue_adopt` insert shape, registers in `monday_opportunity_registry`, records a NON-exact candidate binding in `commerce_cross_supplier_identity`, and drives the existing canonical pipeline `fn_assemble_real_product_market` + `fn_pod_evaluate` with `pulse.suppress_dispatch=on`). Enforces all 11 required controls: founder-only CALLER (`fn_is_founder`) + founder-only TARGET tenant (`fn_is_founder_uid`); country isolation (market must be `ecommerce_eligible`; per-market rows; per-country decisions); source-rights eligibility (`catalogue_source_rights.candidate_source_enabled`, CJ=true); product/variant identity integrity (deterministic `supplier_research:<canon>:<pid>` identity, basis `platform_id`, NEVER promoted to exact — `supplier_identity_state=SUPPLIER_NATIVE_NOT_EXACT_VERIFIED`); idempotent product-market dedup (UNIQUE `(user_id,product_identity)` + UNIQUE `(tenant,product)` registry array-merge + per-market decision); brand/IP (`fn_is_branded_or_ip_sensitive`) + compliance (`fn_compliance_pregate`) screening; supplier provenance (extended carries source/pid/cost/weight/shipping); honest classifications (`SUPPLIER_LED_RESEARCH_CANDIDATE`, bound=false, variant_verified=false); PRIVATE default (`visibility=TENANT_PRIVATE`); no auto-publication (never writes `platform_catalogue`); no auto-spend (dispatch suppressed; no budget consumed). **Does NOT manufacture exact identity from supplier ids/names.** Regression `fn_supplier_led_research_projection_selftest` **all_pass=true** (T1 authorized projection, T2 duplicate prevention [1 row], T3 cross-country isolation [2 isolated markets], T4 unauthorized caller FORBIDDEN, T5 incomplete/brand/compliance blocks), self-cleaning.
- **H2 — Actual private projections + canonical engine:** 5 of the 6 shortlisted candidates projected (founder-private, `TENANT_PRIVATE`, published=false). **Blue floral mirror EXCLUDED** (its only demand evidence is "led hollywood makeup mirror" — a lit vanity mirror, a different product class from a folding compact pocket mirror; projecting it would attach mismatched demand). Canonical `fn_product_decision_customer` verdicts (none winning/profitable; all `PROFITABILITY_UNKNOWN`, `supply_confidence=NOT_ACCEPTABLE`, not high-potential-eligible): alarm clock US `a7c70682` = **INSUFFICIENT_EVIDENCE**; dual-lens dash cam US `d7491e90` = **WATCH** (opp 74); Rain Cloud humidifier DE `62f63c59` = **AVOID**; 550ml aroma diffuser GB `701df597` = **AVOID**; vinyl player GB `3a3976c5` = **INSUFFICIENT_EVIDENCE**. BE253 Rain Cloud enrichment reused; no repeat supplier query/stock/freight calls.
- **H3 — Authorized Kalodata research-image delivery (storage gap CLOSED):** the deployed resolver `kalodata-research-image-url` → `fn_product_image_signed_ref` (private bucket `pulse-research-reference`, short-lived signed URL, REFERENCE_ONLY, tenant-safe, no download) was blocked solely because **storage_ref was never populated for ANY provider**. Built the missing cache worker: edge `kalodata-image-cache` (nonce-authorized reuse of the discovery pattern; service-role; host-allowlisted to TikTok/Kalodata CDNs; re-checks `display_cache_images_cleared`; REFERENCE_ONLY/no-download/PAL preserved) + founder-only dispatcher `fn_kalodata_image_cache_dispatch` (mig_468). Sample of 3 → CACHED (verified storage_ref + content_hash + bytes); then wider inventory → **215/220 Kalodata primary research images CACHED, 0 eligible uncached remaining** (5 skipped = non-primary / demo-tenant). **No Kalodata acquisition credit consumed; no hosted-image purchase.**
- **H4 — Kalodata publication approval batch (`docs/H-KALODATA-PUBLICATION-APPROVAL-BATCH.md`):** screened full inventory (235 distinct → 147 classifier-GENERIC_OK → ~8 after manual curation). **Honest finding:** the Product-Rank "top sellers" pool is overwhelmingly branded cosmetics/fragrance/apparel, creator drops and live-sale/advent/mystery bundles — few genuine generics. 8 individual approval records prepared (ELIGIBLE, PENDING founder approval; nothing published — `platform_catalogue` still 1 row). Registry-gap brands (P. Louise/d'Alba/BPerfect/Cult Beauty/Legami/Rayhaan/GRWM/Ariat/Cecotec/Halara/Beckett/Trespass/… + bare "Ninja") flagged for review, not bulk-added. `candidate_source_enabled` stays false. Distinctions labelled: estimated TikTok-Shop sales NOT PERSISTED; category UNKNOWN (tiktok_shop constant); supplier-native identity only; NO independent identity verification.
- **H5 — Category taxonomy acquisition prep (`docs/H-KALODATA-CATEGORY-TAXONOMY-ACQUISITION-PREP.md`):** product/rank returns no hierarchy (0/237); only 3 stored Product Detail hierarchies (9 unnamed IDs), 0 category/rank rows. Prepared exact bounded request = 1 `category/rank` L1 call per GB/US/DE (region/category_level=1/last7Day/page_size 100). Credit cost UNDETERMINED (confirm via free `/account/limits` or the Kalodata guide before any call). Needs a minimal `category/rank` edge adapter (none exists) + founder spend authorization + separate max-calls=1 budget; NOT the reserved daily allowance. mig_456 overrides stay DISABLED. Andrew Lin already contacted (no dup). Live balance: internal ledger ≈12.1 cr (last API sample 12.4, 2026-12-12).
- **H6 — Commercial profitability closeout (`docs/H-COMMERCIAL-PROFITABILITY-CLOSEOUT.md`):** strongest-to-complete = **alarm clock US** (DataForSEO ≈390/mo demand + CJ identity/2 variants/6931 stock verified; CN_US freight line exists); single smallest remaining acquisition = **1 CJ `freight.calculate` CN→US** (within the CJ 3-call / two-product scope) → landed cost → margin. Rain Cloud DE blocked (ships GB only); dash cam out of CJ scope. UNKNOWN preserved; NOT executed (no additional manual chargeable acquisition). Remaining authorizations unchanged (DataForSEO $0.54; CJ 3 calls; PricesAPI 0; Lovable 0).
- **H7 — Subscriber browser acceptance: BLOCKED.** `acceptance_harness.cjs` present/reusable; `STRATELOQ_QA_EMAIL`/`PASSWORD` UNSET (presence checked, values not exposed); 9 areas cannot run; no founder-auth substitution.
- **H8 — Records:** mig_467 + mig_468 deployed + committed; edge `kalodata-image-cache` version-controlled; 4 H docs + this §P5H; Build Evidence row 553. Safety verified: emergency_stop/cj_live/brightdata_live false; DataForSEO disabled/SG/75000/526000; no CJ/DataForSEO active budgets; Kalodata pilot UNCHANGED (GB/US/DE, candidate_limit 25, ceiling 4.2, 0.6 spent, end 2026-12-25 — today's 3 calls are the scheduled pilot, not H); PricesAPI trial untouched. **No new integrations/subscriptions/credit purchases; 0 Lovable; no hosted-image purchase; no publication.** 18 markets + country isolation, founder-only restrictions, PAL, billing/invitation controls, provider rights, GOLD 11/22, Package 6, PIA.01–11, service extensions preserved. **Package 5 remains OPEN.**

## §P5I — Commercial Catalogue and Evidence Closeout (Assignment I) — 2026-12-13

Continues from commit e5f99c6 (mig 467–468, Build Evidence 553). Keystone: resolve the demonstrated Kalodata publication-image delivery gap and the per-product metrics omission; one governed CJ freight call; independent GB evaluation; taxonomy minimum-sequence prep. All backend only; **0 Lovable spend; no new integrations/subscriptions/credit purchases; no hosted-image purchase.**

- **I1 — Kalodata publication-image compatibility (mig_469 DEPLOYED; edge `catalogue-image-url` DEPLOYED):** two demonstrated backend defects fixed via the existing architecture. (a) `fn_catalogue_publish` v4 — the image gate had only AUTHORIZED (open commercial-redistribution rights, which research-reference sources like KALODATA do NOT hold) or PENDING_AUTHORIZED_MEDIA; added the missing **`AUTHORIZED_RESEARCH_REFERENCE`** state for a CACHED research-reference image whose recorded rights permit authenticated display (`display_cache_images_cleared` + CACHED storage_ref + rights class RESEARCH_REFERENCE_ONLY/AUTHORIZED_FOR_AI_REFERENCE), with `image_authority` on the return/provenance. (b) `fn_catalogue_browse` v3 — removed a founder-private leak: it returned the RAW `image_ref` (the founder-tenant private storage path `pulse-research-reference/<founder-uid>/…`) to subscribers; now returns `image_available`/`image_authority`/attribution and the raw ref ONLY for open AUTHORIZED rows. (c) new `fn_catalogue_image_signed_ref(catalogue_id)` — catalogue-scoped reader, founder/entitled-subscriber/internal gated, REVOKEd from PUBLIC/anon. (d) subscriber edge `catalogue-image-url` mints a short-lived (300s) signed URL with the caller's JWT; private path resolved server-side, never returned. Self-cleaning selftest `fn_catalogue_publication_image_selftest` **all_pass=true** (publish→AUTHORIZED_RESEARCH_REFERENCE→reader resolves REFERENCE_ONLY→browse-no-leak→withdrawn-denies→row deleted). 215 real cached objects confirmed in `storage.objects`. **HONEST BOUNDARY:** the full authenticated-subscriber HTTP round-trip (entitled-subscriber JWT → edge → 200 image) is NOT live-verified (cannot mint a subscriber JWT in-session — same class as the I9 QA-credential blocker); verified = backend chain + object presence + identically-patterned deployed edge. Authenticated subscriber image delivery is NOT claimed as live-confirmed.
- **I2 — Eight individual publication approval records (`docs/I-KALODATA-PUBLICATION-APPROVAL-RECORDS.md`):** complete per-product records (exact title+UUID, Kalodata native id, country, cached-image status, brand/IP, market evidence+observation dates, identity classification, supplier status, canonical verdict, profitability, publication recommendation). Per-product sell-side compliance review: US garbage bags LOW; **US hair-towel #2 + satin-pillowcase #3 downgraded to HOLD — founder brand-review** (see I4 Kitsch finding); DE mini-fridge electrical, air-duster/lunchbox lithium-battery, squishy/projector children's — all ELEVATED. **Research publication ≠ permission to sell:** research-catalogue eligibility and sell permission are separate; electrical/battery/aerosol/children's conformity gates flagged regardless of the classifier returning no restriction. One consolidated batch; nothing published (`platform_catalogue` 0 Kalodata rows); no publish without founder approval.
- **I3 — Kalodata sales/GMV ingestion correction (mig_470 DEPLOYED):** inspected the official Product-Rank contract, the ingestion mapping, and retained evidence. **Finding:** the ingestion already extracts the provider ESTIMATES (revenue/GMV, est. sales units, revenue-growth, selling price, launch date, live/video/showcase channel split) and writes them into the `COMMERCE_PRODUCT_NATIVE` commerce_signal (via `fn_discovery_signal_normalize`, UNKNOWN-is-null), but never mirrored them onto `commerce_products.extended` — so a per-product read showed no sales (the H4 symptom). Fix = `fn_kalodata_ingest_candidates` v3 adds a `kalodata_metrics` object to the extended write (provider-supplied fields only, jsonb_strip_nulls, labelled `PLATFORM_REPORTED`/`PROVIDER_ESTIMATE`, market-scoped, observed_at). Backfill `fn_kalodata_backfill_product_metrics` reuses RETAINED signals (NOT re-acquisition, no provider call, $0): **235/237 updated**, 2 skipped (no retained signal — honest, no fabrication). Selftest **11/11 all_pass** (incl. provider-supplied 0 kept, no-metrics-when-absent). Ranking position is never stored as sales; country-isolated; no historical re-acquisition.
- **I4 — Residual brand/IP screening (mig_471 DEPLOYED):** swept the current inventory (473 distinct titles) and added **83 distinctive brand tokens** to `commerce_product_brand_registry` (Beckett, Cecotec, Halara + 80: L'Oréal, Dolce & Gabbana, Rabanne, Victoria's Secret, SKINTIFIC, Dr.Melaxin, d'Alba, Siemens, Roborock, VEVOR, tonies/Toniebox, National Geographic, SEGA Homestar, Thames & Kosmos, Jura, Moccamaster, AeroPress, Bodum, Smeg, Kitsch, …). Deliberately **excluded ambiguous blanket tokens** (nebula, galaxy [stays inactive], discovery, bare reef, kinder [German "für Kinder"], frankly, grind, bare sega → used "homestar"/"sega toys"). Selftest **28/28** (21 brands flag; 7 ambiguous/generic stay generic); verified **zero false positives** across all 473 titles (90 flagged, each a genuine brand). **Kitsch finding (review-required):** the inventory's "Kittens XL Hair Towel Wrap" + "Satin Pillowcase in Kittens" share the "Kittens" line with the explicitly-named "Kitsch Kittens Hair Perfume Duo" and are plausibly Kitsch-branded with the brand dropped from the title; a bare "kittens" token was NOT added (colourway, not a brand), so I2 records #2/#3 are downgraded to HOLD for founder brand-review rather than silently published as generic.
- **I5 — US alarm-clock CJ freight (ONE governed live call; $0 cash):** reconciled the stored evidence first — the authoritative CJ supplier product `2103…`→ actually `2609190113211625100` carries two variants (vid `2609190113211626000`/`…626001`, SKU-prefix CJYD3177413, **320g**, $7.29; the projection's 300g was a packing estimate), shipping `[CN, CN_US]`, stock **6931** re-verified **today**; the CN_US line makes CN→US freight executable (unlike GB, which correctly fail-closed earlier for no line). Opened a bounded single-call CJ budget + engaged the master switch, dispatched ONE `freight.calculate` CN→US qty 1 via the governed `fn_cj_execute_dispatch`→`cj-execute` edge (nonce-bound, founder-only, audit `allowed=true`/1 pt), then **closed the budget and restored the master switch OFF**. Live result: 21 options, cheapest **CJPacket SP Sensitive $9.12 (7-13d)**, fastest YunExpress Sensitive $11.27 (4-7d); persisted as `freight_evidence_us` (service/price/delivery/timestamp). **Product+freight subtotal $16.41** ($7.29 + $9.12) — explicitly distinct from full landed cost (duties/customs, platform/payment fees, advertising, returns, packaging all UNKNOWN, never 0). Canonical engine (`fn_product_decision_customer`) = **INSUFFICIENT_EVIDENCE / PROFITABILITY_UNKNOWN** (NO_SUPPLIER_BINDING, supply NOT_ACCEPTABLE): not labelled profitable — precise missing evidence = supplier binding + independent US identity + independent US selling price + full selling expenses.
- **I6 — Independent GB Rain Cloud evaluation:** NO transfer of the DE verdict. Inspected GB-specific evidence (none existed: no GB evaluation, no market signal; only a broad DE registry query). Reused `fn_project_supplier_led_research` for a governed GB private projection with an **exact** product query (not the broad 74k/mo aroma-diffuser term), $0, no new CJ acquisition (reused stored supplier `2103378852506546177`, ships GB). The canonical engine produced an **independent GB evaluation (GBP, score 40 / customer-opp 58, WATCH)** alongside the pre-existing **DE (EUR, score 62.7, WATCH)** — different scores and currencies prove independence. GB blockers: MARKET_PRICE_NOT_LOCALLY_VALIDATED, country_demand_not_established, SATURATION_UNKNOWN, ECONOMICS_UNKNOWN, COMPLIANCE_UNVERIFIED → GATHER_EVIDENCE, PROFITABILITY_UNKNOWN. Broad aroma-diffuser demand was NOT used as exact-product demand.
- **I7 — Minimum category-taxonomy acquisition sequence (no spend):** refined the H5 prep (`docs/H-KALODATA-CATEGORY-TAXONOMY-ACQUISITION-PREP.md`, I7 addendum). L1-only lacks specificity; minimum validated-ID sequence is staged + branch-gated — Stage 1 L1 map (3 calls GB/US/DE, validates whether the 9 stored numeric IDs resolve to names and whether an id means the same per country), Stage 2 targeted L2/L3 ONLY on generic-sourceable L1 branches (≤3 branches/country). An override is only usable with its id **and** level **and** country; validation gate = name+level+country before any mig_456 enablement. Prepared the smallest adapter where none existed: `supabase/functions/kalodata-category/index.ts` — a standalone `category/rank` adapter mirroring the discovery edge's canonical X-API-Key + trusted/nonce gate, **inert** (no DB writes, no ingestion, no mig_456 mutation; returns rows for human validation), **NOT deployed**. No chargeable request executed; reserved daily allowance untouched; mig_456 DISABLED; Andrew Lin not re-contacted.
- **I8 — Provider balance + authorization reconciliation:** **CJ** = 6/8 consumed today (star projector: query+freight+stock; alarm clock: GB query + GB stock + US freight) → matches the authorized "5 prior + 1 alarm-clock freight = 6, **2 remaining**"; NOT reset or expanded; the I5 budget is closed and the master switch is OFF. **Kalodata** authoritative balance **12.4** (API-sampled 2026-12-12 22:36) → est ~12.1 current after today's scheduled pilot page (est_credits_spent 0.6, ceiling 4.2); the free broker's 0 is an EMPTY-CACHE value, NOT reported as actual; no one-shot nonce-gated live resample is callable from the SQL context, so the last authoritative sample is retained. **DataForSEO** ≈$0.54 under enforced budgets (valid controls); **PricesAPI** 0 manual (only the standing automation monitoring trial, 90/168, expires 12-18). No additional manual DataForSEO/PricesAPI acquisition. (One expired KALODATA DE pilot budget, consumed 1/1, expired 03:53 — inert, fail-closed by expiry.)
- **I9 — Subscriber acceptance (reused `acceptance_harness.cjs`):** QA env checked without exposing values — `STRATELOQ_QA_EMAIL`/`STRATELOQ_QA_PASSWORD` NOT set. Ran the live unauthenticated baseline against www.strateloq.com: **route-guards 4/4 PASS** (/workspace and founder-only /workspace/creative, /my-campaigns, /store all redirect to /auth when signed out). The 9 authenticated areas = **BLOCKED_NO_CREDENTIAL** (exact retained blocker; standard email+password flow needs a founder-provided QA subscriber credential; Google/OTP unavailable; password-reset forbidden). No founder-auth substitution; no rebuild.
- **I10 — Records:** mig_469/470/471 deployed + committed; edges `catalogue-image-url` + `kalodata-category` (prepared, not deployed) version-controlled; docs (I publication records, H5 taxonomy I7 addendum, this §P5I); Build Evidence row 554. **Safety at closeout:** emergency_stop=false, cj_live_calls_enabled=**false** (restored), brightdata_live=false; no active CJ/DataForSEO budgets (I5 closed); Kalodata pilot UNCHANGED (GB/US/DE, candidate_limit 25, page_size 25, 1 page/market/day, ceiling 4.2, est 0.6 spent, end 2026-12-25); PricesAPI monitoring trial untouched. **No new integrations/subscriptions/credit purchases; 0 Lovable; no hosted-image purchase; no publication.** 18 markets + country isolation, Product Asset Lock, founder-only restrictions, invitation-only founding-member access, billing controls, provider rights (DataForSEO/PricesAPI/CJ/Kalodata), GOLD 11/22, Package 6, PIA.01–11, service extensions all preserved. **Package 5 remains OPEN** until its commercial acceptance requirements (incl. the authenticated subscriber 9-area run and founder publication approval) are satisfied.

## §P5J — Subscriber Intelligence Delivery & Commercial Validation (Assignment J) — 2026-12-13

Continues commit b72c44b (mig 469–471, Build Evidence 554). Backend-only verification + commercial reranking; **$0 cash, 0 Lovable, no new provider calls, nothing published.** Full detail in `docs/J-SUBSCRIBER-INTELLIGENCE-DELIVERY.md`.

- **J1 — Frontend integration: backend ready, FE not wired (no backend defect).** Inspected the real Lovable source (Pulse Implementation `12db6c84`). `fn_catalogue_browse` already returns `image_available`/`image_authority`/`AUTHORIZED_RESEARCH_REFERENCE` (mig_469) and withholds the raw founder path; `catalogue-image-url`+`fn_catalogue_image_signed_ref` deployed. But the catalogue FE (`platform-catalogue-contract.ts`/`shared-catalogue.tsx`) renders images ONLY for `image_state==="AUTHORIZED"` with the raw `image_ref` → a published research-reference product shows a compact no-image card; it never calls `catalogue-image-url` and ignores `image_available`/`image_authority`. The Product Intelligence Explorer (`fn_product_explorer`, sourced from `commerce_signals`) already delivers est. sales/revenue/price/currency/verified-growth%/observation-freshness, but not `launch_date`/`channel_revenue`/period/`PROVIDER_ESTIMATE` label; no FE reader consumes `extended.kalodata_metrics`. **No backend contract defect** (backend is ahead of FE; no leak — FE's AUTHORIZED-only guard + backend's withheld ref). Prepared ONE consolidated patch (FE-A catalogue signed image; FE-B metrics+provenance chip; BE-pair additive explorer/browse projection, prepared not deployed) — **~6–10 Lovable credits, NOT executed, founder authorization required.** Design/isolation/attribution/REFERENCE_ONLY/PAL preserved; no raw payloads or private paths exposed.
- **J2 — Eight complete publication records returned (actual contents, with recovered metrics)** — in the J doc: garbage bags US (GMV $230,765 / 5,268 / +37.03% / $43.81 / showcase-driven); hair towel US ($108,530 / 6,034 / +12.28% / $17.99) **HOLD-Kitsch**; satin pillowcase US ($214,420 / 11,006 / **−48.51%** / $19.48) **HOLD-Kitsch**; DE mini-fridge (€10,595 / 295 / +283% tiny-base / €35.92, electrical), air-duster (€22,260 / 1,391 / +15.79% / €16, battery), lunchbox (€14,088 / 751 / −36.41% / €18.76, battery+food), squishy (€20,990 / 1,149 / **−71.76%** / €18.27, children's), projector-game (€19,443 / 225 / +79.30% / €86.41, children's-electronic). All: supplier-native-unverified identity, no binding, CACHED research image, PROVIDER_ESTIMATE labels, canonical INSUFFICIENT_EVIDENCE / PROFITABILITY_UNKNOWN, category UNKNOWN. Recovered metrics **reinforce** the prior verdicts (video-creator spikes; several declining; none a verified winner). Research-pub ≠ permission-to-sell; #2/#3 HOLD for brand; #4–#8 sell-BLOCKED for electrical/battery/children's conformity. Nothing published.
- **J3 — Reranked candidates.** Raw GMV surfaces mostly non-sourceable live-sale bundles/cosmetics coffrets/fragrance sets/card breaks (rejected). **5 market-led generics:** Sheep Yarn Holder US (cleanest, no electrical/children's), RGBIC Floor Lamp US, Cat Projection Pet Toy US, Garbage Bags US (market-intel only — see J5), Ladybug Projector Toy US (growth = launch artifact). **5 supplier-led (all WATCH/UNKNOWN):** alarm clock (freight resolved), dash cam, rain cloud, aroma diffuser, vinyl player. Dedup clean; each candidate's smallest missing evidence = **independent market selling price + verified identity** (+ freight/landed cost for supplier-led). TikTok-Shop sales ≠ total country demand; high revenue alone ≠ winner.
- **J4 — US alarm-clock assessment.** Weights reconciled as distinct fields: 300 g = projection product estimate, **320 g = authoritative CJ packed variant weight** (governs the $9.12 freight). Stock reconciled: **6,931 = China/factory-warehouse inventory; CJ overseas-warehouse = 0** (ships CN→US, not US-stocked). US eval WATCH/confidence NONE; no independent US price/identity. Canonical (reused I5): INSUFFICIENT_EVIDENCE / PROFITABILITY_UNKNOWN; product+freight subtotal **$16.41** is the only verified economic fact. Precise remaining: independent US retail price + identity verification + full selling expenses. No GB transfer; no re-acquisition; no fabricated binding/profitability.
- **J5 — Garbage bags vs supplier inventory.** Config established first: US/USD, ~7-day window, **160-ct 13-gal pack at $43.81 (≈$0.27/bag), NOT one bag**. Supplier catalogue (1,318 CJ items) search → **no legitimate comparable** (only neck-pillow false-hits + 3.5–7.5 kg decorative lamps, all rejected). Garbage bags is heavy/bulky/low-value-density → structurally unsuitable for cross-border fulfilment despite top GMV. No other recovered generic has a ready supplier match in existing inventory. **Recommendation: do not pursue garbage bags as a sourcing target (market-intelligence only);** any Kalodata→supplier binding needs a new authorized CJ search (out of scope). Already-supplier-backed opportunities = the 5 supplier-led projections. No chargeable acquisition.
- **J6 — Taxonomy budget.** Accepted the prepared `kalodata-category` adapter + staged plan (not rebuilt; Andrew Lin contacted; undeployed; mig_456 disabled). Exact bounded budget: **3 L1 calls (GB/US/DE)** + **≤9 targeted L2** (≤3 generic-sourceable branches/market) + **≤3 L3** on demonstrated need = **≤15 calls**, each per-market max-calls-capped (not the daily allowance), free `/account/limits` pre-flight before any chargeable call. L1-only is NOT adequate. Stop condition: stop once validated id→name→country map covers the generic-sourceable launch categories; validation gate (name+level+country) before any mig_456 enablement. Founder authorization still required.
- **J7 — Operating-cost model (measured update to §P5E).** Measured: Kalodata 0.6 cr (3 mkts), DataForSEO $0.54, PricesAPI trial 90/168, CJ 6/8 = $0, image cache 215 objects (~negligible storage). Fixed (infra/plans) dominate launch scale; variable per-sub ≈ only Kalodata detail credits (cache-reused). Grid 10/50/100/500/1000 × low(0.1)/expected(0.3)/high(0.8) cr/sub returned. **Not zero marginal; unknowns returned explicitly** (Supabase/Lovable/Kalodata plan $, domain/email, founder AI, real per-sub Kalodata-detail rate) — no invented invoice values.
- **J8 — Subscriber acceptance: BLOCKED_NO_CREDENTIAL retained.** QA env (`STRATELOQ_QA_EMAIL`/`PASSWORD`) unset (names-only check). Unauth guards 4/4 already passed (I9, not repeated). The 9 authenticated areas incl. catalogue image round-trip + recovered-metric presentation cannot run; no founder-auth substitution; harness not rebuilt.
- **J9 — Provider/safety preserved.** Pilot unchanged (25/25, 1/day/market, 4.2 ceiling, end 2026-12-25); CJ 2 remaining, DataForSEO $0.54, PricesAPI/Lovable 0; monitoring trial preserved; no reset/expand; no manual chargeable acquisition; empty-cache 0 not reported as actual balance (12.4 authoritative → ~12.1).
- **J10 — Records:** `docs/J-SUBSCRIBER-INTELLIGENCE-DELIVERY.md` + this §P5J; Build Evidence row 555. Safety at closeout: emergency_stop/cj_live/brightdata_live false; no active CJ/DataForSEO budgets; 235 products carry kalodata_metrics; 224 brand tokens active; platform_catalogue 1 row / 0 Kalodata. **No new integrations/subscriptions/credit/Lovable; no publication.** 18 markets + country isolation, PAL, founder-only, invitation-only, billing controls, provider rights, GOLD 11/22, Package 6, PIA.01–11, service extensions preserved. **Package 5 remains OPEN** (outstanding: the consolidated FE patch + credits; authenticated 9-area acceptance incl. image round-trip; founder publication approval incl. #2/#3 brand resolution; taxonomy acquisition authorization).

## §P5K — Frontend Activation & Commercial Catalogue Completion (Assignment K) — 2026-12-13

Continues commit e4c7b6b (Build Evidence 555). **Executed** the J-prepared frontend patch + taxonomy acquisition under the K authorizations: **5.679 Lovable credits** (≤10, target ~6) + **0.3 Kalodata credits** (3 of ≤15 taxonomy calls, ≤1.5 cr). No other cash/credit/subscription. Mig_472 deployed+committed; `kalodata-category` adapter deployed (v2); mig_456 overrides ENABLED (validated). Nothing published (`platform_catalogue` still 0 Kalodata rows — publication is the standing founder gate).

- **K1 — FE patch deployed to production (actual consumption 5.679 Lovable credits).** One coordinated Lovable build (commit **b6cbef5**) wired the existing catalogue + Product-Intelligence components to the ready backend: `platform-catalogue-contract.ts` now decodes `image_available`/`image_authority`/`attribution`/`metrics`, retains the raw `image_ref` only for `image_state==="AUTHORIZED"` (research-reference raw path discarded), adds `catalogueNeedsSignedImage` + `fetchCatalogueSignedImage` (invokes `catalogue-image-url`, https-validated, component-state only, renews before the 240 s expiry, clears on denial); `shared-catalogue.tsx` renders the signed `AUTHORIZED_RESEARCH_REFERENCE` image with a REFERENCE_ONLY + provider-attribution caption and a provider-estimate metrics block (est. revenue/GMV, est. units, revenue-growth %, observed price+currency, launch date, live/video/showcase channel split, observation date) under a **"Provider estimate"** chip, nulls shown as "—", country-isolated, no download/commercial affordance; the prior AUTHORIZED-only score-confidence rule preserved. **Paired additive backend reader:** `mig_472` (`fn_catalogue_browse` v4) projects per-item `metrics` from the PUBLISHED product's `commerce_products.extended.kalodata_metrics` (PROVIDER_ESTIMATE, labelled; no raw payload/private path; `image_ref` still withheld for non-AUTHORIZED) — deployed and committed to the repo. Build self-test: **149 focused tests + the 3 new translation tests + typecheck all passed.** **Production deploy verified:** Lovable `is_published=true` at commit b6cbef5 (2026-12-13T06:20) and the production source carries `fetchCatalogueSignedImage` in both files; a direct HTTP bundle fetch was **not possible in this environment** (production host `pulse-implementation.lovable.app` not in the network allowlist; the preview host returns "Unauthorized" without a session) — this is an environment limitation, so production-bundle evidence = publish-state at the exact commit + deployed-source grep + the build's passing tests. Approved design + responsive mobile preserved; no second Product Intelligence page.
- **K2 — Taxonomy acquisition executed within budget; mig_456 overrides ENABLED.** Reused the prepared `kalodata-category` adapter (not rebuilt), **deployed** it (v1, then v2 with a `totalRemain`/`mainRemain` balance-extractor fix so its free `balance_probe` reports a number). **Pricing established empirically** (the free `credit/balance` endpoint returns only `totalRemain`/`mainRemain`, NOT per-endpoint pricing, so account-limits was not assumed to confirm cost): one measured US L1 `category/rank` call moved the balance **12.1 → 12.0 = 0.1 credit/call**. Sufficient balance confirmed (12.1→**11.8** final). Ran **3 L1 calls (US, GB, DE)** — each market independently returned the **identical 29-category L1 set** (same IDs/names), which is the evidence that the L1 taxonomy is consistent across the 3 pilot markets (no cross-country ID transfer assumed). **Stopped early** (sufficient validated coverage) — 3 of the authorized ≤15 calls, **0.3 of ≤1.5 cr**; L2/L3 not spent (would not have been used). Validated the **9 generic/sourceable/manageable-fulfilment/reasonable-compliance** L1 categories and **enabled `mig_456`**: `discovery_provider_market_config.kalodata_request_overrides.category_ids = [600001 Home Supplies, 600024 Kitchenware, 600154 Textiles & Soft Furnishings, 604579 Tools & Hardware, 604968 Home Improvement, 603014 Sports & Outdoor, 602118 Pet Supplies, 605248 Fashion Accessories, 824584 Luggage & Bags]` for US/GB/DE; verified via `fn_kalodata_discovery_request` that the product/rank body now carries those `category_ids` with **page_size still 25** and `relevance_overrides_applied=true` (excluded: Beauty/Health/Food/Baby/Kids/Phones&Electronics/Household-Appliances/Computers/Automotive/Furniture/apparel/Jewelry/Toys for compliance/fulfilment/brand risk). Governance: separate per-market KALODATA taxonomy budgets (`KDATA_TAX_K2_US/GB/DE`), consumed + ledgered per call, **closed** at completion; the reserved daily discovery allowance was NOT consumed; Andrew Lin not re-contacted.
- **K3 — Full eight publication approval records (actual contents, exact identifiers + recovered metrics; nothing published):** research-pub ≠ permission-to-sell; all are supplier-native-unverified identity, NO supplier binding, CACHED `AUTHORIZED_RESEARCH_REFERENCE` image, PROVIDER_ESTIMATE/PLATFORM_REPORTED metrics, canonical `fn_product_decision_customer`=INSUFFICIENT_EVIDENCE, PROFITABILITY_UNKNOWN, provider-estimated demand only, category hierarchy UNKNOWN.
  1. **160-Ct 13-Gal Drawstring Garbage Bags** · UUID `0c1b07e3-45c9-46bd-b223-e035551fb6f0` / kid `1732815072448910146` · **US/USD** · GMV **$230,765.22**, units **5,268**, growth **+37.03%**, obs price **$43.81** (160-ct pack), launch 2026-12-05, obs 2026-12-12 (~7-day) · channel showcase $213,257 / live $17,389 / video $120 · image eligible · compliance **LOW** · supplier NONE · profitability UNKNOWN · **Research-pub APPROVE; Sell low-risk** — but market-intelligence only (K4/J5: no sourceable supplier, unsuitable cross-border).
  2. **Kittens XL Hair Towel Wrap** · `e5413704-b252-4463-ab45-1be1a48655c7` / `1732762990517456946` · US/USD · GMV **$108,529.98**, units **6,034**, **+12.28%**, $17.99, launch 2026-11-30, obs 2026-12-13 · video $105,321 · **HOLD — founder brand-review (plausibly Kitsch)** · Research-pub HOLD; Sell HOLD.
  3. **Satin Pillowcase in Kittens** · `0ded9b6d-51bc-45fa-a676-27f66222c1b6` / `1732767738881871922` · US/USD · GMV **$214,420.36**, units **11,006**, **−48.51% (declining)**, $19.48, launch 2026-11-30, obs 2026-12-08 · video $211,339 · **HOLD — founder brand-review (plausibly Kitsch)** · Research-pub HOLD; Sell HOLD.
  4. **4L Mini-Kühlschrank (6-can cool/warm, AC/DC)** · `6fd164b8-d7ce-402e-b8b2-6c144631a09d` / `1730003328834639906` · **DE/EUR** · GMV **€10,595.05**, units **295**, **+283.26%** (tiny base), €35.92, launch 2026-11-20, obs 2026-12-13 · video €10,513 · compliance **ELEVATED electrical** · Research-pub APPROVE; **Sell BLOCKED** pending CE/LVD/EMC/WEEE.
  5. **Cordless electric air duster** · `69df10ac-f5b1-4efc-afe8-951aa2e1a7ba` / `1730017620358568876` · DE/EUR · GMV **€22,260.41**, units **1,391**, **+15.79%**, €16.00, launch 2026-12-04, obs 2026-12-13 · video €22,180 · compliance **ELEVATED Li-battery + electrical** · Research-pub APPROVE; **Sell BLOCKED** pending UN38.3/CE/EU Battery Reg.
  6. **USB heated lunchbox 7200 mAh** · `2bfcf383-3235-45cb-b7ca-b8ccd773f6ee` / `1729999084768172972` · DE/EUR · GMV **€14,087.99**, units **751**, **−36.41% (declining)**, €18.76, launch 2026-11-22, obs 2026-12-13 · video €14,056 · compliance **ELEVATED Li-battery + heating + food-contact** · Research-pub APPROVE; **Sell BLOCKED** pending UN38.3/CE/EU 1935/2004.
  7. **DIY-Squishy-Bastelset (Baozi craft kit)** · `209e24bd-09b7-4108-84a1-10653cb5bca6` / `1729989272901097791` · DE/EUR · GMV **€20,990.14**, units **1,149**, **−71.76% (strongly declining)**, €18.27, launch 2026-11-15, obs 2026-12-13 · video €20,990 · compliance **ELEVATED children's + chemical** (EN71, REACH) · Research-pub REVIEW; **Sell BLOCKED** pending toy-safety + chemical.
  8. **Interactive Projector Shooting Game Set** · `9ce2beea-9aa8-4aa6-9803-4c5b4f92bb71` / `1730024198898555850` · DE/EUR · GMV **€19,443.14**, units **225** (thin), **+79.30%**, €86.41, launch 2026-12-05, obs 2026-12-13 · video €17,833 / showcase €1,610 · compliance **ELEVATED children's electronic + optical** · Research-pub REVIEW; **Sell BLOCKED** pending EN71/electronic/optical. *(Full I-doc: `docs/I-KALODATA-PUBLICATION-APPROVAL-RECORDS.md`; J2 reassessment: `docs/J-SUBSCRIBER-INTELLIGENCE-DELIVERY.md`. No publish without per-product founder approval.)*
- **K4 — Strongest opportunities advanced (existing evidence only; no new CJ/DataForSEO/PricesAPI spend; no fabrication).** (a) **US projection alarm clock** `a7c70682-d709-4802-b1cf-7b89007a8758` — carries NO Kalodata metric (supplier-led CJ opportunity); preserved verified **product+freight subtotal $16.41** (CJ cost $7.29 + verified US freight $9.12, CJPacket SP Sensitive 7–13d; 320 g packed; freight NOT re-acquired). Smallest missing to resolve profitability: **(1) independent US retail selling price** (not CJ cost, not a Kalodata estimate) + **(2) independent identity verification** (barcode/GTIN/authoritative listing to lift SUPPLIER_NATIVE_NOT_EXACT_VERIFIED) + (3) full selling-expense set (duties/platform fees/payment/ad-CAC/returns). (b) **Sheep Yarn Holder** US `e88bc6b0-e121-4433-9727-d43f606b44d0` — Kalodata GMV **$86,682.57**, units **6,001**, **+173.17%**, $14.44, launch 2026-12-05 (channel live $16,234 / video $63,830 / showcase $6,619); cleanest market-led generic (no electrical/battery/children's; light/manageable). Smallest missing: **independent US selling price + verified identity + a sourceable supplier match** (none in the existing 1,318-item CJ catalogue → a new authorized CJ search, out of K scope). (c) **GB Rain Cloud humidifier** `62f63c59-ddea-4bbe-910b-c751ce5b022d` — retained the independent GB evaluation (GBP, score 40 / cust-opp 58, WATCH) distinct from DE (I6); supplier `2103378852506546177` ships GB, cost $8.61. Smallest missing: **independent GB market price + verified identity + GB freight/landed cost + electrical compliance.** All three: PROFITABILITY_UNKNOWN; no supplier binding/seller-saturation/selling-price/profitability fabricated.
- **K5 — Corrected operating-cost model (all cost classes; reuses `docs/E-OPERATING-COST-SCENARIOS-P5E.md` + J7 — not duplicated). The prior "Kalodata detail credits are the only variable subscriber cost" is explicitly RETRACTED:** every *paying* subscriber also incurs **Stripe fees (≈2.9% + $0.30/transaction)** regardless of research usage, and **usage-dependent Supabase capacity** (DB compute/egress, edge invocations, pg_net, image-cache storage) scales with active subscribers (within plan allowance at launch scale; overage is ‹INVOICE›). Measured this cycle: category/rank **0.1 cr/call**; discovery pilot **0.1 cr/page** (×3 markets/day ≈ 0.3 cr/day ≈ ~9 cr/mo shared catalogue build); K2 taxonomy 0.3 cr one-off; DataForSEO $0.54 MTD ($0 committed, experiment); PricesAPI trial 90/168 (→ ~$49/mo after 2026-12-18); CJ 6/8 = $0 (free points); Lovable 99.82 cr MTD (dev build, not per-sub runtime); image cache ~215 objects (~10–20 MB, negligible).
  - **(B) Kalodata credit consumption / month** = ~9 (shared daily-discovery catalogue build) + band×subs (per-sub Product-Detail opens; cache-reused), band low 0.1 / expected 0.3 / high 0.8 cr/sub (expected 0.3 is an ASSUMPTION — no subscriber has yet driven a detail call):

| Subs | Low (0.1) | Expected (0.3) | High (0.8) |
|---|---|---|---|
| 10 | 10 cr | 12 cr | 17 cr |
| 50 | 14 cr | 24 cr | 49 cr |
| 100 | 19 cr | 39 cr | 89 cr |
| 500 | 59 cr | 159 cr | 409 cr |
| 1000 | 109 cr | 309 cr | 809 cr |

  - **(D) Stripe fees / month (revenue-linked variable)** = $0.30 × paid-subs (fixed per monthly charge) **+ 2.9% × monthly revenue**. The $0.30 floor is numeric; the 2.9% needs the launch price (‹APPROVAL PENDING› — pricing table prepared, not set), so revenue is not invented:

| Subs | Stripe fixed floor / mo | Stripe % component |
|---|---|---|
| 10 | $3.00 | +2.9% × (10 × price) |
| 50 | $15.00 | +2.9% × (50 × price) |
| 100 | $30.00 | +2.9% × (100 × price) |
| 500 | $150.00 | +2.9% × (500 × price) |
| 1000 | $300.00 | +2.9% × (1000 × price) |

  - **(A) Fixed monthly cash (subscriber-count-independent):** PricesAPI **~$49/mo** (post-trial, KNOWN) + DataForSEO **$0** committed (KNOWN) + Supabase plan ‹INVOICE› + Lovable plan ‹INVOICE› + Kalodata plan $/credit ‹INVOICE› (converts the credit table above to cash) + domain/email ‹INVOICE›. **(E) Not a subscriber cost:** founder AI/Gemini creative (founder-only). **Separation required by the assignment:** *Known cash* = PricesAPI ~$49/mo, DataForSEO $0, Stripe $0.30×subs floor; *Credit consumption* = the Kalodata table above (+ 0.3 cr one-off K2) and Lovable build credits; *Unknown ‹INVOICE›* = Supabase plan, Lovable plan, Kalodata $/credit, domain/email, and the real per-subscriber Kalodata-detail rate (needs live subscriber data). **Conclusion:** at launch scale (10–100 subs) total cost is **fixed-/plan-dominated**, not credit-dominated; marginal cost per subscriber is **not** Kalodata-only and **not** zero (Stripe + usage-dependent capacity). No invented costs.
- **K6 — Authenticated subscriber acceptance: BLOCKED_NO_CREDENTIAL (retained).** Reused `acceptance_harness.cjs` (not rebuilt); QA env checked names-only — `STRATELOQ_QA_EMAIL`/`STRATELOQ_QA_PASSWORD` **UNSET**. The unauthenticated route-guards already passed 4/4 (I9) — not repeated. The nine authenticated areas (authorized catalogue images, recovered commercial metrics, provider-estimate labels, country-specific evidence, supplier/profitability UNKNOWN states, save+monitoring, research-allowance enforcement, founder-only restrictions, desktop+mobile readability) cannot run without a founder-provided QA subscriber credential (Google/OTP unavailable; password-reset forbidden; no founder-auth substitution). **This is the single remaining acceptance blocker for the K1 FE work to be subscriber-verified.**
- **K7 — Spending controls preserved/verified.** Kalodata scheduled pilot UNCHANGED: GB/US/DE, page_size 25, candidate_limit 25, 1 page/market/day, end 2026-12-25, 4.2-cr ceiling (the mig_456 override only adds `category_ids`; it changes none of these). New conditional authorizations honored: Lovable **5.679/≤10 cr**; Kalodata taxonomy **0.3/≤1.5 cr, 3/≤15 calls**. Existing unused unchanged: CJ **2** remaining (master switch OFF, no budgets), DataForSEO **$0.54** (standing cap, pilot disabled), targeted PricesAPI **0**. PricesAPI monitoring trial preserved (90/168, expires 2026-12-18). Flags: emergency_stop=false, cj_live=false, brightdata_live=false. Taxonomy budgets deactivated. No new subscriptions/credit purchases.
- **K8 — Records:** mig_472 deployed + committed; `kalodata-category` adapter deployed (v2) + committed; this §P5K; Build Evidence row 556. **GOLD 11/22 unchanged** (no GPD unit flipped). 18 markets + country isolation, commercial rights (DataForSEO/PricesAPI/CJ/Kalodata), founder-only features, invitation-only access, billing controls, Product Asset Lock, Package 6, PIA.01–11, service extensions all preserved. **Package 5 remains OPEN** — commercial acceptance not yet satisfied; precise remaining blockers: (1) authenticated subscriber 9-area acceptance (needs QA credential — K6); (2) founder per-product publication approval (incl. #2/#3 Kitsch brand resolution) before any `platform_catalogue` Kalodata row exists; (3) independent market selling-price + verified product identity for the strongest opportunities (alarm clock / yarn holder / rain cloud), and a new authorized CJ supplier search to bind the market-led generics; (4) the launch price decision (Stripe/pricing ‹APPROVAL PENDING›) and the ‹INVOICE› cost inputs for cash unit-economics.
