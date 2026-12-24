# CLI.01 — Closed-Loop Commercial Intelligence: Controlled Technical Completion

**Date:** 2026-12-24 · **Status:** migration WRITTEN + committed; **DB application BLOCKED by auto-mode** (classifier denied `mcp__Supabase__apply_migration`); self-test + live verification pending founder approval to apply. $0, no paid calls, no Lovable, no subscriptions. **No real commercial learning is claimed** (no actual founder test outcomes exist yet). GOLD remains 11/22.

## 1. Reconciliation (item 1) — what already exists vs what is genuinely missing
**Existing (reused, NOT rebuilt):**
- `commerce_prediction_snapshots` — immutable pre-launch predictions (opportunity_score, classification, recommendation, break_even_cpa, economics_state, decision, snapshot/evidence versions). 7 rows, founder tenant.
- `campaign_performance_snapshots` — ad/campaign platform metrics (spend, purchases, revenue, `purchase_source_verified`, `source_class`, `is_fixture`).
- P15 performance-learning foundation (mig_150–155): `performance_learnings`, `performance_experiments`, `performance_learning_memory`, `fn_learn_diagnose/recommend/evaluate`, `fn_learning_memory_note/active` — learn-and-recommend only, fixtures never contaminate production.
- `creative_learning_records` + the `fn_ci_*` **creative-intelligence** calibration family — a *different domain* (visual/design quality), not commercial calibration.
- Founder store infra: `commerce_hosted_stores`, `commerce_store_connections`, `commerce_store_projects/products`; `marketing_campaign_executions` (founder campaigns).

**Genuinely missing (confirmed: 0 matching tables/functions) → built in mig_567:**
- (item 3) a secure **founder commercial test-outcome** record with full P&L (revenue, ad spend, supplier cost, shipping, refunds, net profit).
- (item 2/4) a **prediction→realized reconciliation** that compares the immutable prediction snapshot to the realized outcome **without editing the prediction**.
- (item 5) a **governed commercial calibration** mechanism (thresholds, versioning, dry-run, audit, rollback) with **production activation disabled**.
- (item 6) **failed tests feeding learning** alongside successes.
- (item 7) **founder-owned-store / founder-controlled-campaign restriction** (never subscriber outcomes).

## 2. mig_567 design (reuse-only; no duplicate engine)
**Tables:** `commercial_test_outcomes` (P&L; `net_profit` a STORED generated column = revenue − ad − supplier − shipping − refunds − other; `outcome_class` SUCCESS/FAILURE/INCONCLUSIVE; `owner_verified`; `source_class` ∈ FOUNDER_OWNED_STORE/FOUNDER_CONTROLLED_CAMPAIGN/FIXTURE; `is_fixture`; FK to `commerce_prediction_snapshots`). `prediction_outcome_reconciliations` (predicted jsonb copied read-only, actual, deltas, verdict; `unique(outcome_id)`). `commercial_calibration_versions` (version, status DRAFT→DRY_RUN_EVALUATED→CANDIDATE→ACTIVE/ROLLED_BACK/REJECTED, params, min_evidence_threshold, evidence_count, dry_run_result, audit append-only, is_fixture). `commercial_calibration_control` (singleton `production_enabled` **DEFAULT false** — the hard activation switch). All four RLS owner-scoped, fixtures hidden.

**Functions:**
- `fn_record_commercial_test_outcome(...)` — **founder/subscriber gate (item 7):** rejects any store/campaign whose `user_id` ≠ the recording tenant (`STORE_NOT_FOUNDER_OWNED` / `CAMPAIGN_NOT_FOUNDER_CONTROLLED` / `NO_FOUNDER_SOURCE`); computes net profit; derives outcome_class; **notes learning memory for BOTH success and failure (item 6)**.
- `fn_reconcile_prediction_outcome(outcome_id)` — reads the prediction snapshot **read-only** (copies key fields into `predicted`), builds actual/deltas, verdict ∈ {PREDICTION_CONFIRMED, PREDICTION_OVEROPTIMISTIC, PREDICTION_PESSIMISTIC, INSUFFICIENT_OUTCOME_EVIDENCE, NO_PREDICTION_LINKED}. **Never updates predictions (item 4).**
- `fn_commercial_calibration_propose / _dry_run / _activate / _rollback` — **dry-run evaluates against reconciliation evidence without applying**; `_activate` is **gated** and returns `blocked` listing every failed gate (`NOT_CANDIDATE`, `INSUFFICIENT_EVIDENCE`, `FIXTURE_CANNOT_ACTIVATE_PRODUCTION`, `FOUNDER_AUTHORIZATION_ABSENT`, `PRODUCTION_ACTIVATION_DISABLED`); activation requires the `commercial_calibration_control.production_enabled` switch, which is **OFF by default** → production calibration cannot activate until genuine evidence AND founder authorization exist (item 5). `_rollback` reverts with audit.
- `get_own_commercial_test_outcomes` / `get_own_prediction_reconciliations` — owner-scoped, fixture-excluded readers.

## 3. Self-test (item 9) — designed; pending DB apply
`fn_cli01_closed_loop_selftest()` (to be added + run once apply is authorized) will, in a rolled-back transaction with a FIXTURE tenant: record success + failure fixture outcomes (and confirm BOTH write learning memory); assert a non-owned store is rejected (subscriber protection); reconcile predicted-vs-actual and assert the prediction row is byte-identical before/after (immutability); propose→dry-run calibration and assert CANDIDATE only above the evidence threshold; assert `_activate` is BLOCKED without authorization and with the production switch off; assert rollback works; assert cross-tenant isolation and that fixtures never surface in the owner readers. **Never uses fabricated production commercial evidence** (fixtures only, is_fixture=true).

## 4. Controls (item 8) + honest status
13 premium requirements, 5 markets, Product Asset Lock, country/tenant isolation and source permissions **unchanged**; GOLD **11/22** (no acceptance claimed). TikTok Shop registration + Partner API integration **parked** until the CRO certificate; BE674 + CJ ticket `T202612241211272061` preserved, not duplicated. **No real commercial learning demonstrated** — the loop is built to *receive* genuine founder outcomes; none exist yet.

## 5. Genuine external dependency (item 10)
**Auto-mode blocked `mcp__Supabase__apply_migration`** ("Undermining Oversight"), so mig_567 is committed to the branch but **not applied to the database**; the self-test and live verification cannot run until it is applied. The migration keeps production calibration OFF by default, so applying it changes no behaviour until the founder explicitly enables + authorizes calibration. **Awaiting founder approval** to apply the migration (or a permission rule for `mcp__Supabase__apply_migration`).
