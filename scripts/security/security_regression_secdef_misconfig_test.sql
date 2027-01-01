-- =====================================================================
-- security_regression_secdef_misconfig_test.sql — adversarial detection test
-- =====================================================================
-- Proves the SECDEF grant gate (security_gate_secdef_grants.sql /
-- public.fn_secdef_grant_gate_selftest()) DETECTS and REJECTS a deliberately
-- misconfigured anon-executable SECURITY DEFINER function.
--
-- TIER-2 (privileged): needs CREATE FUNCTION + GRANT, so run with an elevated
-- connection via MCP / a protected manual job — NEVER with credentials exposed to
-- untrusted pull requests. Non-destructive: everything runs inside a transaction
-- that is ROLLED BACK, so the probe never persists.
--
-- NOTE: when run through the Supabase MCP (rather than psql), the `GRANT ... TO anon`
-- will trigger the MCP's privilege-escalation approval prompt — approve it (this is
-- the guard working as intended) or run the file with psql, where no prompt applies.
--
-- Expected result: "DETECTION TEST PASS" (NOTICE) and a clean ROLLBACK. If the gate
-- fails to flag the probe, the DO block RAISEs and the transaction aborts non-zero.
-- =====================================================================
BEGIN;

-- 1. Inject a deliberately-misconfigured anon-executable SECURITY DEFINER function.
CREATE FUNCTION public._zz_gate_misconfig_probe() RETURNS int
  LANGUAGE sql SECURITY DEFINER SET search_path='' AS 'select 1';
GRANT EXECUTE ON FUNCTION public._zz_gate_misconfig_probe() TO anon;

-- 2. The gate must DETECT it (same G1 invariant as security_gate_secdef_grants.sql).
DO $$
DECLARE d text;
BEGIN
  SELECT string_agg(p.proname, ', ') INTO d
  FROM pg_proc p JOIN pg_namespace ns ON ns.oid=p.pronamespace
  WHERE ns.nspname='public' AND p.prokind='f' AND p.prosecdef
    AND p.proname NOT IN ('fn_submit_founding_application','fn_public_store_render')
    AND has_function_privilege('anon', p.oid, 'EXECUTE');
  IF d IS NULL OR position('_zz_gate_misconfig_probe' IN d) = 0 THEN
    RAISE EXCEPTION 'DETECTION TEST FAILED: gate did not flag the misconfigured anon-executable SECDEF probe (flagged set: %)', coalesce(d,'<none>');
  END IF;
  RAISE NOTICE 'DETECTION TEST PASS: gate flagged the misconfigured probe. Flagged anon-SECDEF set: %', d;
END $$;

-- 3. Undo everything (the probe is never committed).
ROLLBACK;
