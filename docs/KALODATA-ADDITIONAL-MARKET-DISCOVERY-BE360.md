# BE360 — Kalodata additional-market product discovery execution

**Executed:** 2026-11-30 · **Start:** BE359, commit `999cd78` · **Authority:** founder "attempt additional-market Kalodata product discovery using the existing integration; run discovery only where an existing allowance explicitly permits; do not activate paid collection, top up credits or bypass the budget gate without an approved spending allowance." **FREE diagnostics only — NO chargeable call made; NO provider budget opened; no rebuild; CJ supplier matching NOT reopened; no GS1/Oxylabs/Bright Data; no DataForSEO rights-flag change. Zero products acquired.**

---

## Phase 1 — Market eligibility

Eligible = Kalodata **supported + enabled** ∩ Strateloq **18-country selector** ∩ **not already sufficiently covered** (no Kalodata-native products). IE excluded.

- **Kalodata supported+enabled** (`discovery_provider_market_config`): DE, ES, FR, GB, IT, MY, PH, SG, US (9). **IE = supported=false / enabled=false** (UNSUPPORTED_MARKET; Ireland is a valid API region param but kept disabled pending entitlement + data-availability verification — unchanged).
- **18-country selector** (`ecommerce_market_universe`, `ecommerce_eligible=true`, count = **18**): AT, AU, BE, CA, CH, DE, ES, FR, GB, HK, IE, IT, MY, NL, PH, PL, SG, US. All 9 Kalodata markets are inside the 18.
- **Already covered** (Kalodata-native products, `extended->kalodata_product_id`): **DE (23)** and **US (10)** only — these have fresh/aged Product Detail from prior BEs.
- **Eligible-uncovered set (7):** **GB, IT** (priority), then **ES, FR, MY, PH, SG** — every one has **zero** Kalodata-native products (`kalodata_native_in_eligible = 0`). GB (89) and SG (21) products exist but are **non-Kalodata** (dataforseo_merchant/fastmoss/reddit/dataforseo).

**Discovery history (cursor + request ledger):**
- **GB — never attempted via Kalodata** (`discovery_refresh_request` WHERE provider=KALODATA AND market=GB → 0 rows; no `kalodata_discovery_cursor` row). The one genuinely-unattempted priority market.
- **ES/FR/IT/MY/PH/SG** — a **2026-11-18 7-market trial** (founder-authorised, 1 call/market) **consumed its budgets and advanced the cursors to page 2**, but persisted **zero products** and recorded **no `discovery_refresh_request` outcomes** → a prior **zero-yield** attempt. Per the directive, these are not re-run to "force a result" (and cannot be, absent an allowance).
- **DE** — genuine `DISCOVERY_REFRESH` 2026-11-10 (new_products 3, duplicates 7, SUCCESS); the US cursor (page 2) is from a founder-authorised single US rank call 2026-11-20.

## Phase 2 — Cost and authorization

**Budget gate (the real fail-closed chokepoint):** `fn_kalodata_run_discovery` calls `fn_provider_budget_try_consume('KALODATA', user, market)` **before** any outbound call/nonce. KALODATA is a **metered provider**: with no active, non-expired, non-exhausted `provider_call_budget` row it returns `allowed=false, reason=no_budget_fail_closed` and the run returns **`BUDGET_BLOCKED` (no outbound Kalodata call)**. A budget is opened only by `fn_provider_budget_open(...)` — i.e. an explicit founder EXECUTE approval.

**Pricing (founder's own prior approval note + request builder):** Product Rank `page_size=10` → **1 provider call = 1 page = 10 candidate products = 0.1 Kalodata credit** (`need_image=1` cover image at no extra charge). Smallest meaningful wave costs:

| Wave | Calls | Cost (credits) | Candidates |
|---|---|---|---|
| GB only, 1 page | 1 | **0.1** | up to 10 |
| GB + IT, 1 page each | 2 | **0.2** | up to 20 |
| All 7 eligible, 1 page each | 7 | **0.7** | up to 70 |

**Current authorization state (live, free reads):**
- `provider_call_budget` active KALODATA budgets = **0** (every KALODATA row is `active=false`, fully consumed; latest expired 2026-11-20).
- `discovery_credit_allowance` = **empty** (0 active).
- `discovery_credit_ledger` net balance (founder) = **0** (all PHASE-D bounded-test grants reconciled to zero; the one €5 test-mode wallet purchase reversed).
- `discovery_credit_price` = 1 row (DE, inactive).
- `fn_discovery_is_stopped()` = **false** (emergency stop is NOT the blocker — the budget gate is).

**Stored-results / non-chargeable reuse (checked first, per directive):** there are **no** stored Kalodata discovery results for any of the 7 eligible markets to reuse (no products, no refresh-request outcomes). Nothing can satisfy the need without a fresh chargeable call.

## Phase 3 — Discovery execution

**Not executed. No chargeable call made. Zero products acquired.** The existing allowance does not permit it: the fail-closed budget gate evaluates to `BUDGET_BLOCKED (no outbound call)` / `allowed=false no_budget_fail_closed` for **all 7** eligible markets (proven read-only, per-market). Opening a `provider_call_budget` via `fn_provider_budget_open` would itself be "activating paid collection / bypassing the budget gate without an approved spending allowance" — explicitly forbidden — so it was **not** done. No credits were consumed; no cursor advanced; no nonce issued.

## Phase 4 — Verification

No records were returned this session, so there is nothing to dedup, isolate or confirm via readers. The reuse scan confirmed no stored Kalodata results exist for the 7 markets. The isolation/rights posture of the discovery + reader stack is intact and verified by the regression below (country isolation, tenant isolation, rights gating, UNKNOWN≠zero, reference-only media, no video playback). For the historical ES/FR/IT/MY/PH/SG zero-yield: the provider returned/persisted nothing and no outcome was recorded — recorded here honestly; not re-run.

## Phase 5 — Regression + tracker

**Production-safe regression (no code/schema changes this session):**
- `fn_provider_budget_gate_selftest` **10/10** ✓ (authoritative proof the fail-closed gate blocks no-budget / expired / exhausted / wrong-market / emergency-stop; atomic no-overrun; no external escape; no residue).
- `fn_dataforseo_merchant_budget_bypass_selftest` **8/8** ✓
- `fn_kalodata_commerce_adapter_selftest` **17/17** ✓
- `fn_kalodata_caller_lifecycle_selftest` **12/12** ✓
- `fn_market_provider_config_selftest` **8/8** ✓
- `fn_gpd07_social_attention_selftest` **8/8** ✓ (run in isolation; see note)
- `fn_kalodata_product_detail_selftest` **8/8** ✓
- `fn_kalodata_product_images_selftest` **11/11** ✓
- `fn_kalodata_video_selftest` **10/10** ✓
- `fn_kalodata_e2e_mock_lifecycle_selftest` — **pre-existing test-fixture error** (not a BE360 regression): `commerce_products_user_id_fkey` violation because the selftest's mock fixture user is not created in `public.users` (FK → `users(id)`). Deterministic in isolation; no production impact (the live reader + all other Kalodata selftests + the gate are green). Flagged as a separate suggested task; out of BE360 scope.

**Selftest-isolation note (honest):** when the six selftests were first run in **one** batched statement, `fn_gpd07_social_attention_selftest` reported 6 fail / 2 pass — all `NOT_OWNED_OR_NOT_FOUND`. Root cause: a sibling selftest in the same statement sets a **session-level** `request.jwt.*`, so `auth.uid()` became non-NULL and `fn_gpd07_social_attention_display`'s `coalesce(auth.uid(), p_user_id)` used that test user instead of the passed founder id. Re-run **in isolation** it is **8/8**. Confirmed independently: `auth.uid()=NULL` / role `postgres` here; a direct call with the explicit founder id returns `AVAILABLE` (DE 109/220/124, mig_387 `EXACT_NATIVE_KALODATA_ID` field present); stored DE/US detail intact. No code/data regression.

**GOLD:** No genuinely new evidence was acquired (zero products). **GPD.07 remains OPEN / NOT ACCEPTED** (social attention ≠ demand; search leg GPD.06/GPD.01-blocked; coverage still DE+US only). No build duplicated; no gate newly passed; **GOLD 11/22 unchanged.** GPD.07 row 8 evidence updated with the BE360 eligibility + exact cost + the no-allowance blocker.

## Outcome — market-by-market

| Market | Priority | Eligible | Kalodata-native products | Status this session |
|---|---|---|---|---|
| GB | 1 | ✓ | 0 (never attempted) | BUDGET_BLOCKED — no allowance; needs 0.1cr + founder-opened budget |
| IT | 2 | ✓ | 0 (2026-11-18 zero-yield) | BUDGET_BLOCKED — no allowance; prior attempt persisted nothing |
| ES | 3 | ✓ | 0 (2026-11-18 zero-yield) | BUDGET_BLOCKED — no allowance |
| FR | 4 | ✓ | 0 (2026-11-18 zero-yield) | BUDGET_BLOCKED — no allowance |
| MY | 5 | ✓ | 0 (2026-11-18 zero-yield) | BUDGET_BLOCKED — no allowance |
| PH | 6 | ✓ | 0 (2026-11-18 zero-yield) | BUDGET_BLOCKED — no allowance |
| SG | 7 | ✓ | 0 (2026-11-18 zero-yield) | BUDGET_BLOCKED — no allowance |
| IE | — | ✗ | — | excluded (Kalodata-unsupported) |

**Genuine new product counts:** 0. **New Kalodata product IDs:** none. **Actual credit usage:** 0 (no chargeable call; no budget opened). **External blocker:** no active KALODATA `provider_call_budget` and internal net credit balance 0 → fail-closed gate; proceeding requires a founder-approved spend — `fn_provider_budget_open('KALODATA', founder, '<market>', max_calls=N, ttl)` — then 0.1 credit per page (10 candidates) per market, with GB the only priority market never yet attempted and IT/ES/FR/MY/PH/SG prior zero-yield (so a re-attempt there may again return nothing and should not be forced). **Regression:** green across the BE360-relevant stack; one pre-existing out-of-scope test-fixture error logged. **Next BE id: BE361.**
