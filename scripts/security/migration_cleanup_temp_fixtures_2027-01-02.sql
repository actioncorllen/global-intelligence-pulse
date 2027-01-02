-- ============================================================================
-- E4: Remove remaining temporary test/probe fixtures (functions + tables).
-- Dependency-verified: none of these are referenced by cron jobs, triggers,
-- event triggers, other function bodies, inbound foreign keys, or views.
--
-- PRESERVED (legitimate rollback snapshots, NOT dropped):
--   _gold_rollback_20261115, _img_release_rollback_20261115,
--   _fastmoss_caseb_fn_rollback_20261116, _fastmoss_fn_rollback_20261116,
--   _fastmoss_identity_backfill_rollback_20261116
-- Idempotent (IF EXISTS).
-- ============================================================================

-- Temporary probe functions
DROP FUNCTION IF EXISTS public._stage_del_probe();
DROP FUNCTION IF EXISTS public.fn_ddl_channel_probe();
DROP FUNCTION IF EXISTS public.fn_strateloq_wchan_probe();
DROP FUNCTION IF EXISTS public.fn_be253_delisted_probe_check();

-- Temporary probe tables
DROP TABLE IF EXISTS public._ci_probe_fk;
DROP TABLE IF EXISTS public._ci_probe_nofk;
DROP TABLE IF EXISTS public._mig348_probe;
DROP TABLE IF EXISTS public._mig348_probe_a;
DROP TABLE IF EXISTS public._mig348_probe_b;
