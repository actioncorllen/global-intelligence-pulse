# BE389 — Founder Initiation Mechanism: verified implementation + prepared execution

**Executed:** 2026-12-08 · New implementation inspection (FE source + edge source + RPC internals) to determine exactly how the founder initiates genuine fresh Kalodata discovery and CJ supplier verification — then prepared the existing mechanism for execution within the authorized envelope. **No Lovable build, no cash, no Stripe, $0.** Kalodata authorized bound (≤6 calls / ≤0.6 credit) provisioned; the `provider_call_budget` cap is the binding control. BE389 stays OPEN.

## Verified answers to the seven questions

1. **Is there an existing FE button for fresh Kalodata discovery?** — **YES.** `RefreshDiscoveryControl` is mounted in the workspace header (`src/routes/workspace.tsx:834`; component `src/components/business-discovery/refresh-discovery-modal.tsx:296`) → opens the Refresh Discovery modal → `refresh-discovery-contract.ts` drives `fn_discovery_refresh_quote → reserve → authorize → fire → status`.

2. **Can the signed-in founder obtain the required nonce through that FE action?** — **YES, entirely server-side (the founder never handles a raw nonce).** `fn_discovery_refresh_fire(p_request_id, p_anon_key)` (SECURITY DEFINER) dispatches the `kalodata-discovery` edge and mints/passes the single-use `x-pulse-nonce`; the edge validates it via `fn_kalodata_consume_invoke_nonce`. The browser passes only the **public publishable key** as the gateway apikey — never a secret. This is exactly the `service_role_or_valid_nonce` gate the automation session could not pass; the deployed founder flow passes it by design.

3. **Can the founder check the Kalodata balance through the workspace?** — The founder sees the **discovery-credit** balance + required credits in the Refresh modal (`fn_discovery_refresh_quote` returns `available_credits`/`required_credits`). The raw Kalodata **provider** balance is not surfaced (it is server-owned; `kalodata-credit-balance` is a service-role/nonce reconciliation broker). So the founder's visible currency is discovery credits, by design.

4. **How are the previously authorized temporary provider budgets opened?** — Two distinct controls: (a) **founder/subscriber path** spends **discovery credits** via `fn_discovery_refresh_reserve` (reserve/settle/refund in `discovery_credit_ledger`), gated on `entitlement_active` + `provider_authorized` + balance; (b) **the KALODATA `provider_call_budget`** (the per-market call cap the quote's `provider_authorized` checks) is opened by `fn_provider_budget_open(provider,user_id,market,max_calls,note,ttl_minutes)` (service-role). **Newly found:** `fn_provider_budget_open` keeps **one active KALODATA budget per provider at a time** — opening a new market deactivates the prior one (a single-active-window safety control). So the trial runs **one market at a time**.

5. **Is there an existing founder interface for enabling bounded CJ supplier research?** — **NO** (`grep "cj-execute"` in the FE = 0 matches). There is no founder-facing button that triggers live CJ supplier verification. CJ verification runs only via the service-role/n8n path (`cj-execute` edge / CJ n8n workflows) under `cj_live_calls_enabled` + a CJ `provider_call_budget`. **This is the one genuine FE gap** (§CJ below).

6. **Will fresh provider results persist and appear in the workspace?** — **YES, verified in code.** `kalodata-discovery` edge → `fn_kalodata_ingest_candidates` (promotes new products) → `commerce_products` under the founder tenant → surfaced in the Product Explorer; `fn_discovery_refresh_complete_from_edge` settles the request; the modal polls `fn_discovery_refresh_status` for `new_visible`/`new_total`.

7. **Can approved paying subscribers initiate authorized research through entitlement + budget controls?** — **YES (same mechanism).** `fn_discovery_refresh_quote`/`reserve` gate on `entitlement_active` + `provider_authorized` + discovery-credit balance; reserve charges a credit. A subscriber with an active plan, a per-plan discovery-credit allowance, and a KALODATA provider budget can refresh. (Credit allowances per plan and provider authorization are config, governed by `discovery_credit_allowance` / `provider_call_budget` — not yet granted to subscribers; the mechanism is built and entitlement-gated.)

## Prepared for execution (within the authorized envelope; existing mechanisms only)

The founder's Refresh Discovery control was fully built but three server-side preconditions were unconfigured for GB/US/IT/SG. Using the existing RPCs (no new code, $0 cash):

| Precondition | Before | Prepared |
|---|---|---|
| `discovery_credit_price` (internal metering unit — **not** the deferred subscription price) | only `DE=1 (inactive)` | GB/US/IT/SG = **1 credit/refresh**, active |
| Founder discovery-credit balance | 0 | **+5 GRANT** (covers ≤5 authorized fresh discovery actions) |
| KALODATA `provider_call_budget` (founder, market) | none active | GB(max 2), US(1), IT(1), SG(1) provisioned; **GB active now**, US/IT/SG inactive (one-active-window) |

**Verified quote preconditions now:** GB → price 1 · balance 5 · entitlement active · provider_authorized **true** → `can_refresh=true`. US/IT/SG pre-provisioned; I activate each in turn (which also honors the 50%-consumption re-authorization rule: GB 2 + US 1 = 3 calls = 50% of 6, then I pause and report before IT/SG).

**Spending controls intact:** the KALODATA `provider_call_budget` cap (≤2 GB, ≤5 total) + the 5 discovery credits are the binding caps; Kalodata uses existing prepaid credits (≤0.5 credit for ≤5 pages), **$0 cash**. `research_budget_config` (DataForSEO) stays disabled; CJ live stays OFF until its own authorized step. Country/tenant isolation and founder-only gates unchanged.

## ONE founder action now (GB) — production `https://www.strateloq.com`

- **Page:** sign in → Product Discovery workspace → set the country selector to **United Kingdom (GB)**.
- **Button:** the **Refresh Discovery** control in the workspace header → in the modal, **Confirm** the refresh (it shows "1 credit", available 5).
- **Expected result:** the refresh runs (RESERVED → EXECUTING → SETTLED); new GB products appear in the Product Explorer list; the modal shows "N new / duplicates" and "1 credit used".
- **Confirmation/screenshot:** a screenshot of the completed modal (new-product count + "1 credit used") **or** the GB Product Explorer showing newly-dated products.

On your confirmation I reconcile the actual Kalodata call + credit consumption from `provider_call_budget`/`kalodata-credit-balance`/`discovery_credit_ledger`, then activate **US** for the next action (and so on: US → [50% checkpoint: I report + you confirm continue] → IT → SG). After fresh candidates exist, CJ supplier verification follows (§CJ).

## CJ supplier verification — the one implementation gap (smallest correction)

There is **no founder-facing FE action** for live CJ supplier verification. Options:
- **Smallest FE correction (needs Lovable credits + your authorization):** add a founder-only "Verify supplier (live)" action on the Supplier Research card, wired to the existing `cj-execute` edge (which already enforces `fn_cj_execute_gate` + `cj_live_calls_enabled` + a CJ `provider_call_budget`). I will not build this without your authorization + credit approval.
- **No-FE path for the trial (reachable now):** after your GB discovery yields candidates, I run the 3 CJ verifications via the existing CJ n8n workflows under a founder-opened CJ budget + `cj_live_calls_enabled` (your authorized ≤15 req / ≤150 free-pool pts, $0), then re-disable CJ and close the budget.

## Records & status

- Records: this report + master Addendum 186 + Build Evidence row `BE389-PREP`. GOLD 11/22 unchanged; Built 38/49, Done 19/49; no GPD/4.06 flip.
- Prepared state is reversible (deactivate budgets, zero the grant, deactivate the internal price) and time-boxed (budgets expire in 48h).
- **BE389 stays OPEN** pending the founder's GB action and the subsequent reconciled live results. BE390 not started.
