-- =====================================================================
-- provision_prod_gate_role.sql — OPTIONAL least-privilege read-only role for
-- running the SECDEF grant gate against PRODUCTION from CI
-- =====================================================================
-- Project: Strateloq Technologies PRODUCTION (nxaunmyihhjixxxljcqt).
--
-- This is OPTIONAL. Production is ALREADY protected without any CI credential by:
--   * PREVENTION — default privileges no longer auto-grant EXECUTE to anon/PUBLIC on
--     new functions (migration sec_hardening_secdef_grant_gate_and_default_privileges);
--   * DETECTION — public.fn_secdef_grant_gate_selftest() run by the pg_cron job
--     'secdef-grant-gate-daily' (logs to public.security_gate_log) and on demand via MCP.
--
-- Provision this role ONLY if you also want the GitHub Actions workflow
-- (.github/workflows/billing-staging-security-gate.yml, job `secdef-grant-gate`,
-- manual `workflow_dispatch`) to run scripts/security/security_gate_secdef_grants.sql
-- against production. It is a dedicated, inert, READ-ONLY, catalog-only login role:
--   * NO password set here (inert until an operator sets one — leaks no secret);
--   * NOT a member of anon / authenticated / service_role (cannot SET ROLE);
--   * NO table privileges, NO EXECUTE on any RPC (the gate uses only catalog reads);
--   * NOSUPERUSER, NOBYPASSRLS, NOCREATEROLE, NOCREATEDB.
-- A leaked credential for this role exposes no customer/business data — only schema
-- metadata. Idempotent.
-- =====================================================================
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='secdef_gate_ro') THEN
    CREATE ROLE secdef_gate_ro WITH LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT NOREPLICATION NOBYPASSRLS;
  END IF;
END $$;

GRANT CONNECT ON DATABASE postgres TO secdef_gate_ro;
GRANT USAGE   ON SCHEMA public       TO secdef_gate_ro;   -- USAGE only; NOT CREATE
REVOKE CREATE ON SCHEMA public       FROM secdef_gate_ro;

COMMENT ON ROLE secdef_gate_ro IS
  'Optional least-privilege CI role for scripts/security/security_gate_secdef_grants.sql '
  '(read-only catalog checks on production). No data access, no SET ROLE, no RPC execute. '
  'Password set by operator; used only by the manual secdef-grant-gate CI job.';

-- -------------------------------------------------------------------------
-- OPERATOR STEPS (not performed here — keep the password out of source):
--   1. Set a strong password (Supabase SQL editor, so it never passes through CI/logs):
--        ALTER ROLE secdef_gate_ro PASSWORD '<generated-strong-password>';
--   2. Build the pooler connection string (transaction pooler; confirm host/port under
--      Supabase -> Project -> Connect):
--        postgresql://secdef_gate_ro.nxaunmyihhjixxxljcqt:<password>@aws-0-eu-central-1.pooler.supabase.com:6543/postgres?sslmode=require
--   3. Store it as the GitHub Actions secret PROD_DB_URL_RO
--      (repo -> Settings -> Secrets and variables -> Actions).
--   4. Run the gate: Actions -> "billing-staging security gate" -> Run workflow
--      (the secdef-grant-gate job runs only on manual dispatch with the secret present).
-- To revoke later: DROP ROLE secdef_gate_ro;  (and delete the secret).
-- =====================================================================
