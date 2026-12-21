# BE670 — Package H.02: Consolidated Frontend Implementation — Phase 1 Reconciliation & Dispatch Plan

**Status:** Phase 1 complete — awaiting founder approval of expenditure ceiling (and credit-availability confirmation) before any Lovable build is dispatched.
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
