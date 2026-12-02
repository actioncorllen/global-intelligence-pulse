-- STRATELOQ — BE380. Competitor-evidence quality: (B) exact-match locale spelling normalization;
-- (C) seller-identity integrity (generic 'listing'/unknown placeholders excluded from VERIFIED
-- distinct-seller counts). Applied to production via authenticated execute_sql; recorded in
-- supabase_migrations.schema_migrations (version 20261202190000). Quality/correctness only —
-- NO change to rights gating, display_cleared, scores, prices, or persisted rows; no provider call;
-- no paid credit; no new acquisition. GOLD 11/22 unchanged; no GPD gate closed.
--
-- ============================================================================================
-- (B) MATCHING / NORMALIZATION DEFECT — fn_brightdata_ecommerce_ingest
-- ============================================================================================
-- DIAGNOSIS (from the EXISTING 120 persisted pilot observations; raw titles survive in
-- comparable rows' match_evidence->>'title'):
--   * DE: all 40 titles are German ("Schuhschrank"/"Schuhregal"...) — GENUINE cross-language
--     mismatch against English identity tokens [shoe, organizer, door]. Correct that DE=0 exact;
--     NOT a defect to force.
--   * GB: NO GB title contains the token "door" at all (all discovered items are multi-tier shoe
--     racks/cabinets, not over-door organizers) — GB=0 exact is a GENUINE mismatch. Spelling
--     normalization below does NOT change GB (still 0), proving the fix does not inflate matches.
--   * IE: 3 comparable rows are genuine over-the-door hanging shoe organisers
--     ("AUAUY Over the Door Shoe Storage Organiser...", "Over the Door Organiser for Shoes...",
--     "Cruise Cabin Over Door Organiser for Shoes...") rejected ONLY because they use British
--     "organiser" while the identity token was American "organizer". These are WRONGLY-REJECTED
--     exact matches — a demonstrated normalization defect.
--
-- FIX: canonicalize British<->American '-ise/-isation' vs '-ize/-ization' spelling, applied
-- SYMMETRICALLY to both the lowercased title and each identity token before the substring test.
-- This does NOT weaken the identity control (every identity token must still be present); it only
-- makes token presence locale-robust. Collision-safe: the tokens in use (shoe, door) contain no
-- 'ise'/'ize'; only a title that genuinely contained the British spelling of a required token can
-- now match. Verified by dry-run on the real observed IE/GB/DE titles (see migration notes):
-- IE exact recovers 1 -> 4; GB stays 0 (no 'door'); DE stays 0 (German).
-- Persisted rows are NOT rewritten (no re-acquisition, no reconstructed data); the corrected engine
-- applies to future ingests and is what a genuine re-acquisition would classify.
--
-- ============================================================================================
-- (C) SELLER-IDENTITY INTEGRITY — fn_product_competitor_evidence
-- ============================================================================================
-- DIAGNOSIS: the generic 'listing' placeholder (brand AND title both absent at ingest) exists as a
-- competitor_identity on IE 34 / GB 15 / DE 9 CLOSE_COMPARABLE rows. It is NOT NULL, so the reader's
-- count(DISTINCT competitor_identity) counted it as one "distinct seller", inflating verified
-- distinct-seller context by an unidentifiable listing.
-- FIX: distinct-seller counts now count only VERIFIED seller identities — excluding the generic
-- placeholders ('listing', 'unnamed offer') and empty/NULL. Unidentified listings are reported
-- separately as `unidentified_listings` (context, never sellers). An unknown seller is never a
-- verified distinct seller; comparable listings (own match_class group) never inflate the
-- exact-product group's seller count. The lone IE exact seller identity is the marketplace channel
-- "eBay" (a named entity, retained and reported honestly as a channel, not an individual merchant).
--
-- VERIFICATION (prod): fn_brightdata_integration_selftest 10/10; fn_product_competitor_evidence_selftest 6/6;
-- fn_gpd01_aggregate_display_selftest 5/5; dry-run exact recovery IE 1->4 on real titles; IE evidence
-- read shows 'listing' excluded (comparable verified distinct_sellers drops to 5, unidentified_listings=34);
-- display_cleared unchanged (false); no rights change. The two CREATE OR REPLACE bodies below are the
-- exact deployed definitions (see pg_get_functiondef).

-- === (B) fn_brightdata_ecommerce_ingest : add v_title_norm; normalize title + each token ===
CREATE OR REPLACE FUNCTION public.fn_brightdata_ecommerce_ingest(p_user_id uuid, p_market text, p_product_id uuid, p_response jsonb, p_match_tokens text[] DEFAULT NULL::text[], p_dry_run boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_market,''))); v_cfg_ccy text;
  v_items jsonb; rec jsonb; opt jsonb; v_bo jsonb; v_comp jsonb := '[]'::jsonb;
  v_seen text[] := '{}'; v_seller text; v_price numeric; v_ccy text; v_title_l text; v_title_norm text; v_is_exact boolean;
  v_total_records int := 0; v_exact_records int := 0; v_comparable_records int := 0;
  v_offers int := 0; v_distinct int := 0;
  v_prices numeric[] := '{}'; v_deliv numeric[] := '{}'; v_min numeric; v_max numeric; v_med numeric;
  v_incomplete boolean; v_count_is_floor boolean; v_count_claim text; v_ready boolean;
  v_tok text; v_all_tok boolean; v_pme_id uuid; v_pmc jsonb; v_comp_sub numeric; v_eval jsonb; v_price_known numeric;
BEGIN
  IF v_mkt !~ '^[A-Z]{2}$' THEN RETURN jsonb_build_object('status','bad_market'); END IF;
  SELECT (public.fn_market_provider_config(v_mkt)->>'currency') INTO v_cfg_ccy;
  v_items := CASE
    WHEN jsonb_typeof(p_response)='array' THEN p_response
    WHEN p_response ? 'data' AND jsonb_typeof(p_response->'data')='array' THEN p_response->'data'
    WHEN p_response ? 'results' AND jsonb_typeof(p_response->'results')='array' THEN p_response->'results'
    WHEN jsonb_typeof(p_response #> '{snapshot,data}')='array' THEN p_response #> '{snapshot,data}'
    ELSE NULL END;
  IF v_items IS NULL THEN RETURN jsonb_build_object('status','no_records','note','no Bright Data Google-Shopping records parsed'); END IF;
  FOR rec IN SELECT * FROM jsonb_array_elements(v_items) LOOP
    v_total_records := v_total_records + 1;
    v_title_l := lower(coalesce(rec->>'title',''));
    -- BE380: locale spelling normalization (British '-ise/-isation' <-> American '-ize/-ization'),
    -- applied symmetrically to title + each token below. Does NOT loosen the "all identity tokens
    -- present" rule; only makes token presence locale-robust (e.g. British "organiser" == token "organizer").
    v_title_norm := replace(replace(v_title_l,'isation','ization'),'ise','ize');
    -- EXACT-PRODUCT match: all required identity tokens present in the title (conservative; UNKNOWN if no tokens)
    v_is_exact := false;
    IF p_match_tokens IS NOT NULL AND cardinality(p_match_tokens) > 0 AND v_title_l <> '' THEN
      v_all_tok := true;
      FOREACH v_tok IN ARRAY p_match_tokens LOOP
        IF position(replace(replace(lower(btrim(v_tok)),'isation','ization'),'ise','ize') in v_title_norm) = 0 THEN v_all_tok := false; EXIT; END IF;
      END LOOP;
      v_is_exact := v_all_tok;
    END IF;
    IF NOT v_is_exact THEN
      v_comparable_records := v_comparable_records + 1;
      -- comparable listing: context only, NOT counted as an exact-product seller
      v_comp := v_comp || jsonb_build_array(jsonb_build_object(
        'match_class','CLOSE_COMPARABLE','competitor_kind','CATEGORY_LISTING',
        'competitor_identity', coalesce(nullif(btrim(rec->>'brand'),''), left(coalesce(rec->>'title','listing'),60)),
        'platform','GOOGLE_SHOPPING','source','BRIGHTDATA_ECOMMERCE','evidence_class','OBSERVED','confidence','LOW',
        'match_evidence', jsonb_build_object('basis','keyword_discovered_not_exact_product','title', left(coalesce(rec->>'title',''),80))));
      CONTINUE;
    END IF;
    v_exact_records := v_exact_records + 1;
    v_bo := rec->'buying_options';
    IF jsonb_typeof(v_bo) = 'array' AND jsonb_array_length(v_bo) > 0 THEN
      -- offers come from buying_options ONLY (never also the top-level price -> no double counting)
      FOR opt IN SELECT * FROM jsonb_array_elements(v_bo) LOOP
        v_seller := btrim(coalesce(opt->>'seller', opt->>'merchant', opt->>'seller_name', opt->>'name', opt->>'store'));
        IF v_seller IS NULL OR v_seller='' THEN v_seller := coalesce(nullif(btrim(rec->>'brand'),''),'unnamed')||' offer'; END IF;
        v_price := nullif(regexp_replace(coalesce(opt->>'price', opt->>'total_price', opt->>'item_price',''),'[^0-9.]','','g'),'')::numeric;
        v_ccy := coalesce(opt->>'currency', rec->>'currency', v_cfg_ccy, 'GBP');
        v_offers := v_offers + 1;
        IF NOT (lower(v_seller) = ANY(v_seen)) THEN v_seen := array_append(v_seen, lower(v_seller)); v_distinct := v_distinct + 1; END IF;
        IF v_price IS NOT NULL AND v_ccy = coalesce(v_cfg_ccy,'GBP') THEN v_prices := array_append(v_prices, v_price); END IF;
        v_comp := v_comp || jsonb_build_array(jsonb_build_object(
          'match_class','EXACT_PRODUCT','competitor_kind','MARKETPLACE_SELLER','competitor_identity', v_seller,
          'platform','GOOGLE_SHOPPING','source','BRIGHTDATA_ECOMMERCE','evidence_class','OBSERVED','confidence','MEDIUM',
          'match_evidence', jsonb_build_object('basis','brightdata_google_shopping_buying_option','reviews_count', rec->>'reviews_count','rating', rec->>'rating','note','reviews/rating are CONTEXT only - NOT sales/orders/revenue; NOT standalone saturation proof'),
          'price', jsonb_build_object('amount', v_price, 'currency', v_ccy, 'source_class','OBSERVED','country', v_mkt)));
      END LOOP;
    ELSE
      -- no buying_options: the record itself is ONE offer (top-level price), counted once (no double counting)
      v_seller := btrim(coalesce(rec->>'seller', rec->>'merchant', nullif(btrim(rec->>'brand'),''), left(coalesce(rec->>'title','listing'),40)));
      v_price := nullif(regexp_replace(coalesce(rec->>'total_price', rec->>'item_price',''),'[^0-9.]','','g'),'')::numeric;
      v_ccy := coalesce(rec->>'currency', v_cfg_ccy, 'GBP');
      v_offers := v_offers + 1;
      IF NOT (lower(v_seller) = ANY(v_seen)) THEN v_seen := array_append(v_seen, lower(v_seller)); v_distinct := v_distinct + 1; END IF;
      IF v_price IS NOT NULL AND v_ccy = coalesce(v_cfg_ccy,'GBP') THEN v_prices := array_append(v_prices, v_price); END IF;
      v_comp := v_comp || jsonb_build_array(jsonb_build_object(
        'match_class','EXACT_PRODUCT','competitor_kind','MARKETPLACE_SELLER','competitor_identity', v_seller,
        'platform','GOOGLE_SHOPPING','source','BRIGHTDATA_ECOMMERCE','evidence_class','OBSERVED','confidence','MEDIUM',
        'match_evidence', jsonb_build_object('basis','brightdata_google_shopping_top_level','reviews_count', rec->>'reviews_count','rating', rec->>'rating','note','reviews/rating context only - NOT sales; single top-level offer, buying_options absent'),
        'price', jsonb_build_object('amount', v_price, 'currency', v_ccy, 'source_class','OBSERVED','country', v_mkt)));
    END IF;
    -- observed delivery cost where reliable
    v_price := nullif(regexp_replace(coalesce(rec->>'delivery_price',''),'[^0-9.]','','g'),'')::numeric;
    IF v_price IS NOT NULL THEN v_deliv := array_append(v_deliv, v_price); END IF;
  END LOOP;
  IF array_length(v_prices,1) > 0 THEN
    SELECT round((percentile_cont(0.5) WITHIN GROUP (ORDER BY v))::numeric,2), min(v), max(v) INTO v_med, v_min, v_max FROM unnest(v_prices) v;
  END IF;
  -- incomplete when nothing matched, or the discover limit (<=50) likely truncated the result
  v_incomplete := (v_offers = 0) OR (v_total_records >= 50);
  v_count_is_floor := v_incomplete;
  v_count_claim := CASE
    WHEN v_offers = 0 THEN 'UNKNOWN (no exact-product offers observed; NOT zero sellers; NOT proof of fewer than five national sellers)'
    WHEN v_incomplete THEN '>='||v_distinct::text||' (observed floor; keyword-discover result not exhaustive)'
    ELSE v_distinct::text||' (observed exact-product sellers for this query)' END;
  IF p_dry_run THEN
    RETURN jsonb_build_object('status','dry_run','provider','BRIGHTDATA_ECOMMERCE','market',v_mkt,
      'total_records', v_total_records, 'exact_product_records', v_exact_records, 'comparable_records', v_comparable_records,
      'distinct_sellers', CASE WHEN v_offers=0 THEN NULL ELSE v_distinct END, 'offers', v_offers,
      'incomplete', v_incomplete, 'count_is_floor', v_count_is_floor, 'seller_count_claim', v_count_claim,
      'price_range', CASE WHEN v_med IS NOT NULL THEN jsonb_build_object('min',v_min,'median',v_med,'max',v_max,'currency',v_cfg_ccy) ELSE NULL END,
      'delivery_observed', CASE WHEN array_length(v_deliv,1)>0 THEN jsonb_build_object('n',array_length(v_deliv,1),'min',(SELECT min(d) FROM unnest(v_deliv) d),'max',(SELECT max(d) FROM unnest(v_deliv) d),'currency',v_cfg_ccy) ELSE NULL END,
      'competitors_built', jsonb_array_length(v_comp),
      'claim_safety','Returned product count != seller count (distinct sellers derived from buying_options/offers, deduplicated on seller). reviews != verified sales; review_count is not standalone saturation proof. Incomplete/keyword-discover results are an observed FLOOR, never proof of fewer than five national sellers; missing evidence = UNKNOWN, never zero competition. No double-counting between top-level price and buying_options. Unresolved variants are NOT counted as the exact product. Seller names/URLs are internal matching/dedup inputs, not customer-facing.',
      'contract','pulse_brightdata_ecommerce_ingest_v2_google_shopping');
  END IF;
  v_ready := coalesce((public.fn_brightdata_integration_readiness()->>'live_calls_permitted')::boolean,false);
  IF NOT v_ready THEN
    RETURN jsonb_build_object('status','fail_closed','reason','brightdata_not_ready',
      'note','Live persistence refused: live_calls_permitted=false. Use p_dry_run for normalization; persistence auto-enables once readiness is flipped + source-use confirmed.',
      'contract','pulse_brightdata_ecommerce_ingest_v2_google_shopping');
  END IF;
  SELECT id INTO v_pme_id FROM public.product_market_evaluations WHERE tenant_id=p_user_id AND product_id=p_product_id AND country_code=v_mkt ORDER BY evaluation_ts DESC LIMIT 1;
  DELETE FROM public.product_market_competitors WHERE tenant_id=p_user_id AND product_id=p_product_id AND country_code=v_mkt AND coalesce(is_fixture,false)=false AND source='BRIGHTDATA_ECOMMERCE';
  v_pmc := public.fn_pmc_evaluate(p_user_id, p_product_id, v_mkt, coalesce(v_cfg_ccy,'GBP'), v_comp, v_pme_id, '{}'::jsonb, false, true);
  v_comp_sub := nullif(v_pmc->'score_components'->>'competition_saturation_gap','')::numeric;
  SELECT observed_price INTO v_price_known FROM public.commerce_products WHERE id=p_product_id;
  v_eval := public.fn_evaluate_product_market(p_user_id, p_product_id, v_mkt, coalesce(v_cfg_ccy,'GBP'),
    jsonb_build_object(
      'observed_market_price', jsonb_build_object('source_class','PLATFORM_REPORTED','value', coalesce(v_med, v_price_known),'currency', coalesce(v_cfg_ccy,'GBP')),
      'competition_saturation_gap', CASE WHEN v_comp_sub IS NULL THEN '{}'::jsonb ELSE jsonb_build_object('subscore', v_comp_sub::text, 'source','BRIGHTDATA_ECOMMERCE','source_class','OBSERVED') END,
      'observed_sellers', jsonb_build_object('provider_observed_distinct', v_distinct, 'offers_observed', v_offers,
         'count_is_floor', v_count_is_floor, 'incomplete', v_incomplete, 'source','BRIGHTDATA_ECOMMERCE',
         'claim_safety','observed exact-product competing seller OFFERS; NOT sales/orders/revenue; observed floor when not exhaustive'),
      'stock_state','UNKNOWN','compliance_risk','UNKNOWN','fulfilment_usable', NULL),
    NULL, '{}'::jsonb, false, true);
  RETURN jsonb_build_object('status','ok','dry_run',false,'provider','BRIGHTDATA_ECOMMERCE','product_id',p_product_id,'market',v_mkt,
    'total_records',v_total_records,'exact_product_records',v_exact_records,'comparable_records',v_comparable_records,
    'distinct_sellers',v_distinct,'offers',v_offers,'incomplete',v_incomplete,'count_is_floor',v_count_is_floor,'seller_count_claim',v_count_claim,
    'competition_subscore',v_comp_sub,
    'price_range', CASE WHEN v_med IS NOT NULL THEN jsonb_build_object('min',v_min,'median',v_med,'max',v_max,'currency',v_cfg_ccy) ELSE NULL END,
    'reevaluation', jsonb_build_object('decision', v_eval->>'market_decision','coverage', v_eval->>'coverage','confidence', v_eval->>'evidence_confidence'),
    'contract','pulse_brightdata_ecommerce_ingest_v2_google_shopping',
    'claim_safety','derived aggregate intelligence; raw payloads/individual seller records/URLs not displayed; reviews!=sales; product-count!=seller-count');
END; $function$;

-- === (C) fn_product_competitor_evidence : exclude generic placeholders from VERIFIED distinct-seller counts ===
CREATE OR REPLACE FUNCTION public.fn_product_competitor_evidence(p_product_id uuid, p_country text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid(); v_owner uuid; v_c text := upper(btrim(coalesce(p_country,'')));
  v_offers int; v_price_ccy text; v_summary jsonb; v_groups jsonb; v_ad jsonb;
  v_fresh timestamptz; v_stale_days int := 14; v_excluded int;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF v_c = '' THEN RETURN jsonb_build_object('status','market_required'); END IF;
  SELECT user_id INTO v_owner FROM public.commerce_products WHERE id = p_product_id;
  IF v_owner IS NULL THEN RETURN jsonb_build_object('status','product_not_found'); END IF;
  IF v_owner <> v_uid THEN RETURN jsonb_build_object('status','cross_tenant_rejected'); END IF;

  -- Count of observed offers EXCLUDED because their source is not analyse_cleared (audit/transparency).
  SELECT count(*) INTO v_excluded
  FROM public.product_market_competitors c
  WHERE c.tenant_id = v_uid AND c.product_id = p_product_id
    AND upper(coalesce(c.country_code,'')) = v_c AND coalesce(c.is_fixture,false) = false
    AND NOT EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                    WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%');

  SELECT count(*) INTO v_offers
  FROM public.product_market_competitors c
  WHERE c.tenant_id = v_uid AND c.product_id = p_product_id
    AND upper(coalesce(c.country_code,'')) = v_c AND coalesce(c.is_fixture,false) = false
    AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%');

  -- BE380: a VERIFIED seller identity excludes generic placeholders ('listing','unnamed offer') and
  -- empty/NULL. Distinct-seller counts count ONLY verified identities; unidentified listings are
  -- reported separately and NEVER counted as distinct sellers.
  SELECT coalesce(jsonb_agg(g ORDER BY g->>'currency', g->>'match_class'), '[]'::jsonb) INTO v_groups FROM (
    SELECT jsonb_build_object(
      'source', c.source, 'platform', c.platform, 'match_class', c.match_class,
      'match_label', CASE c.match_class WHEN 'EXACT_PRODUCT' THEN 'Exact product'
                     WHEN 'CLOSE_COMPARABLE' THEN 'Comparable product' ELSE coalesce(c.match_class,'Unclassified') END,
      'currency', c.price_currency,
      'observed_offers', count(*),
      'offers_with_price', count(*) FILTER (WHERE c.price_original IS NOT NULL),
      'distinct_sellers', count(DISTINCT c.competitor_identity) FILTER (WHERE c.competitor_identity IS NOT NULL AND lower(btrim(c.competitor_identity)) NOT IN ('listing','unnamed offer') AND btrim(c.competitor_identity) <> ''),
      'verified_distinct_sellers', count(DISTINCT c.competitor_identity) FILTER (WHERE c.competitor_identity IS NOT NULL AND lower(btrim(c.competitor_identity)) NOT IN ('listing','unnamed offer') AND btrim(c.competitor_identity) <> ''),
      'distinct_sellers_known', bool_and(c.competitor_identity IS NOT NULL AND lower(btrim(c.competitor_identity)) NOT IN ('listing','unnamed offer') AND btrim(c.competitor_identity) <> ''),
      'sellers_with_identity', count(DISTINCT c.competitor_identity) FILTER (WHERE c.competitor_identity IS NOT NULL AND lower(btrim(c.competitor_identity)) NOT IN ('listing','unnamed offer') AND btrim(c.competitor_identity) <> ''),
      'unidentified_listings', count(*) FILTER (WHERE c.competitor_identity IS NULL OR lower(btrim(c.competitor_identity)) IN ('listing','unnamed offer') OR btrim(c.competitor_identity) = ''),
      'price_low', min(c.price_original) FILTER (WHERE c.price_original IS NOT NULL),
      'price_high', max(c.price_original) FILTER (WHERE c.price_original IS NOT NULL),
      'price_source_class', max(c.price_source_class),
      'newest_observed_at', greatest(max(c.observed_at), max(c.price_observed_at)),
      'confidence', max(c.confidence), 'authority','REFERENCE_ONLY',
      'limitations', CASE WHEN bool_and(c.competitor_identity IS NOT NULL AND lower(btrim(c.competitor_identity)) NOT IN ('listing','unnamed offer') AND btrim(c.competitor_identity) <> '')
          THEN 'Offers are observed listings; distinct-seller count reflects distinct VERIFIED seller identities (may include resellers of the same stock).'
          ELSE 'Distinct-seller count reflects only VERIFIED seller identities; '||(count(*) FILTER (WHERE c.competitor_identity IS NULL OR lower(btrim(c.competitor_identity)) IN ('listing','unnamed offer') OR btrim(c.competitor_identity) = ''))::text||' listing(s) had no extractable seller identity and are reported as unidentified_listings, never as distinct sellers. Offer count is a listing count, not a seller count.' END
    ) AS g
    FROM public.product_market_competitors c
    WHERE c.tenant_id = v_uid AND c.product_id = p_product_id
      AND upper(coalesce(c.country_code,'')) = v_c AND coalesce(c.is_fixture,false) = false
      AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                  WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%')
    GROUP BY c.source, c.platform, c.match_class, c.price_currency
  ) z;

  SELECT c.price_currency INTO v_price_ccy
  FROM public.product_market_competitors c
  WHERE c.tenant_id = v_uid AND c.product_id = p_product_id
    AND upper(coalesce(c.country_code,'')) = v_c AND coalesce(c.is_fixture,false) = false
    AND c.price_original IS NOT NULL AND c.price_currency IS NOT NULL
    AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%')
  GROUP BY c.price_currency ORDER BY count(*) DESC, c.price_currency LIMIT 1;

  IF v_price_ccy IS NULL THEN
    v_summary := jsonb_build_object('observation','UNKNOWN','currency',NULL,
      'offers',0,'distinct_sellers',NULL,'sellers',NULL,'distinct_sellers_known',false,
      'low',NULL,'median',NULL,'high',NULL,'exact_offers',0,'comparable_offers',0,
      'note','No competitor prices observed for this product in this market yet.');
  ELSE
    SELECT jsonb_build_object('observation','OBSERVED','currency',v_price_ccy,
      'offers', count(*),
      'distinct_sellers', count(DISTINCT c.competitor_identity) FILTER (WHERE c.competitor_identity IS NOT NULL AND lower(btrim(c.competitor_identity)) NOT IN ('listing','unnamed offer') AND btrim(c.competitor_identity) <> ''),
      'sellers', count(DISTINCT c.competitor_identity) FILTER (WHERE c.competitor_identity IS NOT NULL AND lower(btrim(c.competitor_identity)) NOT IN ('listing','unnamed offer') AND btrim(c.competitor_identity) <> ''),
      'distinct_sellers_known', bool_and(c.competitor_identity IS NOT NULL AND lower(btrim(c.competitor_identity)) NOT IN ('listing','unnamed offer') AND btrim(c.competitor_identity) <> ''),
      'unidentified_listings', count(*) FILTER (WHERE c.competitor_identity IS NULL OR lower(btrim(c.competitor_identity)) IN ('listing','unnamed offer') OR btrim(c.competitor_identity) = ''),
      'low', min(c.price_original), 'high', max(c.price_original),
      'median', percentile_cont(0.5) WITHIN GROUP (ORDER BY c.price_original),
      'exact_offers', count(*) FILTER (WHERE c.match_class='EXACT_PRODUCT'),
      'comparable_offers', count(*) FILTER (WHERE c.match_class='CLOSE_COMPARABLE'),
      'excluded_other_currency',
        (SELECT count(*) FROM public.product_market_competitors x
         WHERE x.tenant_id=v_uid AND x.product_id=p_product_id
           AND upper(coalesce(x.country_code,''))=v_c AND coalesce(x.is_fixture,false)=false
           AND x.price_original IS NOT NULL AND x.price_currency IS DISTINCT FROM v_price_ccy
           AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                       WHERE r.analyse_cleared AND upper(x.source) LIKE upper(r.source_provider)||'%')),
      'note','Offers are observed listings, not necessarily distinct sellers; single-currency range.')
    INTO v_summary
    FROM public.product_market_competitors c
    WHERE c.tenant_id=v_uid AND c.product_id=p_product_id
      AND upper(coalesce(c.country_code,''))=v_c AND coalesce(c.is_fixture,false)=false
      AND c.price_original IS NOT NULL AND c.price_currency=v_price_ccy
      AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                  WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%');
  END IF;

  SELECT jsonb_build_object(
    'observation', CASE WHEN count(*) FILTER (WHERE c.observable_ad_count IS NOT NULL) > 0 THEN 'OBSERVED' ELSE 'UNKNOWN' END,
    'competitors_with_ads', count(*) FILTER (WHERE coalesce(c.observable_ad_count,0) > 0),
    'observable_ads_total', sum(coalesce(c.observable_ad_count,0)),
    'platforms', coalesce(jsonb_agg(DISTINCT c.ad_platform) FILTER (WHERE c.ad_platform IS NOT NULL), '[]'::jsonb))
  INTO v_ad
  FROM public.product_market_competitors c
  WHERE c.tenant_id=v_uid AND c.product_id=p_product_id
    AND upper(coalesce(c.country_code,''))=v_c AND coalesce(c.is_fixture,false)=false
    AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%');

  SELECT greatest(max(c.observed_at), max(c.price_observed_at)) INTO v_fresh
  FROM public.product_market_competitors c
  WHERE c.tenant_id=v_uid AND c.product_id=p_product_id
    AND upper(coalesce(c.country_code,''))=v_c AND coalesce(c.is_fixture,false)=false
    AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%');

  RETURN jsonb_build_object(
    'status','ok','product_id',p_product_id,'country_code',v_c,
    'count', v_offers,
    'competitors', '[]'::jsonb,
    'offers_aggregate', v_groups,
    'price_summary', v_summary,
    'ad_summary', v_ad,
    'freshness', jsonb_build_object('newest_observed_at',v_fresh,
       'stale', CASE WHEN v_fresh IS NULL THEN NULL ELSE (now()-v_fresh) > make_interval(days=>v_stale_days) END,
       'stale_after_days', v_stale_days),
    'authority','REFERENCE_ONLY', 'source_contract','product_market_competitors',
    'rights_enforcement', jsonb_build_object(
       'applied_at','evidence_boundary',
       'only_analyse_cleared_sources', true,
       'excluded_uncleared_offers', coalesce(v_excluded,0),
       'note','Competitor observations from sources without analyse_cleared (e.g. eBay) are excluded from counts, price range and ad summary and are not shown to the customer. Raw observations are retained for audit.'),
    'invariants', jsonb_build_object('server_owned_auth_uid',true,'tenant_market_scoped',true,
       'single_currency_range',true,'unknown_not_zero',true,'reference_only',true,
       'offers_not_equated_to_sellers',true,'verbatim_seller_list_withheld',true,
       'placeholder_sellers_excluded',true,
       'only_analyse_cleared_sources_in_decision',true),
    'contract','pulse_product_competitor_evidence_v2_aggregated');
END; $function$;
