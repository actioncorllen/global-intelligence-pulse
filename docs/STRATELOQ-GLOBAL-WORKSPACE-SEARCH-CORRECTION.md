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

## §6 Frontend assignment (ONE consolidated Lovable build) — authorization requested

The backend is ready. The remaining work is the frontend wiring, which is Lovable (credit-costing). Exact changes, prepared as one build:

1. **`src/components/foundation/search-bar.tsx`** — keep as the presentational input (no behaviour change), or accept optional `value`/`onChange`/`onKeyDown`/`onFocus` passthrough (already spread via `...props`). No new component duplicated.
2. **New `src/components/layout/global-search.tsx`** — a results-dropdown/command surface that: holds query state; debounces (~250 ms); calls `supabase.rpc("fn_workspace_search", { p_query, p_limit: 20 })` for records AND `supabase.rpc("fn_catalogue_browse", { p_search: query, p_page: 1, p_pagesize: 8 })` for the Shared Catalogue slice; merges + groups results by record type with a **country badge** and a type label; adds static **accessible-page** name matches (Discovery, Saved, Problems, Recommendations, Monitoring, Store, Plans) from the route list; renders **loading** and **empty** ("No results for …") states; on select, `navigate({ to: destination })`.
3. **`src/components/layout/top-nav.tsx`** — mount `GlobalSearch` in place of the bare `SearchBar`; wire the **⌘K / Ctrl-K** global key listener (focus/open) + Esc to close; keep the rounded styling. Mobile: the search is hidden on small screens today (`hidden md:flex`) — add a search affordance in the mobile nav/header so mobile users can open the same surface.
4. No change to routing, guards, founder-only gating, or the local product search.

**Estimated credit requirement:** ONE Lovable build, roughly **2–4 credits** (one new ~150-line component + two small edits + ⌘K handler + mobile affordance; no visual redesign, reuses existing primitives). A single agent run; if a follow-up fix is needed it would be ≤1 credit.

**Acceptance after the build (founder, production):** exact + partial product-name search; the "over door shoe organizer" candidate appears and opens `/workspace_/problems`; saved-product + country-specific results; result navigation; empty + loading states; ⌘K opens/focuses; desktop + mobile; founder vs subscriber (no founder-only records to a subscriber); zero provider spend while typing.

**Status:** backend applied + verified. **Frontend build awaits the founder's authorization** (no build started). Recorded against BE389 — BE389 OPEN; GOLD 11/22; AWD.01 pinned; Package 6 not started.
