# STRATELOQ TECHNOLOGIES — AUDIT CORRECTION PACKAGE 3: METERING & EXECUTION INTEGRITY

**Status:** COMPLETE (applied + verified in production) · **Date:** 2026-12-10
**Continues from:** commit `67715e7` (Package 2), Addendum 204, Build Evidence row 451
**Migration:** `mig_423_aud_metering_execution_integrity` (applied, version `20261210115623`)
**Executed under existing launch Unit 3.10** — no duplicate tracker unit, no parallel metering architecture, no second ledger.
**Supabase prod:** `nxaunmyihhjixxxljcqt` · **Branch:** `claude/sharp-archimedes-n0l0tl`
**Author session:** https://claude.ai/code/session_01QYpwmuq5sVjprZxHXB2bXA

## 0. Constraints honoured
No provider calls, CJ points, Kalodata credits, additional cash, or Lovable spend. No pricing/billing/
commercial-rights/provider-activation change. No duplicate builds, functions, ledgers or tracker units.
Package 1 (`mig_422`) security lockdown, existing rights gates, provider integrations and security controls
preserved. **GOLD remains 11/22; BE389 OPEN; AWD.01 pinned.** Only metering/execution-integrity objects changed.

---

## 1. Root causes confirmed (reuse-first reconciliation; no repeat diagnostics where already established)

| Ref | Defect | Root cause (from existing records) | Status |
|---|---|---|---|
| **AUD-04** | Kalodata double-consume | `fn_discovery_refresh_authorize` consumed the provider budget at RESERVED→EXECUTING ("pre-charge") **and** `fn_discovery_refresh_fire` consumed again at the actual `net.http_post`. Live path = authorize→fire ⇒ **2 budget units per 1 Kalodata dispatch.** Empirically confirmed: every BE389 Kalodata founder-trial budget (GB/US/IT/SG) is `max_calls=2, consumed_calls=2` for exactly **one** settled discovery each; the budgets were even pre-sized to 2 to absorb the defect. | **FIXED** (mig_423 §2) |
| **AUD-05** | `provider_call_ledger` empty (coverage gap) | The ledger existed but no live pathway wrote to it (only a legacy broker path, unused). Authoritative consumption lived in `provider_call_budget` / `cj_execution_audit` / `dataforseo_merchant_dispatch` / `discovery_refresh_request`. | **FIXED** (mig_423 §3 chokepoint + backfill) |
| **AUD-06** | 2 exhausted/expired `active=true` budgets | `KALODATA SG` (2/2, active, exhausted) + `BRIGHTDATA_ECOMMERCE DE` (1/1, active, expired 2026-12-02). Both already non-consumable (`try_consume` blocks exhausted/expired), but still flagged active. | **FIXED** (mig_423 §6) |
| **BE388 8-vs-5** | 8 budget units vs 5 audited chargeable | `cj_execution_audit` (12-06) shows **5 chargeable rows = 5 points** (product.query GB, stock GB, product.query US, stock US, freight US) — provider charging exactly correct. The +3 units = **1 `cj_gate_selftest` (ZZ, no real call) + 2 units on an early GB budget (`fade5cf40bf`) whose per-unit attribution to specific audit rows is not reconstructable from retained records.** Never a provider over-charge (points=5). | **Reconciled + recorded transparently; not overwritten** |
| **BE389** | 9 chargeable / 9 units / 330 points / $0 | Verified: CJ budgets 3+3+1+1+1 = **9 units**; `cj_execution_audit` (12-08) 9 chargeable = **9 points** (pointsInfo 0→330 provider-reported); $0 cash (free pool). | **Preserved (reconciles exactly)** |
| **Italy counter** | request recorded `new_products=8, duplicates=2`; authoritative 10 retrieved / 9 persisted / 1 duplicate | The kalodata-discovery edge classifies each retrieved item `dedup_status "new"` (→new_products) vs `"deduplicated"` (→duplicates); `fn_discovery_refresh_complete_from_edge` faithfully records those counts. IT = 8 new + 2 deduplicated = 10 retrieved. The authoritative "9 persisted" counts one **re-observed existing** product as persisted while the edge classifies it "deduplicated". **Benign definitional difference** — dedup functioned correctly (no duplicate product rows), country isolation intact, no data loss (new+dup=retrieved=10). | **No code/data change; documented (not overwritten)** |

---

## 2. Existing completed work preserved
`mig_422` (Package 1 grants + nonce binding) intact; `fn_cj_execute_gate` (Package-1-hardened) **not modified**;
CJ/Kalodata/DataForSEO/BrightData integrations, rights gates (`catalogue_source_rights`, image-rights,
GPD.01 aggregate), emergency stop, master switches, and the BE389 freight evidence all untouched. BE389
reconciliation preserved verbatim. No GOLD criterion altered.

---

## 3. Exact corrections (one consolidated migration, mig_423)

**§2 — Kalodata double-consume (reserve-vs-consume).**
- `fn_discovery_refresh_authorize` → **v2**: at RESERVED→EXECUTING it now performs a **non-mutating
  capacity check** (the same EXISTS pattern already in `fn_discovery_refresh_quote`) instead of consuming.
  Fail-closed preserved: no capacity ⇒ `fn_discovery_refresh_settle(PROVIDER_FAILED_PRE_CHARGE)` refunds the
  reserved discovery credits and denies. **No pre-charge.**
- `fn_discovery_refresh_dispatch` → **v2**: gains the **single atomic consume** at the `dispatched_at`
  transition (after the idempotent-replay guard), mirroring `fire`. Fail-closed: no budget ⇒ `BUDGET_BLOCKED`,
  **not marked dispatched, nothing consumed.** (This closes the alternate path so it can never become an
  unmetered dispatch after authorize stopped consuming.)
- `fn_discovery_refresh_fire` — **unchanged**; it already consumes exactly once after its `dispatched_at`
  idempotent-replay guard.
- **Net:** live path authorize→fire now consumes **1 unit per dispatch (was 2)**; both fire and dispatch are
  `dispatched_at`-guarded so retries never double-consume; the consume is the existing atomic
  `UPDATE … WHERE consumed_calls < max_calls FOR UPDATE` so concurrency can never exceed the budget; failed
  authorization/dispatch consumes nothing; expired reservations still release via `fn_discovery_refresh_reconcile`;
  entitlement (`fn_discovery_refresh_quote`) and emergency-stop remain enforced (regression-proven below).

**§3 — Unified ledger at the single consume chokepoint.**
- `fn_provider_budget_try_consume` now writes **one `provider_call_ledger` row per actual budget unit
  consumed** (provider, user_id=tenant/initiating user, market=country, budget_id, enforced, timestamp, and
  `detail` referencing the richer per-provider audits). This gives **guaranteed unified coverage** for every
  chargeable provider (CJ, Kalodata, DataForSEO, DataForSEO-Merchant, BrightData, …) from a single write point
  — no per-pathway edits, no missed pathway, no second ledger. Idempotent by construction (one consume = one
  increment = one row; the upstream dispatch functions are `dispatched_at`-guarded, so retries/callbacks reach
  the consume only once).
- A **`BEFORE DELETE` trigger** (`trg_pcb_delete_ledger_rows`) removes a budget's ledger rows when the budget
  is deleted. Only selftests delete budgets; real budgets are retired via `active=false` and never deleted —
  so this keeps the ledger free of synthetic test rows with zero changes to any selftest.

**§4 — Idempotent historical backfill (reconstructed, distinguished from live).** One ledger row per
authoritative per-call record, tagged `detail.source='reconstructed_*'` + `recon_key`, guarded by `NOT EXISTS`
(safe to re-run). Sources: `cj_execution_audit` (29), `dataforseo_merchant_dispatch` (40),
`discovery_refresh_request` dispatched KALODATA (8). Historical source rows **not overwritten**. The Kalodata
reconstruction records **1 row per actual dispatch** (the authoritative execution record) with a note that
`provider_call_budget` historically double-consumed 2 units/dispatch pre-fix.

**§6 — Budget lifecycle housekeeping.** `UPDATE … SET active=false WHERE active AND (consumed_calls>=max_calls
OR expired)` — closed both AUD-06 budgets; rows preserved for audit; exhausted/expired can no longer authorize.

**§8 — Regression selftest.** New `fn_metering_integrity_selftest()` (service_role only; synthetic ZZ fixtures;
non-chargeable).

**§5 Italy — no change** (benign definitional difference; dedup correct; historical row not overwritten).

---

## 4. Migration & deployment status
`mig_423_aud_metering_execution_integrity` **applied successfully** to prod `nxaunmyihhjixxxljcqt`
(migration version `20261210115623`). File committed at
`supabase/migrations/mig_423_aud_metering_execution_integrity.sql`. No edge redeploy required (the §2 changes
are RPC-side; the kalodata-discovery edge only calls `complete_from_edge`, unchanged).

## 5. Before → after accounting

| Metric | Before | After |
|---|---|---|
| Kalodata consume per dispatch (live path) | **2** units (authorize + fire) | **1** unit (fire; or dispatch) |
| `fn_discovery_refresh_authorize` | consumes budget (pre-charge) | **reserves/verifies capacity only** |
| `provider_call_ledger` rows | 0 (coverage gap) | **77** (CJ 29, DataForSEO-Merchant 40, Kalodata 8) — all reconstructed; 0 live yet |
| Ledger provider coverage | none | CJ + DataForSEO-Merchant + Kalodata (live chokepoint covers all metered providers going forward) |
| Active `provider_call_budget` rows | 2 (both exhausted/expired) | **0** |
| Provider points charged (BE388 / BE389) | 5 / 330 | **unchanged** (5 / 330) — no overwrite |

## 6. Regression results (synthetic, non-chargeable; no live external requests)

- **`fn_metering_integrity_selftest` → ok, 7/7:** C1 one-dispatch-one-consume-one-ledger; C2 no-double-consume
  (N never N+1, `budget_exceeded`, no extra ledger row); C3 expired refused, no charge; C4 wrong-market
  refused; C5 ledger reconciles with `consumed_calls`; C6 structural (authorize has no `try_consume`; fire +
  dispatch each do); C7 budget-delete trigger cleans ledger (0 residue).
- **Existing selftests all PASS** (unchanged behaviour):
  - `fn_provider_budget_gate_selftest` 10/10 — incl. emergency-stop blocks, atomic no-overrun (2 allowed / 3
    blocked), **no residue (budgets 62→62, 0 leaked active), no external escape.**
  - `fn_cj_execute_gate_selftest` 6/6 — image search not allowed, non-founder refused, budgeted-allow path.
  - `fn_dataforseo_spend_control_selftest` 10/10 — incl. T8 concurrency one-winner / ceiling-not-exceeded,
    `no_persist_after_rollback`.
  - `fn_kalodata_caller_lifecycle_selftest` 12/12 — full reserve→authorize→settle incl.
    `provider_budget_precharge_fail_closed`, `cross_tenant_rejected`, `expired_nonce_rejected`,
    `credit_exhaustion_denied`, `unsupported_market_denied`.
  - `fn_kalodata_e2e_mock_lifecycle_selftest` 5/5 — full lifecycle + reconcile + idempotent late completion.
- **Post-regression ledger: 77 rows, 0 live/synthetic, 0 selftest residue** — the trigger cleaned every
  budget-deleting selftest's rows. No pollution.

**§8 checklist mapping:** one-authorized-dispatch→one-consume (C1, lifecycle happy-path); duplicate
authorization no double (C6 structural + C2); duplicate settlement no double-charge (lifecycle
`double_settle_idempotent`); concurrency respects limit (gate `7_atomic_no_overrun`, dataforseo
`T8_concurrency_ceiling`); failed/expired reservations settle (C3, lifecycle
`malformed_or_failure_refund`/`abandoned_executing_reconciled_refund`); tenant/country isolation
(`cross_tenant_rejected`, gate attribution ES); unauthorized denied (cj gate `NONFOUNDER_REFUSED`); nonce
security intact (`expired_nonce_rejected_fresh_accepted`); switch OFF prevents execution (cj gate
`cj_live_calls_disabled`); emergency stop effective (gate `5_emergency_stop_blocks`); historical records
preserved (0 overwrites); ledger reconciles with authoritative records (C5, 77 reconstructed = audit rows);
ingest counts reconcile with persisted records (Italy: benign definitional, dedup correct).

## 7. §7 Subscriber cost & allowance integrity (verified, no change)
A subscriber cannot bypass research allowances: `fn_discovery_refresh_reserve` fails closed via
`fn_discovery_refresh_quote` (checks active entitlement `account_entitlement`/`fn_entitlement_active` +
discovery-credit balance + provider-budget availability); `authorize`/`fire`/`dispatch` are `auth.uid()`-scoped
to the tenant, idempotency-keyed (`idempotency_key` at reserve; `dispatched_at` at dispatch), and the actual
provider-budget consume is atomic. The lifecycle selftest proves credit-exhaustion, unsupported-market,
cross-tenant, pre-charge-fail-closed and expired-nonce denials. No subscription price changed; no charging
activated; final paid-plan allowances remain the founder's commercial decision. Founder-only creative/store/
advertising execution preserved (Package 1 + BE346/BE350).

## 8. Remaining historical discrepancies (transparent, not forced into agreement)
1. **BE388 GB budget `fade5cf40bf` (2 units):** per-unit attribution to specific audit rows is not
   reconstructable from retained records. Not a provider over-charge (points=5=chargeable). Expired/closed.
   Recorded, not overwritten.
2. **Italy counter (8 new / 2 dup vs 9 persisted / 1 dup):** benign definitional difference (edge counts
   new-vs-deduplicated; one re-observed-existing product persisted but classified "deduplicated"). Dedup
   correct, no data defect. Not overwritten.

## 9. Preserved commercial-rights qualifications (Package 2; not reopened)
Bright Data Dec-3 follow-up already sent (no duplicate enquiry); dataset-specific upstream rights remain
outstanding; CJ research freight independent-estimate requirement stands; subscriber fresh supplier-research
acceptance remains under BE389; **AWD.01 pinned.** No rights flag changed in Package 3.

## 10. Tracker
Unit 3.10 (metering) corrections AUD-04/05/06 **RESOLVED + verified in production** (double-consume fixed,
unified ledger live + backfilled, exhausted/expired budgets closed). **GOLD 11/22 unchanged; BE389 OPEN;
AWD.01 pinned.** Records: this report, Addendum 205, audit-findings annotation, Build Evidence row
`METERING-EXEC`. **Package 3 complete — stop before Package 4.**
