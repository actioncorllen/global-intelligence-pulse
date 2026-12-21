-- mig_550 — H.02 P0 regression safeguard: durably grant the subscriber fn_own_* wrappers to 'authenticated'
-- and reload the PostgREST schema cache.
--
-- During founder authenticated acceptance (2026-12-21 ~18:24 UTC) the product-detail drawer's intelligence
-- RPCs returned 401 / "permission denied for function fn_own_*" — consistent with a transient grant / schema
-- cache gap after a function recreation. This migration re-asserts EXECUTE for 'authenticated' on every
-- public.fn_own_* wrapper (idempotent; a no-op where already granted) and reloads the PostgREST schema cache.
--
-- NOTE: the PRIMARY P0 (Product Explorer cards stuck on loading / 504 timeouts on fn_ecommerce_product_intelligence)
-- is a FRONTEND fix (lazy-loading the drawer's intelligence sections so a product-open no longer fires ~11
-- concurrent expensive fn_own_* queries that saturate the connection pool). This SQL only closes the secondary
-- drawer-401 issue. Applied via MCP execute_sql on prod (nxaunmyihhjixxxljcqt); reconciled into schema_migrations.

DO $grant$
DECLARE r record;
BEGIN
  FOR r IN
    SELECT p.oid::regprocedure AS sig
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.proname LIKE 'fn_own_%'
  LOOP
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', r.sig);
  END LOOP;
END $grant$;

NOTIFY pgrst, 'reload schema';
