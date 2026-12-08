# BE389 — CJ execution blocker permanently resolved (server-authorized dispatch); trial status

**Executed:** 2026-12-08 · Backend-only correction (no frontend, no Lovable, $0 cash, 0 CJ points). The CJ **execution blocker is permanently resolved and proven end-to-end**. Two residual, specific gaps remain before a *real* CJ product call; both are reported precisely. BE389 stays OPEN.

## 1. Reuse-first inspection (what already existed)

- **`fn_invoke_provider_broker`** — the existing server-authorized dispatch primitive: SECURITY DEFINER (no `auth.uid()`), budget-gated via `fn_provider_budget_try_consume`, mints a single-use nonce into `kalodata_invoke_nonce`, calls the edge via `net.http_post` with `x-pulse-nonce`, writes the unified `provider_call_ledger`. Generic except a hard allowlist (`fastmoss-product-detail` only).
- **`kalodata_invoke_nonce`** (token/user_id/market/created_at/used_at) + the Kalodata nonce pattern — the proven server→edge authorization used by `fn_discovery_refresh_fire`.
- **`cj-execute` edge** (BE387) — the sanctioned CJ executor: `fn_cj_execute_gate` (method allowlist, no image-search, emergency-stop, master switch, **founder-only**, dedup, single points-budget consume, audit) + server-side CJ credentials. It identified the caller **only** from a founder USER JWT → 401 for any server/automation context.
- `pg_net` + `http` present; `server_integration_config.edge_gateway` configured.

**Why historical Dec-6 CJ calls worked but automation couldn't:** they ran from a founder-authenticated context (caller = founder uid). No service-role dispatch RPC, no n8n CJ workflow, and no founder-facing CJ action existed for a non-interactive path.

## 2. Smallest permanent correction (applied + deployed)

Mirrors the broker + Kalodata nonce pattern; leaves budget/gate logic untouched (single consume — no new double-consume):

- **mig_415** (`supabase/migrations/mig_415_be389_cj_server_authorized_dispatch.sql`, applied to prod):
  - `fn_cj_consume_invoke_nonce(token)` → returns the authorized subject (single-use, 5-min TTL; reuses `kalodata_invoke_nonce`).
  - `fn_cj_execute_dispatch(method, user_id, market, pid, vid, external_url, source_id, extra)` — SECURITY DEFINER, **founder-only subject** (`fn_is_founder_uid`), **server-authorized** (no `auth.uid()` dependency), bounded to the CJ method allowlist, **no budget consume** (edge gate is the single consumer). Mints a nonce, calls `cj-execute` via `net.http_post`. `REVOKE ALL FROM PUBLIC; GRANT EXECUTE TO service_role`.
- **cj-execute edge v2** (`supabase/functions/cj-execute/index.ts`, deployed): additive **nonce path** — if `x-pulse-nonce` validates via `fn_cj_consume_invoke_nonce`, `callerUid` is set from the nonce's recorded subject; otherwise the **existing founder-JWT path** runs. Then the **unchanged** `fn_cj_execute_gate` runs. No weakening.

**Design properties (match the directive):** founder-authorized trial execution ✓; future automated supplier verification following discovery ✓ (same primitive, server-authorized); entitled-subscriber research ✓ (future entitlement-checked wrapper calls the same dispatch); scheduled AWD.01 discovery ✓ (no user session needed); server-side credentials never exposed ✓; country/tenant isolation ✓ (market carried through; gate + tenant scoping unchanged); exact identity/variant verification path ✓ (product.query/stock/sourcing unchanged); budget + dedup + idempotency (single-use nonce) + audit ✓; founder-only admin control preserved ✓ (master switch + budget opening remain admin-gated; dispatch subject is founder-only, extensible to entitlement later); **no general-purpose service-role executor** (bounded method allowlist + founder-only + gate) ✓; **no frontend** ✓.

## 3. Proof — end-to-end, $0, 0 points

Enabled the master switch, called `fn_cj_execute_dispatch('setting.get', <founder>, 'US')`, polled the `pg_net` response, restored the switch OFF:

- Dispatch returned `net_request_id=282`. The edge responded **HTTP 200** with gate `{"allowed":true,"reason":"authorized_free","points_consumed":0}` → **the server-authorized nonce path works**: caller derived from the nonce, `fn_cj_execute_gate` ran with the founder as caller, founder-only passed, single-consume honored (free method = 0). `cj_execution_audit` recorded it (`authorized_free`, 0 points).
- The edge then returned **`no_credentials_fail_closed`** — see §4a.
- **Gate regression:** `fn_cj_execute_gate_selftest` → **6/6 PASS, 0 failed** (image-search blocked, CJ-catalogue URL rejected, non-founder refused, budgeted-allow path intact). The correction did not weaken any control.
- **Master switch restored to OFF** (verified `cj_live_calls_enabled=false`); no CJ budget opened; **0 points; $0 cash**.

## 4. Two residual gaps before a *real* CJ product call (honest, specific — not fabricated)

**(a) CJ API credential not configured in the edge env.** The edge returned `no_credentials_fail_closed`: `Strateloq_CJ_ACCESS_TOKEN` (or `Strateloq_CJ_EMAIL`+`Strateloq_CJ_PASSWORD`) is not currently set (it was present for the Dec-6 runs). **Minimum action:** the founder/admin sets the CJ access token as an edge-function secret (not cash, not Lovable). I will not request the token value in chat.

**(b) The discovered candidates carry no external identifier.** The 3 strongest sourceable candidates (US 3D puffy-paint pens; US bottle-top wine attachment; IT heated USB meal container) have **no CJ PID and no external `product_url`** on their discovery records — Kalodata yields attention candidates without a resolvable supplier identifier. The edge verifies by PID (`product.query`) or sources by external URL (`sourcing.create`); with neither, there is nothing to hand CJ, and the edge exposes **no keyword/image search** (image-search is deliberately disallowed; keyword search would return *similar*, not *exact*, and must feed the strict resolver). **Minimum next step:** capture a resolvable external identifier at discovery, or add a keyword-resolution → strict-verify bridge (separate, bounded engineering). **No match was fabricated.**

Because of (a)+(b), **no exact identity / variant / stock / price / delivery / URL was obtained for the candidates, and PROFITABILITY_UNKNOWN stands for all 37** — honestly, not for want of the execution path (now fixed), but for want of a CJ credential and a product identifier.

## 5. Remaining trial activities (verified independently)

- **Country comparison** — delivered (Addendum 192): generic-sourceable yield US 50% › IT 33% › GB 25% › SG 10%; markets kept isolated.
- **Problem-to-Product journey** — **verified independently** via engine selftests: `fn_problem_discovery_selftest` **15/15 PASS**, `fn_problem_solution_selftest` **18/18 PASS** (incl. market isolation, cross-market exclusion, no-fabrication, supplier-cannot-establish-demand). Internal, $0. Distinct from monitoring.
- **Monitoring cycle** — engine present (`fn_monitor_saved_products`, `fn_saved_product_evidence_snapshot`). Prerequisite: ≥1 **saved** product; `save_own_product` is `auth.uid()`-based, so it needs one founder action. The founder tenant currently has no saved candidate from this trial, so the cycle has nothing to re-evaluate yet.
- **Commercial cost/value** — $0 cash; ~0.4 prepaid Kalodata credit; 4 real Kalodata calls; 0 CJ points. New durable value: a **permanent server-authorized CJ execution capability** reusable by automation, scheduler and subscribers.

### One precise founder action (optional, to exercise monitoring now)
At `https://www.strateloq.com` → Product Discovery → open any discovered product → **Save**. Then reply "saved"; I run the monitoring cycle + saved-product evidence snapshot evidence-based (no provider call). *(This is separate from the CJ credential action in §4a.)*

## 6. Controls & status

- CJ master switch **OFF** (fail-closed, verified); no CJ budget opened; DataForSEO/Bright Data disabled; prepaid only; **$0 cash, 0 CJ points**; gate selftest 6/6; founder-only + isolation preserved; credentials never exposed.
- Recorded under existing BE389 + Unit 3.10 (no new unit/build number). AWD.01 pinned. Records: this report + master Addendum 193 + Build Evidence row `BE389-CJ-EXEC-FIXED` + mig_415 + edge v2.
- **BE389 stays OPEN** pending (a) the CJ credential, (b) the discovery-identifier bridge, and founder review of the complete trial. BE390 not started.
