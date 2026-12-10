# Audit Correction Package 1 — Security Lockdown (AUD-01/02/03 + nonce payload binding)

**Prepared:** 2026-12-10 · Continues commit `c5bb82e`, Addendum 202, Build Evidence 449. · Supabase prod `nxaunmyihhjixxxljcqt` · Branch `claude/sharp-archimedes-n0l0tl`.
**Applied:** migration **mig_422** (transactional DDL) + **cj-execute edge v8 (version 11)**. Standing production-migration authorization (as used for mig_418–421). No provider calls, CJ points, Kalodata credits, cash, Lovable, pricing/billing/rights-flag/supplier-activation changes. BE389 OPEN; AWD.01 pinned; GOLD **11/22 unchanged**; CJ+Bright Data switches OFF; emergency-stop normal; 0 active CJ budgets.

---

## 1. Exact changes (one consolidated migration + one edge)

**Caller analysis first (no blind revoke).** Every legitimate caller of the four objects was enumerated before any permission change:
- `fn_cj_execute_gate` ← **cj-execute edge** (service_role) + `fn_cj_execute_gate_selftest` (SECURITY DEFINER, definer=postgres). No frontend/anon caller.
- `fn_dispatch_provider_authorize` ← only `fn_research_dispatch` (SECURITY DEFINER, definer=postgres). No edge/frontend/anon caller.
- `fn_discovery_refresh_complete_from_edge` ← only the **kalodata-discovery edge** (service_role; `rpc()` uses `SUPABASE_SERVICE_ROLE_KEY`). No DB/frontend/anon caller.
- `kalodata_invoke_nonce` table ← only SECURITY DEFINER mint/consume fns (definer=postgres, table owner) + service_role (BYPASSRLS). anon/authenticated never touch it directly.

Because every caller is service_role or a postgres-owned SECURITY DEFINER function (which uses definer rights, not the caller's), revoking anon/authenticated breaks no legitimate workflow — confirmed by the regression below.

**mig_422 (applied):**
1. **AUD-01/02** — `REVOKE EXECUTE … FROM PUBLIC, anon, authenticated` on `fn_cj_execute_gate`, `fn_dispatch_provider_authorize`, `fn_discovery_refresh_complete_from_edge`; `GRANT EXECUTE … TO service_role`.
2. **AUD-03** — `REVOKE INSERT,SELECT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER ON kalodata_invoke_nonce FROM anon, authenticated` (RLS already denied them; this removes the latent grant so protection no longer hinges solely on RLS).
3. **Nonce payload binding** — added nullable columns `bound_keyword, bound_page, bound_size, bound_start_country, bound_end_country, bound_quantity`; `fn_cj_execute_dispatch` now stores the full server-constructed request at mint (contract `…_v5_full_payload_binding`); `fn_cj_consume_invoke_nonce` (dropped 6-arg → recreated 13-arg, service_role-only) now validates market + keyword + page + size + start/end country + quantity in addition to method/pid/vid/url/source. New params default NULL so the Kalodata broker path (separate consume fn + minters that don't set these) is unaffected.

**cj-execute edge v8 (version 11):** passes the binding params (`p_market, p_keyword, p_page, p_size, p_start_country, p_end_country, p_quantity`) to the consume RPC, mirroring exactly what the dispatcher stored. No other behaviour changed.

**"Caller-supplied founder UUID" concern (founder's §1):** resolved structurally — `fn_cj_execute_gate` and `fn_dispatch_provider_authorize` are now **service_role-only**, so the only caller is the trusted edge, which authenticates the subject (nonce full-payload-bound, or founder JWT) **before** passing the uid. anon/authenticated can no longer reach them to supply a forged uid.

## 2. Before → after grants (verified via `has_function_privilege` / `has_table_privilege`)

| Object | anon (before→after) | authenticated (before→after) | service_role | postgres |
|---|---|---|---|---|
| `fn_cj_execute_gate` | EXECUTE → **revoked** | EXECUTE → **revoked** | EXECUTE ✓ | EXECUTE ✓ |
| `fn_dispatch_provider_authorize` | EXECUTE → **revoked** | EXECUTE → **revoked** | EXECUTE ✓ | EXECUTE ✓ |
| `fn_discovery_refresh_complete_from_edge` | EXECUTE → **revoked** | EXECUTE → **revoked** | EXECUTE ✓ | EXECUTE ✓ |
| `fn_cj_consume_invoke_nonce` | (6-arg had none) → **revoked (13-arg)** | → **revoked** | EXECUTE ✓ | EXECUTE ✓ |
| `kalodata_invoke_nonce` (table) | SELECT/INSERT/… → **revoked** | SELECT/INSERT/… → **revoked** | ✓ | ✓ |

After-state measured: anon=false, authenticated=false, service_role=true, postgres=true for all five.

## 3. Nonce payload-binding completeness (founder's §2)

Before: the nonce bound subject(user_id) + method + pid + vid + external_url + source_id. **Demonstrated omissions** (now corrected): market was stored but not enforced in the CJ consume; listV2 keyword/page/size and freight startCountryCode/endCountryCode/quantity were not bound at all. After mig_422 the consume enforces, per the founder's list:
- Tenant/authenticated subject — `user_id` (minted by the founder-only dispatcher; returned by consume). ✓
- Destination market — `market` column, now enforced. ✓
- Provider/endpoint — `method` (the CJ method = endpoint). ✓
- Product/variant identifiers — `bound_pid` / `bound_vid`. ✓
- Search keywords + pagination — `bound_keyword` / `bound_page` / `bound_size`. ✓ (new)
- Nested freight request params — `bound_start_country` / `bound_end_country` + `bound_vid` + `bound_quantity`. ✓ (new)
- Quantity — `bound_quantity`. ✓ (new)
- Warehouse origin — `bound_start_country` (the server-derived origin). ✓ (new)

Single-use (atomic `used_at IS NULL` + UPDATE…RETURNING), 5-min TTL and replay protection **preserved unchanged**.

## 4. Regression & security verification (non-chargeable; switch OFF throughout; $0)

| # | Requirement | Result |
|---|---|---|
| 1 | Anonymous unauthorized execution denied | **PASS** — anon EXECUTE = false on all 4 fns + no table access |
| 2 | Authenticated non-founder impersonation denied | **PASS** — authenticated EXECUTE = false on gate/authorize/consume; dispatcher raises `cj_dispatch_founder_only` for a non-founder uid |
| 3 | Cross-tenant / cross-country substitution denied | **PASS** — consume T3 (wrong market) + T5 (wrong freight origin CN≠US) denied `invalid_expired_or_payload_mismatch` |
| 4 | Unauthorized budget consumption denied | **PASS** — `fn_cj_execute_gate` + `fn_dispatch_provider_authorize` no longer anon/authenticated-executable |
| 5 | Unauthorized settlement callbacks denied | **PASS** — `fn_discovery_refresh_complete_from_edge` no longer anon/authenticated-executable |
| 6 | Nonce replay + payload substitution denied | **PASS** — T7b replay denied; T2 (keyword), T6 (quantity) denied; T8 expired(6min) denied |
| 7 | Legitimate internal execution still functional | **PASS** — founder product.list dispatch (net_req 300): edge consumed the full-bound nonce (reached the gate, not a nonce failure) → gate refused `cj_live_calls_disabled`, 0 points |
| 8 | Existing founder/subscriber workflows not broken | **PASS** — only the 3 named edge/internal fns + the CJ consume changed; subscriber discovery/refresh RPCs (`fn_discovery_refresh_dispatch` etc., tenant-bound/authenticated) untouched; kalodata-discovery edge calls the settlement fn as service_role; Kalodata broker nonce path unaffected (separate consume fn; new columns stay NULL) |

9 synthetic-nonce unit tests (T1–T8) all green; synthetic rows cleaned up (0 remaining); no destructive tests; no external provider request.

## 5. Deployment verification

- mig_422 applied (transactional) — `success:true`. Function signatures confirmed; `fn_cj_consume_invoke_nonce` 6-arg dropped, 13-arg created, re-granted service_role-only.
- `cj-execute` edge redeployed — **version 11, status ACTIVE**. Live path exercised (net_req 300) post-deploy.
- Controls re-confirmed after all tests: cj_live_calls_enabled=false, brightdata_live_calls_enabled=false, emergency_stop=false, 0 active CJ budgets.

## 6. Outstanding audit omissions — recorded against existing units (no new builds, no GOLD change)

| Item | Existing unit | Status / note |
|---|---|---|
| CJ freight retention & display compliance | GPD.16/17 scope + CJ rights (Addendum 200/201) | Compliant: freight persisted as `RESEARCH_FREIGHT_ESTIMATE` (not transactional), 14-day freshness, auth-gated display to authenticated customers (CJ 22-Nov). No change needed. |
| Bright Data alternative-dataset upstream provenance | GPD.01 leg B / BE376 | External dependency: Web Scraper Ecommerce dataset Order-Form confirmation; pilot fail-closed. Unchanged. |
| Subscriber supplier-research entitlement pathway | GPD.16/19 | Subscribers read **stored** supplier evidence via `auth.uid()`-gated readers (`fn_supplier_research_products`, `fn_resolve_supplier_economics`); live CJ remains founder-only. No founder privilege granted to subscribers. |
| Historical monitoring & retention rights | GPD.18 / provider terms | Monitoring over saved products; retention of derived structured data permitted (Bright Data #764233; CJ research estimates dated). Unchanged. |
| Kalodata candidate-source activation status | GPD.01/GPD.04 | `candidate_source_enabled=false` by design — Kalodata discovery runs founder-tenant-private, not shared-catalogue-enabled. Not a defect. |
| Italy request-counter discrepancy | Unit 3.10 | Explained/benign: IT retrieved 10 → 9 persisted = 1 dedup; country isolation verified. No change. |
| Market-first exact supplier acceptance | GPD.16 | None establishable without further spend; SUPPLIER_UNKNOWN / CLOSE_COMPARABLE preserved. Unchanged. |
| Legal-page content adequacy | GPD.01 / commercial readiness | Pages published (`/privacy`,`/terms`,`/cookies`,`/security`,`/data-deletion`); content adequacy = founder/counsel review (not an engineering gap). |

## 7. Status

Security Package 1 **COMPLETE and verified in production** (mig_422 + edge v11). AUD-01/02/03 closed; nonce binding completed; all 8 required denials + legitimate-path checks pass; no legitimate workflow broken. Artifacts: `supabase/migrations/mig_422_aud_security_lockdown_and_nonce_binding.sql`, `supabase/functions/cj-execute/index.ts` (v8). Ready to proceed to the next correction package on the founder's instruction.
