# PricesAPI — Production Integration & End-to-End Acceptance (PA-I.01–PA-I.09)

**Date:** 2026-12-11 · **Branch:** `claude/sharp-archimedes-n0l0tl` · **Supabase prod:** `nxaunmyihhjixxxljcqt`
**Adapter:** `pricesapi-execute` v6 · **Migrations:** `mig_436` (eval hardening, renamed), `mig_437` (integration bridge), `mig_438` (PA-I.09 corrections)
**Spend:** cumulative real **191 / 1,500** credits (reconciled ledger == PricesAPI account-used); **$0 cash; $0 Lovable**.
**Decision context:** PricesAPI approved for controlled integration as a complementary retail pricing / competition / monitoring intelligence provider (UPDATE 6 Decision B). NOT a replacement for Kalodata / DataForSEO / CJ / AliExpress / eBay. NOT customer-facing (`candidate_source_enabled=false`).

This report is authoritative for PA-I; the master tracker Addendum 231 **UPDATE 7** carries the summary. GOLD 11/22 preserved — **no unit flipped**.

---

## 1. Status at a glance (do NOT conflate these)

| Dimension | Status | Evidence |
|---|---|---|
| Backend security / metering (PA-I.01) | **DONE — live-proven** | v6 delta-fallback eliminated; metering 7/7; free regression $0; −6 reconciliation (ledger==account 191) |
| Backend integration bridge (PA-I.02–06) | **BUILT — live-verified** | `mig_437`/`mig_438`; integration selftest 9/9; real-payload e2e all green |
| End-to-end backend pathway (PA-I.09) | **PASS on real data (GB+US live)** | inline bridge→engines on 3 live payloads; isolation/UNKNOWN/no-image-leak/metering all asserted |
| Frontend display (PA-I.08) | **PENDING — not built (no Lovable spend)** | patch package below; hard dependency chain unmet |
| Scheduled monitoring + history (PA-I.07) | **BLOCKED — external/authz dependency** | no `schedules` adapter action; forward-only history; needs founder spend authz |
| Commercial release | **NOT started** | not customer-facing |

**PricesAPI is NOT "fully integrated":** the display and monitoring pathways are unverified end-to-end in production.

---

## 2. PA-I.01 — security / metering acceptance (PASS)

- **Delta-fallback eliminated (v6):** billable charge = provider-reported `credits_used` only; `/account/limits` delta recorded for transparency, never charges; reservation `worstCase` is the sole fallback. Closes the concurrency over-attribution class at source.
- **−6 reconciliation:** auditable ledger row (`origin=reconciliation_adjustment`, `cost_credits=-6`) — no genuine rows deleted. Reconciled sum == account-used at every checkpoint (170 pre-session → **191** at teardown). Over-count was isolated to the deactivated v4 test budget `717a58af`.
- **Selftests:** metering integrity **7/7**; free `/account/limits` through v6 = HTTP 200, `free:true`, `credits_used:0`, founder gate passed, `x-api-key` resolved, **secret never returned**.
- **Gate order preserved** (config → api-key → eval approval-key sha256 → founder `fn_is_founder_uid` → emergency-stop → allowlist). Single-use nonce replay protection intact.
- **Migration collision resolved:** `mig_433_pricesapi_eval_hardening` → `mig_436` (idempotent; no prod change; no history deleted).
- **Automated-research authorization is SEPARATE:** the eval approval-key authorizes only founder-initiated calls (reserve RPC re-checks `fn_is_founder_uid`). Future automated/subscriber research requires a **distinct** server-controlled budget + approval-key + entitlement gate; the adapter cannot be driven by a subscriber.

## 3. PA-I.02–06 — integration bridge (`mig_437` + `mig_438`), reuse-first

No new tables, scheduler, or research engine. Functions feed the **existing** engines + stores:
- `fn_pricesapi_normalize` — artifact filter (`%interactive autorotating%image%`), domain dedup, separated product/offer/distinct-seller counts, price_min/median/max.
- `fn_pricesapi_identity_bind` — wraps existing `fn_resolve_supplier_identity`; EXACT only with a shared identifier → PricesAPI (no GTIN) resolves CLOSE_COMPARABLE, never authoritative.
- `fn_pricesapi_to_competitors` — country-stamped, source=PRICESAPI, EXACT vs COMPARABLE price-class, display_derived+analyse rights, no images.
- `fn_pricesapi_integration_selftest` — **9/9 green** (C1 artifact filtered; C2 seller dedup counts; C3 price range; C4 exact binds with shared id; C5 no-shared-id does not bind; C6 category basket not authoritative; C7 country/source/price-class; C8 empty preserves UNKNOWN; C9 country isolation).

Grants: `identity_bind` + `normalize` + `to_competitors` + `selftest` revoked from anon/authenticated (service_role/postgres only). `fn_stage3b_market_pricing` is service_role-only.

## 4. PA-I.09 — real-data end-to-end proof

3 live searches (18cr): Ninja CREAMi **GB** (3 products, 20 offers→13 sellers), Ninja CREAMi **US** (contained live artifact *"interactive autorotating 180 image"* → removed; 2 products), garlic press **GB** (generic; 3 products). Pushed through the bridge inline (no production writes). Assertions all **true**:

| Claim | Result |
|---|---|
| US artifact removed | artifacts_removed=1, product_count=2 |
| exact/comparable not confused | branded + generic both `bind_allowed=false`, COMPARABLE |
| country isolation | GB≠US; all GB competitors GB; all US competitors US (no cross-country reuse) |
| price class | all COMPARABLE_PRODUCT_PRICE (never EXACT) |
| no provider images in output | true (cannot leak into ad assets) |
| source labelled | all source=PRICESAPI |
| profitability | PROFITABILITY_UNKNOWN, is_net_profit=false (no supplier cost) |
| market pricing | status=UNKNOWN, "prices never invented" (DERIVED excluded from observed-direct) |
| metering | reconciled ledger == account (191); no writes leaked (0 PRICESAPI store rows) |
| customer access | adapter founder-only; bridge server-side only → no unrestricted subscriber access |

5-market behaviour (us/gb/ie/de/it) reused from UPDATE 6's 20-product live validation (not re-bought).

## 5. PA-I.07 — monitoring trial (started; ongoing BLOCKED)

- Window **2026-12-11 → 2026-12-18**, 3 GB Ninja CREAMi variants; day-0 baseline from search prices (£209 / £209.99 / £249.99), labelled search-observed (not monitored).
- Mechanism: snapshot of these (uncrawled) pids = `observation.state="unobserved"` (a crawled pid like medicube 102591157 returns observed — per-product crawl coverage); history **empty / forward-only** — no retroactive series; none invented.
- **Blocker:** adapter allowlist `{limits,search,snapshot,history}` has **no `schedules`** action. Native enrollment needs (a) a prepared fail-closed `schedules` action (nonce+budget-gated) and (b) **founder authorization for scheduled-refresh credit spend** (600/mo entitlement). Interim reuse: existing saved-product monitor re-running SEARCH (~6cr/product/refresh) — also needs recurring-spend authz. No duplicate scheduler.

## 6. PA-I.08 — FRONTEND PATCH PACKAGE (prepared; NOT implemented; no Lovable spend)

**Principle:** display via EXISTING components; distinguish exact / comparable / unavailable; NO separate PricesAPI dashboard; rights-gated + country-isolated; consolidate with the pinned workspace redesigns.

**Hard dependency chain (updated after PA-R — backend contracts now EXIST):**
1. **Persist decision — DONE (PA-R.02).** `mig_439 fn_pricesapi_ingest_observations` persists PricesAPI evidence into `product_market_competitors` (source=PRICESAPI, match_class=CATEGORY_COMPETITOR for comparable / EXACT_PRODUCT for model-verified, price_source_class, country_code, provenance) + `market_price_observations`, idempotently. Live-verified rows exist (product `cda3f71a`, US+GB). Production ingestion for other products is an operational run, not a schema gap.
2. **Reader RPC — DONE (PA-R.04).** `fn_pricesapi_research_read(p_product uuid, p_market text)` (SECURITY DEFINER, granted `authenticated`) is the FE data contract: returns `{has_pricesapi_evidence, label, distinct_sellers, comparable_price_min/median/max, currency, competitors[], rights, isolation}` — tenant+product+country-scoped, entitlement-gated, comparable-labelled, no raw URLs/images. `has_pricesapi_evidence:false` for uncovered markets (UNKNOWN).
3. **FE patch (below)** — now wire the components to `fn_pricesapi_research_read`; still PENDING (no Lovable spend).
4. **Consolidation** with outstanding workspace redesigns (pinned).

**FE data source (confirmed):** the Compare Countries / Product Intelligence components call `fn_pricesapi_research_read` (above) for the labelled comparable block; they do NOT call the adapter (subscribers cannot acquire). The observed-direct price block continues to come from `fn_own_product_country_explorer` (PricesAPI comparable is deliberately excluded from observed-direct).

**Exact FE patches (targets confirmed by read-only inspection):**

| Surface | File | Change |
|---|---|---|
| Compare Countries (per-country panel) | `src/components/market-explorer/product-country-explorer.tsx` (+ hook `src/hooks/use-product-country-explorer.ts`) | Add a labelled **"Comparable retail prices (PricesAPI-derived)"** sub-block: price_min/median/max + distinct_seller_count for the viewed country only; explicit copy *"Comparable products, not an exact-variant match — exact-match pricing is not available from this provider."* Reuse existing price/skeleton components. Do NOT merge into the exact/observed-direct pricing block. |
| Product Intelligence detail | `src/components/business-discovery/product-explorer.tsx` | Where competitor/seller counts render, add PricesAPI comparable retail-competition count (current snapshot) using the existing Supplier-Unknown 4-state pattern for exact/comparable/unavailable; label provider + freshness; never show provider images. |
| Saved Products / Monitoring | `src/components/business-discovery/saved-products-collection.tsx` + monitoring panel | When (and only when) PA-I.07 monitoring is live, surface meaningful comparable-price changes via the EXISTING monitoring alert component; until then render "monitoring not enrolled" (no fabricated trend). |
| Profitability panel | existing profitability panel | PricesAPI selling price is a comparator input only; keep PROFITABILITY_UNKNOWN unless cost evidence present (backend already enforces). No FE change beyond label clarity. |

**Acceptance tests (extend existing suites; add before shipping):**
- `product-explorer.research-images.test.tsx` / new `product-country-explorer.pricesapi.test.tsx`: (a) comparable block renders with the "not exact" label; (b) no "exact match" claim for PricesAPI; (c) only the viewed country's data shows (isolation); (d) empty/unobserved → "no comparable pricing available" (UNKNOWN, no fabrication); (e) **no `<img>` sourced from a provider/retailer URL** in the PricesAPI block.
- `saved-products-actions.test.tsx`: Compare Countries link preserves exact product + country (already covered) — assert PricesAPI block respects the selected country.

**Status:** PENDING — not built, no credits spent. Frontend remains pending until implemented + verified.

## 7. GPD determination (no unit flipped)

- **GPD.08** PARTIALLY SATISFIES (current distinct sellers + dedup + artifact filter, live-verified; 30-day temporal census still needs elapsed monitoring). Cannot close.
- **GPD.10** PARTIALLY SATISFIES (country-isolated, local-currency, comparable-labelled ranges; comparable-only; FE unbuilt). Cannot close alone.
- **GPD.11** INPUT ONLY (engine returns UNKNOWN for DERIVED pricing; no saturation verdict from counts). Cannot satisfy alone.
- **GPD.17** INPUT ONLY (selling-price input; never net profit; UNKNOWN without cost evidence).
- **GPD.16** CANNOT SATISFY (no authoritative identifiers; never EXACT). Stays OPEN.
- **GPD.18 / GPD.19** NOT ADVANCED by PricesAPI (FE display pending).

## 8. Controls honored

No duplicate tables/schedulers/research engines/provider accounting; country + tenant isolation; Product Asset Lock untouched; founder-only execution preserved; no provider images into ad assets; no fabrication (artifact/UNKNOWN/history-empty recorded honestly); Kalodata/DataForSEO/CJ/AliExpress/eBay unaffected; `candidate_source_enabled=false`; B2-R + workspace redesigns + Creative Studio + AWD.01 pinned; GOLD 11/22 preserved; budget `36aae3a2…` deactivated (0 active). Reactivate only on further founder authorization.

## 9. Outstanding / escalations (genuine dependencies)

1. **FE display** — blocked on a persist decision + reader RPC + FE build + workspace-redesign consolidation; no Lovable authorization.
2. **Scheduled monitoring + history** — native enrollment stays blocked (provider shared free pool exhausted → `cap_reached: personal_pool`); **now mitigated** by the Strateloq-controlled trial (§10). History is time-dependent (accumulating).
3. **$49 Developer plan** — still DO NOT buy (unchanged from UPDATE 6); buy only once a defined branded watchlist exceeds free capacity AND the Strateloq-controlled trial confirms usable history.

---

# CLOSEOUT ADDENDUM — Final Operational Closeout & Alternative Monitoring Trial (2026-12-11)

> Supersedes the pre-closeout monitoring statements in §5/§6/§9 above where they conflict. Adapter unchanged (v7). New migration `mig_440` (monitor trial). Cumulative real spend now **239 / 1,500** credits (ledger-authoritative, 60 calls; trial added exactly 36). **$0 cash; $0 Lovable.** GOLD 11/22 preserved — no unit flipped.

## 10. §1 — security / orchestration verification (PASS, with honest posture notes)

| Check | Result | Evidence |
|---|---|---|
| Automated-research authz **server-persisted**, not in-session | **PASS** | Secret generated server-side, stored only in Vault `pricesapi_automation_secret`; AUTOMATION `provider_call_budget` holds sha256(secret). The cron tick reads it via `vault.decrypted_secrets` inside a SECURITY DEFINER function — no secret in session state or source. |
| Automated principal **bounded** + secure credential storage + no unrestricted acquisition | **PASS** | AUTOMATION budget: `max_calls=168`, `expires_at=now+7d`, `active` flag; tick self-caps at `max_searches=28`, `products_per_search=3`, ≤1 search/assignment/day (via `last_search_date`). No open-ended acquisition path. |
| Existing executor invoked through the **authorized server pathway** | **PASS** | pg_cron (job 4) → `fn_pricesapi_monitor_trial_tick` → `extensions.http` → **the same `pricesapi-execute` adapter** (single chokepoint) → PricesAPI. Not a second orchestration system: reuses adapter + `fn_pricesapi_ingest_observations` + `saved_product_monitor_state` + provider budget/ledger. |
| Caller identity vs eval-secret (honest) | **NOTED** | The autonomous loop runs as the **AUTOMATION server principal** (x-pulse-automation), *not* as any human JWT and *not* the founder eval secret — correct for a cron job (no human impersonation). The adapter authorizes by secret-possession bound to a founder-owned/automation budget + `fn_is_founder_uid`; it records the (unverified, `verify_jwt=false`) JWT `sub` only as audit metadata. This is authorization-by-server-secret, not cryptographic end-user authentication — stated plainly, not overclaimed. |
| Reserve/reconcile under load | **PASS (live)** | 6 sequential monitoring searches each took a **fresh single-use nonce**, reserved + reconciled against the AUTOMATION budget; counter landed exactly at **36 = 6×6cr**, no double-count, no lost update. Metering integrity selftest 7/7 (PA-I.01). |
| Timeout fail-closed | **PASS (live, defect found + fixed)** | Day-0: 2 assignments' adapter round-trip exceeded pg_http's default 5s → recorded `failed`, **did NOT ingest / did NOT fabricate** (fail-closed), though the provider still charged. Fixed by `http_set_curlopt('CURLOPT_TIMEOUT_MS','25000')`; retries then ingested cleanly. Both the failures and the retries are preserved in `pricesapi_monitor_trial_event`. |
| Replay | **PASS** | single-use `x-pulse-nonce`; tick mints a new nonce per call. |
| Emergency-stop fail-closed | **PASS (live)** | With `emergency_stop=true` the tick returns `{skipped:"emergency_stop"}` before any billable work; flag restored to false (test used an uncommitted window on a pre-launch system — no other job observed it). |
| Budget-exhaustion fail-closed | **PASS (coded + path-verified)** | tick deactivates the trial + AUTOMATION budget when `consumed_calls >= max_calls`. |
| No subscriber bypass | **PASS** | anon-only call → **HTTP 401 `missing_authorization`**; authenticated-subscriber-without-secret → **403 `subscriber_acquisition_forbidden`** (PA-R). No acquisition without a server principal secret. $0 (fails before any provider call). |

## 11. §2 — persistent research acceptance (PASS)

- **Regression on reused records:** the 5 competitor + 2 market-price records from PA-R reused; **idempotent re-ingest of an identical payload made NO provider call** and left US row counts unchanged (delete-then-insert per tenant/product/country, scoped to the PricesAPI evidence class — prior exact `OBSERVED`/`CLOSE_COMPARABLE` Compare-Countries rows were **not** clobbered).
- **Cross-tenant / unentitled refusal:** `fn_pricesapi_research_read` as a random non-founder tenant → `not_entitled`; tenant+product+country isolation enforced in the SECURITY DEFINER body (`auth.uid()`).
- **Model/MPN matching hardened (NOT naive LIKE):** operational selftest **v2 = 7/7** — M1 verified-model corroborates EXACT; M2 no-model ≠ EXACT; M3 conflicting model (NC300UK vs NC501UK) not corroborated; **M6 substring collision (NC300 ⊄ NC3000) rejected** (whole-token match: `(' '||tok||' ') like ('% '||model||' %')`); **M7 short model (<4 chars, X90) rejected**. No fabricated identifiers; UNKNOWN preserved.
- **Comparable separate from exact (storage layer):** trial observations persist as `CATEGORY_COMPETITOR` / `price_source_class=COMPARABLE_PRODUCT_PRICE`, **distinct** from exact observed-direct evidence — so category-level movements can never be rendered as exact-product changes.
- **Stored-evidence retrieval through the monitoring pathway:** `saved_product_monitor_state` is populated by the tick (4 rows, timestamped) and read by the existing monitoring surface — not a new read path.

## 12. §3/§4 — monitoring: Strateloq-controlled trial LIVE; native remains externally blocked

- **Native (PricesAPI `schedules`)**: adapter action kept, **auto-enrollment disabled**; enrollment blocked by the provider's **shared free-tier pool exhaustion** (`cap_reached: personal_pool`) — recorded as an **external dependency**, not a code gap. Do not buy the Developer plan to unblock it.
- **Strateloq-controlled trial (the alternative), `mig_440`:** a dedicated monitoring scheduler that **reuses** the authorized adapter, ingest, state store, provider budget and emergency-stop — *distinguishable in records* from native monitoring (its own `pricesapi_monitor_trial*` tables + AUTOMATION budget market).
  - **Config:** 4 product-market assignments; 7-day window (2026-12-11 → 2026-12-18); ≤1 search/assignment/day; `max_searches=28`; AUTOMATION budget ceiling **168 credits**; $0 cash; $0 Lovable; **auto-expiry** (tick deactivates trial + budget at `ends_at`), **auto-stop on budget exhaustion**, global emergency-stop honored.
  - **Assignments (all COMPARABLE-market scope — clearly labelled, never exact-product):** cool mist humidifier US & GB (cda3f71a); red light therapy LED mask US (275266ba); digital picture frame US (256eb5cb).
  - **Day-0 (live):** all 4 observed — humidifier US $39.99–49.99 (14 sellers) / GB £37.93–59.99 (13); LED mask US $99.99–569.99 (16); picture frame US $59–209 (34). 6 searches total (4 + 2 timeout-retries) = **36 credits**. Failures/retries recorded honestly.
  - **Auto-run:** pg_cron job 4, daily 03:07 UTC.
  - **Honest limitation:** this is **comparable-market** monitoring (category basket composition can shift); the tick persists current distinct-seller/price-range snapshots and builds **Strateloq's own** forward-only historical series. **No historical validation is claimed** until enough real daily observations accumulate across the window. Change-detection against shifting comparable composition will be evaluated as the series grows (avoid false alerts).

## 13. §5 — FINAL FRONTEND HANDOFF (7 surfaces, real contracts; no Lovable spend)

**Single FE data contract for all customer surfaces:** `fn_pricesapi_research_read(p_product uuid, p_market text)` (SECURITY DEFINER, granted `authenticated`; tenant+product+country-scoped; entitlement-gated; comparable-labelled; **no raw URLs/images/creds**). The adapter is **never** called from the client (subscribers cannot acquire). Observed-direct/exact pricing continues to come from `fn_own_product_country_explorer` (PricesAPI comparable is deliberately excluded from observed-direct).

| # | Surface | Contract / source | Required distinctions to render |
|---|---|---|---|
| 1 | **Product Intelligence** (detail) | `fn_pricesapi_research_read` comparable block + existing Supplier-Unknown 4-state | exact ✗ for PricesAPI (always comparable); **distinct sellers** (deduped) labelled as retail-competition count, *not* offer count; freshness timestamp; UNKNOWN when `has_pricesapi_evidence:false`; never show provider images. |
| 2 | **Products & Discovery** (list/cards) | existing card components; comparable count from reader | show comparable retail-competition presence as a secondary signal only; do NOT let a comparable count drive an exact "saturation" verdict; no exact-price claim. |
| 3 | **Compare Countries** (per-country panel) | `fn_own_product_country_explorer` (observed-direct) **+** `fn_pricesapi_research_read` (separate labelled sub-block) | **local currency price range** (min/median/max) for the **viewed country only** (country isolation); explicit copy "Comparable products, not an exact-variant match — exact-match pricing is not available from this provider"; keep the two blocks visually separate. |
| 4 | **Competitors** | reader `competitors[]` (comparable) | **retail competition (distinct sellers)** distinct from **market saturation** (never inferred from counts alone → saturation stays UNKNOWN); source=PricesAPI labelled; aggregate only, no raw listing URLs. |
| 5 | **Saved Products** | `saved_product_monitor_state.last_snapshot` | show last comparable snapshot + freshness; show **"historical monitoring: Strateloq-controlled trial active (comparable-market)"** availability flag only for enrolled product-markets; otherwise "not enrolled" (no fabricated trend). |
| 6 | **Monitoring** | `saved_product_monitor_state` + (trial) `pricesapi_monitor_trial_event` series | surface **meaningful** comparable-price/seller/availability changes via the EXISTING alert component once enough observations exist; label comparable-market scope; suppress alerts attributable to comparable-basket composition change; distinguish **native (blocked)** vs **Strateloq-controlled (live)** monitoring. |
| 7 | **Profitability** | existing panel (backend enforces) | PricesAPI selling price = comparator **input only**; PROFITABILITY_UNKNOWN / `is_net_profit=false` unless supplier cost evidence present; label clarity only, no FE logic change. |

**Consolidated handoff for B2-R / B3 / B4:** these 7 surfaces fold into the pinned workspace redesigns (one Lovable build, not a standalone PricesAPI dashboard). All seven read `fn_pricesapi_research_read` (and `saved_product_monitor_state` for 5/6); none call the adapter. Acceptance tests to add before shipping: comparable-block renders with the "not exact" label; no exact-match claim; country isolation; empty→UNKNOWN (no fabrication); **no `<img>` from a provider/retailer URL** in any PricesAPI block; native-vs-Strateloq monitoring states render distinctly. **Status: PENDING — not built, $0 Lovable** (reserved for the consolidated redesign build).

## 14. §6/§7 — budget, controls, tracker

- **Spend:** cumulative real **239 / 1,500** credits (ledger-authoritative; 203 pre-trial + 36 trial); **2,761 free remaining** (3,000 one-time tier); trial budget **36 / 168** (132 headroom for the remaining window). **$0 cash; $0 Lovable.** No subscription / top-up / unrestricted activation.
- **Authorizations after closeout:** main budget `36aae3a2…` and all other ALL-market PRICESAPI budgets **deactivated**; **only** the bounded AUTOMATION trial budget (168/7-day, auto-expiring) remains active — exactly as authorized. `emergency_stop=false` (restored). No temporary test authorization left active.
- **GOLD honesty:** GPD.08/10/11/16/17/18/19 **NOT closed** — monitoring history is still accumulating; FE display still pending; EXACT still unattainable from this provider. GPD.08/10/11 can only advance once sufficient real daily observations exist AND the FE renders the required distinctions. GOLD 11/22 preserved.
