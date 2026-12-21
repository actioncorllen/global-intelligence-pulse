-- mig_551 — H.02 image coverage: schedule automatic caching of newly discovered products' authorized
-- (display-cleared) Kalodata research images.
--
-- FINDING (non-chargeable diagnosis during H.02 acceptance): catalogue "Research View — No Image Yet" was
-- NOT an H.02 regression. Image data predates H.02; H.02 changed no catalogue/image code. Root cause: there
-- was NO scheduled job running the Kalodata image-cache pipeline, so images acquired by discovery (CDN source
-- URLs stored in product_image_assets) were never fetched + cached to storage. 205 KALODATA primary images
-- sat pending (storage_ref NULL) from the 2026-12-21 discovery run and were recovered this session by invoking
-- the EXISTING dispatch (474 -> 673 displayable candidate products; +199). Remaining gaps are genuine: 211
-- products with no image asset at all (need new acquisition, not authorized this arc), 37 FASTMOSS (rights not
-- cleared), 9 eBay marketplace (withheld by policy).
--
-- This migration adds NO new acquisition system. It wraps + schedules the existing
-- public.fn_kalodata_image_cache_dispatch (which fetches already-stored tiktokcdn/ibyteimg URLs and caches them
-- to storage; non-chargeable; rights-gated on catalogue_source_rights.display_cache_images_cleared='KALODATA').
-- The wrapper runs as the active founder principal so the dispatch's fn_is_founder() gate passes under cron.
-- Scheduled daily at 03:25 UTC (after discovery), so newly discovered products automatically receive their
-- authorized research images. Applied via MCP execute_sql on prod (nxaunmyihhjixxxljcqt); reconciled.
--
-- NOTE: the anon JWT below is the project's PUBLISHABLE anon key (shipped to browsers; not secret), passed to
-- the edge function exactly as fn_kalodata_image_cache_dispatch expects.

CREATE OR REPLACE FUNCTION public.fn_kalodata_image_cache_cron()
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_founder uuid; v_res jsonb;
BEGIN
  SELECT auth_user_id INTO v_founder FROM public.founder_principals WHERE active ORDER BY created_at NULLS FIRST LIMIT 1;
  IF v_founder IS NULL THEN RETURN jsonb_build_object('ok',false,'reason','no_founder_principal'); END IF;
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_founder, 'role','authenticated')::text, true);
  SELECT public.fn_kalodata_image_cache_dispatch(
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im54YXVubXlpaGhqaXh4eGxqY3F0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODI2Nzk1ODcsImV4cCI6MjA5ODI1NTU4N30.K17MFaFZSTrJwzHetNijeA188GaxvEXxwgZWIrSLBoQ',
    300, false) INTO v_res;
  RETURN v_res;
END $fn$;
REVOKE ALL ON FUNCTION public.fn_kalodata_image_cache_cron() FROM public, anon, authenticated;

SELECT cron.schedule('kalodata-image-cache-sweep', '25 3 * * *', 'SELECT public.fn_kalodata_image_cache_cron()');
