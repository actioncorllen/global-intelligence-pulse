# BE389 — CJ credential diagnosis, catalogue-search reconciliation, and dispatch security hardening

**Executed:** 2026-12-08 · Backend-only; no frontend, no Lovable, **$0 cash, 0 CJ points**. Dispatch (mig_415/edge v2) is technical progress only — **CJ live integration and the subscriber supplier journey are NOT complete.** BE389 stays OPEN.

## Part 3 — Dispatch security hardening (DONE + VERIFIED) — the priority fix

Reviewing mig_415 surfaced a real **independent-caller-authorization defect**, exactly as flagged ("a founder-only subject is not sufficient unless the caller is independently authorized"):

- **Defect:** the ACL showed `fn_cj_execute_dispatch` + `fn_cj_consume_invoke_nonce` executable by **anon + authenticated** — Supabase default privileges grant EXECUTE to those roles, and mig_415's `REVOKE … FROM PUBLIC` did not remove them. A subscriber/anon could call the dispatch passing the founder uid as `p_user_id`; `fn_is_founder_uid(p_user_id)` would pass → **founder impersonation driving CJ calls.**
- **Fix (mig_416, applied; edge v3 deployed):**
  1. **Independent caller authorization** — `REVOKE EXECUTE … FROM anon, authenticated` on both functions. **Verified ACL now `postgres + service_role` only.** Subscribers/anon cannot invoke; a future subscriber path must go through an entitlement-checked SECURITY DEFINER wrapper (runs as definer, never direct subscriber EXECUTE).
  2. **Arbitrary founder-impersonation prevention** — grant removal + an end-user **JWT subject-mismatch guard** (`request.jwt.claims.sub` must equal `p_user_id`; service contexts have no claim → allowed).
  3. **Nonce binding** — now bound to **subject + market + method** (new `method` column). **Verified:** a nonce minted for `product.query` is **rejected** when presented for `setting.get` (`invalid_expired_or_method_mismatch`); the matching method is accepted and **consumes** it (single-use); 5-min TTL = expiry; `used_at` = replay prevention. Payload params (pid/vid/url) are re-validated by `fn_cj_execute_gate` on every call, so they need no separate nonce hash.
  4. **Budget + concurrency** — unchanged single consumer `fn_provider_budget_try_consume` (atomic) in the gate; the nonce single-use `UPDATE … WHERE used_at IS NULL` is atomic → concurrent double-spend prevented.
  5. **Country/tenant isolation** — market carried through dispatch→nonce→gate; commerce scoping unchanged.
- **Regression:** `fn_cj_execute_gate_selftest` **6/6 PASS, 0 failed** (image-search blocked, CJ-catalogue URL rejected, non-founder refused, budgeted-allow intact). Re-proof: `fn_cj_execute_dispatch('setting.get',<founder>,'US')` → edge HTTP 200, gate `authorized_free`, 0 points. **Master switch restored OFF.**

## Part 1 — CJ credential (diagnosed; exact founder procedure)

- **Why `Strateloq_CJ_ACCESS_TOKEN` is unavailable:** the `cj-execute` edge returned `no_credentials_fail_closed` → **neither** `Strateloq_CJ_ACCESS_TOKEN` **nor** (`Strateloq_CJ_EMAIL`+`Strateloq_CJ_PASSWORD`) is currently set in the edge env. (A token was present for the 6-Dec runs; it is absent now.)
- **Reuse attempt:** the existing CJ credential is n8n `2IV5tXPu9jAItjKh` "CJ Dropshipping API" (`httpCustomAuth`). Per BE388 §1 its value is **non-extractable by design** and cannot be copied into the edge secret without exposure — so the edge genuinely needs a founder-set `Strateloq_CJ_*`. I did not duplicate or expose any secret, and did not request a token in chat.
- **Renewal (not repeated manual replacement):** the edge's `cjToken()` already mints a **short-lived token per call via `getAccessToken`** when `Strateloq_CJ_EMAIL`+`Strateloq_CJ_PASSWORD` are set. So the renewal mechanism already exists — it just needs email+password rather than a static token (this is also BE388 §1's standing recommendation). Account context (BE388): CJ **CJ3989091**, GENERAL tier, free quota **1000 requests/endpoint/day** (not cash), production.
- **Exact founder procedure (secure):** Supabase Dashboard → project **nxaunmyihhjixxxljcqt** → **Edge Functions → Secrets** (Manage secrets) → add two secrets: **`Strateloq_CJ_EMAIL`** = the CJ account email, **`Strateloq_CJ_PASSWORD`** = the CJ account password (type: secret/string). This gives automatic token renewal. (A static `Strateloq_CJ_ACCESS_TOKEN` also works but needs periodic manual replacement — not preferred.) Enter values only in the dashboard; never in chat.

## Part 2 — Product-identifier gap / catalogue-search reconciliation (reuse map + exact wiring)

Kalodata-discovered products carry no CJ PID (and no external `product_url`), so the PID-only `product/query` cannot start from them. The existing BE385–388 components (NOT to be rebuilt):

| Stage | Existing component |
|---|---|
| Catalogue keyword search (CJ **`product/listV2`**: `productNameEn` + optional `categoryId`, paged) | `fn_stage2_cj_retrieval_plan` → `fn_stage2_cj_search_claim` → `fn_stage2_cj_search_complete` → `fn_stage2_cj_finalize_candidates` (+ `fn_stage2_cj_should_continue`, `fn_stage2_cj_budget`); **1,317 CJ products already cached** via `ingest_cj_supplier_products` |
| Candidate assembly | `fn_supplier_candidates_from_canonical`, `fn_supplier_candidate_lookup_stored`, `fn_product_supplier_candidate` |
| **Strict** identity verification (similarity ≠ exact) | `fn_resolve_supplier_identity`, `fn_resolve_supplier_identity_multi` (BE246 engine) |
| Stock / economics / official URL | `fn_cj_normalize_stock`/`fn_supplier_stock_state`, `fn_resolve_supplier_economics`, `fn_resolve_supplier_product_url` |

**The one missing link:** `fn_stage2_cj_search_complete` *ingests* a result the caller supplies (`p_result jsonb, p_provider_called boolean`); it does not itself call CJ. The actual `product/listV2` HTTP call was historically "founder-authorized-external (no edge)". The `cj-execute` edge does **not** yet expose `product/listV2`. **Required wiring (confirmed contract):** add `product.list` (→ `product/listV2`, `productNameEn`[+`categoryId`], paged) to `fn_cj_execute_gate` + the edge + `fn_cj_execute_dispatch`, and have `fn_stage2_cj_search_claim` dispatch it + feed `fn_stage2_cj_search_complete`. The required workflow then runs end-to-end: **discovered product → listV2 keyword/spec search → candidate products → strict identity verification → exact PID + variant → stock + destination landed cost**; keyword similarity alone never establishes an exact match; where identity can't be established → **SUPPLIER_UNKNOWN + PROFITABILITY_UNKNOWN**.

**Deliberately deferred (not fabricated, not shipped blind):** the `product/listV2` edge handler + stage2 dispatch wiring are built **together with the live test once the CJ credential (Part 1) is set**, so the handler's exact query params (pageNum/pageSize) are verified against a real CJ response rather than guessed. No image-search (`queryProductsByImage` remains absent/separately-gated). This is "connect where necessary" — necessary at the moment of live execution.

## Parts 4 & 5 — gated on the two founder inputs (not executable now)

- **Part 4 (live CJ trial, 3 products ≤15 req/≤150 pts/$0):** blocked until (1) the CJ credential is set and (2) the listV2 wiring is live-built with it. Then: listV2 search → strict verify → `product/query`+`stock/queryByVid` on the accepted PID → identity/variant/stock/price/official URL; economics only where genuinely verified; no fabrication.
- **Part 5 (live acceptance — kept separate from technical validation):** P2P engine selftests passing (15/15 + 18/18) are **technical validation only, not a live founder research journey**. The **monitoring cycle** needs one founder **Save** (at https://www.strateloq.com → Product Discovery → open a product → Save; `save_own_product` is session-based). Commercial cost/value uses actual evidence (to date: $0 cash, ~0.4 prepaid Kalodata credit, 4 real Kalodata calls; CJ 0 — no verified supplier economics yet → PROFITABILITY_UNKNOWN for all 37).

## Controls & status

CJ master switch **OFF** (verified); no CJ budget opened; DataForSEO/Bright Data disabled; prepaid only; **$0 cash, 0 CJ points**; gate selftest 6/6; founder-only + independent-caller-auth + isolation + credentials-never-exposed all preserved. Recorded under existing BE389 + Unit 3.10 (no new unit/build number). AWD.01 pinned. Records: this report + master Addendum 194 + Build Evidence row `BE389-CJ-SEC-HARDENED` + mig_416 + edge cj-execute v3.

**BE389 stays OPEN** pending: (1) founder sets the CJ edge credential (email+password), (2) the listV2 wiring built+live-tested with it, (3) the 3-product live trial, (4) the founder Save → live monitoring cycle, and founder review of the complete trial. BE390 not started.
