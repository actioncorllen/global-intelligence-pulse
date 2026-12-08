# BE389 — Authorized Live Execution: Reachability Blocker (honest stop)

**Executed:** 2026-12-08 · The founder authorized the bounded live trial (markets GB/US/IT/SG; Kalodata ≤6 calls/≤0.6 credit; CJ ≤15 requests/≤150 free-pool points; $0 cash). Per the authorization I performed the **free balance check first** — and it established that **this automation session cannot reach the provider execution pathways.** I therefore **stopped before opening any budget or enabling any gate**, per point 3 ("ensure sufficient resources / stop before incurring excess") and point 4 ("report the dependency rather than silently exceeding the budget"). **$0 spent · 0 provider calls · 0 budgets opened · nothing enabled · no fabrication.** BE389 stays OPEN.

---

## 1. Decisive finding — provider pathways are fail-closed to this session

**Free Kalodata balance check:** `POST /functions/v1/kalodata-credit-balance` (anon bearer) → **HTTP 403 `{"ok":false,"error":"forbidden_requires_service_role_or_valid_nonce"}`.**

The live research edges — `kalodata-credit-balance`, `kalodata-discovery`, `kalodata-product-detail`, `cj-execute` — are all `verify_jwt:true` and additionally require **service_role** or a **valid founder-minted nonce** (`kalodata_invoke_nonce`). This automation session holds:
- **No service_role key** — it is a Supabase secret, not exposed through the MCP (the MCP does SQL + edge deploy/read only, not privileged invoke).
- **No founder session / nonce** — a nonce is minted only by a signed-in founder session; this session cannot authenticate as the founder ("session cannot reach an authenticated session", the standing limitation recorded in Addenda 168–170).

**No alternative Kalodata path:** the n8n search for "kalodata" returns **0 workflows** — Kalodata discovery exists only as the edge pathway above. So fresh Kalodata discovery (the core of the 5 discovery actions + country comparison) **cannot be executed here**.

**CJ:** `discovery_orchestration_control.cj_live_calls_enabled=false` (gate closed; `cj-execute` fail-closed). CJ n8n workflows exist (`canExecute:true`) but they (a) enrich/verify **already-known PIDs**, not fresh discovery, and (b) running them against cached PIDs (leather patch / lens clip / star projector) would be **re-verifying cached records / repeating historical acquisition**, which the founder explicitly prohibited ("Do not substitute cached evidence for fresh acquisition"; "Do not… repeat historical provider acquisition"). Without fresh discovery candidates there is no genuine new CJ verification to perform.

**Conclusion:** the trial as authorized (genuine *fresh* acquisition) depends on a founder-authenticated execution context that this session cannot supply. This is the platform's **correct fail-closed security posture** (founder-only authenticated execution + service-role-gated edges), not a defect — and it is precisely why the automation cannot spend.

## 2. State after the check — nothing changed (point 7 verification)

| Control | State | Changed by me? |
|---|---|---|
| `kalodata-credit-balance` call | HTTP 403 (free, rejected) | — (read attempt only, $0) |
| `discovery_orchestration_control.cj_live_calls_enabled` | **false** (since 6 Dec) | **No** |
| `brightdata_live_calls_enabled` | false | No |
| `research_budget_config.enabled` | false (SG) | No |
| `provider_call_budget` touched today | **0** | No budget opened/consumed |
| Kalodata credits / CJ points | **not consumed** | $0 |

No temporary budget was opened; CJ live execution was never enabled; no Stripe/Lovable/provider expenditure occurred. All commercial-activation, publication, isolation and founder-only restrictions preserved.

## 3. Exact execution dependency + path forward

The founder's own point 4 names the resolution: **"initiate research through the founder-facing production workspace."** Because the edges require the founder's authenticated session, genuine fresh discovery must be run **by the founder, signed in at `https://pulse-implementation.lovable.app`**, which supplies the JWT/nonce the edges require — within the authorized ≤6 Kalodata calls / ≤0.6 credit and CJ free-pool limits. Then:

1. **Founder runs the 5 fresh discovery actions** (GB×2, US×2, IT or SG×1) from the workspace; newly-acquired products persist to the DB under the founder tenant.
2. **Founder runs supplier verification / monitoring** in-workspace on the fresh candidates (CJ via the authorized gate, which their session + a founder-opened budget permit).
3. **I then reconcile** actual cost from the existing authoritative records — `provider_call_budget.consumed_calls` delta + `kalodata-credit-balance` delta + `cj_execution_audit` + `research_spend_month` — measure per-case evidence/time, and report (no new ledger).

**Alternatively**, if the founder wants the automation to execute directly, it needs one of: (a) a short-lived founder-minted nonce / service-role-gated trigger for the Kalodata edges, or (b) explicit authorization to run the **specific CJ n8n workflows** (CJ only, and only for genuinely new candidates) with a founder-opened `provider_call_budget` + `cj_live_calls_enabled=true`. Kalodata discovery has **no** automation path regardless.

## 4. Commercial metering acceptance dependency (point 6) — recorded under Unit 3.10

The unified `provider_call_ledger` is unpopulated because the active execution paths (n8n Kalodata/DataForSEO; BE388 CJ via gated n8n) record consumption in `provider_call_budget` + per-provider audit tables (`cj_execution_audit`, `dataforseo_merchant_dispatch`) + `research_spend_month`, not in the unified ledger — a **coverage gap, not data loss** (BE389-REOPEN / Addendum 184). This is now documented as a **commercial-metering acceptance dependency under launch Unit 3.10**: acceptance of unified per-call cost metering requires either wiring those executors to append `provider_call_ledger` (engineering, deferred, no duplicate ledger) or reconciling cost from the existing authoritative records. No new ledger built; no historical acquisition repeated.

## 5. Records & status

- Records: this report + master Addendum 185 + Build Evidence row `BE389-EXEC-BLOCKED` + Launch Unit Tracker 3.10 metering-dependency annotation (no checkbox flip; GOLD 11/22 preserved; Built 38/49, Done 19/49).
- **$0 · 0 provider calls · 0 budgets opened · CJ live still OFF · no Stripe/Lovable spend · isolation + founder-only intact · no fabrication.**
- **BE389 remains OPEN.** Genuine live results require the founder-initiated workspace run (§3) or an explicit authorized execution mechanism. BE390 / unrelated work not started.
