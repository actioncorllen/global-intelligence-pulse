-- STRATELOQ — BE381. Final competitor-identity integrity: distinguish marketplace CHANNELS from
-- individual (verified) MERCHANTS from UNIDENTIFIED listings; safely reclassify the three recovered
-- Irish exact-product observations. Applied to production via authenticated execute_sql; recorded in
-- supabase_migrations.schema_migrations (version 20261202200000). Integrity/quality only — NO change
-- to rights gating, display_cleared, scores, prices, provider calls, or acquisitions ($0). GOLD 11/22
-- unchanged; no GPD gate closed.
--
-- WHY (demonstrated in BE380): the lone IE "exact-product distinct seller" was competitor_identity
-- 'eBay' — a MARKETPLACE CHANNEL, not an individual merchant — yet it counted as a verified distinct
-- seller (verified_distinct_sellers=1). A marketplace must not count as a verified distinct merchant
-- unless the actual merchant identity is independently established. The same latent defect existed in
-- fn_pmc_monday_block.seller_presence (count(DISTINCT competitor_identity) with only a NULL guard).
--
-- GERMAN RE-EXAMINATION (BE381 A.4/A.5): all 40 DE observations were re-read with German product
-- terminology. Every non-empty DE title is a Schuhschrank (shoe cabinet) or Schuhregal (shoe rack);
-- the five with "Türen"/"Klapptüren" denote the cabinet's own hinged doors, NOT over-door mounting;
-- none contains häng-/Hängeorganizer/Tasche/Organizer. So DE 0-exact is a GENUINE product-class
-- mismatch (free-standing furniture, not an over-door hanging organizer), proven in German — NOT a
-- foreign-language token artefact. There is no missed German over-door organizer, so cross-language
-- token-synonym normalization is NOT a demonstrated-missing capability and is deliberately NOT added
-- (A.6 — implement only demonstrated missing normalization).
--
-- CHANGES:
--  1) Helper fn_competitor_identity_class(identity, kind) -> 'VERIFIED_MERCHANT' | 'MARKETPLACE_CHANNEL'
--     | 'UNIDENTIFIED'. UNIDENTIFIED for placeholders ('listing','unnamed offer', empty/NULL) and for
--     any row without a resolved marketplace seller (competitor_kind <> 'MARKETPLACE_SELLER', e.g. a
--     keyword-discovered CATEGORY_LISTING whose seller was never resolved). MARKETPLACE_CHANNEL for
--     known marketplace platform names (ebay, amazon, aliexpress, etsy, walmart, ...). VERIFIED_MERCHANT
--     only when competitor_kind='MARKETPLACE_SELLER' AND the identity is neither a platform nor a
--     placeholder. (Shared "identity resolution architecture" reused by both readers.)
--  2) fn_product_competitor_evidence — distinct-seller counts now count ONLY VERIFIED_MERCHANT
--     identities; marketplace channels are preserved SEPARATELY as marketplace_channels (names) +
--     marketplace_channel_count; unidentified listings reported as unidentified_listings. Preserves
--     the rights-safe literals (verbatim_seller_list_withheld, competitors '[]').
--  3) fn_pmc_monday_block — seller_presence.distinct_sellers now = verified merchants; adds
--     verified_distinct_merchants, marketplace_channel_count, unidentified_listings as COUNTS only
--     (no channel NAMES on this customer surface, to keep verbatim identities withheld).
--  4) Reclassify the 3 IE over-door observations CLOSE_COMPARABLE -> EXACT_PRODUCT, preserving
--     observed_at, source, country, competitor_identity and competitor_kind (CATEGORY_LISTING — seller
--     NOT resolved). They become exact-product OBSERVATIONS, not verified merchants.
--
-- VERIFICATION (prod): IE evidence read EXACT group -> verified_distinct_sellers=0,
-- marketplace_channels=["eBay"], unidentified_listings=3, exact_offers=4, price €10.07 preserved;
-- selftests brightdata_integration 10/10, product_competitor_evidence 6/6, gpd01_aggregate_display 5/5.
-- The CREATE OR REPLACE bodies and the UPDATE below are the exact deployed statements.

-- === 1) shared identity-class helper ===
CREATE OR REPLACE FUNCTION public.fn_competitor_identity_class(p_identity text, p_kind text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  SELECT CASE
    WHEN p_identity IS NULL OR btrim(p_identity) = ''
         OR lower(btrim(p_identity)) IN ('listing','unnamed offer') THEN 'UNIDENTIFIED'
    WHEN lower(btrim(p_identity)) ~ '^(ebay|amazon|aliexpress|alibaba|etsy|walmart|wish|temu|otto|kaufland|allegro|cdiscount|bol|fnac|shopee|lazada|rakuten|mercadolibre|mercado libre|idealo|kelkoo|google shopping)($|[^a-z])'
         THEN 'MARKETPLACE_CHANNEL'
    WHEN upper(coalesce(p_kind,'')) = 'MARKETPLACE_SELLER' THEN 'VERIFIED_MERCHANT'
    ELSE 'UNIDENTIFIED'
  END;
$function$;

-- === 2) fn_product_competitor_evidence : marketplace/merchant/unidentified distinction ===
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

  -- BE381: VERIFIED_MERCHANT = resolved marketplace seller that is neither a marketplace platform nor
  -- a placeholder. Marketplace channels preserved separately; placeholders/unresolved = unidentified.
  SELECT coalesce(jsonb_agg(g ORDER BY g->>'currency', g->>'match_class'), '[]'::jsonb) INTO v_groups FROM (
    SELECT jsonb_build_object(
      'source', c.source, 'platform', c.platform, 'match_class', c.match_class,
      'match_label', CASE c.match_class WHEN 'EXACT_PRODUCT' THEN 'Exact product'
                     WHEN 'CLOSE_COMPARABLE' THEN 'Comparable product' ELSE coalesce(c.match_class,'Unclassified') END,
      'currency', c.price_currency,
      'observed_offers', count(*),
      'offers_with_price', count(*) FILTER (WHERE c.price_original IS NOT NULL),
      'distinct_sellers', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'verified_distinct_sellers', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'verified_distinct_merchants', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'distinct_sellers_known', (count(*) > 0 AND bool_and(public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT')),
      'sellers_with_identity', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'marketplace_channels', coalesce(jsonb_agg(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='MARKETPLACE_CHANNEL'), '[]'::jsonb),
      'marketplace_channel_count', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='MARKETPLACE_CHANNEL'),
      'unidentified_listings', count(*) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='UNIDENTIFIED'),
      'price_low', min(c.price_original) FILTER (WHERE c.price_original IS NOT NULL),
      'price_high', max(c.price_original) FILTER (WHERE c.price_original IS NOT NULL),
      'price_source_class', max(c.price_source_class),
      'newest_observed_at', greatest(max(c.observed_at), max(c.price_observed_at)),
      'confidence', max(c.confidence), 'authority','REFERENCE_ONLY',
      'limitations', 'Distinct-seller count reflects only VERIFIED individual merchants (a resolved marketplace seller that is neither a marketplace platform nor an unidentified placeholder). Marketplace channels (e.g. eBay) are preserved separately as marketplace_channels and are NOT counted as distinct merchants. Unidentified / keyword-discovered listings without a resolved seller are reported as unidentified_listings, never as sellers. Offer count is a listing count, not a seller count.'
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
      'distinct_sellers', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'sellers', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'verified_distinct_merchants', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'distinct_sellers_known', (count(*) > 0 AND bool_and(public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT')),
      'marketplace_channels', coalesce(jsonb_agg(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='MARKETPLACE_CHANNEL'), '[]'::jsonb),
      'marketplace_channel_count', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='MARKETPLACE_CHANNEL'),
      'unidentified_listings', count(*) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='UNIDENTIFIED'),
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
       'note','Competitor observations from sources without analyse_cleared (e.g. eBay Browse) are excluded from counts, price range and ad summary and are not shown to the customer. Raw observations are retained for audit.'),
    'invariants', jsonb_build_object('server_owned_auth_uid',true,'tenant_market_scoped',true,
       'single_currency_range',true,'unknown_not_zero',true,'reference_only',true,
       'offers_not_equated_to_sellers',true,'verbatim_seller_list_withheld',true,
       'placeholder_sellers_excluded',true,
       'marketplace_channels_separated_from_merchants',true,
       'verified_merchant_requires_resolved_seller',true,
       'only_analyse_cleared_sources_in_decision',true),
    'contract','pulse_product_competitor_evidence_v2_aggregated');
END; $function$;

-- === 3) fn_pmc_monday_block : seller_presence counts verified merchants only (no channel names) ===
CREATE OR REPLACE FUNCTION public.fn_pmc_monday_block(p_tenant uuid, p_product uuid, p_country text, p_market_currency text DEFAULT 'EUR'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_tenant uuid;
  v_c text := upper(btrim(coalesce(p_country,'')));
  j jsonb;
  v_sellers jsonb;
BEGIN
  IF v_uid IS NOT NULL AND p_tenant IS DISTINCT FROM v_uid THEN
    RETURN jsonb_build_object('status','cross_tenant_rejected','contract','pulse_monday_competitor_block_v2');
  END IF;
  v_tenant := coalesce(v_uid, p_tenant);

  j := public.fn_pmc_summary(v_tenant, p_product, p_country, p_market_currency);

  SELECT jsonb_build_object(
      'distinct_sellers', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'verified_distinct_merchants', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'distinct_sellers_known', (count(*) > 0 AND bool_and(public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT')),
      'marketplace_channel_count', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='MARKETPLACE_CHANNEL'),
      'unidentified_listings', count(*) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='UNIDENTIFIED'),
      'observed_offers', count(*),
      'exact_match_present', coalesce(bool_or(c.match_class = 'EXACT_PRODUCT'), false),
      'verbatim_identities_withheld', true,
      'note','Aggregate seller presence only; distinct-seller count = VERIFIED individual merchants; marketplace channels (counted separately) and unidentified listings are NOT counted as distinct sellers; verbatim marketplace-seller identities withheld (rights-safe). Offers are observed listings, not necessarily distinct sellers.')
    INTO v_sellers
  FROM public.product_market_competitors c
  WHERE c.tenant_id = v_tenant AND c.product_id = p_product
    AND upper(coalesce(c.country_code,'')) = v_c
    AND c.match_class IN ('EXACT_PRODUCT','CLOSE_COMPARABLE')
    AND coalesce(c.is_fixture,false) = false
    AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%');

  RETURN jsonb_build_object(
    'status','ok',
    'seller_presence', coalesce(v_sellers, jsonb_build_object(
        'distinct_sellers', NULL, 'distinct_sellers_known', false, 'observed_offers', 0,
        'exact_match_present', false, 'verbatim_identities_withheld', true,
        'note','No analyse-cleared competitor offers observed for this product in this market.')),
    'where', (j->'advertising'->'platforms'),
    'observed_prices', (j->'market_price'),
    'competition_level', (j#>'{competition,level}'),
    'observable_ad_activity', (j->'advertising'->'observable_ads'),
    'advertising_platforms', (j->'advertising'->'platforms'),
    'creative_offer_patterns', (j->'advertising'->'creative_patterns'),
    'opportunity_gaps', (j->'opportunity_gaps'),
    'evidence_confidence', (j#>'{competition,confidence}'),
    'metrics_safety', 'observable only; never sales/revenue/ROAS/winning-ad; verbatim seller identities withheld (rights-safe aggregate)',
    'schedule_note', 'Monday-only cadence unchanged; no new recurring workflow.',
    'contract', 'pulse_monday_competitor_block_v2');
END; $function$;

-- === 4) Reclassify the 3 IE over-door observations CLOSE_COMPARABLE -> EXACT_PRODUCT ===
-- Preserves observed_at, source, country, competitor_identity and competitor_kind (CATEGORY_LISTING —
-- seller NOT resolved, so they count as exact-product OBSERVATIONS, never verified merchants).
UPDATE public.product_market_competitors
SET match_class = 'EXACT_PRODUCT',
    match_evidence = jsonb_build_object(
      'basis','be381_reclassified_exact_locale_spelling_normalized',
      'title', match_evidence->>'title',
      'reclassified_from','CLOSE_COMPARABLE',
      'note','Exact-product match recovered via BE380 British/American -ise/-ize normalization; product identity established from title; seller identity NOT resolved (category listing). Counts as an exact-product observation, not a verified merchant.')
WHERE source='BRIGHTDATA_ECOMMERCE' AND coalesce(is_fixture,false)=false AND country_code='IE'
  AND match_class='CLOSE_COMPARABLE'
  AND lower(match_evidence->>'title') LIKE '%organiser%'
  AND lower(match_evidence->>'title') LIKE '%door%';
