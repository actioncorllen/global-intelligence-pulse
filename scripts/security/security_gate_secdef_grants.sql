-- =====================================================================
-- security_gate_secdef_grants.sql — SECURITY DEFINER grant regression gate
-- =====================================================================
-- Prevents recurrence of the drift where newly-created functions silently became
-- anon-executable: Supabase's default privileges (ALTER DEFAULT PRIVILEGES FOR ROLE
-- postgres / supabase_admin IN SCHEMA public) granted EXECUTE on EVERY new function
-- to anon + authenticated + service_role, so each migration's new SECURITY DEFINER
-- functions re-opened an anon attack surface unless explicitly re-locked.
--
-- This gate is CATALOG-ONLY and READ-ONLY (pg_proc / pg_default_acl /
-- has_function_privilege — all catalog reads). It performs NO data reads, NO
-- SET ROLE, and NO function execution, so it is safe to run with a least-privilege
-- read-only role and safe against any database.
--
-- Primary target: PRODUCTION (nxaunmyihhjixxxljcqt) — that is where the app's
-- SECURITY DEFINER surface (800+ functions) and the observed drift live. On prod the
-- same invariants are ALSO enforced continuously in-database by
-- public.fn_secdef_grant_gate_selftest() (service-role), run by the pg_cron job
-- 'secdef-grant-gate-daily' and after each migration. This file is the portable
-- psql/CI form of that probe.
--
-- Exit behaviour: one NOTICE per check; RAISE (non-zero under `psql -v ON_ERROR_STOP=1`)
-- on any HARD violation. G5 is advisory (NOTICE only — it surfaces the root-cause
-- default privileges without failing the gate).
--
-- HARD checks:
--   G1 no public SECURITY DEFINER function is EXECUTE-able by anon, EXCEPT the two
--      authorized public entry points (fn_submit_founding_application,
--      fn_public_store_render)
--   G2 no *selftest* function is EXECUTE-able by anon or authenticated (server-only)
--   G3 the two authorized public entry points REMAIN anon + authenticated executable
--      (preserve legitimate public functionality — a migration that revokes them fails)
--   G4 service_role retains EXECUTE on every public SECURITY DEFINER function
--      (preserve legitimate server-side / edge-function functionality)
--   G6 cross-tenant guard invariant (RES-3/4/5): every authenticated-executable public
--      SECURITY DEFINER function that takes a caller-supplied tenant/owner/user uuid
--      parameter (p_tenant / p_tenant_id / p_user_id / p_owner) carries an authorization
--      marker — public.fn_reject_cross_tenant(), a service_role gate, or a founder gate.
--      SECURITY DEFINER bypasses RLS, so an unguarded tenant-parameter function lets any
--      authenticated subscriber reach another tenant's rows. Prevents regression of the
--      cross-tenant remediation.
-- ADVISORY:
--   G5 default privileges that still auto-grant EXECUTE on NEW public functions to
--      anon / PUBLIC (the root cause — should be empty after the prevention migration
--      sec_hardening_secdef_grant_gate_and_default_privileges)
-- =====================================================================
DO $$
DECLARE
  fails text[] := ARRAY[]::text[];
  allow text[] := ARRAY['fn_submit_founding_application','fn_public_store_render'];
  d text; n int;
BEGIN
  -- G1 — anon must not execute SECDEF functions outside the allowlist
  SELECT string_agg(p.proname, ', ' ORDER BY p.proname) INTO d
  FROM pg_proc p JOIN pg_namespace ns ON ns.oid=p.pronamespace
  WHERE ns.nspname='public' AND p.prokind='f' AND p.prosecdef
    AND p.proname <> ALL(allow)
    AND has_function_privilege('anon', p.oid, 'EXECUTE');
  IF d IS NOT NULL THEN fails := fails || ('G1 anon-executable SECDEF outside allowlist: '||d); END IF;
  RAISE NOTICE 'G1 no-anon-SECDEF-outside-allowlist .... %', CASE WHEN d IS NULL THEN 'PASS' ELSE 'FAIL ['||d||']' END;

  -- G2 — selftests are server-only (service_role)
  SELECT string_agg(p.proname, ', ' ORDER BY p.proname) INTO d
  FROM pg_proc p JOIN pg_namespace ns ON ns.oid=p.pronamespace
  WHERE ns.nspname='public' AND p.prokind='f' AND p.proname ~ 'selftest'
    AND (has_function_privilege('anon',p.oid,'EXECUTE') OR has_function_privilege('authenticated',p.oid,'EXECUTE'));
  IF d IS NOT NULL THEN fails := fails || ('G2 client-executable selftest fns: '||d); END IF;
  RAISE NOTICE 'G2 selftests-server-only ............... %', CASE WHEN d IS NULL THEN 'PASS' ELSE 'FAIL ['||d||']' END;

  -- G3 — preserve the two authorized public entry points
  SELECT string_agg(a, ', ' ORDER BY a) INTO d
  FROM unnest(allow) a
  WHERE NOT EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace ns ON ns.oid=p.pronamespace
    WHERE ns.nspname='public' AND p.proname=a AND p.prosecdef
      AND has_function_privilege('anon',p.oid,'EXECUTE')
      AND has_function_privilege('authenticated',p.oid,'EXECUTE'));
  IF d IS NOT NULL THEN fails := fails || ('G3 public entry point(s) NOT anon+authenticated executable: '||d); END IF;
  RAISE NOTICE 'G3 public-entrypoints-preserved ........ %', CASE WHEN d IS NULL THEN 'PASS' ELSE 'FAIL ['||d||']' END;

  -- G4 — preserve service_role execute (server-side / edge functions)
  SELECT string_agg(p.proname, ', ' ORDER BY p.proname) INTO d
  FROM pg_proc p JOIN pg_namespace ns ON ns.oid=p.pronamespace
  WHERE ns.nspname='public' AND p.prokind='f' AND p.prosecdef
    AND NOT has_function_privilege('service_role',p.oid,'EXECUTE');
  IF d IS NOT NULL THEN fails := fails || ('G4 SECDEF fns missing service_role EXECUTE: '||d); END IF;
  RAISE NOTICE 'G4 service_role-execute-preserved ...... %', CASE WHEN d IS NULL THEN 'PASS' ELSE 'FAIL ['||d||']' END;

  -- G5 — ADVISORY: default privileges that still auto-grant anon/PUBLIC on new functions
  SELECT string_agg(coalesce(r.rolname,'(owner)')||' => '||dacl.defaclacl::text, ' | ') INTO d
  FROM pg_default_acl dacl
  LEFT JOIN pg_roles r ON r.oid=dacl.defaclrole
  LEFT JOIN pg_namespace ns ON ns.oid=dacl.defaclnamespace
  WHERE dacl.defaclobjtype='f' AND ns.nspname='public'
    AND (dacl.defaclacl::text ~ 'anon=X' OR dacl.defaclacl::text ~ '[,{]=X');
  RAISE NOTICE 'G5 default-privileges (advisory) ....... %',
    CASE WHEN d IS NULL THEN 'clean (no anon/PUBLIC auto-grant on new functions)' ELSE 'REVIEW ['||d||']' END;

  -- G6 — cross-tenant guard invariant (RES-3/4/5). Every authenticated-executable
  -- public SECURITY DEFINER function that accepts a CALLER-SUPPLIED tenant/owner/user
  -- uuid parameter (p_tenant / p_tenant_id / p_user_id / p_owner) MUST carry an
  -- authorization marker: the reusable guard public.fn_reject_cross_tenant(), OR a
  -- service_role gate (v_is_service / 'service_role'), OR a founder gate (fn_is_founder).
  -- Because SECURITY DEFINER bypasses RLS, such a function that trusts its tenant param
  -- unguarded lets any authenticated subscriber read/write another tenant's rows. This
  -- check prevents regression of the cross-tenant remediation (no new or altered
  -- migration may re-introduce an unguarded tenant-parameter SECDEF function).
  SELECT string_agg(p.proname, ', ' ORDER BY p.proname) INTO d
  FROM pg_proc p JOIN pg_namespace ns ON ns.oid=p.pronamespace
  WHERE ns.nspname='public' AND p.prokind='f' AND p.prosecdef
    AND has_function_privilege('authenticated', p.oid, 'EXECUTE')
    AND pg_get_function_identity_arguments(p.oid) ~ '(p_tenant_id|p_tenant|p_user_id|p_owner)\s+uuid'
    AND p.prosrc !~ 'fn_reject_cross_tenant'
    AND p.prosrc !~ 'fn_is_founder'
    AND p.prosrc !~* 'v_is_service'
    AND p.prosrc !~* '''service_role''';
  IF d IS NOT NULL THEN fails := fails || ('G6 tenant-parameter SECDEF without cross-tenant/service/founder guard: '||d); END IF;
  RAISE NOTICE 'G6 cross-tenant-guard-on-tenant-params .. %', CASE WHEN d IS NULL THEN 'PASS' ELSE 'FAIL ['||d||']' END;

  -- informational count
  SELECT count(*) INTO n
  FROM pg_proc p JOIN pg_namespace ns ON ns.oid=p.pronamespace
  WHERE ns.nspname='public' AND p.prokind='f' AND p.prosecdef AND has_function_privilege('anon',p.oid,'EXECUTE');
  RAISE NOTICE '   anon-executable SECDEF count = % (expected 2 — the public entry points)', n;

  -- informational: cross-tenant guard coverage (a large drop signals a regression)
  SELECT count(*) INTO n
  FROM pg_proc p JOIN pg_namespace ns ON ns.oid=p.pronamespace
  WHERE ns.nspname='public' AND p.prokind='f' AND p.prosrc ~ 'fn_reject_cross_tenant';
  RAISE NOTICE '   cross-tenant guard sites (fn_reject_cross_tenant) = % (expected >= 131)', n;

  IF array_length(fails,1) > 0 THEN
    RAISE EXCEPTION E'SECDEF GRANT GATE FAILED (% check(s)):\n  - %',
      array_length(fails,1), array_to_string(fails, E'\n  - ');
  END IF;
  RAISE NOTICE 'SECDEF GRANT GATE PASSED: all hard checks green';
END $$;
