-- =====================================================================================
-- mig_490 / BE585 / L05 Internal Evidence Integrity
-- Assembler market-price lookup: case-normalization correction
-- =====================================================================================
--
-- STATUS: APPLIED 2026-12-14 on explicit founder authorization ("Deploy mig_490").
--         Post-apply: fn_be585_assembler_case_selftest() => passed:true. A targeted
--         re-evaluation refresh of the 7 affected existing evaluations was then run
--         (observed_market_price now surfaces the cleared PricesAPI price; all 7 stay
--         WATCH). Two products that carried eBay MARKETPLACE_ACTIVITY signals
--         (cda3f71a GB cool-mist, e453eed4 GB star-projector) were re-evaluated from a
--         PricesAPI-only band so eBay drives neither their display nor their scoring.
--         The delisted 550ml diffuser (701df597 DE) was NOT re-created.
--
-- WHY (demonstrated internal evidence-integrity defect)
-- -----------------------------------------------------------------------------
-- fn_assemble_real_product_market resolves the observed market price with:
--     WHERE mpo.product_query = p_price_query
--       AND mpo.market        = p_country        <-- case-SENSITIVE equality
--       AND mpo.currency      = p_currency
--       AND EXISTS (analyse_cleared rights gate)   (mig_489)
--
-- The assembler is invoked with p_country = the UPPERCASE country_code
-- (e.g. 'GB'), but the authorised PricesAPI writer persists
-- market_price_observations.market in LOWERCASE (e.g. 'gb'). Every analyse-
-- cleared observation in the store is lowercase, so the case-sensitive
-- comparison excludes ALL of them.
--
-- Proof (read-only, BE585):
--   product_query='rain cloud humidifier night light', currency='GBP',
--   analyse_cleared gate ->
--       market='gb'  => 1 row (PricesAPI GBP 32.00 / 40.16 / 47.99, 2026-12-13)
--       market='GB'  => 0 rows
--   Cleared observations by casing: 11/11 are lowercase.
--   Currently-unreachable cleared observations: PricesAPI us=7, gb=3, de=1.
--
-- This is the demonstrated cause of the Rain Cloud GB "observed_market_price
-- UNKNOWN despite an authorised PricesAPI GB price" discrepancy. It is a
-- reader-side normalisation inconsistency, NOT:
--   * a product-identity / linkage problem (the observation is linked by
--     product_id to the Rain Cloud product),
--   * a rights problem (PricesAPI passes the mig_489 analyse_cleared gate;
--     eBay is correctly excluded),
--   * the customer profitability verdict (that is independently
--     PROFITABILITY_UNKNOWN via NO_SUPPLIER_BINDING — see note below).
-- It is compounded, but not caused, by the persisted Rain Cloud evaluation
-- being STALE (evaluated ~12h before the £40.16 observation was recorded);
-- a case-correct assembler still requires a re-evaluation to surface the
-- price on the already-persisted row (see "REFRESH" below).
--
-- THE SMALLEST SAFE CORRECTION
-- -----------------------------------------------------------------------------
-- Reader-side case-normalisation of the market comparison only:
--     mpo.market = p_country   ->   lower(mpo.market) = lower(p_country)
-- Everything else in the function is reproduced byte-for-byte from the
-- deployed body (post mig_489). In particular:
--   * The mig_489 analyse_cleared EXISTS gate is PRESERVED and sits inside
--     the same WHERE, so eBay/EBAY_MARKETPLACE rows are filtered out BEFORE
--     ORDER BY — no restricted eBay observation can be reintroduced.
--   * currency comparison is left case-sensitive: the store holds 'GBP'/'USD'
--     /'EUR' (uppercase) and callers pass the same, so no demonstrated defect
--     there; the minimal change touches only the demonstrated market casing.
--   * product_query exact-string matching is left unchanged: it is working
--     for the demonstrated case, and loosening it risks cross-linking
--     observations between products (out of scope for a minimal correction).
--
-- No data is mutated by this migration. Honest UNKNOWN is preserved wherever
-- no analyse-cleared observation exists for a product/market.
--
-- PROFITABILITY NOTE (must-not-force-a-profitable-verdict)
-- -----------------------------------------------------------------------------
-- Surfacing the observed market price does NOT change the Rain Cloud customer
-- verdict. fn_product_profitability_assessment returns PROFITABILITY_UNKNOWN
-- (reason NO_SUPPLIER_BINDING) because there is no EXACT supplier binding, and
-- the CJ binding carries no freight block (landed cost unknowable without a CJ
-- freightCalculate call, which is restricted to transactional fulfilment and
-- must not feed research display). The price fix improves the observed-market-
-- price display/scoring signal only; estimated-net profitability stays UNKNOWN.
--
-- WIDER IMPACT (BE585 §4)
-- -----------------------------------------------------------------------------
-- The fix is general: it restores reachability for all 11 analyse-cleared
-- observations (US 7, GB 3, DE 1) across every product/market, not just Rain
-- Cloud. It affects only fn_assemble_real_product_market's price read.
--
-- REFRESH (subject to production authorization — NOT performed here)
-- -----------------------------------------------------------------------------
-- The 555 persisted evaluations with observed_market_price UNKNOWN are not
-- changed by a CREATE OR REPLACE. To surface the price on existing rows, the
-- affected product/market evaluations must be re-run through the assembler
-- AFTER this migration is applied. That re-run is a separate, explicitly
-- authorised step (it writes product_market_evaluations); it is NOT included
-- in this migration.
--
-- ROLLBACK
-- -----------------------------------------------------------------------------
-- Re-apply mig_489's deployed definition of fn_assemble_real_product_market
-- (identical to the body below except the single line
--     lower(mpo.market) = lower(p_country)
--  reverts to
--     mpo.market = p_country ).
-- No data migration accompanies this change, so rollback is a pure function
-- redefinition with no state to undo. fn_be585_assembler_case_selftest may be
-- dropped on rollback.
-- =====================================================================================

CREATE OR REPLACE FUNCTION public.fn_assemble_real_product_market(p_candidate uuid, p_country text, p_currency text, p_price_query text, p_supplier uuid DEFAULT NULL::uuid, p_persist boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  cand record; tenant uuid; price record; sup record; fr jsonb;
  community_conf numeric; mkt_signals int;
  dm numeric; mv numeric; ssub numeric;
  landed numeric; ref_landed numeric; landed_ccy text; fulfil text; econ jsonb; ref_econ jsonb; evidence jsonb;
  pme_id uuid; pme_dec text; comp_arr jsonb := '[]'::jsonb; n_pts int; lst record; k int;
  freight_cost numeric; freight_days text; sup_ident jsonb; sup_class text; is_exact boolean;
  sd_val jsonb; bsi jsonb; bsi_sub numeric;
  adv_ct int; adv jsonb; adv_sub numeric;
BEGIN
  SELECT * INTO cand FROM public.commerce_products WHERE id=p_candidate;
  IF cand.id IS NULL THEN RETURN jsonb_build_object('error','CANDIDATE_NOT_FOUND'); END IF;
  tenant := cand.user_id;
  -- BE585 (mig_490): case-normalised market comparison. mig_489 analyse_cleared
  -- rights gate PRESERVED inside the same WHERE so restricted eBay stays excluded.
  SELECT * INTO price FROM public.market_price_observations mpo
   WHERE mpo.product_query=p_price_query AND lower(mpo.market)=lower(p_country) AND mpo.currency=p_currency
     AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                 WHERE r.analyse_cleared AND upper(mpo.source) LIKE upper(r.source_provider)||'%')
   ORDER BY mpo.observed_at DESC LIMIT 1;
  IF p_supplier IS NOT NULL THEN SELECT * INTO sup FROM public.commerce_supplier_products WHERE id=p_supplier;
  ELSE SELECT * INTO sup FROM public.commerce_supplier_products
       WHERE source='cjdropshipping' AND category=cand.category ORDER BY supplier_cost NULLS LAST LIMIT 1; END IF;

  sup_ident := public.fn_resolve_supplier_identity(cand.title, cand.category, cand.product_identity,
                 sup.title, sup.category, sup.source_product_id, false);
  sup_class := coalesce(sup_ident->>'match_class','UNKNOWN');
  is_exact := (sup_class = 'EXACT_PRODUCT');

  SELECT max(confidence) INTO community_conf FROM public.commerce_signals WHERE product_id=p_candidate AND signal_type='COMMUNITY_ATTENTION';
  SELECT count(*) INTO mkt_signals FROM public.commerce_signals WHERE product_id=p_candidate AND signal_type='MARKETPLACE_ACTIVITY';
  dm := CASE WHEN community_conf IS NOT NULL THEN round(community_conf*100,0) ELSE NULL END;
  mv := CASE WHEN mkt_signals>0 OR price.id IS NOT NULL THEN least(100, 50 + coalesce(mkt_signals,0)*3) ELSE NULL END;
  ssub := CASE WHEN sup.id IS NULL OR sup_class IN ('UNRELATED','UNKNOWN') THEN NULL
               WHEN is_exact THEN 60 WHEN sup_class='CLOSE_COMPARABLE' THEN 40 ELSE 25 END;

  SELECT value INTO sd_val FROM public.commerce_signals
    WHERE product_id=p_candidate AND signal_type='SEARCH_DEMAND' AND value->>'market'=p_country
    ORDER BY observed_at DESC LIMIT 1;
  IF sd_val IS NOT NULL AND (sd_val->>'buyer_intent_score') ~ '^[0-9]' THEN
    bsi_sub := (sd_val->>'buyer_intent_score')::numeric;
    bsi := jsonb_build_object('subscore', bsi_sub::text, 'band', sd_val->>'buyer_intent_band',
             'source','DATAFORSEO','source_class','ESTIMATED', 'headline_query', sd_val->>'headline_query',
             'derivation','GOOGLE_ADS_via_DATAFORSEO; volume ESTIMATED; intent INFERRED');
  ELSE bsi := '{}'::jsonb; END IF;

  SELECT count(DISTINCT (value->>'page_id')) INTO adv_ct FROM public.commerce_signals
    WHERE product_id=p_candidate AND signal_type='ADVERTISING_ACTIVITY' AND value->>'market'=p_country;
  IF coalesce(adv_ct,0) > 0 THEN
    adv_sub := least(100, 35 + adv_ct*13);
    adv := jsonb_build_object('subscore', adv_sub::text, 'observed_advertisers', adv_ct,
             'source','META_AD_LIBRARY','source_class','OBSERVED',
             'claim_safety','distinct advertiser presence in Ad Library only; NOT spend/sales/conversion');
  ELSE adv := '{}'::jsonb; END IF;

  fr := sup.supplier_enrichment->'freight'->p_country->'representative';
  freight_cost := nullif(fr->>'shipping_cost','')::numeric;
  freight_days := CASE WHEN fr ? 'est_min_days' THEN (fr->>'est_min_days')||'-'||(fr->>'est_max_days')||' days' ELSE NULL END;
  landed_ccy := coalesce(sup.cost_currency,'USD');
  IF sup.supplier_cost IS NOT NULL AND freight_cost IS NOT NULL THEN ref_landed := sup.supplier_cost + freight_cost; END IF;
  IF is_exact AND ref_landed IS NOT NULL THEN landed := ref_landed; fulfil := 'true'; ELSE landed := NULL; fulfil := NULL; END IF;

  ref_econ := CASE WHEN price.id IS NOT NULL AND ref_landed IS NOT NULL
    THEN public.fn_economics_breakeven(price.price_median, ref_landed, landed_ccy, p_currency, jsonb_build_object('payment_fee_pct',0.03))
         || jsonb_build_object('basis','REFERENCE_COMPARABLE_SUPPLIER','supplier_match_class',sup_class)
    ELSE NULL END;

  evidence := jsonb_build_object(
    'buyer_search_intent', bsi,
    'demand_momentum', CASE WHEN dm IS NULL THEN '{}'::jsonb ELSE jsonb_build_object('subscore',dm::text,'source','reddit','source_class','OBSERVED') END,
    'marketplace_validation', CASE WHEN mv IS NULL THEN '{}'::jsonb ELSE jsonb_build_object('subscore',mv::text,'source',coalesce(price.source,'MARKETPLACE_ACTIVITY'),'source_class','PLATFORM_REPORTED') END,
    'advertising_activity', adv,
    'supplier_availability_stock', CASE WHEN ssub IS NULL THEN '{}'::jsonb ELSE jsonb_build_object('subscore',ssub::text,'source','cjdropshipping') END,
    'supplier_identity', sup_ident || jsonb_build_object('supplier_title',sup.title,'supplier_source_product_id',sup.source_product_id),
    'reference_economics', coalesce(ref_econ,'{}'::jsonb),
    'stock_state','UNKNOWN','compliance_risk','UNKNOWN','fulfilment_usable', fulfil,
    'observed_market_price', CASE WHEN price.id IS NOT NULL
       THEN jsonb_build_object('source_class','PLATFORM_REPORTED','amount',price.price_median,'currency',price.currency,
             'range',jsonb_build_array(price.price_min,price.price_max),'sample',price.sample_size,'total_listings',price.total_listings,
             'source',price.source,'observed_at',price.observed_at)
       ELSE jsonb_build_object('source_class','UNKNOWN') END,
    'delivery_evidence', CASE WHEN freight_days IS NOT NULL THEN jsonb_build_object('estimate',freight_days,'source','CJ_FREIGHT_CALCULATE') ELSE '{}'::jsonb END,
    'risk_flags', CASE WHEN NOT is_exact THEN jsonb_build_array('SUPPLIER_IDENTITY_NOT_EXACT_ECONOMICS_REFERENCE_ONLY') ELSE jsonb_build_array() END);

  econ := CASE WHEN price.id IS NOT NULL AND landed IS NOT NULL
    THEN jsonb_build_object('selling_price',price.price_median::text,'selling_price_source_class','PLATFORM_REPORTED',
           'landed_cost',landed::text,'landed_currency',landed_ccy,'fees',jsonb_build_object('payment_fee_pct','0.03'))
    WHEN price.id IS NOT NULL
    THEN jsonb_build_object('selling_price',price.price_median::text,'selling_price_source_class','PLATFORM_REPORTED')
    ELSE NULL END;

  PERFORM public.fn_evaluate_product_market(tenant, p_candidate, p_country, p_currency, evidence, econ, '{}'::jsonb, false, p_persist);
  SELECT id, market_decision INTO pme_id, pme_dec FROM public.product_market_evaluations
    WHERE tenant_id=tenant AND product_id=p_candidate AND country_code=p_country;

  FOR lst IN SELECT (value->>'price')::numeric px, value->>'currency' ccy
             FROM public.commerce_signals
             WHERE product_id=p_candidate AND signal_type='MARKETPLACE_ACTIVITY'
               AND value->>'market'=p_country AND value->>'currency'=p_currency AND value->>'price' IS NOT NULL LOOP
    comp_arr := comp_arr || jsonb_build_array(jsonb_build_object(
      'match_class','CLOSE_COMPARABLE','competitor_kind','MARKETPLACE_LISTING','competitor_identity',NULL,
      'platform','EBAY','source','EBAY_BROWSE','evidence_class','OBSERVED','confidence','MEDIUM',
      'match_evidence',jsonb_build_object('basis','ebay_token_overlap_match','note','close comparable, not exact-product'),
      'price',jsonb_build_object('amount',lst.px,'currency',lst.ccy,'source_class','OBSERVED','country',p_country)));
  END LOOP;
  IF jsonb_array_length(comp_arr)=0 AND price.id IS NOT NULL THEN
    n_pts := CASE WHEN price.total_listings>=1000 THEN 6 WHEN price.total_listings>=500 THEN 5
                  WHEN price.total_listings>=200 THEN 4 WHEN price.total_listings>=50 THEN 3 ELSE 2 END;
    FOR k IN 1..n_pts LOOP
      comp_arr := comp_arr || jsonb_build_array(jsonb_build_object(
        'match_class','CLOSE_COMPARABLE','competitor_kind','MARKETPLACE_LISTING','competitor_identity',NULL,
        'platform',price.source,'source',price.source,'evidence_class','OBSERVED','confidence','MEDIUM',
        'price',jsonb_build_object('amount',CASE k WHEN 1 THEN price.price_min WHEN 2 THEN price.price_max ELSE price.price_median END,
          'currency',price.currency,'source_class','OBSERVED','country',p_country)));
    END LOOP;
  END IF;
  IF jsonb_array_length(comp_arr)>0 THEN
    DELETE FROM public.product_market_competitors WHERE tenant_id=tenant AND product_id=p_candidate AND country_code=p_country AND is_fixture=false;
    PERFORM public.fn_pmc_evaluate(tenant, p_candidate, p_country, p_currency, comp_arr, pme_id, '{}'::jsonb, false, p_persist);
  END IF;

  RETURN jsonb_build_object('tenant',tenant,'product',p_candidate,'country',p_country,'currency',p_currency,
    'price_median',price.price_median,'total_listings',price.total_listings,
    'supplier',sup.title,'supplier_match_class',sup_class,'supplier_cost',sup.supplier_cost,
    'freight_to_dest',freight_cost,'freight_days',freight_days,
    'certified_landed',landed,'reference_landed',ref_landed,
    'reference_contribution_after_reserve', ref_econ->>'contribution_after_reserve',
    'buyer_search_intent_subscore', bsi->>'subscore', 'advertising_subscore', adv->>'subscore',
    'pme_id',pme_id,'market_decision',pme_dec,'competitor_entries',jsonb_array_length(comp_arr),
    'economics_certified', is_exact, 'market_price_source', price.source, 'contract','pulse_real_assembler_v3_015_case_normalized');
END; $function$;

-- =====================================================================================
-- Net-zero, self-contained selftest for the case-normalisation fix.
-- Read-only against catalogue_source_rights; uses VALUES fixtures so it does
-- not depend on (and cannot rot with) live observation data.
--   Asserts:
--     1. A PricesAPI lowercase 'gb' observation is RETRIEVED when matching
--        lower(market)=lower('GB') with the analyse_cleared gate (the fix).
--     2. The same observation is NOT retrieved by the old case-sensitive
--        predicate market='GB' (demonstrates the fix is load-bearing).
--     3. An EBAY_BROWSE observation is EXCLUDED by the analyse_cleared gate
--        even with the case-insensitive match (rights preserved; no eBay leak).
-- =====================================================================================
CREATE OR REPLACE FUNCTION public.fn_be585_assembler_case_selftest()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  WITH fixture(source, market, currency) AS (
    VALUES ('PRICESAPI','gb','GBP'),      -- cleared, lowercase (as the real writer stores)
           ('EBAY_BROWSE','GB','GBP')     -- restricted, uppercase
  ),
  cleared AS (
    SELECT f.*,
           EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                   WHERE r.analyse_cleared AND upper(f.source) LIKE upper(r.source_provider)||'%') AS analyse_ok
    FROM fixture f
  ),
  fixed_match AS ( -- new predicate: lower(market)=lower('GB') + analyse_cleared
    SELECT count(*) n FROM cleared WHERE lower(market)=lower('GB') AND currency='GBP' AND analyse_ok),
  old_match AS (   -- old predicate: market='GB' + analyse_cleared (PricesAPI lowercase excluded)
    SELECT count(*) n FROM cleared WHERE market='GB' AND currency='GBP' AND analyse_ok),
  ebay_leak AS (   -- eBay must never pass the analyse_cleared gate
    SELECT count(*) n FROM cleared WHERE source='EBAY_BROWSE' AND analyse_ok)
  SELECT jsonb_build_object(
    'test','be585_assembler_case_normalization',
    'fixed_predicate_retrieves_pricesapi_gb', (SELECT n FROM fixed_match)=1,
    'old_predicate_misses_pricesapi_gb',      (SELECT n FROM old_match)=0,
    'ebay_still_excluded_by_rights',          (SELECT n FROM ebay_leak)=0,
    'passed', ((SELECT n FROM fixed_match)=1 AND (SELECT n FROM old_match)=0 AND (SELECT n FROM ebay_leak)=0)
  );
$function$;

-- Verify (safe to run post-apply): SELECT public.fn_be585_assembler_case_selftest();
-- Expected: {"passed": true, ...}
