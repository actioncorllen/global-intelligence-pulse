# Workspace Redesigns Resume + PricesAPI Frontend Handoff (consolidated, no-spend prep)

**Date:** 2026-12-11 · **Branch:** `claude/sharp-archimedes-n0l0tl` · **Supabase prod:** `nxaunmyihhjixxxljcqt`
**FE:** Lovable "Pulse Implementation" `12db6c84-161b-4c23-aac4-e19e8cd24ab1` @ **`93e2d12`** (B2-R baseline) · preview `https://id-preview--12db6c84-161b-4c23-aac4-e19e8cd24ab1.lovable.app`
**Continues:** commit `d6cadd8`, `mig_440`, Addendum 231 UPDATE 9, Build Evidence 510–514.
**Spend this assignment:** $0 cash; **$0 Lovable** (all work below is read-only inspection, source-level preparation, tracker reconciliation, or an already-authorized backend safety correction). **GOLD 11/22 preserved — no unit flipped.**

This document is the consolidated handoff for §2–§8. The actual Lovable builds are **PENDING founder authorization** of the §7 credit estimate.

---

## §1 — Monitoring trial safety closeout — DONE (backend, authorized)

Delivered as tracked migration **`mig_441_pricesapi_monitor_trial_accounting`** (applied via `apply_migration`, version `20261211145838`; committed `eb6d948`). See Addendum 231 (to be extended) and `PRICESAPI-PA-I-INTEGRATION-ACCEPTANCE.md`.

- **Accounting corrected:** the trial now counts **every dispatched billable search** (incl. failed/timed-out) toward the 28-search cap via a persisted `searches_dispatched` counter, incremented **before** each call so a timeout still counts; backfilled from the event log to **6**. Remaining allowance: **22 searches / 132 credits** (budget consumed 36/168).
- **Both limits enforced** each iteration (search cap AND credit ceiling); **balanced coverage** (least-observed assignments served first).
- **Automatic termination** when ANY limit is reached (expiry / credit ceiling / search cap): deactivate trial + deactivate AUTOMATION budget + **unschedule the cron job**. Proven on all three paths via a fully reversible simulation (each → `trial_active=false`, `budget_active=false`, `cron_exists=false`, correct reason), then live state re-asserted intact.
- **Window & ceilings unchanged** (ends 2026-12-18; 168-credit ceiling; 4 assignments). Timeout fix (`http_set_curlopt` 25s) + cron registration now reproducible through **migration history**, not just an edited file. Native PricesAPI monitoring stays recorded as **externally blocked** (shared free-pool `cap_reached: personal_pool`). No subscription purchased.

---

## §2 — B2-R visual acceptance — founder-only visual checks required (authenticated browser unavailable here)

**Finding (source inspection, read-only):** all four B2-R pages are **BUILT to the premium standard** — each renders the gradient `MetricTile` (`src/components/foundation/metric-tile.tsx`), compact spacing (`stack-compact`/`panel-compact`), responsive grids, and **real RPC data** (demo data only behind `data.isFixture`). So B2-R is *built + functionally wired*; what remains is **founder visual acceptance**, which requires an authenticated signed-in session this cloud session cannot perform. **I have not marked visual acceptance complete.**

**Founder visual-check checklist** (sign in at the preview URL, then visit each; verify on desktop AND a phone-width viewport):

| # | Surface | Deep link (after sign-in) | Check (premium benchmark) |
|---|---|---|---|
| 1 | **Product Intelligence** | `/workspace?view=opportunities` → open any product (drawer `?product=<id>`) | Header + 4 gradient Explorer metric tiles; 4 tabs (Overview/Evidence/Market Intelligence/Supplier Match); Profitability panel in centre column; compact spacing; type hierarchy; real values (UNKNOWN where no data, never 0); drawer scroll + close work on mobile. |
| 2 | **Compare Countries** | `/workspace/product-markets/<productId>?market=<CC>` | Gradient `MetricTile`s (Local price / Opportunity / Saturation / Ad headroom) in the IntelligencePanel + side-by-side MarketComparison; `grid-cols-2 … xl:grid-cols-4` collapses cleanly on phone; 4-state evaluation labels (EVALUATED/ANALYSIS_REQUIRED/LIMITED_EVIDENCE/UNSUPPORTED); local currency; market switch works. |
| 3 | **Saved Products** | `/workspace/saved` | Top row of 4 gradient tiles (Saved/Changes/Overdue/Pending); `GlassCard` cards; each card's links to Compare Countries + Monitoring + "View Product Intelligence" (gradient button) all navigate; responsive `lg:grid-cols-2`; real saved list. |
| 4 | **Monitoring** | `/workspace/monitoring?productId=<id>&market=<CC>` | 4 gradient tiles (Changes/No-changes/Overdue/Pending); `SupplierStatusBadge`; "Check" runs `fn_monitor_saved_products` and events render; 4-state monitoring; `md:grid-cols-2 xl:grid-cols-3` responsive. |

**Acceptance rule:** do not mark B2-R visually accepted without founder sighting evidence. Any defects the founder reports fold into the §7 "B2-R corrections" package.

---

## §3 — PricesAPI frontend integration (source-level, reuse-first; PENDING build, $0 Lovable)

**Confirmed:** `pricesapi` has **0 references** in the FE today → net-new integration, **no duplication risk**. Subscribers **never** call the adapter; the single client contract is the SECURITY-DEFINER reader **`fn_pricesapi_research_read(p_product uuid, p_market text)`** (granted `authenticated`; `anon` fails closed to `status:"unauthenticated"`). Exact output: `{status, product_id, country, has_pricesapi_evidence, evidence_class:"COMPARABLE_RETAIL_PRICING_PRICESAPI_DERIVED", label:"Comparable retail prices (PricesAPI-derived) — comparable products, NOT an exact-variant match", distinct_sellers, comparable_price_min|median|max, currency, competitors[{competitor_identity,price,currency,price_source_class,match_class,observed_at}], rights, isolation}`; other statuses `unauthenticated | bad_request | not_entitled | ok+has_pricesapi_evidence:false` (UNKNOWN). No raw URLs/images/creds.

**New FE plumbing (reuse the existing pattern exactly):**
- `src/lib/business-discovery/pricesapi-research-contract.ts` — decoder (fail-closed; unknown→null, never 0), mirroring `product-competitor-evidence-contract.ts`.
- `src/hooks/use-pricesapi-research.ts` — React Query hook over `supabase.rpc("fn_pricesapi_research_read",{p_product,p_market})`.
- Reuse `MetricTile` (gradient), `priceRangeLine()`, `FxSecondary`/`converted-price.tsx`, `GlassCard`, `premium-empty-state.tsx`.

**Per-surface integration (preserve accepted designs; add a labelled block, never redesign a page just to add PricesAPI):**

| # | Surface | File to touch | Integration |
|---|---|---|---|
| 1 | Product Intelligence | `src/components/business-discovery/product-evidence-sections.tsx` (`CompetitorEvidenceSection`, Evidence tab) | Add a **"Comparable retail prices (PricesAPI-derived)"** sub-block **below** the existing exact "Competitor prices" block (do not merge). Show `distinct_sellers` + `comparable_price_min–max · median` via `priceRangeLine`-style line; the "NOT an exact-variant match" label verbatim; hide when `has_pricesapi_evidence:false`. |
| 2 | Products & Discovery | `product-explorer.tsx` card/list | Optional secondary "comparable retail competition present" chip only; **never** drive an exact saturation verdict from the comparable count. |
| 3 | Compare Countries | `src/components/market-explorer/product-country-explorer.tsx` | Separate labelled comparable sub-block in the per-country panel (viewed country only — country isolation); local currency range; keep visually distinct from observed-direct `fn_product_country_explorer` pricing. |
| 4 | Competitors | `product-evidence-sections.tsx` / `CompetitorsBody` | Label comparable **distinct sellers** as retail-competition, distinct from **offer counts** and from **saturation** (saturation stays UNKNOWN; never inferred from counts). Aggregate only. |
| 5 | Saved Products | `saved-products-collection.tsx` | Show last comparable snapshot + freshness; a "historical monitoring: Strateloq-controlled trial (comparable-market)" availability flag only for enrolled product-markets; else "not enrolled". |
| 6 | Monitoring | `saved-products-monitor.tsx` + `saved-monitor-api.ts` | Surface meaningful comparable price/seller/availability changes via the existing event/alert UI once enough observations exist; label comparable-market scope; distinguish **native (blocked)** vs **Strateloq-controlled (live)** monitoring; suppress alerts caused by comparable-basket composition change. |
| 7 | Profitability | `profitability-panel.tsx` | PricesAPI selling price = comparator **input only**; keep PROFITABILITY_UNKNOWN / not-net-profit unless cost evidence present (backend enforces). Label clarity only. |

**Required distinctions to render accurately (all seven):** exact vs comparable evidence; distinct observed sellers vs offer counts; retail competition vs overall market saturation; country-specific prices & local currencies; evidence timestamps & freshness; historical-monitoring availability (native-blocked vs Strateloq-live); UNKNOWN where insufficient. **Never** show comparable seller counts as exact-product seller counts; **never** present incomplete profitability as verified net profit; **never** expose raw provider data/images for commercial advertising.

**Acceptance tests (add before shipping, extend existing suites):** comparable block renders with the "not exact" label; no exact-match claim for PricesAPI; viewed-country isolation; empty→UNKNOWN (no fabrication); **no `<img>` from a provider/retailer URL** in any PricesAPI block; native-vs-Strateloq monitoring states render distinctly.

---

## §4 — B3: remaining research workspace redesigns (source-level prep; PENDING build)

Reuse the approved design foundation (`MetricTile`, `GradientSectionHeader`, `GlassCard`, `premium-empty-state/error-state`, `StatusIndicator`, `SupplierStatusBadge`). Preserve read-only research boundaries and existing RPC contracts (do not change backend).

| Surface | Route / file | RPCs (unchanged) | Redesign scope |
|---|---|---|---|
| **Product-to-Product Research** ⚠️ | `/workspace/problems` → `ProblemToProductView` (`problem-to-product.tsx`) — **see clarification** | `fn_problem_clusters_read`, `fn_problem_evidence_card`, `fn_problem_fit_read`, `fn_problem_solution_read` | Premium research layout: clear product/solution comparisons, evidence classifications (reuse 4-state + `MetricTile`), meaningful research actions; **preserve read-only boundaries**. |
| **Competitors** | `/workspace?view=competitors` → `CompetitorsBody`/`CompetitorCard` + per-product `product-evidence-sections.tsx` | `fn_ecommerce_competitor_intelligence`; `fn_product_competitor_evidence` | Premium country-specific competition intelligence; **separate** exact competitors, comparable products (PricesAPI), observed seller counts, offer counts, pricing, and saturation assessments; add the §3 comparable block here too. |
| **Suppliers** | `/workspace?view=opportunities` "Supplier research" → `SupplierResearchProducts` (`supplier-research-products.tsx`) + PDP `supplier-candidate-section.tsx` | `fn_supplier_research_products`, `fn_resolve_supplier_economics`, `fn_product_commercial_readiness_badge`, `fn_product_supplier_candidate` | Premium supplier research; **preserve** verified supplier identity, variant matching, availability, shipping, sourcing economics, and honest UNKNOWN states (reuse `SupplierStatusBadge` 4-state). **Do not fabricate** supplier matches or product links. |

> ⚠️ **Clarification needed (§4 "Product-to-Product Research"):** there is **no** route/component literally named "product-to-product". The closest premium research surface is **"Problem to Product"** (`/workspace/problems`). The only other "product comparison" surfaces are Compare Countries (one product across countries) and the ProductExplorer "My research" segment. I mapped it to Problem-to-Product; please confirm which surface you mean before the B3 build.

---

## §5 — B4: commercial & account workspace redesigns (inspection + prep; PENDING build)

Preserve founder-only gating (server-side `fn_is_founder()`/mig_395 + FE `FounderGuard`, verified live in BE368/BE371). Preserve the approved Nightlight quality benchmark. **Do NOT** begin Product-in-Action / original-AI-imagery functional development during B4 (that is PIA.01–11, §6 — separate).

| Surface | Route / file (guard) | RPCs / edges | Redesign scope |
|---|---|---|---|
| **My Store** | `/workspace/store` (FounderGuard) → `StoreWebsitePanel` (`commerce/store-website-panel.tsx`) | `fn_store_website`, `fn_public_store_home`, `fn_product_page_builder_context`, `fn_load/save_product_page_draft`, `fn_storefront_publish` | Premium storefront; **distinctive, product-appropriate storefront designs — not a generic repeated template**. Founder-only; preserve publish pipeline. |
| **Campaigns & Creative Studio** | `/workspace/creative` (FounderGuard) + `/workspace/my-campaigns` → `MyCampaignsView` | `creative-studio-api.ts` (format catalog/select/generate, `media-asset-url`, `start_content_generation`); `fn_ecommerce_campaign_executions`; gated `creative-studio-panel.tsx` (`fn_product_variants`) | Premium campaigns/creative management shell. **B4 = visual redesign only**; the creative *generation* quality bar is PIA (§6), not built here. |
| **Account & Subscription** | `/workspace/billing` → `BillingCreditsView`; `/workspace/plans` → `SubscriptionPlansView` | `get_own_credit_wallet`, `get_own_payment_methods`, `fn_entitlement_status`; `fn_billing_list_plans`, `fn_feature_usage_status`, `fn_billing_create_checkout_intent`, `fn_billing_portal_intent`; edges `stripe-card-setup`/`stripe-wallet-topup` | Premium account/subscription UI; preserve entitlement/metering/Stripe wiring (no price invented; pricing activation remains a separate founder decision per Unit 4.07). |

---

## §6 — Commercial creative benchmark (PIA.01–11) — RECORDED (not started)

Recorded in the roadmap PINNED tab (rows 45–46). PIA.01–10 = the pinned Product-in-Action / original-AI-imagery functional requirements (Creative Studio pin history: BE340–346 + 015x). **PIA.11 is the non-negotiable commercial acceptance requirement** (10 points, verbatim in the tracker): premium professional product photography; high-end advertising imagery; photorealistic 2K–4K; accurate product identity & functionality; realistic product-in-action imagery & video; consistent product appearance across assets; original assets without copying restricted provider photographs; automated quality inspection & regeneration; commercial usage rights & provenance verification; founder visual acceptance. **Target: match or exceed the approved commercial quality benchmark.** Kept **separate from B4**; **not started**.

---

## §7 — Consolidated Lovable credit estimate (CORRECTED after founder reconciliation)

**Correction:** an earlier draft of this section estimated ~220–395 credits. That was wrong by ~20×. It was calibrated from **weekly/aggregate build totals** (e.g. "~75/week", "~178/week", "478 over 6 weeks") which, per the `group_by=project` data, are the **entire account's build spend across 40 days and dozens of unrelated assignments** (BE316–389, audits, PA/PAF/PA-I, Kalodata, CJ, GS, …), not per-package costs. It also priced pages as if the foundation components needed rebuilding (they are reused at $0), risked double-counting PricesAPI+Competitors, and wrongly charged regression testing to Lovable (automated/source/backend tests = $0 Lovable). A single cohesive redesign build is low single digits of credits, consistent with the recorded **B3 ≈ 4–6, B4 ≈ 4–6, cumulative ≈ 40.3**.

Corrected estimates (founder's A/B/C/D packaging; reuse-first; one cohesive build each; **excludes** account-wide usage, unrelated builds, backend work, foundation rebuilds, and regression that consumes no Lovable credits):

| Package | Scope | Est. Lovable credits |
|---|---|---|
| **A** | B2-R visual corrections (only those the founder flags) **+** PricesAPI integration into the already-built surfaces (1 contract + 1 hook + comparable blocks, reuse MetricTile/priceRangeLine; preserve layouts) | **4–8** |
| **B** | Problem-to-Product + Competitors (PricesAPI from A, surfaced not re-wired) + Suppliers — premium redesign reusing foundation | **4–8** |
| **C** | My Store (distinctive storefronts) + Campaigns/Creative Studio shell + Account/Subscription | **4–8** |
| **D** | Final cross-workspace regression (automated/source = $0 Lovable) + necessary corrections only | **2–4** |
| **TOTAL** | | **≈ 14–28 credits** |

**Maximum proposed total expenditure: 30 credits** (hard ceiling for authorization; realistic ~15–25). PricesAPI↔Competitors done once (in A); B reuses it — no double charge. Backend/tests/inspection/docs are **not** Lovable-billable.

**Recommended sequence:** **A → B → C → D** (A reuses the most and unblocks GPD.08/10/11 FE evidence; PricesAPI wired once). **No Lovable spend is authorized until the founder reviews this revised estimate.** (Live remaining workspace balance is visible to the founder in Lovable; not exposed to this session.)

---

## §8 — 13-area workspace acceptance matrix + GOLD reconciliation

States: **Built** (implemented) · **Visually accepted** (founder sighted the premium design) · **Functionally verified** (real-data behaviour proven) · **Awaiting implementation** (redesign/integration not built) · **Awaiting founder visual verification**.

| # | Workspace area | Built | Visually accepted | Functionally verified | Status |
|---|---|---|---|---|---|
| 1 | Product Intelligence | ✅ | ⏳ | ✅ (real RPC) | B2-R built; **awaiting founder visual verification**; +PricesAPI block (Pkg B) awaiting implementation |
| 2 | Products & Discovery | ✅ | ⏳ | ✅ | awaiting founder visual verification; optional PricesAPI chip (Pkg B) |
| 3 | Compare Countries | ✅ | ⏳ | ✅ | B2-R built; awaiting founder visual verification; +PricesAPI comparable sub-block (Pkg B) |
| 4 | Competitors | ✅ | ⏳ | ✅ | built; +PricesAPI separation (Pkg B); B3 premium redesign awaiting implementation |
| 5 | Saved Products | ✅ | ⏳ | ✅ | B2-R built; awaiting founder visual verification; +monitoring availability flag (Pkg B) |
| 6 | Monitoring | ✅ | ⏳ | ✅ | B2-R built; awaiting founder visual verification; +native-vs-Strateloq states (Pkg B) |
| 7 | Profitability | ✅ | ⏳ | ✅ | built (display-only, UNKNOWN-safe); label clarity (Pkg B) |
| 8 | Product-to-Product (Problem→Product) | ✅ | ⏳ | ✅ | **B3 awaiting implementation** (scope confirm needed, §4 ⚠️) |
| 9 | Suppliers | ✅ | ⏳ | ✅ | **B3 awaiting implementation** (preserve 4-state/UNKNOWN) |
| 10 | My Store | ✅ (founder-only) | ⏳ | ✅ | **B4 awaiting implementation** (distinctive storefronts) |
| 11 | Campaigns & Creative Studio | ✅ (founder-only) | ⏳ | ✅ | **B4 awaiting implementation**; creative quality = PIA (not B4) |
| 12 | Account & Subscription | ✅ | ⏳ | ⚠️ (engine verified BE369; live charge pending) | **B4 awaiting implementation**; pricing activation separate (Unit 4.07) |
| 13 | Workspace Overview / Navigation | ✅ | ⏳ | ✅ | subscriber-restriction package live (BE371); awaiting founder visual verification |

**GOLD reconciliation (no duplicate units):** **GOLD DONE 11/22 unchanged**; launch units **49 / BUILT 38 / DONE 19** unchanged. Nothing here advances a GPD unit — B2-R visual acceptance is pending founder sighting, PricesAPI FE is unbuilt, and GPD.08/10/11 still require accumulated monitoring history + the rendered distinctions. No acceptance tick changed.

---

## Controls honored

No Lovable spend; no provider spend; $0 cash. No backend redesign (only the authorized `mig_441` safety correction). No duplicate FE surfaces (PricesAPI = net-new, 0 prior refs). Accepted designs preserved; no page redesigned merely to add PricesAPI. Founder-only store/campaign/creative gating preserved. Monitoring trial remains within its existing authorization (22 searches / 132 credits, auto-expiring 2026-12-18) with auto-termination + cron deactivation proven. Native PricesAPI monitoring stays externally blocked; no subscription. PIA.01–11 recorded, not started. GOLD 11/22 preserved.
