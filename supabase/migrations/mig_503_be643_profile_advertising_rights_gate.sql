-- BE643 (GPD.07/09 cross-source validation): rights-gate advertising at the SCORING boundary.
--
-- DEFECT: fn_build_evidence_profile_v2 emitted an ADVERTISING_ACTIVITY *score* from
-- META_AD_LIBRARY gated only by market router-state (fn_category_market_state), NOT by
-- catalogue_source_rights.analyse_cleared. The customer-facing display reader
-- (fn_product_ad_evidence, BE264/BE641) correctly withholds uncleared advertiser
-- observations (NOT_AUTHORISED), but the SCORING profile that feeds
-- fn_canonical_product_decision_v2 did not — so uncleared Meta advertising could
-- contribute to a customer opportunity verdict. (Latent today: only GLOBAL-tenant proof
-- products carry Meta observations; no customer product does. Fixed to be rights-correct
-- and future-proof, and to remove the display-vs-scoring inconsistency.)
--
-- FIX: gate the ADVERTISING_ACTIVITY OBSERVED branch by analyse_cleared for META_AD_LIBRARY.
-- When observations exist but the source is not analyse-cleared, emit state NOT_AUTHORISED
-- with NO score, so uncleared advertising never drives the opportunity engine. Everything
-- else in the function is unchanged (verbatim from the deployed definition).

CREATE OR REPLACE FUNCTION public.fn_build_evidence_profile_v2(p_product_id uuid, p_target_market text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
DECLARE
  v_prod public.commerce_products%rowtype; v_cj_pid text; v_sup public.commerce_supplier_products%rowtype;
  v_mkt text := upper(btrim(coalesce(p_target_market,''))); v_freight jsonb; v_rep jsonb;
  v_comm_posts int; v_comm_last timestamptz; v_comm_markets text[]; v_comm_state text; v_comm_score numeric; v_fresh text; v_align text;
  v_reviews jsonb; v_supplier jsonb; v_product jsonb; v_profile jsonb; v_evver text;
  v_adv_count int; v_adv_last timestamptz; v_adv jsonb; v_adv_auth boolean;
  v_mkt_count int; v_mkt_last timestamptz; v_mkt_pmin numeric; v_mkt_pmax numeric; v_mkt_cur text; v_mktp jsonb;
  v_sd_count int; v_sd_last timestamptz; v_sd_val jsonb; v_search jsonb;
  v_search_rt text; v_mkt_rt text; v_adv_rt text;
BEGIN
  SELECT * INTO v_prod FROM public.commerce_products WHERE id = p_product_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','product_not_found'); END IF;
  v_cj_pid := v_prod.extended->>'cj_source_product_id';
  IF v_cj_pid IS NOT NULL THEN SELECT * INTO v_sup FROM public.commerce_supplier_products WHERE source_product_id = v_cj_pid; END IF;

  SELECT count(DISTINCT coalesce(dedup_key, id::text)), max(coalesce(source_event_at, observed_at)),
         array_agg(DISTINCT upper(coalesce(value->>'market', evidence->>'market','UNKNOWN')))
    INTO v_comm_posts, v_comm_last, v_comm_markets
    FROM public.commerce_signals WHERE product_id = p_product_id AND signal_type = 'COMMUNITY_ATTENTION';
  v_comm_posts := coalesce(v_comm_posts,0);
  IF v_comm_posts > 0 THEN
    v_comm_state := 'OBSERVED'; v_comm_score := least(85, 45 + v_comm_posts*8);
    v_fresh := CASE WHEN v_comm_last >= now()-interval '30 days' THEN 'FRESH' WHEN v_comm_last >= now()-interval '90 days' THEN 'AGING' ELSE 'STALE' END;
    v_align := CASE WHEN v_mkt = ANY(v_comm_markets) THEN 'SAME_MARKET' WHEN 'UNKNOWN' = ANY(v_comm_markets) THEN 'GLOBAL_CONTEXT' ELSE 'CROSS_MARKET' END;
  ELSE v_comm_state := 'NOT_OBSERVED'; v_comm_score := NULL; v_fresh := 'UNKNOWN'; v_align := 'UNKNOWN_MARKET'; END IF;

  SELECT count(DISTINCT coalesce(dedup_key, id::text)), max(coalesce(source_event_at, observed_at)) INTO v_adv_count, v_adv_last
    FROM public.commerce_signals WHERE product_id=p_product_id AND signal_type='ADVERTISING_ACTIVITY'
      AND upper(coalesce(value->>'market', evidence->>'market','')) = v_mkt;
  v_adv_count := coalesce(v_adv_count,0);
  v_adv_rt := public.fn_category_market_state('ADVERTISING', v_mkt);
  -- BE643 rights enforcement at the SCORING boundary: advertiser observations from a source
  -- without analyse_cleared must NOT contribute a score to the opportunity engine
  -- (mirrors fn_product_ad_evidence display gate + BE264 decision-boundary rights enforcement).
  v_adv_auth := EXISTS (SELECT 1 FROM public.catalogue_source_rights r WHERE r.analyse_cleared AND r.source_provider = 'META_AD_LIBRARY');
  IF v_adv_count > 0 AND v_adv_auth THEN
    v_adv := jsonb_build_object('state','OBSERVED','score', least(80, 40 + v_adv_count*6),'distinct_ads', v_adv_count,
      'source','META_AD_LIBRARY','provenance','PLATFORM_REPORTED','observed_at', v_adv_last,'note','ad presence != sales/profit');
  ELSIF v_adv_count > 0 AND NOT v_adv_auth THEN
    v_adv := jsonb_build_object('state','NOT_AUTHORISED','distinct_ads', NULL,'source','META_AD_LIBRARY',
      'rights_authorised', false,'router_state', v_adv_rt,
      'note','advertising source not cleared for analysis; withheld from opportunity scoring and customer display');
  ELSE
    v_adv := jsonb_build_object('state', CASE WHEN v_adv_rt IN ('AVAILABLE','PARTIAL','UNKNOWN') THEN 'NOT_OBSERVED' ELSE v_adv_rt END,
      'router_state', v_adv_rt, 'source_routing', public.fn_route_evidence('ADVERTISING', v_mkt));
  END IF;

  -- SEARCH_DEMAND (routed + real buyer-intent signal)
  v_search_rt := public.fn_category_market_state('SEARCH_DEMAND', v_mkt);
  SELECT count(*), max(coalesce(source_event_at,observed_at)), (array_agg(value ORDER BY observed_at DESC))[1]
    INTO v_sd_count, v_sd_last, v_sd_val
    FROM public.commerce_signals WHERE product_id=p_product_id AND signal_type='SEARCH_DEMAND'
      AND upper(coalesce(value->>'market',''))=v_mkt;
  v_sd_count := coalesce(v_sd_count,0);
  IF v_sd_count > 0 THEN
    v_search := jsonb_build_object('state','OBSERVED','score', nullif(v_sd_val->>'buyer_intent_score','')::numeric,
      'band', v_sd_val->>'buyer_intent_band','subscores', v_sd_val->'subscores','headline_query', v_sd_val->>'headline_query',
      'source', v_sd_val->>'source_platform','provenance','PLATFORM_REPORTED','observed_at', v_sd_last,
      'note','search interest ESTIMATED; intent INFERRED; NOT sales/conversion','router_state', v_search_rt);
  ELSE
    v_search := jsonb_build_object('state', CASE WHEN v_search_rt IN ('AVAILABLE','PARTIAL','UNKNOWN') THEN 'NOT_OBSERVED' ELSE v_search_rt END,
      'router_state', v_search_rt, 'source_routing', public.fn_route_evidence('SEARCH_DEMAND', v_mkt));
  END IF;

  v_mkt_rt := public.fn_category_market_state('MARKETPLACE', v_mkt);
  SELECT count(DISTINCT coalesce(dedup_key, id::text)), max(coalesce(source_event_at, observed_at)),
         min((value->>'price')::numeric), max((value->>'price')::numeric), min(value->>'currency')
    INTO v_mkt_count, v_mkt_last, v_mkt_pmin, v_mkt_pmax, v_mkt_cur
    FROM public.commerce_signals WHERE product_id=p_product_id AND signal_type='MARKETPLACE_ACTIVITY'
      AND upper(coalesce(value->>'market', evidence->>'market','')) = v_mkt;
  v_mkt_count := coalesce(v_mkt_count,0);
  IF v_mkt_count > 0 THEN
    v_mktp := jsonb_build_object('state','OBSERVED','score', 60, 'matched_listings', v_mkt_count, 'source','EBAY_BROWSE_API',
      'provenance','PLATFORM_REPORTED','observed_at', v_mkt_last, 'price_min', v_mkt_pmin, 'price_max', v_mkt_pmax, 'currency', v_mkt_cur,
      'competition_signal', CASE WHEN v_mkt_count >= 20 THEN 'HIGH_PRESENCE' WHEN v_mkt_count >= 5 THEN 'MODERATE_PRESENCE' ELSE 'LOW_PRESENCE' END,
      'note','active listings = real marketplace presence + competition/saturation; NOT demand/sales/orders/revenue/conversion/winner',
      'router_state', v_mkt_rt);
  ELSE
    v_mktp := jsonb_build_object('state', CASE WHEN v_mkt_rt IN ('AVAILABLE','PARTIAL','UNKNOWN') THEN 'NOT_OBSERVED' ELSE v_mkt_rt END,
      'router_state', v_mkt_rt, 'source_routing', public.fn_route_evidence('MARKETPLACE', v_mkt));
  END IF;

  IF v_sup.id IS NOT NULL THEN
    v_freight := v_sup.supplier_enrichment->'freight'->v_mkt; v_rep := v_freight->'representative';
    v_supplier := jsonb_build_object('source', v_sup.source, 'supplier_id', v_sup.supplier_id,
      'supplier_cost', v_sup.supplier_cost, 'cost_currency', v_sup.cost_currency, 'is_free_shipping', v_sup.is_free_shipping,
      'shipping_cost', nullif(v_rep->>'shipping_cost','')::numeric, 'shipping_country_codes', v_sup.shipping_country_codes,
      'sale_status', v_sup.sale_status, 'delivery_estimate', v_rep, 'stock', v_sup.supplier_enrichment->'stock');
    v_reviews := jsonb_build_object('total', coalesce((v_sup.supplier_enrichment->'product_comments'->>'total')::int, 0),
      'source','CJ_PRODUCT_COMMENTS','observed_at', v_sup.supplier_enrichment->'product_comments'->>'observed_at');
  ELSE v_supplier := jsonb_build_object('source','none'); v_reviews := jsonb_build_object('total',0,'source','none'); END IF;

  v_product := jsonb_build_object('title', v_prod.title, 'category', v_prod.category,
    'description', coalesce(v_prod.description,''), 'brand', v_prod.extended->>'brand', 'material', v_prod.extended->>'material');

  v_profile := jsonb_build_object(
    'SEARCH_DEMAND', v_search,
    'TREND', jsonb_build_object('state','NOT_OBSERVED'),
    'SOCIAL_ATTENTION', jsonb_build_object('state','NOT_OBSERVED'),
    'COMMUNITY_ATTENTION', jsonb_build_object('state', v_comm_state, 'score', v_comm_score, 'distinct_posts', v_comm_posts,
        'freshness', v_fresh, 'market_alignment', v_align, 'provenance','PLATFORM_REPORTED','note','one independent category regardless of post count'),
    'MARKETPLACE_ACTIVITY', v_mktp,
    'ADVERTISING_ACTIVITY', v_adv,
    'COMPETITION_SATURATION', jsonb_build_object('state','NOT_OBSERVED','note','not scored from a capped Browse sample; see MARKETPLACE_ACTIVITY.competition_signal'),
    '_meta', jsonb_build_object('freshness', v_fresh, 'conflicts', false));

  v_evver := md5(coalesce(v_sup.supplier_enrichment->>'observed_at','')||'|'||coalesce(v_comm_last::text,'')||'|'||v_mkt||'|'||v_comm_posts::text||'|adv'||v_adv_count::text||'|mkt'||v_mkt_count::text||'|sd'||v_sd_count::text);

  RETURN jsonb_build_object('status','ok','profile', v_profile, 'product', v_product, 'supplier', v_supplier,
    'reviews', v_reviews, 'market_advantage', NULL, 'cx_signals', '{}'::jsonb,
    'evidence_version', v_evver, 'market_alignment', v_align, 'community_posts', v_comm_posts,
    'pulse_market_supported', public.fn_is_supported_market(v_mkt),
    'display_currency', public.fn_currency_for_country(v_mkt),
    'has_cj_match', (v_sup.id IS NOT NULL),
    'provenance', jsonb_build_object('routing','global_evidence_router','supply','CJ market-specific'));
END; $function$;
