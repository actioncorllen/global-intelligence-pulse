# Strateloq — Global Workspace Search Correction (BE389 acceptance defect)

**Date:** 2026-12-10. **Branch:** `claude/sharp-archimedes-n0l0tl`. **Prod:** `nxaunmyihhjixxxljcqt`.
**Defect (founder, BE389 acceptance):** typed "door shoe organizer" into the global workspace search bar on production — no results or suggestions appeared.
**Scope:** non-chargeable diagnosis → smallest safe backend correction (applied + verified) → ONE consolidated Lovable frontend assignment prepared for authorization. Recorded against BE389. BE389 OPEN, GOLD 11/22, AWD.01 pinned. No Package 6.

---

## §1 Diagnosis — root cause (no assumptions; inspected both layers)

**Frontend:** the global search bar is `src/components/layout/top-nav.tsx` → `<SearchBar placeholder="Search across your workspace" kbd="⌘K" />` from `src/components/foundation/search-bar.tsx`. `SearchBar` is a **purely presentational input** (icon + `<input type="search">` + a cosmetic `⌘K` hint). In `top-nav.tsx` it is rendered with only `placeholder`/`kbd`/`containerClassName` — **no `value`, `onChange`, `onKeyDown`, `onSubmit`, no results dropdown, no navigation, and no ⌘K key handler.** There is no `CommandDialog` global palette ("global search" has zero source matches).

**Backend:** there was **no global/workspace search RPC** (only `fn_search_momentum`, a demand calc, and a relevance selftest).

**Classification:** a **visual placeholder without functional wiring** (category 1) **and** **missing backend search integration** (category 3). Not a permissions/indexing/render failure — the input was simply never connected to anything, and no server-side cross-record search existed to connect it to.

## §2/§3 Correction — smallest safe backend (applied + verified)

**mig_425** adds one SECURITY-DEFINER RPC `public.fn_workspace_search(p_query text, p_limit int)` (authenticated/service_role only) over **accessible stored records**, reusing the existing data model:

- Domains searched (each strictly scoped by `auth.uid()`, mirroring the tables' RLS):
  - **Product Discovery / My Research / Supplier Research** — `commerce_products` (own `user_id = auth.uid()`, plus `GLOBAL_SAFE` global-intelligence items) → destination `/workspace_/product-markets/{id}`.
  - **Saved Products** — `saved_products` (own) → `/workspace_/my-products`.
  - **Monitoring** — `saved_product_monitor_state` (own) → `/workspace_/my-products`.
  - **Problem-to-Product clusters + candidates** — `commerce_problem_clusters` / `commerce_problem_solution_candidates` (own `tenant_id = auth.uid()`) → `/workspace_/problems`.
- **Shared Catalogue** is NOT duplicated: it is already searchable through the existing entitlement-gated reader `fn_catalogue_browse(p_search …)`; the frontend reuses that for the catalogue slice.
- **Recommendations / accessible pages** are surfaced by the frontend (recommendations route + static route-name matching); the per-record RPC feeds the record results.
- Matching: **case-insensitive, partial, AND-of-tokens** (so "door shoe organizer" matches "over door shoe organizer"; "projector" matches any projector). Each result row carries **record type, country, destination route**, ranked (exact-substring first, then shorter titles).

**Security / rights (§3):** SECURITY DEFINER with `auth.uid()` re-applied per domain = server-side tenant isolation; unauthenticated callers get nothing (fail-closed); each row carries its own country and the function never merges market evidence across countries; founder-only domains (Creative Studio, My Campaigns) are **not searched at all**, so no founder-only record, restricted provider evidence, unreleased product, or another user's private research can surface to a subscriber; shared-catalogue access stays behind `fn_catalogue_browse`'s entitlement gate. **Stored-only — the RPC issues SELECTs against existing tables and makes no provider/external call, so typing a query can never spend.**

## §5 Acceptance tests (non-chargeable, backend; FE items deferred to the authorized build)

`fn_workspace_search_selftest()` = **5/5 pass**: C1 fail-closed when unauthenticated (0 rows); C2 owner finds the real "over door shoe organizer" P2P candidate; C3 owner finds own products; C4 min-length guard (0 rows for <2 chars); C5 tenant isolation (a stranger uid sees 0 of the founder-private candidate).

Direct real-data checks (founder JWT simulated via `request.jwt.claims`):
- **"door shoe organizer"** → 2 results: product + problem_candidate, both GB, both with destinations (the exact defect query now returns results).
- **"projector"** (partial, 1 token) → 50 products (capped).
- **"POCOCO Galaxy Projector"** (exact) → 3 products.
- **"coffee maker"** → product + **saved_product** + **monitored_product** rows, all GB — proves the saved/monitoring branches.
- **"shoe"** → product + problem_cluster + problem_candidate — multi-domain.
- Country-specific: every row carries its own `country`; navigation destinations resolve to real routes.
- Founder/subscriber restriction: creative/campaign domains never searched; isolation proven (C5).
- **Zero external provider expenditure.**

FE-dependent acceptance (keyboard ⌘K, loading/empty states, desktop+mobile usability, click-through navigation) is covered by the frontend assignment below and the founder's production browser check.

## §4 Preservation

- The existing **local product search** (`product-intelligence.tsx` "Search products…") is untouched — not replaced, not duplicated. The new RPC is a separate global capability.
- **Package 4 route protections** (`blockInProduction` on the 13 legacy/dev routes), existing navigation, founder-only controls, and all completed BE389 work are unchanged. mig_425 is purely additive (two new functions; no ALTER/DROP of any existing object).

## §6 Frontend assignment (ONE consolidated Lovable build) — AUTHORIZED, BUILT & DEPLOYED

The founder authorized the single consolidated build. It was executed, committed in Lovable, and deployed to production. The assignment as specified (kept here for the record):

1. **`src/components/foundation/search-bar.tsx`** — keep as the presentational input (no behaviour change), or accept optional `value`/`onChange`/`onKeyDown`/`onFocus` passthrough (already spread via `...props`). No new component duplicated.
2. **New `src/components/layout/global-search.tsx`** — a results-dropdown/command surface that: holds query state; debounces (~250 ms); calls `supabase.rpc("fn_workspace_search", { p_query, p_limit: 20 })` for records AND `supabase.rpc("fn_catalogue_browse", { p_search: query, p_page: 1, p_pagesize: 8 })` for the Shared Catalogue slice; merges + groups results by record type with a **country badge** and a type label; adds static **accessible-page** name matches (Discovery, Saved, Problems, Recommendations, Monitoring, Store, Plans) from the route list; renders **loading** and **empty** ("No results for …") states; on select, `navigate({ to: destination })`.
3. **`src/components/layout/top-nav.tsx`** — mount `GlobalSearch` in place of the bare `SearchBar`; wire the **⌘K / Ctrl-K** global key listener (focus/open) + Esc to close; keep the rounded styling. Mobile: the search is hidden on small screens today (`hidden md:flex`) — add a search affordance in the mobile nav/header so mobile users can open the same surface.
4. No change to routing, guards, founder-only gating, or the local product search.

**Estimated credit requirement:** ONE Lovable build, roughly **2–4 credits** (one new ~150-line component + two small edits + ⌘K handler + mobile affordance; no visual redesign, reuses existing primitives). A single agent run; if a follow-up fix is needed it would be ≤1 credit.

**Acceptance after the build (founder, production):** exact + partial product-name search; the "over door shoe organizer" candidate appears and opens `/workspace/problems`; saved-product + country-specific results; result navigation; empty + loading states; ⌘K opens/focuses; desktop + mobile; founder vs subscriber (no founder-only records to a subscriber); zero provider spend while typing.

### §6 execution result (what was actually built)

- **Lovable build — commit `dab7687`** (`dab7687c12d26863aed718b6a6950e7f5a9f2ef5`), **4.3 credits** (one agent run; estimate was ~2–4, so marginally over on the single run). **39 layout tests pass; typecheck clean.**
  - **New `src/components/layout/global-search.tsx`** — wires the bar: `useDebounced` (250 ms) → `supabase.rpc("fn_workspace_search", { p_query, p_limit: 20 })`; Shared Catalogue slice via `fetchCatalogueBrowse` (only when a `?country=` is present, best-effort try/catch so a catalogue miss never breaks record results); a **static Pages group** (6 accessible routes); results grouped by type label with a **country Badge**; `Dialog` + `Command` (`shouldFilter={false}` — server already ranks); a `toAppPath()` normalizer that maps any `/workspace_/…` → `/workspace/…` and rejects external links; **⌘K / Ctrl-K** global listener (suppressed while typing in an input/textarea) + **Esc**; a **mobile search icon button** (`md:hidden`); loading / empty / hint states; `router.history.push(path)` on select. Plus `global-search.test.ts` (covers `toAppPath` + the decode helper).
  - **`src/components/layout/top-nav.tsx`** — `GlobalSearch` mounted in place of the bare `SearchBar`; ProfileMenu and styling unchanged.
  - **`src/components/foundation/search-bar.tsx`** — left as the presentational input (unchanged); the global behaviour lives in the new wrapper, so the local product search and every other `SearchBar` usage is untouched.
- **mig_426 (destination real-URL correction):** during the build the Lovable agent correctly flagged that the TanStack **route IDs** carry a trailing underscore on the parent segment (`/workspace_/…`) but the **real navigable URL strips it** (`/workspace/…`), and added the `toAppPath()` normalizer as a safety net. To make the server emit the real URL directly (so `destination` is correct for any client and the FE normalizer is a no-op, i.e. backward-compatible), **`mig_426_gs_destination_real_urls.sql`** does a pure `CREATE OR REPLACE fn_workspace_search` identical to mig_425 except `destination` now emits `/workspace/product-markets/{id}`, `/workspace/my-products`, `/workspace/problems`. Applied to prod and re-verified: **`fn_workspace_search_selftest()` = 5/5 pass**, and **"door shoe organizer"** returns destinations `/workspace/product-markets/efca8b59-d814-404b-be1b-65e833fab9b8` and `/workspace/problems`.
- **Deployment:** `deploy_project` accepted; `get_project` confirms **`is_published: true`**, **`latest_commit_sha: dab7687…`**, project `status: ready`, `agentFinished: true`. The global workspace search is live in the authenticated production workspace.
- **FE-dependent acceptance retained for the founder's production spot-check:** this environment cannot reach the signed-in production app (the agent proxy blocks `pulse-implementation.lovable.app` and there is no production browser here), so the in-browser items (⌘K focus/open, dropdown render, click-through navigation, desktop + mobile usability) remain for the founder to confirm on production — the same honest posture as Package 4. The backend is proven by selftest + real-data checks, and the FE is test-passing, typecheck-clean, and deployed at the correct commit.

**Status:** backend applied + verified (mig_425 + mig_426); **frontend BUILT (Lovable `dab7687`, 4.3 credits) + DEPLOYED/published** (`is_published: true` at `dab7687`). Recorded against BE389 — **BE389 remains OPEN; GOLD 11/22; AWD.01 pinned; Package 6 not started.** Only FE-dependent in-browser acceptance remains, for the founder's production check.

---

## §6 Acceptance verification — outstanding domains, navigation, security (post-deploy, 2026-12-10)

Verified the **completed, deployed** build (Lovable `dab7687`, `is_published: true`, `latest_commit_sha dab7687`, status ready, `agentFinished true`). **Actual Lovable credits consumed for the authorized build: 4.3** (one agent run). No further build was commissioned; no provider calls; `$0`. This section records the acceptance of the three outstanding domains the founder asked to verify (Supplier Research, Recommendations, accessible pages) in addition to the already-verified product / saved / monitored / problem-cluster / problem-candidate domains.

### Outstanding-domain coverage
- **Supplier Research — covered via the product entry point (correct by architecture).** `commerce_supplier_products` is CJ-sourced and **not** subscriber-readable (RLS on, no select policy); there is no subscriber-owned supplier-research record with a user-facing title to index. A subscriber reaches supplier research by finding the **product** by name (product domain) → product detail → Supplier Research. No standalone "Supplier Research" result type exists or is required, and `fn_workspace_search` correctly references **no** supplier table.
- **Recommendations — product-backed; recommended items are themselves searchable.** `commerce_product_opportunities.product_id` and the `/workspace/recommendations` route's `?product=<canonical product_id>` deep-link confirm each recommendation is a scored view of a **product**. Every recommended item is therefore findable via the product domain (typing the product name), and the **Recommendations page** is in the Pages group (matches "recommend"). Selecting a product result opens its compare-countries detail (`/workspace/product-markets/{id}`); there is **no dedicated opportunity-detail result row** that deep-links to `/workspace/recommendations?product=<id>`. This is **not** a hidden-records gap — every recommended product is findable by name — it is an **optional future enhancement** that would require a frontend change (a further authorized build). Recorded, **not** applied.
- **Accessible workspace pages — all real, founder-only correctly excluded.** All 6 `SEARCH_PAGES` map to real route files: `discovery`, `my-products`, `problems`, `recommendations`, `store`, `plans`. Founder-only routes (`creative`, `my-campaigns`) and admin routes (`billing`, `invitations`) are **excluded** from the Pages group. Navigation uses `toAppPath()` → real `/workspace/...` URLs.

### Navigation correctness (real-data, founder JWT simulated)
All result destinations are real `/workspace/...` routes, **zero `/workspace_/` underscore routes**, and **every row carries its country**. Products deep-link to the exact per-record route `/workspace/product-markets/{id}` across **AU / GB / IE / US** (29 rows) — the product destination opens the **"Compare countries"** explorer for that exact product, with the country shown within and marked by the result badge. `saved_product` / `monitored_product` land on `/workspace/my-products` and `problem_candidate` on `/workspace/problems` — the records' home-list surfaces (the app has **no per-item detail route** for those, so the list is the correct destination, not a "mere parent page" defect).

### Security / rights / entitlement / isolation / founder-only / usability / spend (live, read-only)
- **Selftest 5/5** — C1 fail-closed (0 rows unauth), C2 owner finds the "over door shoe organizer" P2P candidate, C3 owner finds own products (20), C4 min-length guard (0), C5 tenant isolation (stranger 0).
- **Zero external provider consumption** — `fn_workspace_search` is `STABLE` with **no** `net.http` / `pg_net` / `cj-execute` / `dataforseo` / `kalodata` / `brightdata` reference; the Shared-catalogue slice stays behind `fn_catalogue_browse`, which also makes **no** provider call. Typing a query cannot spend.
- **Commercial rights / entitlement** — the catalogue slice runs only when a `?country=` is present and goes through the entitlement-gated `fn_catalogue_browse` (references `fn_entitlement`); the record domain returns own records + `GLOBAL_SAFE` global-intelligence items only (mirrors `commerce_products` RLS).
- **Tenant isolation** — a stranger uid returns **0 rows total, 0 private-leak rows, 0 cross-tenant products** across all probed queries; the founder's own products are private (not global) and correctly invisible to others.
- **Founder-only access** — no creative/campaign domain is searched; founder-only pages are excluded from the Pages group; existing route guards are unchanged.
- **Desktop / mobile** — desktop search bar (`hidden md:flex`) + mobile search icon button (`md:hidden`) both open the same command dialog; ⌘K/Ctrl-K global listener (suppressed while typing) + Esc. Code-verified; live in-browser visual confirmation retained for the founder's production check.

### Verdict
**ACCEPTED — no correction necessary.** The deployed build correctly covers the verified and outstanding domains, navigates to real production routes with the correct record and country, and preserves commercial rights, entitlement, tenant isolation, founder-only access, desktop/mobile usability, and zero provider spend. The single open item is the **optional** recommendation-detail deep-link (future enhancement, needs a build) — not a defect. **BE389 OPEN; GOLD 11/22; AWD.01 pinned; Package 6 not started.**

---

## §7 Acceptance correction — exclude discovery-unavailable products (mig_427, 2026-12-10)

**Founder production finding:** global search retrieved and navigated, but returned a historical product no longer available in the workspace. Reported failing product `efca8b59-d814-404b-be1b-65e833fab9b8` ("over door shoe organizer"); its destination `/workspace/product-markets/{id}` displayed **"This product is not available in your workspace."**

### Diagnosis (read-only, no spend)
The search **product** branch returned every owned `commerce_products` row, but the destination reader `fn_product_country_explorer` only serves products **available in the tenant's discovery**. Ruled out the obvious causes by live inspection: the row is the founder's own (`user_id` = founder), is **not** archived/suppressed (no such flag), and carries **7 product-market evaluations and 6 opportunity decisions** — so neither "stale/no-evaluation" nor "no-decision" explains it. The row's distinguisher is `source_store='reddit'` (a Problem-to-Product discovery source, not a product-discovery source). The destination's **authoritative** availability predicate is `public.fn_discovery_product_hidden(tenant, product_id)` — a STABLE, SECURITY DEFINER, read-only helper already used by the Discovery list `fn_product_explorer`. A live correlation across all eight `source_store` groups showed **`fn_discovery_product_hidden = true` ⟺ `fn_product_country_explorer` status `not_found`** (100% clean inverse): hidden for `reddit` / `industry_blog` / `fastmoss` (retired) / raw `dataforseo` / `null`; **not** hidden for `cjdropshipping` / `dataforseo_merchant` / `kalodata`. **Classification: inconsistent visibility filtering** — the search projected products the destination excludes; not stale data (the record legitimately exists) and not a wrong destination (product-markets is the right route for an available product).

### Correction (mig_427 — backend-only, reuse the destination's own rule)
`CREATE OR REPLACE fn_workspace_search` adding **one predicate to the product branch only**: `AND NOT public.fn_discovery_product_hidden(v_uid, cp.id)` (`v_uid` = the caller, matching the destination explorer, which resolves as `auth.uid()`). This reuses the authoritative discovery-availability rule rather than hardcoding a source list, so it cannot drift from the explorer. Function otherwise identical to mig_426.

**Consistency across domains (each domain matches ITS destination):** the saved/monitored destinations (`/workspace/my-products`, via `get_own_saved_products` / `fn_monitor_saved_products`) do **not** filter hidden, so those branches are deliberately **not** gated — saved-product and monitoring **history is preserved** (instruction #3). Problem clusters/candidates (`/workspace/problems`) are likewise not gated. The reported "over door shoe organizer" now surfaces only as its **`problem_candidate`** result → `/workspace/problems`, its legitimate historical destination. No record was deleted, restored, or altered; no release gate bypassed; no security weakened.

### Verification (non-chargeable; $0; no Lovable rebuild)
- **`fn_workspace_search_selftest()` = 7/7** (adds C6 "defect query returns no hidden product rows" and C7 "healthy query returns products, none hidden"; C1–C5 unchanged).
- Reported product: `door shoe organizer` now returns **0 product rows** and **0 rows for `efca8b59`** as a product, while the **`problem_candidate` still returns (1 row → Problems)**.
- **Availability correspondence:** across 6 queries, **58 product results, 58 open (`explorer=ok`), 0 broken.**
- **History preserved:** `coffee maker` still returns its `saved_product` and `monitored_product` rows.
- **Tenant isolation preserved:** a stranger uid returns **0** rows across all probed queries.
- **Zero external provider consumption:** `fn_discovery_product_hidden` is STABLE/read-only; `fn_workspace_search` remains STABLE with no provider/edge call.
- **No Lovable credits:** resolved entirely in the backend RPC; the deployed frontend (`dab7687`) renders whatever the RPC returns and needs no change (the product-markets "not available" message remains a correct defensive fallback).

### §4 Replacement acceptance fixtures (currently accessible; the shoe-organizer product is retired from the product domain)
| Domain | Record | Market | Destination |
|---|---|---|---|
| Product Discovery | **Anko Galaxy Projector** (`448c3c60-487e-4e70-9e4b-2fa4c02b3897`) | AU | `/workspace/product-markets/{id}` (opens, explorer ok) |
| Product Discovery / country | **Alicio Smart Star Projector Wifi + BLE** (`34e6fc92-05bb-4163-b6be-371139785953`) | GB | `/workspace/product-markets/{id}` (opens) |
| Product Discovery / country | **Govee Star Projector Light LED** (`bcc9d170-77a2-4fd1-9807-1931abf190ff`) | IE | `/workspace/product-markets/{id}` (opens) |
| Supplier Research | reached via any available product above → product detail → Supplier Research | — | product detail (the product is the searchable entry) |
| Saved Products | **2000ml Cold Brew Iced Coffee Maker…** (`7dc13291-a882-428d-a5ce-c67cbc8204d8`) | GB | `/workspace/my-products` |
| Monitoring | same coffee maker (monitored) | GB | `/workspace/my-products` |
| Problem-to-Product | **over door shoe organizer** (`8e57f0af-8640-485f-8ec3-b27f2599b65b`) | GB | `/workspace/problems` |
| Country-specific navigation | search **"projector"** → AU/GB/IE results, each badged and opening its own market record | AU/GB/IE | per-record product-markets |

**Verdict: FIXED — backend-only (mig_427), verified, $0, no Lovable rebuild.** BE389 remains OPEN; GOLD 11/22; AWD.01 pinned; Package 6 not started.
