# Strateloq Technologies — Full Pre-Launch Due-Diligence, Rights-Vetting & Workspace-Integrity Audit

**Prepared:** 2026-12-09 · **Authority:** read-only investigation / non-chargeable diagnostics / evidence reconciliation / reporting ONLY. No paid provider calls, CJ points, Kalodata credits, Lovable spend, production migrations/deployments, external enquiries, permission changes or billing changes were made.
**Authoritative register:** LIVE MASTER — GOLD (Google Sheet "Strateloq — Polished Master Launch Roadmap"). GOLD **11/22 accepted**, unchanged by this audit. Launch target 18 Dec 2026, subject to genuine readiness.
**Preservation:** no completed build repeated, no accepted work undone, no GOLD criterion changed, no duplicate tracker/function/migration created, AWD.01 preserved, BE389 not interfered with.

This audit reconciles existing build records, the canonical `catalogue_source_rights` register, the GOLD tracker, master-doc Addenda 1–201, the `dr/` recovery evidence and targeted read-only DB delta checks (focused on BE389 + migrations 415–421 and the specifically-flagged items). Components already accepted were reconciled, not re-tested, except where a genuine delta justified a spot-check.

---

## A. Bright Data — competitor & licensing findings

- **Ticket #764233 (Alp Baruch, 2026-12-01):** the described derived-intelligence use is **generally permissible**, subject to applicable Order Forms, third-party rights and product-specific restrictions. Recorded verbatim (founder-supplied; Claude did not access Gmail) on `catalogue_source_rights.BRIGHTDATA.rights_evidence` (mig_398).
- **Outstanding 3-Dec question** (dataset-specific Google-Shopping upstream rights, or an alternative licensed ecommerce dataset): **resolved technically by BE376** — the required intelligence (deduplicated **seller counts**, **local price ranges**, **saturation**) is obtainable through the **Bright Data Web Scraper Ecommerce dataset**, which does **not** depend on ungranted Google-Shopping rights. The ingest (`fn_brightdata_ecommerce_ingest` v2) emits derived aggregates only — EXACT-product token match, buying-options seller dedup, **product-count ≠ seller-count**, **offers ≠ sellers**, **no double-count**, local-currency price range, **UNKNOWN-not-zero**, verbatim seller list/URLs **internal-only**; `fn_brightdata_integration_selftest` 12/12; a GB/DE/IE pilot is prepared but **fail-closed, not dispatched** (`BRIGHTDATA` `candidate_source_enabled=false`, `brightdata_live_calls_enabled=false`).
- **Provider/competitor caution applied:** proxy services ≠ scraper APIs ≠ datasets ≠ managed/embedded intelligence; public customer case studies do **not** establish another customer's private contractual permissions; competitor rights are not assumed unrestricted.
- **Remaining external dependency:** confirmation that the specific Bright Data **ecommerce dataset's Order Form + product terms** cover the intended derived display for Strateloq's markets (the 3-Dec enquiry). Provider-level permission is necessary-not-sufficient; display stays fail-closed until confirmed + founder-enabled.

## B. Complete provider permission matrix (canonical `catalogue_source_rights` + correspondence)

Rights flags: analyse = internal analysis/derivation; disp = raw/near-raw display; disp_deriv = derived customer display; disp_img = image display; raw = raw redistribution; comm = commercial redistribution; creative = creative/ad reuse. "enabled" = `candidate_source_enabled`.

| Provider | enabled | analyse | disp | disp_deriv | disp_img | raw | comm | creative | Production status / note |
|---|---|---|---|---|---|---|---|---|---|
| **CJ** (supplier) | ✅ | ✅ | ✗ | ✅ | ✗ | ✗ | ✗ | ✗ | Active supplier research. 22-Nov: supplier identity/product/SKU/variant/stock + CJ page links to authenticated customers PERMITTED; **images not auto-licensed**; **transactional freight live-only** (research estimate ≠ transactional). |
| **KALODATA** | ✗(cand) | ✅ | ✅ | ✅ | ✅ | ✗ | ✗ | ✗ | **Only provider with customer display incl. images** (email 2026-11-11). Raw resale PROHIBITED; creative/sublicense not granted. Discovery runs founder-tenant-private. |
| **DATAFORSEO** (Google Ads keyword demand) | ✗ | ✅ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | Provider-level storage/resale-to-clients/no-attribution confirmed (Gmail 1a1fb5da…, 20 Nov) → analyse TRUE. Keyword-demand is separable from Merchant. |
| **DATAFORSEO_MERCHANT** (Google Shopping/Amazon public) | ✗ | ✅ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | **Upstream Google-Shopping display rights NOT confirmed** — the sole open GPD.01 leg (ToS §7.1/§7.2 keep upstream compliance on Strateloq). |
| **BRIGHTDATA** (ecommerce dataset) | ✗ | ✅ | ✗ | ✅ | ✗ | ✗ | ✗ | ✗ | Derived aggregates permissible (#764233); dataset Order-Form confirmation outstanding; pilot fail-closed. |
| **ALIEXPRESS** | ✅ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | BE366 integration fail-closed; dev profile approved (Dropshipping/Individual); commercial display NOT cleared. Supplier-only, no display. |
| **EBAY / EBAY_MARKETPLACE** | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | Marketplace comparable; BE380/381/383 — publication rights unresolved; display fail-closed. Not customer-display-critical under research scope. |
| **META_AD_LIBRARY** | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | Advertiser transparency (GPD.09 optional); display not cleared. |
| **TIKTOK** | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | Ad library (GPD.07/09 optional social); display not cleared. |
| **FASTMOSS** | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | **Retired** (quarantined); redistribution never cleared. |
| **REDDIT** | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | Community signal; not integrated for display. |
| **BigBuy / Oxylabs / GS1 / AdFlex / Adyntel / AdLemur** | — | — | — | — | — | — | — | — | **Not integrated** (no register row). BigBuy evaluated+declined (BE263/367); Oxylabs evaluated (BE355); GS1 (barcode registry) and AdFlex/Adyntel/AdLemur (ad-intel) are **optional future dependencies**, not current functionality — not required under the approved research scope. |

**Cross-cutting rights facts (verified):** NO source has `reuse_creative_cleared` → commercial creative generation stays rights-gated/fail-closed **even for the founder** (Creative Studio). Customer raw display cleared **only for Kalodata**. CJ data-derived display OK, images not. DataForSEO/Merchant derived display not cleared (GPD.01 open). Internal analysis cleared for Kalodata / CJ / Bright Data / DataForSEO.

## C. Permissions genuinely critical to launch

Under the **approved research-only commercial scope** (product discovery + country-isolated market intelligence + supplier research, invitation-only founding members):

1. **Kalodata display rights** — ✅ **IN HAND** (customer research display incl. images; raw resale excluded). Supports the social-attention/sales evidence that is the primary customer-facing demand signal.
2. **CJ supplier research display** — ✅ **IN HAND** (22-Nov). Supports Supplier Research, supplier identity/variant/stock, and the research freight estimate.
3. **DataForSEO keyword-demand analysis** — ✅ provider-level cleared (analyse). Internal demand derivation.
4. **The ONE open launch-critical legal question (GPD.01 leg B):** the **Google-Shopping/EU-UK database-right upstream assessment** for customer *display* of DataForSEO-Merchant-derived competitor aggregates — **OR** adopting the Bright Data ecommerce dataset alternative (A). This gates customer-facing **competition / seller-count / price-range / saturation** display (GPD.06/08/10/11). It is a **founder + counsel decision**, externally dependent; the rights-safe aggregate presentation is already engineered (no verbatim sellers; counts + ranges + exact-match flag only).

## D. Permissions that can be deferred without compromising the approved service

- **DataForSEO-Merchant / Bright Data customer display** can be **deferred** if launch presents demand via Kalodata + internal keyword-demand only, treating competitor/saturation as **internal/UNKNOWN** until rights clear (the engine already fails closed to UNKNOWN; "saturated ≠ HIGH", "UNKNOWN ≠ zero").
- **Meta/TikTok advertiser observation (GPD.09/07 social)** — **OPTIONAL** for the revised launch (built/verified; display not cleared; narrow signal).
- **eBay marketplace display** — deferrable (publication rights unresolved; comparable only).
- **AliExpress customer display, GS1, AdFlex/Adyntel/AdLemur, BigBuy, Oxylabs** — **future/optional**, not required now.
- **Exact-SKU supplier + landed cost + net profitability (GPD.16/17/19 originals)** — scope-revised 23/24 Nov; GPD.17 removed from launch blockers; supplier verification optional; the customer independently determines final shipping/landed cost/profit.

## E. Complete workspace coverage matrix

Frontend = **Lovable project "Pulse Implementation" (`12db6c84-…`)**, published; TanStack Router **file-based** routing (`src/routes/`), per-route guards (no blanket guard). Many "areas" are `?view=` tabs on `/workspace` or segmented panes inside the Products view. Guards: **AccessGate** (`fn_workspace_access`: auth+email+entitlement+workspace-ready), **OnboardingGuard** (auth + onboarding step), **FounderGuard** (`fn_is_founder`/`list-issuable-applications`; redirects non-founders), **public**.

| Workspace area | Route / view | Impl/deploy | Entitlement | Data source / rights | Safe at launch? |
|---|---|---|---|---|---|
| Workspace Overview | `/workspace?view=overview` (GoldenStandardHub) | Live | subscriber (AccessGate) | `get_own_discovery_intelligence`, `fn_ecommerce_workspace_intelligence` (tenant-private) | ✅ |
| Product Discovery | `/workspace?view=opportunities`; `/workspace/discovery` enrichment | Live | subscriber | Kalodata (display-cleared) + internal; `start-discovery` | ✅ (demand = Kalodata/internal) |
| Product Research | `ProductIntelligenceDrawer` (per product) | Live | subscriber | `fn_product_intelligence`, `fn_product_identity_resolution` | ✅ |
| Product Explorer | Products → "My research" (`fn_product_explorer`) | Live | subscriber (server verdict, not FE founder gate) | tenant-private candidates | ✅ |
| Problem-to-Product | `/workspace/problems` | Live | subscriber (Premium, server-decided) | `fn_problem_clusters_read`, `fn_problem_*` | ✅ |
| Saved Products | Explorer "Saved" sub-view | Live | subscriber | `save/unsave/get_own_saved_products` | ✅ |
| Monitoring | `SavedProductsMonitor` in Saved view | Live | subscriber | `fn_monitor_saved_products`, monitor events | ✅ |
| Country Comparison | `/workspace/product-markets/$productId` | Live | subscriber | `fn_product_country_explorer`, `fn_market_candidacy_screen` (country-isolated) | ✅ |
| Supplier Research | Products → "Supplier research"; `?view=suppliers` | Live | subscriber | `fn_supplier_research_products`, `fn_resolve_supplier_economics` (stored CJ evidence; live CJ founder-only) | ✅ (display over stored evidence; CJ 22-Nov) |
| Shared Catalogue | Products → "Shared catalogue" | Live | subscriber (subscription server-side) | `fn_catalogue_browse`, `fn_catalogue_adopt` | ✅ |
| My Research | Products → "My research"; `/workspace/recommendations` | Live | subscriber | `get_own_opportunity_recommendations` | ✅ |
| Creative Studio | `/workspace/creative` | Live | **FOUNDER-ONLY** (FounderGuard + server BE346/350/351) | creative-studio RPCs; rights-gated (no source has creative reuse) | ✅ founder-only |
| My Store | `/workspace/store` | Live | **FOUNDER-ONLY** | `fn_store_website`, `fn_storefront_*` | ✅ founder-only |
| My Campaigns | `/workspace/my-campaigns` | Live | **FOUNDER-ONLY** | campaign drafts/executions | ✅ founder-only |
| Plans & Subscription | `/workspace/plans` | Live | subscriber | `fn_workspace_access`, subscription-api | ✅ (charging OFF) |
| Billing & Credits | `/workspace/billing` | Live | subscriber | `get_own_credit_wallet`, Stripe card/topup edges | ⚠ charging deferred (AUD-07) |
| Beta Invitations | `/workspace/invitations` | Live | founder (server-enforced; nav-hidden; **not** FounderGuard'd) | `list-issuable-applications`, `issue-invitation` | ✅ (server-authoritative) — AUD-11 |
| Settings | sidebar "Soon" stub | **Not built** | — | — | n/a (mark not built) |
| Administration | no dedicated route (≈ Invitations + ApplicationReviewPanel) | Partial (founder app review only) | founder/server | — | ✅ (no separate admin console) |
| Public website / legal | `/`, `/privacy`, `/terms`, `/cookies`, `/security`, `/data-deletion`, `/store/$slug` | Live | public | — | ✅ **legal pages present** |
| My Products (extra) | `/workspace/my-products` | Live | subscriber; **absent from sidebar** | product acquisitions; `prepare-product` | ✅ — AUD-11 nav gap |
| Connected Channels (extra) | `/workspace?integration=facebook` | Live | subscriber | meta-facebook-oauth edges | ✅ |
| **Legacy demo** `/studio`, `/launch` | `src/routes/studio.tsx`, `launch.tsx` | **Legacy demo, UNGUARDED** | **none (no auth)** | client-side deterministic content (no backend) | ❌ **AUD-09** — remove/guard before launch |
| **Dev preview** `/dev/*` (12 routes) | `src/routes/dev.*.tsx` | preview; appear unguarded | appear unguarded | mixed/mock (incl. `gpd07-social-attention-preview`) | ❌ **AUD-10** — confirm no live/rights-gated data; strip/guard |

**Founder-only vs subscriber-open — verified correct:** Create Ad / Creative Studio / My Store / My Campaigns are FE founder-gated (FounderGuard + buttons return null for non-founders, BE351) **and** server-gated; Product Discovery / Research / Explorer / Compare / Save / Monitor / Shared Catalogue / Supplier Research / Problem-to-Product are subscriber-open (AccessGate/OnboardingGuard only, no accidental founder gate).

Backend contract reconciliation (verified this audit): the workspace areas are served by a canonical, non-duplicated function set — discovery (`fn_discovery_refresh_*`, `start-discovery`/`kalodata-discovery` edges), Explorer/Research (`fn_product_explorer`, `get_own_discovery_intelligence`, `fn_product_competitor_evidence`), opportunity scoring (`fn_stage1_early_opportunity_state`, high-potential gate), Problem-to-Product (`fn_problem_cluster_*`, `commerce_problem_clusters`), Save/Monitor (`saved_products`, `fn_monitor_saved_products`, `saved_product_monitor_state/events`), Supplier Research (`fn_resolve_supplier_economics`, `fn_supplier_economics`, Unified Supplier Architecture mig_406–414, CJ via the founder-only gated `cj-execute` edge), Creative Studio/My Store/My Campaigns (**founder-only**, server-gated BE346/BE368 mig_383 + FE BE371), Plans/Subscription (`billing_plan`, `plan_feature_allowance`, `account_entitlement`), Beta Invitations (`invitation`, `accept-invitation`/`issue-invitation` edges).

## F. Confirmed loopholes & weak points (reproducible evidence)

| ID | Severity | Area | Exact object | Evidence | Status |
|---|---|---|---|---|---|
| **AUD-01** | **P1** | Security / grant hygiene | `fn_cj_execute_gate` EXECUTE = PUBLIC/anon/authenticated | `routine_privileges` shows PUBLIC grant; fn is SECURITY DEFINER, mutates `provider_call_budget` + inserts `cj_execution_audit`; founder check is by passed-uuid, **not JWT**; the edge calls it as service_role | CONFIRMED (grant). Impact reasoned/bounded: budget-DoS + audit-spam **only during an active founder live window** (switch ON + active budget); **no data exfiltration, no cross-tenant read, no cash/points** (CJ points consumed only by the edge's real call). Not live-exploited in this read-only audit. |
| **AUD-02** | **P1** | Security / grant hygiene | `fn_discovery_refresh_complete_from_edge`, `fn_dispatch_provider_authorize` EXECUTE = PUBLIC/anon | Edge-callback / internal budget-authorize fns with **no `auth.uid()` caller binding**, anon-executable | CONFIRMED (grant). Reasoned impact: settlement spoofing requires guessing a random v4 `discovery_refresh_request` UUID (idempotent, low value); provider-authorize enables budget-DoS during an active budget. Bounded; no data breach. |
| **AUD-03** | **P2** | Security / defense-in-depth | `kalodata_invoke_nonce` table | RLS **enabled** with **no policy** (anon/authenticated denied by default = currently safe), but broad anon/authenticated table GRANTs persist → protection hinges solely on RLS | CONFIRMED. Currently non-exploitable; fragile posture. |
| **AUD-04** | **P1** | Metering (Unit 3.10) | `fn_discovery_refresh_authorize` + `fn_discovery_refresh_fire` | Both call `fn_provider_budget_try_consume` → 2 budget units per 1 real Kalodata call | CONFIRMED, **already pinned Unit 3.10** (Addendum 187/188). **Conservative — never over-spends the provider**; mis-counts calls. Fix recorded (authorize = reserve-only), deferred. |
| **AUD-05** | **P1/P2** | Metering (Unit 3.10) | `provider_call_ledger` | 0 rows; real consumption lives in `provider_call_budget`/`cj_execution_audit`/`dataforseo_merchant_dispatch`/`research_spend_month` | CONFIRMED, **already pinned Unit 3.10** (Addendum 184/186). **Coverage gap, not data loss**; unified-ledger back-fill deferred. |
| **AUD-06** | **P2** | Metering housekeeping | 2 `provider_call_budget` rows `active=true` (KALODATA SG 2/2; BRIGHTDATA_ECOMMERCE DE 1/1 expired) | Both **exhausted** (consume requires `consumed < max`) → cannot spend | CONFIRMED benign; optional deactivation for tidiness. |
| **AUD-07** | **P1** | Commercial pre-charging | `discovery_credit_allowance` empty | No active per-plan credit allowance row for `ecommerce_monthly` | CONFIRMED. Irrelevant to the COMP/invitation launch (founder COMP exempt); **must be defined before any paid charging is activated** (paid activation is out of current scope). |
| **AUD-08** | **P1 (external)** | Rights / display | GPD.01 leg B | Google-Shopping/EU-UK database-right upstream assessment for Merchant-derived customer display | OPEN external dependency (counsel + founder); aggregate presentation already built; gates GPD.06/08/10/11 customer display. |
| **AUD-09** | **P1** | Frontend / misleading surface | `src/routes/studio.tsx`, `src/routes/launch.tsx` (Lovable "Pulse Implementation") | Legacy demo routes reachable by direct URL in production; `/studio` has **no auth guard** and generates "AI content" **client-side deterministically** (no backend) | CONFIRMED (sub-agent read). Not a data breach (no backend), but an unguarded production surface presenting fabricated-looking content — a **misleading evidence state** + deprecated-route exposure. Smallest fix: remove the routes or add an auth/founder guard (Lovable FE change). |
| **AUD-10** | **P1** | Frontend / exposure (suspected) | `src/routes/dev.*.tsx` (12 preview routes incl. `gpd07-social-attention-preview`) | Dev/QA preview routes ship in the production bundle, not in nav/sitemap, **appear unguarded** and are directly navigable | CONFIRMED present + routable; **exposure of live/rights-gated data NOT verified** (sub-agent read the route list, not every file) — treated as a suspected risk, not a demonstrated leak. Smallest fix: exclude `/dev/*` + `/studio` + `/launch` from the production build, or guard them; then confirm `gpd07-social-attention-preview` shows no unreleased Kalodata/GPD.07 evidence. |
| **AUD-11** | **P2** | Frontend / consistency | `GoldenStandardHub` (My Store/My Campaigns cards shown to all), `/workspace/my-products` (absent from sidebar), `/workspace/invitations` (OnboardingGuard only, no FounderGuard) | Non-founders see founder cards that bounce; a real route is nav-orphaned; the lone founder area without FE defense-in-depth (server-enforced) | CONFIRMED (sub-agent). UX/nav inconsistencies + defense-in-depth gap; server authorization intact. Optional FE tidy-up. |

**Resolution status — Correction Package 1 (2026-12-10, mig_422 + cj-execute edge v11):** **AUD-01, AUD-02, AUD-03 CLOSED** — anon/authenticated EXECUTE revoked on `fn_cj_execute_gate`, `fn_dispatch_provider_authorize`, `fn_discovery_refresh_complete_from_edge` (service_role-only); nonce-table anon/authenticated DML grants revoked; nonce payload binding completed (market + keyword + pagination + freight origin/destination/quantity). All 8 denial + legitimate-path regression checks pass; no legitimate workflow broken (caller analysis + live-path net_req 300 verified). See `docs/STRATELOQ-AUDIT-CORRECTION-1-SECURITY-LOCKDOWN.md`. AUD-04/05/06/07/08/09/10/11 remain as recorded (metering pinned Unit 3.10; AUD-09/10 FE in a later package; AUD-08 external).

**Resolution status — Correction Package 2 (2026-12-10, read-only commercial-rights closure):** per-provider rights reconciled against existing evidence; **no code/flag/billing change**. **AUD-08 (GPD.01 leg B)** reaffirmed as the one true external rights blocker for customer display, now with the Bright Data alternative made precise: the gap is **structural upstream source-use clearance** (does NOT change by switching Bright Data from Google Shopping to Amazon/Walmart); the exact outstanding instrument is a **Bright Data dataset-specific Order Form under #764233** (drafted BE376 §5, no reply on file). DataForSEO keyword-demand + Merchant are **internal-analysis-cleared now**; only customer display is gated by AUD-08. CJ freight reassessed with actual stored evidence (freightCalculate research estimate labelled "not a transactional quote; CJ terms 2026-11-22", net_req 298; no transactional/order-freight endpoint in the edge allowlist; no image display) → **COMPLIANT, no correction**. Kalodata `candidate_source_enabled=false` confirmed **correct-by-design** (supplier-candidate screening flag only; does not gate discovery/overview/catalogue/monitoring). All 13 providers classified A/B/C/D (A: Kalodata, CJ; B: DataForSEO, DataForSEO-Merchant, BrightData; C: AliExpress, eBay×2, Meta, TikTok; D: Reddit, FastMoss). Rights propagation re-verified read-only (gpd01 5/5, competitor-evidence 6/6 incl 162 uncleared-eBay offers excluded + cross-tenant rejected, cj-image 8/8). See `docs/STRATELOQ-AUDIT-CORRECTION-2-COMMERCIAL-RIGHTS.md`. GOLD 11/22; BE389 OPEN; AWD.01 pinned.

**Suspected-not-verified (explicitly not asserted as vulnerabilities):** a fuller sweep of all SECURITY-DEFINER functions granted to anon for internal caller-binding was not exhaustively executed; AUD-01/02 are representatives of a **grant-hygiene pattern** (edge/internal functions carrying blanket anon grants) that merits one consolidated lock-down pass. The subscriber-facing RPCs spot-checked (`fn_discovery_grant_subscription_credits`, `fn_discovery_refresh_dispatch`, `fn_kalodata_discovery_request`) **do** enforce `auth.uid()`/tenant/entitlement internally and are safe.

## G. Previously completed work preserved (reconciled, not re-built)

GOLD **11/22 accepted** (GPD.02/03/04/05/12/13/14/15/18/20/21) — unchanged. CJ freight integration (mig_421 + `cj-execute` v7), BE389 nonce security (atomic single-use, 5-min TTL, full-payload binding, service_role-only dispatch/consume), strict identity engine (mig_418–420; massager correctly **CLOSE_COMPARABLE** per Addendum 199), Unified Supplier Architecture (mig_406–414), founder-only Creative Studio/store/campaigns (BE346/368/371), billing/entitlement scaffolding (BE369/370), DR evidence (`dr/` runbooks + schema snapshot + manifests), rights-safe aggregate competitor presentation (BE241/242/mig_361). All preserved.

## H. Outstanding P0 / P1 / P2 (consolidated)

- **P0 (genuine launch blockers):** **none newly discovered that are internal/engineering.** The only launch-gating item is **AUD-08 (GPD.01 leg B rights/legal)** — and it is **external** (counsel + founder), with a built fail-closed fallback (present demand via Kalodata + internal keyword demand; competition/saturation stay internal/UNKNOWN until cleared). Classified P1-external rather than an engineering P0.
- **P1:** AUD-01, AUD-02 (security grant-hygiene lock-down — one consolidated migration), AUD-04/AUD-05 (metering, already pinned Unit 3.10), AUD-07 (define paid-plan credit allowance before charging), AUD-08 (external rights), **AUD-09 (remove/guard legacy `/studio`+`/launch`), AUD-10 (strip/guard `/dev/*` + confirm no rights-gated preview data)** — the two FE items are Lovable changes (credit-costing; batch into one coordinated FE build).
- **P2:** AUD-03 (nonce-table grant defense-in-depth), AUD-06 (deactivate exhausted budgets), AUD-11 (FE nav/consistency tidy-up), unified-ledger back-fill.

## I. Minimum commercially viable launch scope (evidence-supported)

Invitation-only founding-member **Product Discovery + country-isolated market intelligence + supplier research**, presenting: Kalodata-sourced demand/social-attention (display-cleared), internal keyword demand (DataForSEO analyse), explainable opportunity score + TEST/WATCH/AVOID/INSUFFICIENT decision (GPD.12/14 accepted), Product Card + workspace + country comparison (GPD.20/21 accepted), Save/Monitor (GPD.18 accepted), Problem-to-Product, and **supplier research display** over stored CJ evidence (CJ 22-Nov cleared; live CJ founder-only). Competition/seller-count/saturation shown **only as internal/UNKNOWN** until GPD.01 leg B clears. Live charging OFF (COMP/invitation). This scope is launchable without any new external rights.

## J. Full intended launch scope & remaining dependencies

Adds customer-facing **competition / seller counts / local price ranges / saturation** (GPD.06/08/10/11) — depends on **AUD-08** (Google-upstream legal **or** Bright Data ecommerce Order-Form confirmation) + founder release; optional **advertiser/social** (GPD.09/07) — optional provider rights; exact-SKU supplier + landed cost + profitability (GPD.16/17/19 originals) — scope-revised/removed; live subscription charging + pricing — deferred (AUD-07 precondition).

## K. Prioritized correction sequence (mapped to existing tracker units — no new tracker)

1. **AUD-01/AUD-02 security lock-down** — ONE consolidated migration `REVOKE EXECUTE … FROM PUBLIC, anon, authenticated` on edge/internal functions (`fn_cj_execute_gate`, `fn_discovery_refresh_complete_from_edge`, `fn_dispatch_provider_authorize`, and a vetted list), keep `service_role`; + REVOKE anon/authenticated on `kalodata_invoke_nonce` (AUD-03). Regression: the `cj-execute` + discovery-refresh edges still function as service_role; direct-anon RPC now denied. *Smallest safe fix; documented, NOT applied under this read-only authority.* Maps to the existing security-hardening lineage (BE324/325/346/368).
2. **AUD-08 (GPD.01 leg B)** — founder + counsel decision using the existing GPD01-LEGAL-REVIEW-PACKAGE; or enable the Bright Data ecommerce alternative. External. Maps to GPD.01/06/08/10/11.
3. **AUD-04 metering double-consume** — authorize=reserve-only (Unit 3.10). Deferred; conservative today.
4. **AUD-07** — define `discovery_credit_allowance`/`plan_feature_allowance` for `ecommerce_monthly` before any paid charging (Unit 3 billing). Deferred with charging.
5. **AUD-09/AUD-10 frontend cleanup** — remove or guard `/studio`, `/launch`, and `/dev/*` from the production build (ONE coordinated Lovable build; confirm `gpd07-social-attention-preview` exposes no unreleased evidence). Maps to the FE deployment lineage (BE351/BE371). Lovable-credit cost (batch; the only credit-costing item).
6. **AUD-05 unified ledger back-fill**, **AUD-06 budget deactivation**, **AUD-11 FE tidy-up** — P2 housekeeping (Unit 3.10 / FE).

Estimated provider/Lovable expenditure for 1,3,4,6 (DB/config): **$0** (SQL-only, no provider calls, no Lovable). AUD-09/10/11 (FE): Lovable credits for one coordinated build. AUD-08: external legal + (if Bright Data path) a bounded prepaid ecommerce-dataset pilot. AUD-07: $0 config.

## L. Evidence-based launch decision

**CONDITIONAL GO for the minimum viable scope (Section I); NO-GO for the full scope (Section J) until AUD-08 clears.**

- The core product-discovery + supplier-research service is **built, deployed and fail-closed**: all provider live switches OFF, research budget disabled, active budgets exhausted/expired, founder-only creative/store/campaign gates server-enforced, 11/22 GOLD accepted, DR evidenced, BE389 freight integration provider-verified.
- **Conditions to clear before/at launch:** (1) apply the AUD-01/02/03 security grant-hygiene lock-down (small, $0, high-value); (2) founder decision on GPD.01 leg B scope — launch competition/saturation as internal/UNKNOWN (no new rights) **or** clear the upstream right / enable Bright Data; (3) remove/guard the legacy + dev surfaces (AUD-09/10) and confirm `gpd07-social-attention-preview` exposes no unreleased evidence; (4) keep live charging OFF until AUD-07 + pricing decided. (Customer-facing legal pages — `/privacy`, `/terms`, `/cookies`, `/security`, `/data-deletion` — are **published**; their legal-content adequacy for an EU/Irish paid service remains a founder/counsel review, not an engineering gap.)
- **No P0 engineering blocker was found.** The dominant launch gate is the single external rights/legal question (AUD-08), which already has a rights-safe fallback that requires no new permission.

*This report changes no GOLD criterion, creates no tracker unit, and marks no missing evidence as complete. All figures are reconciled from existing records.*
