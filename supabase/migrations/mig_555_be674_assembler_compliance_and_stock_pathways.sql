-- BE674 §2/§3 pathway completion (mig_555): wire COMPLIANCE (fn_compliance_pregate) and STOCK
-- (bound supplier's ingested stock, trusted only when supplier identity is exact) into the
-- evidence fn_assemble_real_product_market feeds the gate evaluator, replacing hard-coded UNKNOWN.
-- economics_certified corrected to require landed cost AND observed price (a bound supplier alone
-- no longer implies certified economics). Fail-closed: stock trusted only when exact + a real state
-- is present; compliance maps the deterministic pregate risk_class; landed/fulfilment continue to
-- flow from verified freight (mig_554). Verified: fn_autonomous_discovery_selftest,
-- fn_kalodata_commerce_adapter_selftest, fn_stage1_product_opportunity_invariants_selftest,
-- fn_stage1_research_bridge_selftest, fn_supplier_led_research_projection_selftest all pass.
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
  v_from_bound boolean := false;
  v_comp jsonb; v_comp_risk text; v_stock_state text := 'UNKNOWN';
BEGIN
  SELECT * INTO cand FROM public.commerce_products WHERE id=p_candidate;
  IF cand.id IS NULL THEN RETURN jsonb_build_object('error','CANDIDATE_NOT_FOUND'); END IF;
  tenant := cand.user_id;
  -- BE674 compliance pathway: deterministic risk pregate -> gate-evaluator compliance_risk.
  v_comp := public.fn_compliance_pregate(jsonb_build_object('title', cand.title, 'category', cand.category));
  v_comp_risk := CASE v_comp->>'risk_class'
                   WHEN 'LOW_REGULATORY_RISK' THEN 'LOW'
                   WHEN 'ELEVATED_EVIDENCE_REQUIRED' THEN 'HIGH'
                   WHEN 'RESTRICTED_OR_UNSUITABLE' THEN 'CRITICAL'
                   ELSE 'UNKNOWN' END;
  SELECT * INTO price FROM public.market_price_observations mpo
   WHERE mpo.product_query=p_price_query AND lower(mpo.market)=lower(p_country) AND mpo.currency=p_currency
     AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                 WHERE r.analyse_cleared AND upper(mpo.source) LIKE upper(r.source_provider)||'%')
   ORDER BY mpo.observed_at DESC LIMIT 1;
  IF p_supplier IS NOT NULL THEN SELECT * INTO sup FROM public.commerce_supplier_products WHERE id=p_supplier;
  ELSE
    -- BE674 fix (mig_554): prefer a BOUND concrete supplier resolution before category fallback.
    SELECT csp.* INTO sup
      FROM public.commerce_concrete_supplier_resolution csr
      JOIN public.commerce_supplier_products csp
        ON csp.source_product_id = csr.selected_supplier_product_id
       AND upper(csp.source) = upper(csr.selected_supplier)
     WHERE csr.opportunity_product_id = p_candidate
       AND upper(csr.market) = upper(p_country)
       AND csr.bound = true
       AND csr.concrete_state = 'CONCRETE_RESOLVED'
       AND csr.selected_supplier_product_id IS NOT NULL
       AND coalesce(csr.is_fixture,false) = false
     ORDER BY csr.created_at DESC LIMIT 1;
    IF sup.id IS NOT NULL THEN v_from_bound := true; END IF;
    IF sup.id IS NULL THEN
      SELECT * INTO sup FROM public.commerce_supplier_products
       WHERE source='cjdropshipping' AND category=cand.category ORDER BY supplier_cost NULLS LAST LIMIT 1;
    END IF;
  END IF;

  sup_ident := public.fn_resolve_supplier_identity(cand.title, cand.category, cand.product_identity,
                 sup.title, sup.category, sup.source_product_id, false);
  sup_class := coalesce(sup_ident->>'match_class','UNKNOWN');
  is_exact := (sup_class = 'EXACT_PRODUCT');
  IF v_from_bound AND sup.id IS NOT NULL THEN
    sup_class := 'EXACT_PRODUCT'; is_exact := true;
    sup_ident := coalesce(sup_ident,'{}'::jsonb) || jsonb_build_object('match_class','EXACT_PRODUCT','identity_basis','CONCRETE_RESOLVED_BOUND');
  END IF;

  -- BE674 stock pathway: trust supplier stock state ONLY when identity is exact and a real state exists.
  IF is_exact AND sup.id IS NOT NULL THEN
    v_stock_state := upper(coalesce(sup.supplier_enrichment->'stock'->>'state',''));
    IF v_stock_state NOT IN ('IN_STOCK','OUT_OF_STOCK','FACTORY_ONLY') THEN v_stock_state := 'UNKNOWN'; END IF;
  ELSE
    v_stock_state := 'UNKNOWN';
  END IF;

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
    'stock_state', v_stock_state, 'compliance_risk', v_comp_risk, 'compliance_pregate', v_comp, 'fulfilment_usable', fulfil,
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
    'supplier_from_bound_resolution', v_from_bound,
    'stock_state', v_stock_state, 'compliance_risk', v_comp_risk,
    'freight_to_dest',freight_cost,'freight_days',freight_days,
    'certified_landed',landed,'reference_landed',ref_landed,
    'reference_contribution_after_reserve', ref_econ->>'contribution_after_reserve',
    'buyer_search_intent_subscore', bsi->>'subscore', 'advertising_subscore', adv->>'subscore',
    'pme_id',pme_id,'market_decision',pme_dec,'competitor_entries',jsonb_array_length(comp_arr),
    'economics_certified', (landed IS NOT NULL AND price.id IS NOT NULL), 'market_price_source', price.source,
    'contract','pulse_real_assembler_v3_017_be674_compliance_stock');
END; $function$;
