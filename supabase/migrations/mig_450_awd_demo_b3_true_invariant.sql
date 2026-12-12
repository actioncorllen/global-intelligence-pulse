-- mig_450 — AWD.01 §6: correct the brittle demo-render B3 assertion to the TRUE invariant.
-- Applied to prod via Supabase MCP as migration "awd01_demo_b3_true_invariant" (2026-12-12).
-- Evidence showed B3 is NOT a country-isolation defect (B6 DE-unchanged + B7 tenant-isolation pass; the
-- synthetic ingest returns a candidate BATCH with projected=N). The '+1' expectation wrongly assumed a
-- single-product ingest. Corrected to assert US delta == projected count (stricter; DE isolation still
-- guarded by B6). Server-side surgical replace; no product/engine change.
DO $mig$
DECLARE v_src text; v_new text;
BEGIN
  SELECT pg_get_functiondef(p.oid) INTO v_src FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='fn_demo_product_discovery_render_selftest';
  IF v_src IS NULL THEN RAISE EXCEPTION 'demo selftest not found'; END IF;
  v_new := replace(v_src,
    $old$B3_US_increments_by_one_in_UI_rpc','pass',((v_us_after->>'total_products_in_market')::int = v_us_base + 1)$old$,
    $new$B3_US_increments_by_projected_count_UI_rpc','pass',((v_us_after->>'total_products_in_market')::int = v_us_base + (v_proj->>'projected')::int)$new$);
  IF v_new = v_src THEN RAISE EXCEPTION 'B3 assertion substring not found — aborting'; END IF;
  EXECUTE v_new;
END
$mig$;
