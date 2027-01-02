# SECURITY DEFINER grant regression gate

Permanent protection against the recurrence of **silent `anon` / `PUBLIC` EXECUTE
grants on `SECURITY DEFINER` functions** in `public`, on the Strateloq Technologies
production database (`nxaunmyihhjixxxljcqt`).

## Why this exists (root cause)

Supabase provisions default privileges so that **every new function** created in
`public` by `postgres` or `supabase_admin` is automatically granted `EXECUTE` to
`anon`, `authenticated`, `service_role`:

```
ALTER DEFAULT PRIVILEGES FOR ROLE postgres       IN SCHEMA public GRANT EXECUTE ON FUNCTIONS TO anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT EXECUTE ON FUNCTIONS TO anon, authenticated, service_role;
```

So every migration that adds a `SECURITY DEFINER` function silently re-opened an
`anon` (pre-authentication) attack surface unless it was explicitly re-locked. This
was observed live: a point-in-time lockdown drove anon-executable SECDEF functions to
2, and later the same day new feature migrations pushed it back to 5/10 — a
**continuous** drift, not a one-off.

## Defence in depth

| Layer | Mechanism | Where |
|---|---|---|
| **Prevent** | Default privileges for `postgres` + `supabase_admin` in `public` **REVOKE EXECUTE ON FUNCTIONS FROM anon, PUBLIC** (authenticated + service_role kept, so the frontend and server keep working). New functions can no longer silently become anon-executable. | migration `sec_hardening_secdef_grant_gate_and_default_privileges` |
| **Detect (prod, automated)** | `public.fn_secdef_grant_gate_selftest()` (service-role only) → `public.fn_secdef_grant_gate_cron()` run daily by the pg_cron job `secdef-grant-gate-daily`, logging every result to `public.security_gate_log` (RLS deny-all). Also run after each migration. | in-database, no external credential |
| **Detect (CI / on demand)** | `security_gate_secdef_grants.sql` (catalog-only, read-only) run by psql / MCP, or by the manual `secdef-grant-gate` GitHub Actions job. | `.github/workflows/billing-staging-security-gate.yml` |
| **Test** | `security_regression_secdef_misconfig_test.sql` injects a deliberately misconfigured anon-executable SECDEF function and asserts the gate flags it (then rolls back). | MCP / protected manual |

## Recurrence (2027-01-02) and the auto-lock layer

The 2 Jan production Security Advisor showed anon-executable SECDEF functions back at
**6** (the 2 public entries + 4 new `fn_pia_sourcing_*`). Root cause of the re-drift:

1. The `supabase_admin` default-privilege entry **still** grants `EXECUTE` to `anon` on
   new functions — the 2027-01-01 `REVOKE` took effect for the `postgres` role but not
   for `supabase_admin` (altering supabase_admin's defaults needs rights the migration
   role lacks).
2. New functions also inherit the SQL built-in `GRANT EXECUTE … TO PUBLIC`, of which
   `anon` is a member — so even `postgres`-owned functions can re-acquire anon access.

A controlled probe on 2 Jan proved the deeper problem: **default-privilege edits are
insufficient as the primary control here.** A brand-new `postgres`-owned SECDEF function
*still* received `=X` (PUBLIC → anon) even though the `postgres` default ACL listed no
PUBLIC — i.e. the Supabase platform re-grants PUBLIC/anon on new objects, and the
`supabase_admin` default ACL (unalterable by the migration role) still grants anon. So
the primary control must act **at DDL time**, not via default privileges.

The fix (`migration_secdef_autolock_2027-01-02.sql`, applied as migrations
`secdef_prevention_v2_source_fix_and_media_tenant_guard` +
`secdef_creation_time_event_trigger_primary`) therefore uses three layers:

1. **PRIMARY — DDL event trigger** `trg_secdef_grant_autolock` (on `ddl_command_end` for
   `CREATE`/`ALTER FUNCTION`): revokes `anon`/`PUBLIC` from any non-allowlisted public
   SECDEF function **synchronously at creation** (and `authenticated` from `*selftest*`).
   Fully exception-guarded (nested + outer `EXCEPTION WHEN others THEN NULL`) so it can
   never abort a migration. This closes the between-check gap to zero — a new privileged
   function cannot be anon-executable even momentarily. **Verified:** a fresh SECDEF
   fixture came out `anon=false`/`public=false` at creation.
2. **SECONDARY — fail-closed hourly auto-lock** `public.fn_secdef_grant_autolock()`
   (service_role only): same invariant as a backstop, logs to `security_gate_log`,
   scheduled via pg_cron (`secdef-grant-autolock-hourly`, `5 * * * *`). **Verified live:**
   its first run caught 3 real in-flight PIA functions and locked them.
3. **TERTIARY — daily detection gate/selftest** (from 2027-01-01) surfaces any drift.

No layer ever touches `authenticated` (except selftests) or `service_role`, so legitimate
functionality is preserved; a genuinely-public new function must be added to the allowlist
to keep anon access (secure default). The migration also re-asserts the `postgres`
default-privilege REVOKEs and attempts the `supabase_admin` one best-effort (guarded) —
but that is now a belt-and-braces extra, fully superseded by the event trigger.

The 4 `fn_pia_sourcing_*` functions themselves were de-anon'd on 2 Jan by migration
`sec_advisor_remediation_anon_secdef_and_telemetry_rls` (anon SECDEF 6 → 2).

## Invariants enforced (HARD — fail the gate)

- **G1** No public `SECURITY DEFINER` function is `EXECUTE`-able by `anon`, **except**
  the two authorized public entry points: `fn_submit_founding_application`,
  `fn_public_store_render`.
- **G2** No `*selftest*` function is `EXECUTE`-able by `anon` or `authenticated`
  (server-only / `service_role`).
- **G3** The two authorized public entry points **remain** `anon` + `authenticated`
  executable (a migration that accidentally revokes them fails — legitimate public
  functionality is preserved).
- **G4** `service_role` retains `EXECUTE` on every public `SECURITY DEFINER` function
  (legitimate server-side / edge-function functionality is preserved).

## Advisory (surfaced, does not fail)

- **G5** Reports any default privilege that still auto-grants `EXECUTE` on new public
  functions to `anon` / `PUBLIC`. Empty after the prevention migration.

## Explicit least-privilege for NEW functions (the convention)

Because the defaults no longer grant `anon`/`PUBLIC`:

- A genuinely public (pre-authentication) function must add an **explicit**
  `GRANT EXECUTE ... TO anon;` **and** be added to the allowlist in
  `fn_secdef_grant_gate_selftest()` + `security_gate_secdef_grants.sql`. Without the
  allowlist entry the gate will (correctly) flag it.
- `authenticated` EXECUTE is still granted by default (so the frontend RPC pattern
  keeps working); the gate **counts and surfaces** the authenticated SECDEF set so the
  growth is visible and reviewable rather than silent. A function that must **not** be
  client-callable should be `REVOKE EXECUTE ... FROM authenticated;` (and named with a
  server-only convention such as `*selftest*`), or created as `service_role`-only.
- **Never** rely on the defaults to grant `anon`. The gate treats any unexpected
  anon-executable SECDEF function as a hard failure.

### Optional: also remove the `authenticated` default (stricter)

To require an **explicit** `GRANT ... TO authenticated` on every new client-callable
function (fully eliminating silent authenticated grants), an operator may additionally:

```sql
ALTER DEFAULT PRIVILEGES FOR ROLE postgres       IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM authenticated;
```

This is **deliberately NOT applied** by default: with ~400 SECDEF functions the
frontend calls as `authenticated`, removing the default means every new frontend RPC
must add an explicit grant or it will 403 at runtime. Adopt it only with the
accompanying developer discipline of always granting `authenticated` explicitly in the
creating migration.

## Running

```bash
# Catalog gate (read-only) against production:
psql "$PROD_DB_URL_RO" -v ON_ERROR_STOP=1 -f scripts/security/security_gate_secdef_grants.sql

# In-database probe (service-role), via MCP or SQL editor:
select public.fn_secdef_grant_gate_selftest();

# Adversarial detection test (privileged; rolls back):
psql "$PROD_DB_URL" -v ON_ERROR_STOP=1 -f scripts/security/security_regression_secdef_misconfig_test.sql

# Read the automated daily results:
select checked_at, ok, report->'counts' from public.security_gate_log order by checked_at desc limit 14;
```

CI integration: the `secdef-grant-gate` job in
`.github/workflows/billing-staging-security-gate.yml` runs the catalog gate against
production on **manual `workflow_dispatch`**, only when the optional `PROD_DB_URL_RO`
secret (a least-privilege read-only role — see `provision_prod_gate_role.sql`) is
present. It never runs on push/PR (no production credential is placed on untrusted
triggers), so routine prod protection rests on the pg_cron detector + the prevention
migration; the CI job is an operator convenience.
