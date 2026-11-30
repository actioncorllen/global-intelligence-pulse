# BE361 — Fix fn_kalodata_e2e_mock_lifecycle_selftest (test-harness fixtures)

**Executed:** 2026-11-30 · **Start:** BE360, commit `785c849` · **Authority:** founder "do this task here" (the BE360-surfaced suggested task). **Scope: TEST-HARNESS ONLY.** No production RPC, rights flag, budget gate, credit ledger, release gate, or isolation logic was modified. `mig_388` CREATE OR REPLACEs exactly one self-test function. GOLD 11/22 unchanged.

---

## Problem
`public.fn_kalodata_e2e_mock_lifecycle_selftest()` returned `{status:error, error:"insert or update on table \"commerce_products\" violates foreign key constraint \"commerce_products_user_id_fkey\""}` and was the lone non-green item in the BE360 Kalodata regression. The FK error masked **three** fixture gaps — all in the test harness, none in the lifecycle RPCs it exercises:

1. **Missing user fixture.** The suite inserts a mock `commerce_products` row for fixture user `v_a = ca11e2e0-…-00000000000e`, but never created that user in `public.users`. The FK `commerce_products_user_id_fkey → users(id)` rejected the first insert. (`public.users` has no FK to `auth.users` — only `PK(id)` + `UNIQUE(email)` — so a direct fixture insert is valid.)
2. **Wrong auth GUC.** The suite established identity with `set_config('test.uid', …)`, but `auth.uid()` reads `request.jwt.claim.sub` / `request.jwt.claims->>'sub'`. With `auth.uid()` NULL, `fn_kalodata_op_reserve` returned `UNAUTHENTICATED_OR_BAD_ARGS` and `fn_discovery_credit_balance` read 0 — so no request was ever reserved and every `fn_kalodata_op_complete_from_edge` returned `REQUEST_NOT_FOUND`.
3. **Missing price fixture.** `fn_discovery_refresh_quote` found no active `discovery_credit_price` row for the test market (US) → reserve denied `PRICING_NOT_CONFIGURED`.

These were diagnosed by capturing the actual intermediate values (reserve/quote/balance/outcome) in a throwaway diagnostic function, not by guessing. The lifecycle RPCs themselves behaved correctly throughout (they correctly require authentication, pricing and a valid tenant); the suite simply never satisfied those preconditions.

## Fix (mig_388, version `20261130170000`)
CREATE OR REPLACE of the self-test only, mirroring the proven, passing `fn_kalodata_caller_lifecycle_selftest` (12/12) fixture discipline — three **transaction-local** fixtures, each inserted before use and deleted in **both** the success and the exception cleanup paths:
- `INSERT INTO public.users(id,email) … ON CONFLICT (id) DO NOTHING` (the one extra NOT NULL column is `email`);
- `PERFORM set_config('request.jwt.claim.sub', v_a::text, true)` (replacing `test.uid`);
- `INSERT INTO public.discovery_credit_price(market,active,credits_per_refresh,note) VALUES ('US',true,1,'kalodata_e2e_selftest_transient')`.

Applied via the established `execute_sql` + manual migration-ledger workflow (bounded `lock_timeout`/`statement_timeout`; ledger row inserted `ON CONFLICT (version) DO UPDATE` to carry the accurate description). Migration file: `supabase/migrations/mig_388_be361_kalodata_e2e_mock_lifecycle_users_fixture.sql`.

## Result
- **`fn_kalodata_e2e_mock_lifecycle_selftest` = 5/5, `all_pass: true`** (was `{status:error}`): `e2e_video_rank_mock_success`, `e2e_product_detail_mock_success`, `e2e_video_detail_mock_failure_refund`, `e2e_abandoned_executing_reconciled_refund`, `e2e_late_completion_after_reconcile_idempotent`.
- **Zero residue** after the run: fixture user, product, price row and ledger entries all deleted (verified count = 0). The throwaway diagnostic function was dropped.
- **No regression:** `fn_kalodata_caller_lifecycle_selftest` 12/12, `fn_provider_budget_gate_selftest` 10/10 (spot-checked in isolation; the change is a standalone leaf function called by nothing else). The rest of the Kalodata suite was green in BE360 minutes earlier and nothing else changed.

## Safety
Test-harness only. No production behaviour, rights flag (`catalogue_source_rights`), budget gate (`provider_call_budget` / `fn_provider_budget_try_consume`), `discovery_credit_allowance`/ledger, `customer_source_release`, tenant/country/PAL isolation, or edge function was touched. The transaction-local price/user fixtures exist only for the duration of each self-test call and are removed before commit; production pricing (`discovery_credit_price` has no active US row) and the empty discovery allowance are unchanged. **GOLD 11/22 unchanged** (no acceptance gate affected). **Next BE id: BE362.**
