-- =====================================================================
-- Prevention hardening v2 — SECURITY DEFINER anon/PUBLIC creation-time lockdown
-- Strateloq Technologies production (nxaunmyihhjixxxljcqt)
-- APPLIED 2027-01-02 as two migrations:
--   secdef_prevention_v2_source_fix_and_media_tenant_guard
--   secdef_creation_time_event_trigger_primary
-- This file is the faithful, re-runnable record of both.
--
-- WHY v2 (recurrence root cause, CONFIRMED empirically 2027-01-02):
--   After the 2027-01-01 gate, anon-executable SECDEF functions drifted from
--   2 back to 6. A controlled probe proved that DEFAULT PRIVILEGES edits are
--   INSUFFICIENT as the primary control in this managed environment:
--     * A brand-new postgres-owned SECDEF function STILL received `=X` (PUBLIC ->
--       anon) even though the postgres default ACL lists no PUBLIC — i.e. the
--       Supabase platform re-grants PUBLIC/anon on new objects.
--     * The `supabase_admin` default ACL still grants anon and CANNOT be altered
--       by the migration role (needs supabase_admin/superuser).
--   Therefore the PRIMARY mechanism must act at DDL time, not via default privileges.
--
-- DESIGN (defence in depth):
--   1. PRIMARY  — a DDL event trigger on CREATE/ALTER FUNCTION revokes anon/PUBLIC
--      synchronously AT CREATION from any non-allowlisted public SECDEF function.
--      This closes the between-check gap to zero. Fully exception-guarded so it can
--      never abort a migration.
--   2. SECONDARY — fn_secdef_grant_autolock() on an hourly pg_cron backstop.
--   3. TERTIARY  — the daily detection gate/selftest from 2027-01-01.
--
-- SAFETY: every layer only ever REVOKEs anon/PUBLIC (and authenticated on *selftest*).
--   It NEVER touches authenticated (except selftests) or service_role, so
--   subscriber/founder frontend RPCs and server/edge functionality are preserved.
--   The two authorized public entry points are allowlisted and never revoked.
--   Fail-closed: a new public function must be explicitly allowlisted to keep anon
--   access (secure default).
-- =====================================================================

-- ---------- 1. Re-assert default-privilege REVOKEs (best-effort, not primary) ----------
-- postgres role (persists, but does NOT by itself stop the platform re-grant — see header):
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

-- supabase_admin role (fails for lack of privilege; guarded so it does not abort the
-- migration. The event trigger + auto-lock enforce the invariant regardless of owner.
-- A founder/superuser may run this line from the dashboard SQL editor to remove the source):
DO $$
BEGIN
  EXECUTE 'ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM anon';
  EXECUTE 'ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC';
  RAISE NOTICE 'supabase_admin default privileges REVOKE: applied';
EXCEPTION WHEN others THEN
  RAISE NOTICE 'supabase_admin default privileges REVOKE: NOT applied (%). Event trigger + auto-lock still enforce the invariant; founder/superuser can apply this line from the dashboard SQL editor.', SQLERRM;
END $$;

-- ---------- 2. SECONDARY: auto-remediation function (fail-closed, logged) ----------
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
      v_errors := v_errors || jsonb_build_object('fn', r.proname, 'err', SQLERRM);
    END;
  END LOOP;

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

-- Run once now (resets any current drift to the allowlist) + schedule hourly:
SELECT public.fn_secdef_grant_autolock();
DO $$ BEGIN PERFORM cron.unschedule('secdef-grant-autolock-hourly'); EXCEPTION WHEN others THEN NULL; END $$;
SELECT cron.schedule('secdef-grant-autolock-hourly', '5 * * * *',
                     $cron$ SELECT public.fn_secdef_grant_autolock(); $cron$);

-- ---------- 3. PRIMARY: creation-time DDL event trigger ----------
-- Fires at the end of every CREATE/ALTER FUNCTION and revokes anon/PUBLIC from any
-- non-allowlisted public SECDEF function AT CREATION (and authenticated from selftests).
-- Fully exception-guarded (nested + outer) so a bug here can NEVER abort a migration.
CREATE OR REPLACE FUNCTION public.fn_secdef_grant_autolock_event()
RETURNS event_trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  r record;
  v_allow text[] := array['fn_public_store_render','fn_submit_founding_application'];
  v_is_selftest boolean;
BEGIN
  FOR r IN SELECT objid FROM pg_event_trigger_ddl_commands()
  LOOP
    BEGIN
      IF EXISTS (
        SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE p.oid = r.objid AND n.nspname = 'public' AND p.prokind = 'f' AND p.prosecdef
          AND p.proname <> ALL (v_allow)
          AND ( has_function_privilege('anon', p.oid, 'EXECUTE')
             OR has_function_privilege('public', p.oid, 'EXECUTE')
             OR (p.proname LIKE '%selftest%' AND has_function_privilege('authenticated', p.oid, 'EXECUTE')) )
      ) THEN
        EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM anon, PUBLIC', r.objid::regprocedure);
        SELECT (p.proname LIKE '%selftest%') INTO v_is_selftest FROM pg_proc p WHERE p.oid = r.objid;
        IF coalesce(v_is_selftest,false) THEN
          EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM authenticated', r.objid::regprocedure);
        END IF;
      END IF;
    EXCEPTION WHEN others THEN NULL;  -- never break DDL
    END;
  END LOOP;
EXCEPTION WHEN others THEN NULL;  -- absolute safety
END;
$$;

REVOKE EXECUTE ON FUNCTION public.fn_secdef_grant_autolock_event() FROM anon, PUBLIC, authenticated;

DROP EVENT TRIGGER IF EXISTS trg_secdef_grant_autolock;
CREATE EVENT TRIGGER trg_secdef_grant_autolock
  ON ddl_command_end
  WHEN TAG IN ('CREATE FUNCTION','ALTER FUNCTION')
  EXECUTE FUNCTION public.fn_secdef_grant_autolock_event();

-- ---------- 4. Tenant-exposure fix (req 6): fn_media_product_identity_preserved ----------
-- Adds a tenant guard so a JWT caller cannot probe another tenant's asset by UUID for a
-- PAL verdict/mode. service_role/internal callers (auth.uid() null) and shared (tenant_id
-- null) assets are unaffected. Preserves SECDEF + search_path='' + auth/svc grants (no anon).
CREATE OR REPLACE FUNCTION public.fn_media_product_identity_preserved(p_asset_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE m public.media_assets%rowtype; v_mode text; v_layer text; v_unsafe text[]; v_safe text[];
BEGIN
  SELECT * INTO m FROM public.media_assets WHERE id = p_asset_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('state','FAIL','reason','asset_not_found'); END IF;
  IF auth.uid() IS NOT NULL AND m.tenant_id IS NOT NULL AND m.tenant_id <> auth.uid() THEN
    RETURN jsonb_build_object('state','FAIL','reason','asset_not_found');
  END IF;
  v_mode := upper(coalesce(m.generation_mode, m.provenance->>'generation_mode',''));
  v_layer := m.provenance->>'product_layer_source';
  v_unsafe := ARRAY['IMAGE_EDIT_FROM_PRODUCT_ASSET','TEXT_TO_IMAGE','VIDEO_IMAGE_TO_VIDEO_REDRAW','FULL_FRAME_AI_REDRAW'];
  v_safe := ARRAY['REAL_PRODUCT_LAYER_COMPOSITE'];
  IF m.source_type IN ('SUPPLIER_AUTHORIZED') THEN
    RETURN jsonb_build_object('state','PASS','reason','authoritative_non_generated_source','mode',v_mode);
  END IF;
  IF v_mode = ANY(v_unsafe) THEN
    RETURN jsonb_build_object('state','FAIL','mode',v_mode,
      'reason','full_frame_ai_redraw_can_alter_product; product pixels are AI-generated, not authoritative Product Card pixels');
  ELSIF v_mode = ANY(v_safe) THEN
    IF v_layer IS NOT NULL THEN
      RETURN jsonb_build_object('state','PASS','mode',v_mode,'product_layer_source',v_layer,
        'reason','real_product_card_pixels_composited (human review still required for overall creative)');
    ELSE
      RETURN jsonb_build_object('state','REVIEW_REQUIRED','mode',v_mode,
        'reason','composite mode but product_layer_source not recorded');
    END IF;
  END IF;
  RETURN jsonb_build_object('state','REVIEW_REQUIRED','mode',v_mode,'reason','generation_mode_unclassified');
END;
$fn$;
