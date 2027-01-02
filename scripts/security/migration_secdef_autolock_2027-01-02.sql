-- =====================================================================
-- Prevention hardening v2 — SECURITY DEFINER anon/PUBLIC grant auto-lock
-- Strateloq Technologies production (nxaunmyihhjixxxljcqt)
-- Prepared: 2027-01-02. Apply via apply_migration (needs MCP write approval).
--
-- WHY v2 (recurrence root cause, observed 2027-01-02):
--   After the 2027-01-01 gate, anon-executable SECDEF functions drifted from
--   2 back to 6 (the 4 new fn_pia_sourcing_* functions). Diagnosis:
--     1. The `supabase_admin` DEFAULT PRIVILEGES entry STILL grants EXECUTE to
--        anon on new functions (the 2027-01-01 REVOKE took effect for the
--        `postgres` role but not for `supabase_admin` — altering supabase_admin's
--        defaults needs supabase_admin/superuser rights the migration role lacks).
--     2. New functions also inherit the SQL built-in `GRANT EXECUTE ... TO PUBLIC`
--        default, of which anon is a member — so even postgres-owned functions can
--        re-acquire anon access via PUBLIC.
--   Detection-only (the daily selftest) therefore lets drift accumulate between
--   runs. This migration adds a fail-closed AUTO-REMEDIATION layer so the invariant
--   holds continuously, plus re-asserts the default-privilege REVOKEs best-effort.
--
-- SAFETY: only ever REVOKEs anon/PUBLIC (and authenticated on *selftest*). It NEVER
--   touches authenticated (except selftests) or service_role, so subscriber/founder
--   frontend RPCs and server/edge functionality are preserved. The two authorized
--   public entry points are allowlisted and never revoked. Fail-closed: a new public
--   function must be explicitly allowlisted to keep anon access (secure default).
-- =====================================================================

-- ---------- 1. Re-assert default-privilege REVOKEs (best-effort) ----------
-- postgres role (this normally succeeds):
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

-- supabase_admin role (may fail for lack of privilege; guarded so it does not abort
-- the migration — if it raises, the auto-lock layer below still enforces the invariant):
DO $$
BEGIN
  EXECUTE 'ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM anon';
  EXECUTE 'ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC';
  RAISE NOTICE 'supabase_admin default privileges REVOKE: applied';
EXCEPTION WHEN insufficient_privilege OR others THEN
  RAISE NOTICE 'supabase_admin default privileges REVOKE: NOT applied (%). Auto-lock below still enforces the invariant; founder/superuser can apply this line from the dashboard SQL editor.', SQLERRM;
END $$;

-- ---------- 2. Auto-remediation function (fail-closed, logged) ----------
CREATE OR REPLACE FUNCTION public.fn_secdef_grant_autolock()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_allow text[] := array['fn_public_store_render','fn_submit_founding_application'];
  r record;
  v_revoked jsonb := '[]'::jsonb;
  v_errors  jsonb := '[]'::jsonb;
BEGIN
  FOR r IN
    SELECT p.oid, p.proname,
           pg_get_function_identity_arguments(p.oid) AS args,
           (p.proname LIKE '%selftest%') AS is_selftest
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.prokind = 'f' AND p.prosecdef
      AND p.proname <> ALL (v_allow)
      AND (
           has_function_privilege('anon', p.oid, 'EXECUTE')
        OR has_function_privilege('public', p.oid, 'EXECUTE')
        OR (p.proname LIKE '%selftest%' AND has_function_privilege('authenticated', p.oid, 'EXECUTE'))
      )
  LOOP
    BEGIN
      EXECUTE format('REVOKE EXECUTE ON FUNCTION public.%I(%s) FROM anon, PUBLIC', r.proname, r.args);
      IF r.is_selftest THEN
        EXECUTE format('REVOKE EXECUTE ON FUNCTION public.%I(%s) FROM authenticated', r.proname, r.args);
      END IF;
      v_revoked := v_revoked || to_jsonb(r.proname);
    EXCEPTION WHEN others THEN
      -- e.g. function owned by a role this function's owner cannot revoke on
      v_errors := v_errors || jsonb_build_object('fn', r.proname, 'err', SQLERRM);
    END;
  END LOOP;

  -- best-effort audit (never blocks remediation)
  BEGIN
    INSERT INTO public.security_gate_log(ok, report)
    VALUES (jsonb_array_length(v_errors) = 0,
            jsonb_build_object('check','secdef_grant_autolock',
                               'revoked', v_revoked,
                               'revoked_count', jsonb_array_length(v_revoked),
                               'errors', v_errors,
                               'at', now()));
  EXCEPTION WHEN others THEN NULL;
  END;

  RETURN jsonb_build_object('ok', jsonb_array_length(v_errors) = 0,
                            'revoked', v_revoked,
                            'errors', v_errors);
END;
$$;

REVOKE EXECUTE ON FUNCTION public.fn_secdef_grant_autolock() FROM anon, PUBLIC, authenticated;
GRANT  EXECUTE ON FUNCTION public.fn_secdef_grant_autolock() TO service_role;

-- ---------- 3. Run once now (resets any current drift to the allowlist) ----------
SELECT public.fn_secdef_grant_autolock();

-- ---------- 4. Schedule hourly auto-lock via pg_cron ----------
-- (detection selftest already runs daily; auto-lock runs hourly so drift introduced
--  by a feature migration is closed within the hour rather than within a day.)
DO $$
BEGIN
  PERFORM cron.unschedule('secdef-grant-autolock-hourly');
EXCEPTION WHEN others THEN NULL;
END $$;
SELECT cron.schedule('secdef-grant-autolock-hourly', '5 * * * *',
                     $cron$ SELECT public.fn_secdef_grant_autolock(); $cron$);
