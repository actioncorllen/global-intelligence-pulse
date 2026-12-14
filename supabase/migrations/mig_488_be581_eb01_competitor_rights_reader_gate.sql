-- PREPARED_mig_488 — BE581 / EB.01 — Competitor-intelligence rights-enforcement reader gate.
-- STATUS: APPLIED to production (Strateloq Technologies, nxaunmyihhjixxxljcqt) 2026-12-14 on explicit
--         founder authorization ("Deploy mig_488"). Deploy verified: fn_eb01_competitor_rights_selftest
--         4/4 (net-zero); regression fn_product_competitor_evidence_selftest 6/6 (eBay excluded:
--         excluded_uncleared_offers=157; DataForSEO GB positive control OBSERVED 5 offers £33.99–£39.99
--         intact), fn_ecommerce_intelligence_contracts_selftest 6/6, fn_dataforseo_demand_sellers_selftest
--         12/12, fn_brightdata_integration_selftest 10/10, fn_pricesapi_canonical_integration_selftest 7/7;
--         live fn_pmc_summary: eBay-only product -> direct 0 / price UNKNOWN; BrightData product ->
--         direct 40 / VERY_HIGH (authorized evidence preserved). GOLD 11/22 unchanged.
--
-- ── Demonstrated defect (founder authenticated-workspace screenshots) ────────────────────────────
-- Restricted eBay marketplace observations were reaching subscriber-facing competitor intelligence.
-- Root cause is TWO subscriber-reachable readers that read public.product_market_competitors WITHOUT
-- the centralized source-rights gate that BE264 (mig_336) established for fn_product_competitor_evidence:
--
--   (1) fn_ecommerce_competitor_intelligence()  — the "competitor cards" reader. It returned per
--       product×country×kind×platform×match_class cards (match_label 'Exact product'/'Comparable
--       product', observed_offers, distinct_sellers, price_low/high, observable_ads) filtered only by
--       tenant + is_fixture=false — NO rights filter. eBay (EBAY_BROWSE, 2,016 rows) flowed straight
--       through. This matches the founder's sighting: "exact-product competitor observations", eBay
--       marketplace references, competitor cards across US/DE/FR/GB, unknown sellers/prices/offers.
--
--   (2) fn_pmc_summary(...) — the shared evaluation reader. It SELECTed ALL competitor rows (no rights
--       filter) into the array passed to fn_pmc_evaluate, which computes competitor counts, competition/
--       saturation level, local market price, advertising activity, opportunity gaps AND score_components.
--       fn_pod_evaluate() calls fn_pmc_summary live, so eBay also fed saturation_state, advertising_
--       headroom, opportunity_sweet_spot, the saturation hard-gate, the opportunity score and TEST/WATCH/
--       AVOID classification; fn_pmc_monday_block() derives its prices/competition/ads/gaps from it too.
--
-- Provenance (BE581 §2): these eBay rows are NOT synthetic test fixtures (is_fixture=false) and NOT
-- founder-only diagnostics (the readers above carry no role gate). They are REAL-BUT-RESTRICTED:
-- fn_assemble_real_product_market generates them from EBAY_BROWSE market_price_observations /
-- MARKETPLACE_ACTIVITY signals, labelled match_class='CLOSE_COMPARABLE' by TOKEN-OVERLAP
-- ("ebay_token_overlap_match", "close comparable, not exact-product"), some price points synthesized
-- from listing counts. The FE "Exact product"/"Comparable product" label is match_class — a heuristic,
-- NOT verified product identity. catalogue_source_rights has EBAY and EBAY_MARKETPLACE with
-- analyse_cleared=false AND display_cleared=false → not authorized for analysis or display.
--
-- ── Smallest safe correction (reuses the existing centralized architecture) ───────────────────────
-- Add the SAME fail-closed, rights-table-driven predicate already used by mig_336
-- (fn_product_competitor_evidence) and fn_pmc_monday_block's seller query to the WHERE of the two
-- ungated readers:
--     EXISTS (SELECT 1 FROM public.catalogue_source_rights r
--             WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%')
-- No new table, no new permission concept, no competitor-matching logic change, no backend ingestion
-- change. Raw rows stay in product_market_competitors for permitted internal/audit use (BE581 §3 —
-- preserve historical records; do not delete legitimate evidence). Authorized research sources are
-- preserved: DATAFORSEO(_SELLERS/_MERCHANT), CJ, BRIGHTDATA, PRICESAPI, KALODATA all have
-- analyse_cleared=true and continue to flow. Unauthorized/uncleared sources (EBAY, EBAY_MARKETPLACE,
-- META_AD_LIBRARY, TIKTOK, REDDIT, ALIEXPRESS, FASTMOSS) are excluded. Country/tenant isolation and
-- honest UNKNOWN (0 offers → "none observed") are unchanged.
--
-- Read-only production simulation of the predicate (no mutation) confirmed, 2026-12-14:
--   tenant-wide non-fixture: EBAY_BROWSE 2016 → 0; BRIGHTDATA_ECOMMERCE 120 → 120; PRICESAPI 20 → 20;
--   DATAFORSEO_SELLERS 18 → 18. eBay-only products (e453eed4, 77004cbb, 1fe5b267, d1e42001, …) → 0
--   cleared competitors (honest UNKNOWN); mixed products keep ONLY their cleared rows (no over-suppression).
--
-- ── Related finding deliberately NOT changed here (needs separate founder authorization) ──────────
-- fn_assemble_real_product_market also uses EBAY_BROWSE market_price_observations as the persisted
-- observed_market_price (PLATFORM_REPORTED) and as the 'marketplace_validation' subscore in
-- product_market_evaluations, which feed market score and the estimated-net profitability inputs.
-- Correcting that changes market-price provenance, economics and potentially opportunity DECISIONS for
-- many products, so it is GOLD-sensitive and out of scope for this smallest-safe reader gate. It is
-- reported as the next outstanding EB.01 requirement for a separate, explicitly authorized correction.
-- (No GOLD acceptance is changed by this migration; GOLD remains 11/22.)
-- ─────────────────────────────────────────────────────────────────────────────────────────────────

-- (1) Competitor-cards reader — add the rights gate (everything else identical to the live definition).
CREATE OR REPLACE FUNCTION public.fn_ecommerce_competitor_intelligence()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_uid uuid := auth.uid(); v_rows jsonb;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  SELECT coalesce(jsonb_agg(row ORDER BY (row->>'newest_observed_at') DESC NULLS LAST), '[]'::jsonb) INTO v_rows FROM (
    SELECT jsonb_build_object(
      'product_id', c.product_id, 'product_title', cp.title,
      'country_code', c.country_code, 'competitor_kind', c.competitor_kind,
      'platform', c.platform, 'match_class', c.match_class,
      'match_label', CASE c.match_class WHEN 'EXACT_PRODUCT' THEN 'Exact product'
                     WHEN 'CLOSE_COMPARABLE' THEN 'Comparable product' ELSE coalesce(c.match_class,'Unclassified') END,
      'currency', c.price_currency,
      'observed_offers', count(*),
      'distinct_sellers', CASE WHEN bool_and(c.competitor_identity IS NOT NULL) THEN count(DISTINCT c.competitor_identity) ELSE NULL END,
      'distinct_sellers_known', bool_and(c.competitor_identity IS NOT NULL),
      'price_low', min(c.price_original) FILTER (WHERE c.price_original IS NOT NULL),
      'price_high', max(c.price_original) FILTER (WHERE c.price_original IS NOT NULL),
      'price_currency', c.price_currency, 'price_source_class', max(c.price_source_class),
      'observable_ads_total', sum(coalesce(c.observable_ad_count,0)),
      'newest_observed_at', greatest(max(c.observed_at), max(c.price_observed_at)),
      'confidence', max(c.confidence), 'authority','REFERENCE_ONLY',
      'limitations', CASE WHEN bool_and(c.competitor_identity IS NOT NULL)
          THEN 'Distinct-seller count reflects distinct observed identities; offers are listings.'
          ELSE 'Distinct sellers UNKNOWN (identities not observed); offers are listings.' END
    ) AS row
    FROM public.product_market_competitors c
    LEFT JOIN public.commerce_products cp ON cp.id = c.product_id
    WHERE c.tenant_id = v_uid AND coalesce(c.is_fixture,false) = false
      -- BE581 EB.01: fail-closed source-rights gate (reuses mig_336 predicate). Only analyse-cleared
      -- providers may contribute to subscriber-facing competitor intelligence; eBay and other uncleared
      -- sources are excluded from display/analysis while raw rows remain retained for audit.
      AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                  WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%')
    GROUP BY c.product_id, cp.title, c.country_code, c.competitor_kind, c.platform, c.match_class, c.price_currency
  ) z;
  RETURN jsonb_build_object('status','ok','count', jsonb_array_length(v_rows), 'competitors', v_rows,
    'source_contract','product_market_competitors',
    'invariants', jsonb_build_object('verbatim_seller_list_withheld',true,'offers_not_equated_to_sellers',true,
      'reference_only',true,'restricted_sources_excluded',true),
    'contract','pulse_ecommerce_competitor_intelligence_v2_aggregated');
END; $function$;

-- (2) Shared evaluation reader — add the rights gate at the single point raw rows are read before
--     fn_pmc_evaluate. This cleans fn_pmc_summary itself, fn_pmc_monday_block (derives from it), and
--     fn_pod_evaluate's saturation/sweet-spot/headroom/gate and opportunity score. is_fixture is NOT
--     filtered here (unchanged behaviour) so cleared-source selftest fixtures continue to flow.
CREATE OR REPLACE FUNCTION public.fn_pmc_summary(p_tenant uuid, p_product uuid, p_country text, p_market_currency text DEFAULT 'EUR'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE arr jsonb; v_uid uuid := auth.uid(); v_tenant uuid;
BEGIN
  IF v_uid IS NOT NULL AND p_tenant IS DISTINCT FROM v_uid THEN
    RETURN jsonb_build_object('status','cross_tenant_rejected','contract','pulse_product_market_competitor_v1');
  END IF;
  v_tenant := coalesce(v_uid, p_tenant);

  SELECT coalesce(jsonb_agg(jsonb_build_object(
      'competitor_kind', c.competitor_kind, 'competitor_identity', c.competitor_identity,
      'competitor_ref', c.competitor_ref, 'platform', c.platform, 'match_class', c.match_class,
      'match_confidence', c.match_confidence,
      'price', jsonb_build_object('amount', c.price_original, 'currency', c.price_currency,
               'source_class', c.price_source_class, 'country', c.country_code),
      'observable_ad_count', c.observable_ad_count, 'creative_pattern', c.creative_pattern,
      'offer_pattern', c.offer_pattern, 'cta_pattern', c.cta_pattern, 'evidence_class', c.evidence_class)), '[]'::jsonb)
    INTO arr
  FROM public.product_market_competitors c
  WHERE c.tenant_id = v_tenant AND c.product_id = p_product AND c.country_code = p_country
    -- BE581 EB.01: fail-closed source-rights gate (reuses mig_336 predicate). Only analyse-cleared
    -- providers contribute to counts / competition / market price / advertising / opportunity gaps /
    -- score_components; uncleared sources (e.g. eBay) are excluded. Raw rows remain retained for audit.
    AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%');

  RETURN public.fn_pmc_evaluate(v_tenant, p_product, p_country, p_market_currency, arr, NULL, '{}'::jsonb, false, false);
END; $function$;

-- (3) Net-zero regression selftest. Seeds one cleared (DATAFORSEO_SELLERS) and one uncleared
--     (EBAY_BROWSE) CLOSE_COMPARABLE observation for a synthetic country 'ZZ' on an existing product,
--     then asserts the gate excludes eBay from both readers while retaining the cleared row, and that
--     both raw rows still exist during the test (retention). All seeded rows are rolled back via a
--     subtransaction, so the function is net-zero (no persisted data change).
CREATE OR REPLACE FUNCTION public.fn_eb01_competitor_rights_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_tenant uuid; v_product uuid; v_c text := 'ZZ';
  v_summary jsonb; v_direct int; v_sample int;
  v_cards_cleared int; v_raw_during int;
  pass_summary_excludes_ebay boolean; pass_authorized_retained boolean;
  pass_cards_excludes_ebay boolean; pass_raw_retained boolean;
  checks jsonb := '[]'::jsonb; n_pass int := 0; n_total int := 0;
BEGIN
  SELECT tenant_id, product_id INTO v_tenant, v_product
  FROM public.product_market_competitors WHERE source='EBAY_BROWSE' LIMIT 1;
  IF v_tenant IS NULL THEN
    RETURN jsonb_build_object('status','skipped','reason','no_seed_anchor_row','contract','pulse_eb01_competitor_rights_selftest_v1');
  END IF;

  BEGIN  -- subtransaction: seed, assert, then force rollback
    INSERT INTO public.product_market_competitors
      (tenant_id, product_id, country_code, competitor_kind, competitor_identity, match_class,
       platform, price_original, price_currency, price_source_class, source, evidence_class,
       observed_at, confidence, is_fixture)
    VALUES
      (v_tenant, v_product, v_c, 'MARKETPLACE_SELLER', 'eb01_cleared_seller', 'CLOSE_COMPARABLE',
       'GOOGLE_SHOPPING', 42.00, 'EUR', 'OBSERVED', 'DATAFORSEO_SELLERS', 'OBSERVED', now(), 'MEDIUM', false),
      (v_tenant, v_product, v_c, 'MARKETPLACE_LISTING', NULL, 'CLOSE_COMPARABLE',
       'EBAY', 99.00, 'EUR', 'OBSERVED', 'EBAY_BROWSE', 'OBSERVED', now(), 'MEDIUM', false);

    -- fn_pmc_summary (callable with p_tenant since auth.uid() is NULL in this session)
    v_summary := public.fn_pmc_summary(v_tenant, v_product, v_c, 'EUR');
    v_direct  := coalesce((v_summary->'competitor_counts'->>'direct')::int, -1);
    v_sample  := coalesce((v_summary->'market_price'->>'sample')::int, -1);

    -- cards reader gated WHERE, replicated (fn_ecommerce_competitor_intelligence needs auth.uid())
    SELECT count(*) INTO v_cards_cleared
    FROM public.product_market_competitors c
    WHERE c.tenant_id=v_tenant AND c.product_id=v_product AND c.country_code=v_c
      AND coalesce(c.is_fixture,false)=false
      AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                  WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%');

    SELECT count(*) INTO v_raw_during
    FROM public.product_market_competitors
    WHERE tenant_id=v_tenant AND product_id=v_product AND country_code=v_c;

    RAISE EXCEPTION 'EB01_SELFTEST_ROLLBACK';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'EB01_SELFTEST_ROLLBACK' THEN RAISE; END IF;
  END;

  pass_summary_excludes_ebay := (v_direct = 1);      -- only the cleared DataForSEO row counts as direct
  pass_authorized_retained   := (v_sample = 1);      -- cleared price contributes; eBay 99.00 excluded
  pass_cards_excludes_ebay   := (v_cards_cleared = 1);
  pass_raw_retained          := (v_raw_during = 2);  -- both raw rows present during test (audit retention)

  checks := jsonb_build_array(
    jsonb_build_object('check','pmc_summary_direct_excludes_ebay','pass',pass_summary_excludes_ebay,'observed',v_direct,'expected',1),
    jsonb_build_object('check','pmc_summary_price_sample_authorized_only','pass',pass_authorized_retained,'observed',v_sample,'expected',1),
    jsonb_build_object('check','cards_reader_gate_excludes_ebay','pass',pass_cards_excludes_ebay,'observed',v_cards_cleared,'expected',1),
    jsonb_build_object('check','raw_rows_retained_for_audit','pass',pass_raw_retained,'observed',v_raw_during,'expected',2));
  SELECT count(*) FILTER (WHERE (e->>'pass')::boolean), count(*) INTO n_pass, n_total
  FROM jsonb_array_elements(checks) e;

  RETURN jsonb_build_object('status', CASE WHEN n_pass=n_total THEN 'ok' ELSE 'fail' END,
    'passed', n_pass, 'total', n_total, 'checks', checks,
    'net_zero', true, 'contract','pulse_eb01_competitor_rights_selftest_v1');
END; $function$;
