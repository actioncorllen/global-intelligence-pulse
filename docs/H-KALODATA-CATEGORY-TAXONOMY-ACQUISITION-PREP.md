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
