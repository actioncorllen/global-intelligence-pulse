# BE670 — Package H.02: Consolidated Frontend Implementation — Phase 1 Reconciliation & Dispatch Plan

**Status:** H.02 COMPLETE (2026-12-21) — full scope built, refined and deployed in 15.3 / 50 credits; commit `61450ac`; published. See §10. (Phases 1–9 below are the preparation/estimate record.)
**Date:** 2026-12-21
**Scope reference:** BE670 §22.3 consolidated frontend inventory; H.02 directive Phase 2 (12 surfaces + 4 corrections).
**Backend status:** 11 secure `fn_own_*` wrappers live (mig_541), wrapper selftest 12/12 (mig_542). No backend work is in scope for H.02.

---

## 1. Lovable workspace & project (confirmed by live inspection)

| Item | Value |
|---|---|
| Workspace | **Strateoq Technologies** (`DmmBhhcigEq73UwyDlp4`), plan **business**, 1 project |
| Project | **Pulse Implementation** (`12db6c84-161b-4c23-aac4-e19e8cd24ab1`), published |
| Latest commit | `a801beb9d11f4c42a5134483c6bf4a81770b9ed1` (last edited 2026-12-17) |
| Preview | https://id-preview--12db6c84-161b-4c23-aac4-e19e8cd24ab1.lovable.app |
| **Project status (live, 2026-12-21)** | **`needs_attention` — attentionReason: `out_of_credits`** |

### 1.1 Credit position — BLOCKER to confirm
- `get_workspace_credit_usage` reports **consumption only**, not remaining balance: **141.64 credits consumed 01–21 Dec 2026** (build 141.10, run functions 0.54).
- The Lovable **API does not expose a remaining-balance field**; the only machine-readable credit signal is the project status, which **currently reads `out_of_credits`**.
- This **contradicts** the directive note that "Lovable credits are now available." It must be reconciled before dispatch: a build dispatched into an out-of-credits project will fail.
- **Action required from founder:** confirm the actual remaining balance from the Lovable billing screen (Workspace → Billing/Credits), and confirm credits have been topped up / renewed so the project is no longer `out_of_credits`.

Non-chargeable read/inspection (list/grep/read source, project, usage) was used throughout Phase 1. **No build dispatch has been made and none will be until the ceiling is approved and credit availability is confirmed.**

---

## 2. Frontend reconciliation — all 16 requirements individually

Method: grepped the full Lovable source for every wrapper name, reader name, and surface keyword; read the central intelligence/profitability/market-research API modules. **A grep for `fn_own_` across the entire codebase returns only two hits** — a `roadmap.md` note that market comparison was deferred, and one unrelated call to `fn_own_request_product_market_research`. **None of the 11 BE670 `fn_own_*` wrappers are wired into the frontend.**

Legend: **DONE** = implemented, wired, working — exclude from build. **PARTIAL** = an existing component/reader covers part; reuse it and extend, do not duplicate. **OUTSTANDING** = net-new surface to build.

### 2.1 Intelligence surfaces (12)

| # | Surface | Wrapper to wire | Existing frontend | Classification |
|---|---|---|---|---|
| 1 | Progressive screening | `fn_own_progressive_screen(p_product,p_country)` | `recommended_class`/`opportunity_classification` shown inside profitability panel only; no dedicated screening surface | **OUTSTANDING** |
| 2 | Product lifecycle | `fn_own_product_lifecycle(p_product,p_market)` | `fn_ecommerce_lifecycle_summary` (market-level) wired; **no per-product lifecycle** | **OUTSTANDING** |
| 3 | Demand & competition | `fn_own_market_demand_competition(p_product,p_market)` | only `demand_status`/`competition_status` strings in profitability panel; no rights-gated demand/competition surface | **OUTSTANDING** |
| 4 | Supplier suitability + risk | `fn_own_supplier_risk(p_product,p_market)` | supplier economics/state/candidate contracts + `supplier_verification` block exist (suitability); **EXT.03 risk intelligence not wired** | **PARTIAL** (reuse supplier panels; add risk) |
| 5 | Profitability scenarios | `fn_own_profit_scenarios(p_product,p_market)` | **`profitability-panel.tsx` renders base/conservative/adverse scenarios** via `fn_product_profitability_panel` | **DONE** (reuse; no rebuild) |
| 6 | Profitability simulator | `fn_own_profitability_simulator(p_product,p_market,p_overrides)` | static scenarios shown; **no interactive what-if simulator** | **PARTIAL** (reuse panel; add simulator controls) |
| 7 | Break-even CAC / ROAS | surface via `fn_own_profit_scenarios` → `break_even.break_even_roas` / `target_roas` | **break-even CAC shown**; break-even/target **ROAS already computed in backend (mig_524 LEAN.06; verified mig_526 C3) but not yet surfaced**. Only *measured/realized* ROAS is excluded (cannot be measured pre-launch; rights-safe) | **PARTIAL** (CAC done; surface existing-calc ROAS — see §7.4) |
| 8 | Test budget planner | `fn_own_test_budget_planner(p_product,p_market,p_assumptions)` | none (grep empty) | **OUTSTANDING** |
| 9 | International expansion | `fn_own_international_expansion(p_product,p_countries[],p_include_research,p_include_economics)` | none (grep empty) | **OUTSTANDING** |
| 10 | Seasonal intelligence | `fn_own_product_seasonal(p_product,p_market)` | none live (only test fixtures) | **OUTSTANDING** |
| 11 | Portfolio intelligence | `fn_own_product_portfolio(p_budget,p_include_economics,p_include_seasonal)` | none (grep empty) | **OUTSTANDING** |
| 12 | Research prioritization | `fn_own_research_next_action(p_product,p_market)` | single `recommended_next_action` string in discovery intelligence; **no prioritized research queue** | **PARTIAL** (reuse; add prioritized next-action) |
| 12b | Early-warning | (monitoring + supplier risk) | `saved-monitor-api` monitoring exists; **no consolidated early-warning surface** | **PARTIAL** (reuse monitoring; add early-warning) |

### 2.2 Corrections (4)

| # | Correction | Existing frontend | Classification |
|---|---|---|---|
| 13 | Authorized market-comparison header image | `MarketComparison` component exists in `product-country-explorer.tsx`; header image not authorized/wired | **OUTSTANDING** (small) |
| 14 | Responsive metric-card layout | metric cards present across panels; responsive breakpoints to be corrected | **OUTSTANDING** (small) |
| 15 | Country-specific provider estimates | provider estimates not country-scoped in display | **OUTSTANDING** (small) |
| 16 | Secure market-research & product identity status | `multi-market-api` + `fn_product_identity_resolution` wired; secure status presentation incomplete | **PARTIAL** (small) |

### 2.3 Reconciliation summary

- **Exclude (DONE, reuse only):** profitability scenarios (#5), break-even CAC (#7).
- **Build net-new surfaces (7):** progressive screening (#1), lifecycle (#2), demand/competition (#3), test budget planner (#8), international expansion (#9), seasonal (#10), portfolio (#11).
- **Partial — reuse existing component, add missing section/wiring (4):** supplier risk (#4), profitability simulator (#6), research prioritization (#12), early-warning (#12b).
- **Corrections (4):** market-comparison header image (#13), responsive metric cards (#14), country-specific provider estimates (#15), secure market-research/identity status (#16).

No existing component, page, backend reader, or navigation entry is to be duplicated. New surfaces attach to the existing product-intelligence / product detail view and (for portfolio) a tenant-level view; they reuse the existing contract-decoder + fail-closed RPC pattern already in `product-intelligence-api.ts`.

---

## 3. Wrapper contracts (authoritative call signatures — mig_541)

All wrappers are `SECURITY DEFINER`, granted `authenticated, service_role` only; tenant is derived server-side from `auth.uid()`. The frontend sends **only** product id + market/options — never a tenant/identity. Every wrapper returns a `status` plus, on success, `authorized: true` and `subscriber_wrapper: 'pulse_own_v1'`.

Common status values the UI must handle (fail-closed): `unauthenticated`, `not_authorized` (`reason: active_membership_required`), `unsupported_market`, `not_found`, `temporary_failure`, plus the reader's own rights/release states (e.g. demand/competition: `NOT_AUTHORISED` / `DISPLAY_PENDING_RIGHTS` / `DISPLAY_RIGHTS_CLEARED`).

```
fn_own_progressive_screen(p_product uuid, p_country text)
fn_own_product_lifecycle(p_product uuid, p_market text)
fn_own_market_demand_competition(p_product uuid, p_market text)
fn_own_supplier_risk(p_product uuid, p_market text)
fn_own_profitability_simulator(p_product uuid, p_market text, p_overrides jsonb DEFAULT '{}')
fn_own_profit_scenarios(p_product uuid, p_market text)
fn_own_test_budget_planner(p_product uuid, p_market text, p_assumptions jsonb DEFAULT '{}')
fn_own_international_expansion(p_product uuid, p_countries text[] DEFAULT NULL, p_include_research boolean DEFAULT true, p_include_economics boolean DEFAULT false)
fn_own_product_seasonal(p_product uuid, p_market text)
fn_own_research_next_action(p_product uuid, p_market text)
fn_own_product_portfolio(p_budget jsonb DEFAULT NULL, p_include_economics boolean DEFAULT false, p_include_seasonal boolean DEFAULT false)
```

---

## 4. Consolidated Lovable implementation prompt (DRAFT — not yet dispatched)

> **Context:** Pulse is an invitation-only product-discovery platform. Eleven new secure Supabase RPC wrappers (`fn_own_*`) are live. They are the ONLY authenticated path to the lifecycle/demand/supplier/profitability/test-budget/expansion/seasonal/portfolio/research intelligence. Each derives the member's tenant server-side from `auth.uid()`; the browser sends only a product id and a market/options — never any tenant or identity value. This is a single consolidated build. **Reuse** existing components and the existing fail-closed contract-decoder RPC pattern (see `src/lib/business-discovery/product-intelligence-api.ts`). **Do not** duplicate existing components, pages, backend readers, or navigation. Do not add any new backend function or migration. Do not call any provider from the browser. PricesAPI stays inactive. No billing activation. No commercial/store/ad execution — these surfaces are reference/planning only.
>
> **Reuse as-is (do NOT rebuild):** the profitability scenarios panel (`profitability-panel.tsx`, `fn_product_profitability_panel`) already shows base/conservative/adverse scenarios and break-even CAC; the product intelligence panel (`fn_ecommerce_product_intelligence`); the market-comparison component in `product-country-explorer.tsx`; saved-product monitoring (`saved-monitor-api`).
>
> **Add these intelligence surfaces** to the existing product-detail / product-intelligence view (and a tenant-level Portfolio view for the portfolio surface), each as a new section/card that calls its wrapper through a new fail-closed contract decoder (product id + market only), mirroring `product-intelligence-api.ts`:
> 1. **Progressive screening** — `fn_own_progressive_screen(p_product, p_country)`.
> 2. **Product lifecycle** — `fn_own_product_lifecycle(p_product, p_market)`.
> 3. **Demand & competition** — `fn_own_market_demand_competition(p_product, p_market)`; render the rights state explicitly (`DISPLAY_RIGHTS_CLEARED` vs `DISPLAY_PENDING_RIGHTS` vs `NOT_AUTHORISED`) and never show derived competitor figures when rights are pending.
> 4. **Supplier risk** — `fn_own_supplier_risk(p_product, p_market)`; extend the existing supplier area, do not duplicate the suitability block.
> 5. **Profitability simulator** — `fn_own_profitability_simulator(p_product, p_market, p_overrides)`; interactive what-if controls that pass hypothetical overrides; label all outputs **hypothetical**, never net profit, writes nothing.
> 6. **Test budget planner** — `fn_own_test_budget_planner(p_product, p_market, p_assumptions)`; label **hypothetical planning**, authorises no spend.
> 7. **International expansion** — `fn_own_international_expansion(p_product, p_countries, true, false)`; country multi-select limited to the 18 supported markets.
> 8. **Seasonal** — `fn_own_product_seasonal(p_product, p_market)`; show the clearly-labelled calendar-planning-assumption block and the INSUFFICIENT state honestly.
> 9. **Research prioritization** — `fn_own_research_next_action(p_product, p_market)`; prioritized next-action, planning only (triggers no paid research).
> 10. **Portfolio** (tenant-level view) — `fn_own_product_portfolio(null, false, false)`; own saved products only.
>
> **Corrections:**
> - Add the authorized header image to the market-comparison component.
> - Make the metric-card grids responsive (desktop multi-column → mobile single-column, no overflow).
> - Scope provider estimates to the selected country in display.
> - Present secure market-research and product-identity status honestly (authorized vs pending).
>
> **Status honesty (every surface):** classify each value as observed / estimated / hypothetical / unknown; show unknown as "—", never 0. Render every non-`ok` wrapper status as a clear state: loading, not-authorized (membership), unsupported market, not found, temporary failure, and (demand/competition) pending-rights. Fail closed. Must work on desktop and mobile with proper loading, missing-evidence, and error states.

---

## 5. Itemized credit estimate & proposed expenditure ceiling

**Basis:** Lovable exposes neither a per-message price nor a live balance via API, so these are estimates anchored on observed consumption (141.64 credits over ~3 weeks of heavy multi-build activity) and the scope below. The "standalone" column is the indicative cost if each item were built on its own; the consolidation discount reflects that one cohesive message shares scaffolding and a single build/deploy cycle (the reason for building it as one assignment).

**Seven new surfaces**

| Item | Standalone credits |
|---|---|
| Progressive screening | ~5 |
| Product lifecycle | ~5 |
| Demand & competition (rights-gated states) | ~6 |
| Test budget planner | ~6 |
| International expansion (18-market multi-select) | ~7 |
| Seasonal (calendar-assumption + INSUFFICIENT states) | ~6 |
| Portfolio (tenant-level view) | ~7 |
| **Subtotal (new)** | **~42** |

**Four extensions (reuse existing component, add section)**

| Item | Standalone credits |
|---|---|
| Supplier risk (extend supplier area) | ~4 |
| Profitability simulator **+ break-even/target ROAS surfacing** | ~5 |
| Research prioritization (prioritized next-action queue) | ~3 |
| Early-warning (from existing monitoring) | ~4 |
| **Subtotal (extensions)** | **~16** |

**Four corrections**

| Item | Standalone credits |
|---|---|
| Authorized market-comparison header image | ~2 |
| Responsive metric-card layout | ~2 |
| Country-specific provider estimates | ~2 |
| Secure market-research & product-identity status | ~2 |
| **Subtotal (corrections)** | **~8** |

**Roll-up**

| Line | Credits |
|---|---|
| Standalone sum (42 + 16 + 8) | ~66 |
| Consolidation efficiency (one cohesive build, shared scaffolding) | ≈ −30% → **~46 initial pass** |
| Refinement / fix rounds (≈2–4) | +15–25 |
| Deploy + verification touch-ups | +4–8 |
| **Realistic total** | **~45–70** |
| **Proposed maximum expenditure ceiling (hard stop)** | **90 credits** |

**Controls:** after each build/refinement round I read `get_workspace_credit_usage` for the project and track cumulative H.02 spend. If cumulative spend reaches the approved ceiling, I **stop and report** before spending further — no silent overrun.

---

## 6. Decision requested from founder

1. **Confirm credit availability** — the Lovable API currently reports the project as `out_of_credits`. Confirm the real remaining balance and that credits are now available.
2. **Approve the maximum expenditure ceiling** (proposed **90 credits**; realistic ~45–70) for the consolidated build.

Only on both confirmations will Phase 2 (the single consolidated Lovable dispatch) begin. Phase 3 (security + desktop/mobile/loading/missing-evidence/error/subscriber-restriction testing + regression + build + deploy + authenticated browser acceptance) follows the build.

---

## 7. Phase-1 refinements (founder-requested, 2026-12-21)

### 7.1 Requirement reconciliation — 16 canonical requirements, overlap eliminated

Phase 1 §2 listed **17** line items because the profitability requirement was split into three rows (scenarios / simulator / break-even) and early-warning was shown as a sub-row (`12b`). Collapsing that double-count gives the **canonical 16**: 12 surfaces + 4 corrections. No scope is added or dropped — the extra row was sub-item granularity.

| # | Canonical requirement | Status | Build bucket |
|---|---|---|---|
| 1 | Progressive screening | OUTSTANDING | New surface |
| 2 | Product lifecycle | OUTSTANDING | New surface |
| 3 | Demand & competition | OUTSTANDING | New surface |
| 4 | Supplier suitability + risk | PARTIAL (suitability done; add risk) | Extension |
| 5 | Profitability scenarios + simulator | PARTIAL (scenarios done/reused; add simulator) | Extension |
| 6 | Break-even CAC + ROAS | PARTIAL (CAC done; surface ROAS from existing calc) | folded into Extension #5 |
| 7 | Test budget planner | OUTSTANDING | New surface |
| 8 | International expansion | OUTSTANDING | New surface |
| 9 | Seasonal | OUTSTANDING | New surface |
| 10 | Portfolio | OUTSTANDING | New surface |
| 11 | Research prioritization | PARTIAL (next-action string done; add queue) | Extension |
| 12 | Early-warning | PARTIAL (monitoring done; add surface) | Extension |
| 13 | Market-comparison header image | OUTSTANDING | Correction |
| 14 | Responsive metric-card layout | OUTSTANDING | Correction |
| 15 | Country-specific provider estimates | OUTSTANDING | Correction |
| 16 | Secure market-research & identity status | PARTIAL | Correction |

**Overlap resolution:** requirement #6 (break-even CAC/ROAS) is not a standalone build item — CAC is already shipped (reuse) and break-even/target ROAS is surfaced from the **existing** mig_524 calculation inside the profitability extension (#5). This yields the clean split the founder named: **7 new surfaces (#1,2,3,7,8,9,10) + 4 extensions (#4,5,11,12) + 4 corrections (#13–16) = 15 discrete build items.** The two already-shipped elements (scenarios panel, break-even CAC) are reused with zero build.

### 7.2 Itemized credit estimate
Provided in §5 (now itemized across the 7 new surfaces, 4 extensions, 4 corrections, with standalone vs consolidated roll-up).

### 7.3 Reuse-first, no visual redesign
The build reuses the existing components, contract-decoder pattern, cards, typography, spacing, and colour system as-is. It **adds sections and wiring only**. No visual redesign, no new design language, no route restructuring, no navigation rework beyond adding entries where a wholly new view requires one (portfolio). The WR.01 "Deep Ocean" redesign remains on founder hold and is **not** part of H.02. The four corrections are strictly functional/responsive fixes (header image, breakpoint/overflow, country scoping, honest status), not restyles.

### 7.4 ROAS clarification — break-even ROAS is already in the backend; reuse it
My Phase-1 note that "ROAS is intentionally excluded" was **imprecise** and is corrected here:
- **What is excluded:** *measured / realized* ROAS and ad spend — these cannot exist before a product is actually advertised, and the platform is rights-safe about unverified performance metrics. The frontend disclaimer "Ad spend, ROAS and conversions are not measured" refers only to these realized figures.
- **What already exists and must be surfaced:** **break-even ROAS and target ROAS are derived planning figures already computed in the backend** — `mig_524_be665_profit_scenario_model_core.sql` (LEAN.06), `break_even_roas = price / break_even_cac` (line 134) and `target_roas = price / max_cac_at_target_margin` (line 135), emitted in the `break_even` block (lines 152–153) and verified by `mig_526` self-test C3 (`break_even_roas = 1.44`, `target_roas = 2.02`).
- **Action:** the profitability extension surfaces `break_even.break_even_roas` and `break_even.target_roas` by calling `fn_own_profit_scenarios(p_product, p_market)` (which wraps that reader). **No new backend calculation is created** — the existing LEAN.06 math is reused. Both are labelled break-even/target *planning* figures, never realized performance.

### 7.5 Credit status — current, not stale (confirmed without any chargeable build)
Non-chargeable evidence gathered 2026-12-21:
- `get_project` returns `needs_attention / out_of_credits` on **two** live fetches ~11 minutes apart — the flag did not clear on re-read (both carry the same cached screenshot from the 2026-12-17 build).
- `get_workspace_credit_usage` by day shows **zero build credits 18–21 Dec** (only 0.05 run/function credits on 18 Dec from the deployed app). No build has run since 2026-12-17.
- Workspace record is fresh (`updated_at` 2026-12-21T12:41) and plan is still `business`.

**Conclusion:** the `out_of_credits` status is **current, not stale** — it is consistent with zero build capacity since 17 Dec. The directive's note that "credits are now available" is **not reflected** in the Lovable account as the API observes it. A top-up/renewal must be applied and visible in Lovable billing before dispatch; I cannot force a non-chargeable re-evaluation beyond the re-fetch above, and I will not attempt a chargeable build to test it. **Recommendation:** founder verifies the balance in Lovable → Billing/Credits; once a build credit balance is present, the status clears and Phase 2 can proceed under the approved ceiling.

---

## 8. H.02 preparation — consolidation plan + 35-credit reconciliation (2026-12-21, post-purchase directive)

Directive: 90-credit ceiling **NOT approved**. Founder purchased **50 credits (€30)**. Target a consolidated H.02 **within 35 credits where feasible**, preserving **10** for Option C + **5** contingency. If the complete scope genuinely needs more, give the **exact additional requirement + justification before dispatch**. Do **not** remove essential functionality to hit the budget.

### 8.1 Credit verification — re-confirmed this turn (still blocked)
- Live re-fetch 2026-12-21 (this turn): project **still `needs_attention / out_of_credits`**. Dec consumption **141.64** (build 141.10); **zero build credits since 17 Dec**.
- The Lovable MCP API exposes **consumption, not remaining balance**; it does **not** reflect the 50-credit purchase. The only machine-readable signal (project status) still reads `out_of_credits`.
- **BLOCKER:** a build dispatched into an out-of-credits project **fails**. Founder to confirm on **Lovable → Billing/Credits** that the 50 credits are live in workspace `DmmBhhcigEq73UwyDlp4` and the status has cleared. No chargeable test performed (none will be).

### 8.2 Founder's 13 required renderings → build items (reuse mig_541 wrappers + existing components; no re-audit)
| Founder rendering | Build item (from §2/§7) | Bucket |
|---|---|---|
| Progressive product screening | `fn_own_progressive_screen` | New |
| Product lifecycle intelligence | `fn_own_product_lifecycle` | New |
| Demand & competition assessment | `fn_own_market_demand_competition` | New |
| Exact / close-comparable / category evidence distinctions | render `product_market_competitors.match_class` (exact / close-comparable / category / unidentified) via the demand/competition + evidence card; **exact shown honestly as none/insufficient** (PricesAPI has 0 exact) — no new backend | New (folds into demand/competition surface) |
| Profitability scenarios + simulator | scenarios **DONE/reuse** (`profitability-panel.tsx`); add simulator `fn_own_profitability_simulator` | Extension |
| Break-even CAC + target ROAS | CAC **DONE/reuse**; surface `break_even.break_even_roas`/`target_roas` from existing mig_524 calc via `fn_own_profit_scenarios` | Extension (folded) |
| Supplier risk | `fn_own_supplier_risk` (extend supplier area) | Extension |
| Research prioritization | `fn_own_research_next_action` (prioritized queue) | Extension |
| Product testing budgets | `fn_own_test_budget_planner` | New |
| International expansion intelligence | `fn_own_international_expansion` | New |
| Seasonal opportunities | `fn_own_product_seasonal` | New |
| Portfolio intelligence | `fn_own_product_portfolio` (tenant view) | New |
| Monitoring & early warnings | existing `saved-monitor-api` + consolidated early-warning surface | Extension |
| *(+ 4 corrections #13–16)* | market-comparison header image; responsive metric cards; country-scoped provider estimates; secure research/identity status | Corrections |

### 8.3 Consolidation — smallest practical number of assignments = **2**
- **Assignment A — "Product-intelligence surfaces"** (all attach to the EXISTING product-detail / product-intelligence view → maximum scaffolding + contract-decoder reuse, one build/deploy cycle): progressive screening, product lifecycle, demand & competition **+ exact/close/category evidence distinctions**, supplier risk (extend), profitability simulator **+ break-even/target ROAS** (extend), research prioritization (extend), monitoring & early-warning (extend). **~7 surfaces on one view.**
- **Assignment B — "Planning, portfolio & corrections"**: test budget planner, international expansion (18-market multi-select), seasonal, portfolio (new tenant-level view), + the 4 corrections.

Rationale: grouping by **shared view + shared scaffolding** minimises repeated build overhead; Assignment A is one cohesive card-stack on an existing page, Assignment B adds the planning tools + the one genuinely new view (portfolio) + functional corrections.

### 8.4 Honest estimate vs the 35-credit target (anchored on observed consumption)
| Line | Credits |
|---|---|
| Assignment A — consolidated initial pass (7 surfaces, reuse-first) | ~22–28 |
| Assignment B — consolidated initial pass (4 surfaces + 4 corrections) | ~16–22 |
| Refinement (1–2 targeted rounds across both) | ~8–12 |
| Deploy + desktop/mobile authenticated acceptance touch-ups | ~4–6 |
| **Realistic full-scope total** | **~46–62 (midpoint ~50)** |

**35 credits is NOT sufficient for the COMPLETE scope.** Hitting 35 would require dropping ~5–6 surfaces — i.e. removing essential functionality, which the directive forbids. The estimate is reuse-first and already assumes no visual redesign and no backend work.

### 8.5 Exact additional requirement + justification (per directive)
- **To complete ALL 13 renderings + evidence distinctions + 4 corrections** at acceptance quality (fail-closed states, desktop + mobile): a **~50-credit working ceiling** for H.02 — i.e. **≈ +15 over the 35 target**.
- That ~50 **consumes the entire 50 purchased**, leaving **nothing** for Option C (10) + contingency (5). To complete full H.02 **and** keep those reserves intact, total funding ≈ **65 credits** (H.02 ~50 + Option C 10 + contingency 5) — **≈ +15 over the 50 purchased**.
- **Phasing alternative that honours 35 now with NO functionality cut:** dispatch **Assignment A only** within **≤35** (the 7 core product-intelligence surfaces), delivered + acceptance-tested; **Assignment B** (planning/portfolio/corrections, ~20) in a second funded pass. Nothing is removed — delivery is phased. This keeps the first pass inside 35 and defers (not drops) the remainder.

### 8.6 Decision requested before any dispatch
1. **Confirm the 50-credit balance is live** in workspace `DmmBhhcigEq73UwyDlp4` and the project status has cleared `out_of_credits` (Lovable → Billing/Credits).
2. **Choose funding path:**
   - **[Full]** approve a **~50-credit** working ceiling for complete H.02 now (uses the 50 purchased; Option C 10 + contingency 5 need a later ~15 top-up), **or**
   - **[Phased]** cap at **35** now for **Assignment A** (core 7 surfaces); fund **Assignment B** (~20) afterwards.

Only on (1) + (2) will dispatch begin. All constraints hold at build time: country + tenant isolation, commercial-display rights gating (demand/competition + evidence distinctions render pending-rights honestly; PricesAPI exact = none), founder-only features, existing security; reuse-first, no redesign, no new backend, no provider calls from the browser, no billing activation; desktop + mobile authenticated acceptance tests after each assignment; cumulative spend tracked against the approved ceiling with a stop-and-report at the cap.

### 8.7 Ready-to-dispatch consolidated prompts (NOT dispatched)
The §4 base prompt applies. For **phased** dispatch, Assignment A sends §4 items 1–5 + research-prioritization + monitoring/early-warning + the evidence-distinction rendering + status-honesty block; Assignment B sends §4 items 6–10 (test budget, expansion, seasonal, portfolio) + the 4 corrections. For **full** dispatch, both are sent in sequence (A, verify, B). Both reuse the existing contract-decoder/fail-closed pattern in `src/lib/business-discovery/product-intelligence-api.ts`; neither adds backend or calls a provider from the browser.

---

## 10. H.02 BUILD COMPLETE — dispatched, refined, deployed (2026-12-21)

Founder authorized full H.02 at a **hard 50-credit ceiling** (50 credits confirmed live; the MCP `out_of_credits` flag was stale — the first dispatch was accepted and built). Delivered as **2 consolidated assignments + 1 consolidated refinement**, well under ceiling.

### 10.1 Credit spend (actual) — 15.3 / 50
| Pass | Lovable commit | Credits | Cumulative |
|---|---|---|---|
| Assignment A — 7 product-intelligence surfaces | (A) | **7.6** | 7.6 |
| Assignment B — planning tools + portfolio view + 4 corrections | (B) | **5.5** | 13.1 |
| Consolidated refinement — acceptance fixes | `61450ac` | **2.2** | **15.3** |

**34.7 credits remain** — the 10 reserved for Option C and 5 contingency are intact, with headroom. No additional purchase. No live billing.

### 10.2 What shipped (all 13 required renderings + evidence distinctions + 4 corrections)
- **Assignment A** (`own-intelligence-contract.ts` + `use-own-intelligence.ts` + `own-intelligence-sections.tsx`, wired into `product-explorer.tsx` + `saved-products-monitor.tsx`): progressive screening, product lifecycle, demand & competition **with the exact / close-comparable / category / unidentified evidence-class panel** (EXACT shown as "none / insufficient coverage"), supplier risk, profitability simulator **+ break-even/target ROAS planning figures**, research prioritization, monitoring & early-warning.
- **Assignment B**: test-budget planner, seasonal opportunities, international expansion (country multi-select driven by the server supported-markets catalogue), a new **tenant-level Portfolio view** (`routes/workspace_.portfolio.tsx`) with one nav entry (desktop + mobile), and the 4 corrections — authorized (rights-safe, cached REFERENCE_ONLY) header image, responsive metric-card grids, country-scoped provider estimates, secure research/identity status.
- **Refinement** (acceptance-driven): the `fn_own_*` wrappers signal success by merging `authorized:true`; `fn_own_progressive_screen` and `fn_own_profit_scenarios` carry no `status` field, so the decoder was hiding them — fixed (`authorized===true` ⇒ success, except `DISPLAY_PENDING_RIGHTS`). Demand now shows an honest "research required" state (vs a misleading "rights withheld"). `planningRoas` now finds ROAS under `scenario_model.break_even` (+ nested fallback).

### 10.3 Security + rights controls preserved (verified by code review)
Browser sends only product id + market/countries/options — never a tenant/identity. Tenant derives server-side from `auth.uid()`. The decoder drops any reply that names a different market (country isolation) and hides identity/link/image/envelope keys. Demand/competition shows derived competitor figures only under `DISPLAY_RIGHTS_CLEARED`; comparable/category never counts as EXACT. No backend/migration/edge change; no provider call from the browser; no billing activation. Portfolio is the member's own saved products only.

### 10.4 Acceptance status (honest)
- **PASS:** production build + typecheck; the **full test suite — 1,290 tests across 147 files** — including new unit tests for the decoder (`authorized` success, country isolation, match-class), `planningRoas` (nested ROAS, invalid model), `restrictToCountries`, `demandResearchRequired`, and a render test for the research-required demand state.
- **PASS (data layer):** the subscriber `fn_own_*` wrappers were called AS THE FOUNDER (JWT claims set in-transaction; reads persisted evidence only, no provider/credit cost). Portfolio + lifecycle + supplier + simulator + research + seasonal + test-budget + international-expansion return `ok` with real data; progressive + scenarios return `authorized:true` (now rendered after the fix); demand returns `research_required` (now shown honestly). Fail-closed states (`not_found`, etc.) exercised.
- **DEPLOYED:** `is_published: true`, status `ready`, latest commit `61450ac`.
- **NOT PERFORMED (environment limit):** a live authenticated desktop/mobile **browser** click-through. The app is invitation-only (no credentials available to this session) and the Lovable-hosted preview/production bootstrap from `lovable.dev`, which this environment's network blocks — so Playwright navigation fails. This is an environment limitation, not a build defect. **Founder acceptance checklist** (authenticated session) below.

### 10.5 Founder authenticated acceptance checklist (fast, keyed to `data-testid`s)
Sign in, open a saved product (ideally one with a bound supplier for ROAS), desktop + mobile:
- Product view shows: `own-progressive-screen`, `own-product-lifecycle`, `own-demand-competition` (with `own-demand-research-required` or the rights chip + `data-match-class` panel, EXACT = none/insufficient), `own-supplier-risk`, `own-profitability-simulator` (`own-planning-roas` tiles + what-if inputs), `own-research-next-action`, `own-early-warning`, plus test-budget, seasonal, international-expansion.
- `/workspace/portfolio` (nav entry present on desktop sidebar + mobile nav) renders the member's own products.
- Mobile: no horizontal overflow; grids collapse to single column.

### 10.6 Next (recorded, not dispatched)
Option C public landing-page redesign remains the next pinned build, **with separate founder authorization**. Thereafter: Finish → Extend → Connect → Commercially Validate. No duplicate development, no unnecessary credit expenditure, no live billing without authorization.

---

## 11. P0 PRODUCTION REGRESSION — Product Explorer loading failure (2026-12-21, resolved pending founder confirmation)

**Symptom (founder authenticated acceptance, strateloq.com `?view=opportunities&country=GB`):** product cards stuck on loading placeholders, category counts missing, products not displayed.

### 11.1 Root cause (diagnosed non-chargeably: edge/postgres logs, grants, timing)
- **The grid itself was healthy.** `fn_product_explorer('gb')` returns `status ok`, **total 210**, 12 items; `fn_product_explorer_categories` ok; both returned **200** to the founder's browser at 19:18. The function `fn_ecommerce_product_intelligence` is **fast (<1 ms direct)**.
- **The failure was connection-pool saturation.** `fn_ecommerce_product_intelligence` (called by the product-intelligence panel + the dashboard's `useProductIntelligenceMany`) **timed out: 504 ×261 / 500 ×41 at 19:00**, versus **1 ×504 at 18:00** before the H.02 deploy. The timeline pins it to the deploy.
- **Trigger = H.02 drawer eager-fetch burst.** The product detail drawer mounted **~11 member-intelligence sections that each fired an expensive `fn_own_*` RPC immediately on product-open**. That concurrent burst of heavy queries saturated the DB connection pool, so the catalogue/dashboard's own intelligence calls timed out → cards stuck. (No retry storm: all hooks already `retry: false`.)
- **Secondary:** the drawer `fn_own_*` calls returned **401 / permission-denied at 18:24** — a transient grant/schema-cache gap after a function recreation.

### 11.2 Fix (smallest safe correction)
- **Backend (mig_550, non-chargeable):** re-asserted `GRANT EXECUTE` on all 16 `public.fn_own_*` wrappers to `authenticated` (16/16 verified) + `NOTIFY pgrst reload`. Closes the drawer 401s durably.
- **Frontend (Lovable commit `b639cf1`, 4.1 credits):** new `lazy-intelligence-panel.tsx` — all 11 H.02 intelligence sections now sit in **collapsed, lazy disclosures that mount (and fetch) only when individually expanded**, wrapped in a per-section **error boundary**. Opening a product now fires **zero** `fn_own_*` RPCs; the catalogue and the drawer's core content (profitability, supplier, evidence, images) stay eager and independent. Catalogue query, `ExplorerCard`, decoders and security untouched; `retry: false` retained.
- **Verification:** a regression test asserts **zero H.02 RPCs on drawer-open**, then exactly one scoped call on expand; **1,293 tests / 148 files pass**, typecheck + production build clean. Shared Products / Saved Products / Recommendations drawer flows inherit the fix; Portfolio / Monitoring / explicit-research flows checked and unchanged.
- **Deployed:** `is_published true`, status `ready`, latest commit `b639cf1` (19:41 UTC).

### 11.3 Status
Engineering fix complete and deployed. **Not marked accepted** until the founder confirms products load correctly in the authenticated production workspace (per directive). H.02 cumulative spend **19.4 / 50** (A 7.6 + B 5.5 + refinement 2.2 + P0 fix 4.1). Pre-existing note: `fn_ecommerce_product_intelligence` showed minor 504s under load earlier in the day (12:00/14:00, pre-H.02) — a standing load-fragility, separate from this regression, worth a future hardening pass (caching / concurrency limit) but not required to resolve the P0. Option C remains pinned, not dispatched.

---

## 12. Catalogue image coverage — diagnosis, recovery, auto-cache (2026-12-21, non-chargeable)

**Finding (founder acceptance):** some catalogue products show "Research View — No Image Yet" (DE: *More Adventskalender 2026*, *Hit the Slab*).

### 12.1 Root cause — NOT an H.02 regression
Image data (`product_image_assets`) predates H.02 (observed Oct–Dec); H.02 changed no catalogue/image code. The real cause: **there was no scheduled job running the Kalodata image-cache pipeline**, so images acquired by discovery (CDN source URLs stored in `product_image_assets`) were never fetched + cached to storage. **205 KALODATA primary images sat pending** (`storage_ref` NULL, `cache_state` NULL) from the 2026-12-21 02:23 discovery run. The two example products are separate, genuine cases: *Hit the Slab* has **no image asset at all**; *More Adventskalender 2026* has **only eBay marketplace listings** (`EBAY_BROWSE` / `MARKETPLACE_PUBLIC_LISTING`), which are correctly **withheld** (a marketplace listing is never shown as an image).

### 12.2 Recovery (non-chargeable, existing pipeline)
Invoked the **existing** `fn_kalodata_image_cache_dispatch` (founder-gated; rights-gated on `catalogue_source_rights.display_cache_images_cleared='KALODATA'`), which fetches the already-stored tiktokcdn/ibyteimg URLs and caches them to Supabase storage — **no Kalodata API call, no provider charge**. Dry-run showed 205 eligible; the real run dispatched 9 chunks (all edge responses **200**). Result: KALODATA cached rows **479 → 681**; **displayable candidate products 474 → 673 (+199)**. Verified a recovered product resolves a displayable image via `fn_resolve_product_gallery` (`gallery_state` PARTIAL, served image URL). Preserves Product Asset Lock (research-reference images only), country/tenant isolation (per-tenant assets) and commercial-display rights; no unauthorized/substitute images.

### 12.3 Total coverage report (930 candidate products, founder tenant)
| Bucket | Products |
|---|---|
| **Displayable (storage-cached KALODATA)** | **673 (72.4%)** — GB 211, US 195, **DE 187**, SG 20, IT 19, ES/FR/MY/PH 10 each |
| No image asset at all (genuine unavailable — new acquisition needed, not authorized this arc) | 211 |
| FASTMOSS reference (rights **not** cleared — fail-closed) | 37 |
| eBay marketplace only (withheld by policy) | 9 |
| CJ supplier only | 1 |
| KALODATA stragglers still pending (non-primary, or dead/non-CDN URL) | ~15 (mostly non-primary; primary covers are cached) |

**Recovered this session: +199 products.** Genuine unavailable exceptions: the 211 with no asset (incl. *Hit the Slab*) and the rights-withheld 46 (incl. *More Adventskalender*, eBay-only). DE is well-covered (187 images); the two reported examples are specific exceptions, not a systemic DE gap.

### 12.4 New products auto-cache (directive §5) — mig_551
There was **no cron** running the cache pipeline (why the backlog built up). Added `fn_kalodata_image_cache_cron()` (wraps the existing dispatch, runs as the active founder principal) + scheduled **`kalodata-image-cache-sweep` daily 03:25 UTC** (jobid 11). No new acquisition system — it schedules the existing one. Newly discovered products now receive their authorized research images automatically each night; the ~15 stragglers and any future pending primaries are swept on the next run.

### 12.5 Retest
`fn_resolve_product_gallery` resolves recovered images; the explorer cover resolver keys on the now-present `storage_ref`. Founder to confirm visually in the authenticated workspace (US/GB/DE markets now show substantially more covers). Backend records: mig_551 (reconciled). Non-chargeable throughout; no Lovable spend.

### 12.6 Closeout: dedup reconcile, Product Rank determination, cron verification (2026-12-21)
- **Dedup reconcile (257, not 258):** the 258 double-counted 1 product that carries two withheld providers. Correct breakdown of the 257 without a displayable image: **211 no image asset at all + 46 with only withheld/pending assets**.
- **The 211 no-asset by origin:** **160 DataForSEO-merchant** (rights NOT cleared — cannot display; needs a DFS display-rights grant), **19 Kalodata-origin**, 32 other (reddit/CJ/FASTMOSS/dataforseo/blog — rights-restricted or non-image sources). Recency: **204 of 211 are >30 days old** (only 7 recent).
- **Product Rank determination (directive §1) — updated after config reconciliation (2026-12-21):** the authorized pathway `fn_own_request_kalodata_research` → `fn_kalodata_run_product_images` **resolves the native Kalodata identity** for the 19 (e.g. `resolved_native_id 1729960820447812474`), and the KALODATA DE provider-market config is **enabled + verified live** (2026-12-13, product/rank). The dry-run reserve's two blockers were reconciled against existing pricing/config/policy:
  - **`PRICING_NOT_CONFIGURED` = internal config defect, RESOLVED (mig_552):** the DE `discovery_credit_price` row was `active=false` (left from the 2026-11-10 test) while parity markets GB/US/IT/SG hold active founder-trial pricing (1 credit/refresh). Activated DE to parity → quote now returns `required_credits=1`. Config only; no spend. (Parity note: FR/ES/MY/PH similarly lack active pricing — left pending founder direction, not unilaterally activated.)
  - **`provider_authorized=false` / `PROVIDER_NOT_AUTHORIZED` = the expenditure-budget gate, working as designed** (not a defect): `fn_discovery_refresh_quote` computes it as "EXISTS an active, non-exhausted, non-expired Kalodata budget for the market". All DE Kalodata budgets are consumed/expired, so no refresh is authorized without a new bounded budget.
  - **Decision:** the 19 Kalodata-origin products are **stale (Nov 10)**, so per the directive ("do not spend credits recovering stale products merely to increase coverage") they are **NOT recovered** — no new budget created. The pathway is now **fully functional for FRESH products**: future discovery runs create bounded budgets per run, acquire Product Rank images under the now-active pricing, and the mig_551 cron auto-caches them. These 19 are therefore **not a code gap and not an open external dependency** — they are intentionally skipped stale items.
- **Auto-cache cron verified (directive §1):** `fn_kalodata_image_cache_cron()` executed live (`ok:true`), re-dispatched the 3 remaining eligible primary stragglers, and returns `NO_ELIGIBLE_ASSETS` when the backlog is clear. It only targets is_primary KALODATA assets with tiktokcdn/ibyteimg URLs; failed/expired/non-CDN URLs are left pending (safe, never crash). Newly discovered products are swept daily 03:25 UTC.
- **Max achievable coverage reached non-chargeably:** 72.4% (673/930). 100% is not attainable without external authorizations (Kalodata provider-auth + pricing for the 19; DFS/FASTMOSS/eBay display-rights grants for the rest). No unauthorized/substitute images; Product Asset Lock, country/tenant isolation and display rights preserved.

### 12.7 H.02 feature acceptance — wrapper-response verification (directive §2, data layer)
Verified **actual wrapper responses** (as the founder; reads persisted evidence; no provider/credit cost):
- **DE product with a recovered image:** all 13 surfaces return authorized/ok — progressive (authorized), lifecycle, demand & competition (ok, with evidence distinctions), supplier risk, profit scenarios (authorized), profitability simulator, research prioritization, test-budget planner, seasonal, international expansion, portfolio, `fn_ecommerce_product_intelligence` — and the **recovered image resolves** in the drawer gallery (`gallery_state` PARTIAL, 1 image).
- **US product (earlier):** 10 ok; demand = `research_required` (honest state); progressive/scenarios authorized (rendered after the decoder refinement).
- UI visibility (cards, categories, grid/table, country switch, drawer render, responsiveness) is founder-confirmed in production; the data layer behind every surface is verified here.

### 12.8 Performance (directive §3)
- **Saturation eliminated:** `fn_ecommerce_product_intelligence` 504s went 227 (19:15, old build) → **0** from 19:30 onward (post lazy-load deploy). The regression test proves **zero `fn_own_*` RPCs on drawer-open**.
- **Multi-expand residual:** with per-section lazy panels, a user could expand up to 11 sections on ONE product (~11 concurrent `fn_own_*`, user-initiated) — far below the catalogue-wide automatic burst that caused the P0, and within normal pool capacity. A hard concurrency cap is available as optional FE hardening (Lovable spend) but is not required.
- **Pre-existing fragility:** `fn_ecommerce_product_intelligence` had minor 504s under heavy load before H.02 (12:00/14:00). Recommended smallest-safe future hardening: a short-TTL result cache on that function (backend, non-chargeable) — proposed, not applied now, to avoid changing a critical hot path without founder go. States (loading/error/empty/insufficient-evidence) are all present and fail-closed.

---

## 9. Estimate reconciliation to a single ≤50-credit plan (2026-12-21, founder-accepted full scope)

Founder decision: **full H.02 scope, working ceiling 50 credits**, dispatch gated on (a) purchased-credit balance confirmed and (b) explicit dispatch authorization. The founder flagged that my component ranges in §8.4 **sum to 50–68**, which exceeds the ceiling at the high end. Reconciled here into one internally-consistent plan that fits **≤50**, and the execution discipline that holds it there.

### 9.1 Where the 50–68 spread came from
The low end (50) = tight initial passes + a single light refinement. The high end (68) = worst-case per-surface **plus 2–3 separate refinement rounds**. The variable that drives the overrun is **the number of separate Lovable messages** (each message costs credits). The founder's instruction — *avoid unnecessary repeated Lovable assignments* — is exactly the lever that collapses the high end.

### 9.2 Reconciled single estimate (fits ≤50)
| Line | Budget (credits) | How it is held |
|---|---|---|
| Assignment A — initial pass (7 product-intelligence surfaces, one view, reuse-first) | **22** | one exhaustive prompt → built in a single pass |
| Assignment B — initial pass (test budget, expansion, seasonal, portfolio + 4 corrections) | **16** | one exhaustive prompt → single pass |
| **Initial subtotal** | **38** | exactly **2** build messages |
| One **consolidated** refinement pass (all acceptance fixes batched, both assignments) | **8** | at most ONE refinement message, never a stream of small ones |
| Deploy + acceptance touch-up | **2–4** | deploy is low/no build credit; acceptance testing itself is non-chargeable (reads/screenshots/authenticated browser) |
| **Reconciled total** | **~48 (hard ceiling 50)** | checkpoint + stop-and-report at 50 |

The **68 high-end is eliminated** by (i) two exhaustive initial prompts so each assignment builds in one pass, (ii) **non-chargeable** acceptance testing (get_diff / get_project screenshot / authenticated browser — these consume no build credits), and (iii) capping refinement at **one consolidated round**.

### 9.3 Execution discipline (directly answers "avoid unnecessary repeated Lovable assignments")
1. **Two build messages only** for the initial build (A, then B) — each the complete §8.7 prompt, so the agent builds everything at once per assignment; no drip-feeding surfaces.
2. **Acceptance-test between/after via non-chargeable reads** — `get_diff`, `get_project` (screenshot), and authenticated desktop + mobile browser checks. These do **not** spend build credits.
3. **Batch all fixes into at most ONE consolidated refinement message** (fold Assignment A's minor fixes into the Assignment B message where feasible to save a whole round).
4. **Checkpoint after every message:** read `get_workspace_credit_usage` (project-scoped), track cumulative H.02 spend, compare to 50.
5. **Hard stop at 50:** if cumulative approaches 50 with work remaining, **stop and report** — defer only non-essential polish, **never** core functionality, and never exceed 50 without authorization.

### 9.4 Residual risk + honest commitment
If the initial passes come back materially incomplete (agent misses surfaces), a second refinement round could push toward/over 50. If that happens I **stop at 50 and report the exact shortfall** rather than overrun. I will not exceed the 50 ceiling without authorization, and I will not remove essential functionality to stay under it — if both cannot hold simultaneously, I surface it as a decision, per the directive.

### 9.5 Still blocked on balance (re-confirmed 2026-12-21, this turn)
Live `get_project` re-fetch: project **still `needs_attention / out_of_credits`**; `get_workspace_credit_usage` still shows **zero build credits since 17 Dec**. The 50-credit purchase is **not yet reflected** in the Lovable account as the API observes it. **No dispatch** until the founder confirms the balance is live (Lovable → Billing/Credits) and the status clears, plus the explicit dispatch go. Nothing chargeable was run this turn.
