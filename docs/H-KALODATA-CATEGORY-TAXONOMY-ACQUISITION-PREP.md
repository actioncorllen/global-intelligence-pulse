# Kalodata Category-Taxonomy Acquisition — Prepared Request (Assignment H5)

**Date:** 2026-12-13 · **Prepared by:** Claude (Opus 4.8) · **Status:** PREPARED — NOT EXECUTED. No chargeable taxonomy request made; reserved daily discovery allowance untouched; mig_456 category overrides remain DISABLED.

## Why taxonomy must be acquired (not awaited)
- Product Rank (`product/rank`, the free daily pilot endpoint) returns **no category hierarchy** in its row payload — empirically confirmed in H3: **0 of 237** stored Kalodata products carry a captured `kalodata_category_hierarchy`, and the 73-product 2026-12-13 batch added none. mig_465's capture is live and correct but has nothing to extract from product/rank.
- Stored taxonomy evidence today: **3 Product Detail hierarchies** (DE 604579/871560/881928; DE 951432/810000/823952; US 600942/845064/600852 — `pri/sec/ter_cate_id`), i.e. **9 distinct numeric category IDs, all WITHOUT names**, and **0 Category Rank rows**. This is far too thin to populate validated per-country `category_ids` overrides.
- Therefore the category-ID→name map must be acquired via the **Category Rank** endpoint (authoritative taxonomy) or Product Detail sampling — both chargeable.

## Official Category Rank contract (from the founder-supplied official Open API docs, F reconciliation)
- **Endpoint:** `category/rank` (Kalodata Open API, same base/auth as `product/rank`).
- **Inputs:** `category_ids[]` (optional filter), `category_level` ∈ {1,2,3}, country/`region`, `date_range` (e.g. last7Day), `page_size`/`page_number`.
- **Returns per row:** `category_id` + `category_name` (+ category-level demand/GMV metrics). This is exactly the ID→name map needed, per country, per level.
- **Country-specific:** taxonomy IDs are **not assumed identical across countries** (region param retained; validate per market).

## Exact bounded request (one call per active pilot market)
| Market | Endpoint | Body (exact) |
|---|---|---|
| GB | `category/rank` | `{"region":"GB","category_level":1,"date_range":"last7Day","page_size":100,"page_number":1}` |
| US | `category/rank` | `{"region":"US","category_level":1,"date_range":"last7Day","page_size":100,"page_number":1}` |
| DE | `category/rank` | `{"region":"DE","category_level":1,"date_range":"last7Day","page_size":100,"page_number":1}` |

- **3 calls total** (one per GB/US/DE). Level 1 first (top-level map); levels 2/3 only after L1 is validated and the generic-friendly branches are identified — avoids over-spend.
- Auth/transport: reuse the existing Kalodata execution pattern — nonce-gated `fn_net_post_guarded` → edge → `X-API-Key` server secret. **A `category/rank` edge adapter does not yet exist** (only `product/rank` = `kalodata-discovery`); executing this needs a minimal new adapter (mirror of `kalodata-discovery`, no new integration) OR extension of that edge. Prepared, not built, pending authorization.

## Credit requirement — UNDETERMINED (must confirm before execution)
- The official extracted params do **not** state the per-call credit cost of `category/rank`. It may mirror `product/rank` (0.1 credit per page ⇒ ~**0.3 credit** for the 3 L1 calls), but this is **NOT confirmed**.
- **Before any chargeable call**, confirm cost via EITHER: (a) the free, nonce-gated `/account/limits` balance/limits endpoint (`kalodata-credit-balance` edge — requires service-role or a minted nonce; free), OR (b) the Kalodata knowledge guide. Do a `/account/limits` read immediately before dispatch and gate on it.

## Budget controls (reuse; fail-closed)
- Open a **separate** founder-authorized budget: `fn_provider_budget_open('KALODATA', <market>, max_calls:=1, ...)` per market; atomic `fn_provider_budget_try_consume('KALODATA',...)` gate (no approved budget ⇒ no call).
- **Do NOT draw from the reserved daily discovery allowance** (the 0.3 cr/day pilot pages). Taxonomy spend is additive and must be its own authorized budget.
- `discovery_orchestration_control.emergency_stop` + per-call nonce remain in force.

## Balance reconciliation (free)
- Pilot internal ledger: `pilot_start_balance` 12.7 cr, `est_credits_spent` 0.6 cr ⇒ **≈12.1 cr estimated current**; last authoritative API sample `last_balance=12.4` on 2026-12-12 (day 1; day-2 not resampled). The nonce-gated `kalodata-credit-balance` edge (free) gives a definitive live resample — recommended as the pre-dispatch `/account/limits` check above. A direct anon-key call is correctly refused (`forbidden_requires_service_role_or_valid_nonce`).

## Founder authorization required to proceed
1. Approve a bounded taxonomy acquisition: **3 `category/rank` L1 calls (GB/US/DE), expected ≤~0.3 credit, hard-capped by a separate max-calls=1-per-market budget**, contingent on the pre-call `/account/limits` cost confirmation.
2. Approve the minimal `category/rank` edge adapter (reuse of the `kalodata-discovery` pattern) — or authorize Product Detail sampling as the alternative source.
3. On receipt of the validated ID→name map, enable `mig_456` `category_ids` overrides for generic-friendly branches (default-OFF until then).

Andrew Lin (andrew.lin@kalodata.com) has already been contacted on category/brand-exclusion questions — **no duplicate correspondence**.

---

## I7 refinement (2026-12-13) — minimum validated-ID sequence + prepared adapter

**L1-only is insufficient for validated overrides.** L1 names (e.g. "Home Supplies") are too broad to safely select generic-sourceable branches; the mig_456 overrides need L2/L3 specificity (e.g. L2 "Humidifiers & Purifiers"). But acquiring the full L2/L3 tree for every branch over-spends. The minimum validated-ID sequence is therefore **staged and branch-gated**:

- **Stage 1 — L1 map (3 calls, GB/US/DE, `category_level:1`).** Builds the top-level `category_id → category_name` map per country. Immediately validates whether our **9 stored numeric IDs** (the Product Detail `pri/sec/ter_cate_id` values: DE 604579/871560/881928, DE 951432/810000/823952, US 600942/845064/600852) resolve to names, and — critically — **whether the same numeric id means the same thing in each country** (IDs are NOT assumed identical across markets; confirm per region).
- **Stage 2 — targeted L2/L3 (branch-gated).** ONLY for the L1 branches that are *generic-sourceable and launch-relevant* (e.g. Home/Kitchen/Pet/Sports — never branded/regulated branches). For each selected L1 id: `category/rank {category_ids:[<L1 id>], category_level:2}` (and level 3 only if L2 is still too broad to separate generic from branded sub-categories). **Cap: ≤3 L1 branches per country** → ≤3 L2 calls/country; L3 only on demonstrated need. This keeps total taxonomy spend to ~3 (L1) + ≤9 (L2) calls, each hard-capped by a per-market max-calls budget.
- **L1 vs L2/L3 distinction (for the overrides):** an override `category_id` is only useful if its *level* is known — a mig_456 override must store the id **with** its level and country, because `product/rank`'s `pri/sec/ter_cate_id` filter params are level-specific. Enabling a bare id without its level/country is exactly the ambiguity to avoid.

**Validation gate before ANY mig_456 enablement — all three per id:** (1) confirmed `category_name`; (2) confirmed `category_level` (1/2/3); (3) confirmed applicability **in that specific country** (the id appears in that country's `category/rank`). Until all three hold for an id, its override stays DISABLED.

**Prepared adapter (smallest necessary; NOT deployed):** `supabase/functions/kalodata-category/index.ts` — a standalone `category/rank` adapter that mirrors `kalodata-discovery`'s canonical X-API-Key auth + trusted-server/single-use-nonce gate exactly, adds only the `category/rank` method and a free `balance_probe` pre-flight, and is deliberately **inert**: it makes NO database writes, performs NO product ingestion, and NEVER mutates mig_456 — it returns provider rows (id + name + level + region) for human validation only. It is version-controlled but **not deployed**; it cannot run until the founder deploys it AND opens a separate `KALODATA` budget + master switch + mints a nonce. A standalone file (not a change to the live `kalodata-discovery` pilot edge) was chosen so the active GB/US/DE pilot is untouched. **No chargeable taxonomy request was executed; the reserved daily discovery allowance was not consumed; mig_456 overrides remain DISABLED.**
