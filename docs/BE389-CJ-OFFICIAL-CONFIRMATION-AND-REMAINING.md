# BE389 — CJ official confirmation, dedicated-credential contract, listV2 connection, security closeout

**Executed:** 2026-12-08 · Backend-only; no frontend, no Lovable, **$0 cash, 0 CJ points, no ordering, no fabricated URLs.** CJ live integration + subscriber journey remain **incomplete** (credential + live trial gated on the founder). BE389 stays OPEN.

## Part 1 — CJ Developer Support confirmation (8 Dec 2026, recorded into the rules)

CJ confirmed: (a) **API and website search apply different product-visibility rules**; (b) products returned by `product/query` with a **verified `cjInventory`** from `stock/queryByVid` are **orderable via the API regardless of website-search visibility**; (c) **no current API endpoint/field returns the official product-page URL**; (d) CJ will confirm the official URL format and investigate **PID `2053309935553925122`**.

**Updated supplier-evidence rules (three distinct states — do not conflate):**
1. **API-verified sourcing availability** — established by `product/query` (identity/variant/price) + a verified `cjInventory` via `stock/queryByVid`. This is the authoritative sourcing-availability signal and is **independent of public website search visibility**.
2. **Public website accessibility** — whether a buyer can reach the product on cjdropshipping.com. **Different ruleset; not required for API-sourcing availability; not asserted from API evidence.**
3. **Independent subscriber sourcing** — a subscriber's own ability to source/order; a founder-tenant API verification does **not** establish it.

**Official URL:** remains **UNKNOWN / NOT_AVAILABLE_VIA_API** — `fn_resolve_cj_product_url`/`fn_resolve_supplier_product_url` must not synthesise or assert an official URL; await CJ's URL-format confirmation. **No URL fabricated. No ordering enabled.** Recorded under Unit 3.10 / the CJ rights + evidence records; GPD.16/17/19 unchanged.

## Part 2 — CJ authentication contract verified; dedicated revocable credential (preferred over main password)

Verified against CJ's official API2.0 docs: `POST /authentication/getAccessToken` with **email + a dedicated API key** (generated/revocable in the CJ developer portal — **not** the main-account login password) → `accessToken` + `refreshToken` (both ~**180-day** TTL; server caches tokens for 24h), renewed via `POST /authentication/refreshAccessToken`; the token is sent in the `CJ-Access-Token` header (the edge already does this). getAccessToken is rate-limited (~1/sec per key) — persisting/caching tokens is advised; CJ's 24h cache already gives low-volume robustness.

**Permanent auto-authentication (no repeated manual token replacement):** the edge's `cjToken()` mints a short-lived token via `getAccessToken` using the stored **dedicated API key** — so rotating is automatic. Edge v4 now **prefers `Strateloq_CJ_API_KEY`** (dedicated, revocable) and falls back to `Strateloq_CJ_PASSWORD`; `Strateloq_CJ_ACCESS_TOKEN` still works for a static token. The n8n CJ credential (`2IV5tXPu9jAItjKh`) stays non-extractable; **no duplication, no exposure, no token requested in chat.**

**Exact secret configuration (founder, dashboard only):** Supabase Dashboard → project `nxaunmyihhjixxxljcqt` → Edge Functions → Secrets → add **`Strateloq_CJ_EMAIL`** (CJ account email, `CJ3989091`) + **`Strateloq_CJ_API_KEY`** (the dedicated API key from the CJ developer portal → *Authorization / API* section — **revocable**, not the login password). Enter values only in the dashboard.

## Part 3 — listV2 keyword retrieval connected to the secure dispatcher (reuse; live trial gated on credential)

Connected CJ **`product/listV2`** (keyword `productNameEn` + optional `categoryId`, paged) to the secured dispatcher by reusing BE385–388 — **no rebuild**: added `product.list` → `product/listV2` to `fn_cj_execute_gate` (chargeable, budget-gated, audited; image-search still blocked) + `fn_cj_execute_dispatch` + the edge handler (forwards the stage2 planner's params: `productNameEn/categoryId/pageNum/pageSize/countryCode`). The existing chain consumes results: `fn_stage2_cj_search_claim`/`_complete`/`_finalize_candidates` → `fn_supplier_candidates_from_canonical` → **strict** `fn_resolve_supplier_identity[_multi]` (similarity ≠ exact) → `fn_resolve_supplier_economics` / `fn_resolve_supplier_product_url`.

**Verified end-to-end at $0/0 points:** `fn_cj_execute_dispatch('product.list', <founder>, 'US', extra={productNameEn:…})` → edge HTTP 200, gate `chargeable:true`, refused `no_budget` (no CJ budget open) → no CJ call, no credential needed. So the connection works; the **3-product trial** (≤15 req / ≤150 pts / $0) runs once the credential (Part 2) is set and a bounded CJ budget is opened: discovered product → listV2 search → candidates → strict verify → exact PID+variant → `stock/queryByVid` (cjInventory → API sourcing availability) → economics; else **SUPPLIER_UNKNOWN + PROFITABILITY_UNKNOWN**.

## Part 4 — Security closeout

- **Full nonce payload binding (verified):** the nonce is now bound to subject + market + method + **full payload** (`bound_pid`/`bound_vid`/`bound_external_url`/`bound_source_id`, mig_417). Verified: a nonce bound to `PID_X` is **rejected** for `PID_Y` (`invalid_expired_or_payload_mismatch`); the exact payload is accepted and **consumed** (single-use, 5-min TTL). Combined with service_role-only mint + the mig_416 independent-caller-authorization + gate re-validation, the nonce cannot be replayed, re-methoded, or re-targeted.
- **Exploitation forensic (mig_415 exposure window):** examined the authoritative CJ-dispatch records. The **only** dispatch activity ever recorded is this session's two founder `setting.get` proofs (17:58 pre-hardening, 20:16 post-hardening) — both founder-subject, `authorized_free`, **0 points**, from this session's service-role context — plus today's structural `product.list` no-budget refusal. **No non-founder caller, no unexpected method/market, no chargeable call, no stray nonce mint**; the master switch was OFF across the window (any anon/authenticated attempt would have been gate-refused and audited — none exist). **No evidence of exploitation.** (Window was minutes, same session; the dispatch is unreferenced by any FE.)
- **Regression:** `fn_cj_execute_gate_selftest` **6/6 PASS**; master switch **OFF** (verified).

## Part 5 — Remaining acceptance (gated; kept separate from technical validation)

- **Live CJ 3-product trial** — ready; runs once the dedicated API key is set + a bounded CJ budget is opened (≤15 req / ≤150 pts / $0; no image-search/orders/upgrades).
- **Live Problem-to-Product journey** — the engine is technically validated (selftests 15/15 + 18/18); a **live founder research journey is NOT claimed** on that basis.
- **Monitoring cycle** — needs one founder **Save** (`save_own_product` is session-based) at https://www.strateloq.com → Product Discovery → open a product → Save.
- **Commercial cost/value** — actual to date: **$0 cash**, ~0.4 prepaid Kalodata credit, 4 real Kalodata calls, CJ 0 → **PROFITABILITY_UNKNOWN for all 37**. Finalised after the live trial.

## Controls & status

CJ master switch **OFF** (verified); no CJ budget opened; DataForSEO/Bright Data disabled; prepaid only; **$0 cash, 0 CJ points, no ordering, no fabricated URL**; independent-caller-auth + founder-only + full-payload nonce binding + isolation + credentials-never-exposed all preserved. Recorded under existing BE389 + Unit 3.10 (no new unit/build number). AWD.01 pinned. Records: this report + master Addendum 195 + Build Evidence row `BE389-CJ-OFFICIAL` + mig_417 + edge cj-execute v4. **BE389 OPEN; BE390 not started.**
