-- mig_606 (APPLIED + verified 2026-12-30, final regression): permanent founder-only aggregator that runs the
-- commerce/storefront/PAL/Shopify/multipage/compositor selftests and returns a consolidated green/red report. Each
-- selftest self-rolls-back its own fixtures; the aggregator adds a per-suite exception guard so one failure never aborts
-- the run, and normalizes heterogeneous result shapes (all_pass | ok | status='pass'+failures[] | pass/fail) so a green
-- suite is never mis-reported as failed. Verified: 13/13 suites green, 135 assertions (includes the mig_608 creative-pathway selftest). (Incorporates the mig_606b shape
-- normalization as the canonical deployed form.)
CREATE OR REPLACE FUNCTION public.fn_backend_regression_suite()
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE
  names text[] := ARRAY[
    'fn_asset_use_eligibility_selftest','fn_cj_image_rights_selftest','fn_pal_usage_context_selftest',
    'fn_storefront_runtime_selftest','fn_storefront_runtime_state_selftest','fn_storefront_publish_selftest',
    'fn_storefront_publish_lifecycle_selftest','fn_storefront_branding_selftest','fn_storefront_publish_ux_selftest',
    'fn_shopify_sync_selftest','fn_store_multipage_selftest','fn_ad_compositor_runtime_selftest','fn_ad_creative_pathway_selftest'];
  nm text; r jsonb; out jsonb := '[]'::jsonb; ap boolean; ps int; fl int; tot int;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  FOREACH nm IN ARRAY names LOOP
    BEGIN
      EXECUTE format('select public.%I()', nm) INTO r;
      ps := coalesce((r->>'passed')::int, (r->>'pass')::int, 0);
      fl := coalesce((r->>'failed')::int, (r->>'fail')::int,
                     CASE WHEN r ? 'failures' THEN jsonb_array_length(coalesce(r->'failures','[]'::jsonb)) END, 0);
      tot := coalesce((r->>'total')::int, ps+fl);
      ap := coalesce(
              (r->>'all_pass')::boolean,
              (r->>'ok')::boolean,
              CASE WHEN r->>'status'='pass' THEN true WHEN r->>'status' IN ('fail','error') THEN false END,
              CASE WHEN r ? 'failures' THEN (jsonb_array_length(coalesce(r->'failures','[]'::jsonb))=0) END,
              CASE WHEN fl=0 AND (ps>0 OR tot>0) THEN true END,
              false);
      out := out || jsonb_build_object('suite', nm, 'all_pass', ap, 'passed', ps, 'failed', fl, 'total', tot);
    EXCEPTION WHEN OTHERS THEN
      out := out || jsonb_build_object('suite', nm, 'all_pass', false, 'error', SQLERRM);
    END;
  END LOOP;
  RETURN jsonb_build_object('suite','backend_regression','generated_at', now(),
    'suites_total', jsonb_array_length(out),
    'suites_all_pass', (SELECT count(*) FROM jsonb_array_elements(out) x WHERE (x->>'all_pass')::boolean),
    'suites_failed', (SELECT count(*) FROM jsonb_array_elements(out) x WHERE NOT (x->>'all_pass')::boolean),
    'all_green', NOT EXISTS (SELECT 1 FROM jsonb_array_elements(out) x WHERE NOT (x->>'all_pass')::boolean),
    'total_assertions', (SELECT coalesce(sum((x->>'total')::int),0) FROM jsonb_array_elements(out) x),
    'results', out);
END; $fn$;
REVOKE ALL ON FUNCTION public.fn_backend_regression_suite() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_backend_regression_suite() TO authenticated;
