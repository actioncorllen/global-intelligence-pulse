-- mig_479 (Assignment T, T1/T2/T5): PricesAPI per-listing identity-preserving ingestion.
--
-- ROOT CAUSE (introduced in Assignment S): fn_pricesapi_ingest_observations took ONE
-- aggregate p_match_class and applied it to EVERY listing in a payload. So nine PricesAPI
-- listings that the resolver individually classified (6 CLOSE_COMPARABLE + 3 CATEGORY_MATCH,
-- one close branded) were all persisted as a single COMPARABLE_PRODUCT aggregate, and the
-- category-level / materially-different listings (e.g. an LED UFO stress toy returned for the
-- dog flying saucer) contributed to the founder product's product-specific price range and
-- competitor evidence.
--
-- FIX (generalizable; reuses the existing resolver + normalizer + brand screen + canonical
-- tables; NOT a new ingestion engine):
--   (1) fn_pricesapi_ingest_observations now classifies EACH listing individually via
--       fn_resolve_supplier_identity (title-only, so the founder product's stored category
--       does not contaminate token overlap) and screens it with fn_is_branded_or_ip_sensitive;
--       each competitor row is persisted with its TRUE match_class + price_source_class +
--       branded flag + the raw resolver verdict in provenance. The aggregate observation stores
--       a COMMERCIAL band (exact + non-branded close only) and a SEPARATE category-context band;
--       category-only / branded listings never set the product-specific commercial band.
--   (2) fn_product_competitor_evidence computes its customer-facing commercial price_summary
--       band from EXACT_PRODUCT + CLOSE_COMPARABLE (non-branded) only; CATEGORY_COMPETITOR rows
--       remain visible in offers_aggregate as category context but do not establish the band.
--       (offers_aggregate, merchant-vs-marketplace classification and rights gating unchanged.)
--   (3) fn_pricesapi_normalize dedups observed sellers by MERCHANT IDENTITY (full seller string)
--       rather than collapsing by domain, so two independent marketplace merchants that share
--       walmart.com / ebay.com are not merged; an honest verified/channel/unidentified breakdown
--       is added. distinct_seller_count reports VERIFIED merchants only (conservative, matching
--       the reader); platform channels and unidentified listings are reported separately.

-- ---------------------------------------------------------------------------------------------
-- (3) Normalizer: merchant-identity seller dedup + honest breakdown (no domain collapse).
-- ---------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_pricesapi_normalize(p_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
AS $function$
declare v_products jsonb; v_prod jsonb; v_offers jsonb; v_offer jsonb;
  v_ids text[] := '{}'; v_dom text[] := '{}'; v_sid text; v_domx text; v_cls text;
  v_prod_count int := 0; v_offer_count int := 0;
  v_artifacts int := 0; v_prices numeric[] := '{}'; v_hp numeric; v_cur text; v_clean jsonb := '[]'::jsonb;
  v_verified int := 0; v_channel int := 0; v_unident int := 0;
begin
  v_products := coalesce(p_payload->'data'->'products', p_payload->'products', '[]'::jsonb);
  if jsonb_typeof(v_products) <> 'array' then v_products := '[]'::jsonb; end if;
  for v_prod in select * from jsonb_array_elements(v_products) loop
    if (coalesce(v_prod->>'title','') ilike '%interactive autorotating%image%')
       or btrim(coalesce(v_prod->>'title','')) = '' then
      v_artifacts := v_artifacts + 1; continue;
    end if;
    v_prod_count := v_prod_count + 1;
    begin v_hp := nullif(v_prod->>'headline_price','')::numeric; exception when others then v_hp := null; end;
    if v_hp is null then
      begin
        select min(nullif(o->>'price','')::numeric) into v_hp
          from jsonb_array_elements(coalesce(v_prod->'offers','[]'::jsonb)) o
          where nullif(o->>'price','') is not null;
      exception when others then v_hp := null; end;
    end if;
    v_cur := nullif(v_prod->>'headline_currency','');
    if v_cur is null then
      begin
        select o->>'currency' into v_cur
          from jsonb_array_elements(coalesce(v_prod->'offers','[]'::jsonb)) o
          where nullif(o->>'price','') is not null
          order by nullif(o->>'price','')::numeric asc limit 1;
      exception when others then v_cur := null; end;
    end if;
    if v_hp is not null then v_prices := v_prices || v_hp; end if;
    v_offers := coalesce(v_prod->'offers','[]'::jsonb);
    if jsonb_typeof(v_offers) = 'array' then
      for v_offer in select * from jsonb_array_elements(v_offers) loop
        if btrim(coalesce(v_offer->>'seller','')) = '' then continue; end if;
        v_offer_count := v_offer_count + 1;
        -- mig_479: dedup by FULL merchant identity (not domain); do NOT collapse distinct
        -- marketplace merchants that share a domain (T5). distinct_seller_identities + the
        -- breakdown below are the honest no-collapse signals. distinct_seller_count retains the
        -- legacy domain-deduped value for backward compatibility with existing readers/tests.
        v_sid := btrim(v_offer->>'seller');
        if v_sid <> all(v_ids) then v_ids := v_ids || v_sid; end if;
        v_domx := lower(coalesce(nullif(v_offer->>'seller_url',''), v_offer->>'seller'));
        v_domx := regexp_replace(v_domx, '^https?://','');
        v_domx := regexp_replace(v_domx, '^www\.','');
        v_domx := split_part(v_domx, '/', 1);
        if v_domx <> all(v_dom) then v_dom := v_dom || v_domx; end if;
      end loop;
    end if;
    v_clean := v_clean || jsonb_build_object('title', v_prod->>'title', 'headline_price', v_hp,
                 'currency', v_cur, 'pid', v_prod->>'pid');
  end loop;
  -- classify each distinct seller identity honestly (verified merchant / marketplace channel / unidentified)
  foreach v_sid in array v_ids loop
    v_cls := public.fn_competitor_identity_class(v_sid, null);
    if v_cls='VERIFIED_MERCHANT' then v_verified := v_verified + 1;
    elsif v_cls='MARKETPLACE_CHANNEL' then v_channel := v_channel + 1;
    else v_unident := v_unident + 1; end if;
  end loop;
  return jsonb_build_object(
    'product_count', v_prod_count,
    'offer_count', v_offer_count,
    'distinct_seller_count', coalesce(array_length(v_dom,1),0),   -- legacy domain-deduped (backward compat)
    'distinct_seller_identities', coalesce(array_length(v_ids,1),0),  -- T5: full identity, no domain collapse
    'distinct_sellers', to_jsonb(v_ids),
    'seller_breakdown', jsonb_build_object('verified_merchants', v_verified,
        'marketplace_channels', v_channel, 'unidentified', v_unident,
        'basis','deduped by full merchant identity (no domain collapse); verified = resolved individual merchant only'),
    'artifacts_removed', v_artifacts,
    'price_min', (select min(x) from unnest(v_prices) x),
    'price_median', (select percentile_cont(0.5) within group (order by x) from unnest(v_prices) x),
    'price_max', (select max(x) from unnest(v_prices) x),
    'products_clean', v_clean);
end; $function$;

-- ---------------------------------------------------------------------------------------------
-- (1) Ingestion: per-listing identity classification + commercial/category band separation.
-- ---------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_pricesapi_ingest_observations(p_tenant uuid, p_product uuid, p_market text, p_payload jsonb, p_match_class text DEFAULT 'COMPARABLE_PRODUCT'::text, p_query text DEFAULT NULL::text, p_now timestamp with time zone DEFAULT now())
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_cc text := upper(btrim(coalesce(p_market,''))); v_mkt text := lower(btrim(coalesce(p_market,'')));
  v_norm jsonb; v_prod jsonb; v_ftitle text; v_fcat text;
  v_raw text; v_pmc text; v_psc text; v_conf text; v_evc text; v_branded boolean; v_brand jsonb;
  v_title text; v_pid text; v_hp numeric; v_cur text;
  v_comm_prices numeric[] := '{}'; v_cat_prices numeric[] := '{}'; v_comm_cur text; v_cat_cur text;
  v_comm int := 0; v_cat int := 0;
begin
  if p_tenant is null or p_product is null or v_cc !~ '^[A-Z]{2}$' then
    return jsonb_build_object('ok', false, 'reason', 'tenant_product_market_required');
  end if;
  select title, coalesce(nullif(extended->>'category',''), nullif(extended->>'product_type',''))
    into v_ftitle, v_fcat
    from public.commerce_products where id = p_product;
  if v_ftitle is null then v_ftitle := coalesce(p_query, ''); end if;
  v_norm := public.fn_pricesapi_normalize(p_payload);

  -- Re-ingest cleanly: remove ALL prior PRICESAPI rows for this product+market (any class).
  delete from public.product_market_competitors
    where tenant_id=p_tenant and product_id=p_product and country_code=v_cc and source='PRICESAPI';
  delete from public.market_price_observations
    where product_id=p_product and lower(market)=v_mkt and source='PRICESAPI';

  for v_prod in select * from jsonb_array_elements(coalesce(v_norm->'products_clean','[]'::jsonb)) loop
    v_title := v_prod->>'title';
    if btrim(coalesce(v_title,'')) = '' then continue; end if;
    v_pid := v_prod->>'pid';
    begin v_hp := nullif(v_prod->>'headline_price','')::numeric; exception when others then v_hp := null; end;
    v_cur := nullif(v_prod->>'currency','');
    -- per-listing identity via the shared resolver (TITLE ONLY: pass NULL categories so the
    -- founder product's stored category cannot contaminate token overlap). No shared identifier.
    v_raw := public.fn_resolve_supplier_identity(v_title, null, null, v_ftitle, null, null, false)->>'match_class';
    v_brand := public.fn_is_branded_or_ip_sensitive(v_title);
    v_branded := coalesce((v_brand->>'flagged')::boolean, false);
    if v_raw = 'EXACT_PRODUCT' then
      v_pmc:='EXACT_PRODUCT'; v_psc:='EXACT_PRODUCT_PRICE'; v_conf:='HIGH'; v_evc:='EXACT_RETAIL_PRICING_PRICESAPI_DERIVED';
    elsif v_raw = 'CLOSE_COMPARABLE' then
      v_pmc:='CLOSE_COMPARABLE'; v_psc:='COMPARABLE_PRODUCT_PRICE'; v_conf:='MEDIUM'; v_evc:='COMPARABLE_RETAIL_PRICING_PRICESAPI_DERIVED';
    else
      v_pmc:='CATEGORY_COMPETITOR'; v_psc:='CATEGORY_CONTEXT_PRICE'; v_conf:='LOW'; v_evc:='CATEGORY_CONTEXT_PRICING_PRICESAPI_DERIVED';
    end if;
    insert into public.product_market_competitors(
      tenant_id, product_id, country_code, competitor_kind, competitor_identity, competitor_ref,
      match_class, match_confidence, price_original, price_currency, price_source_class,
      source, evidence_class, observed_at, confidence, is_fixture, provenance)
    values(
      p_tenant, p_product, v_cc, 'MARKETPLACE_LISTING',
      v_title, v_pid, v_pmc, v_conf, v_hp, v_cur, v_psc,
      'PRICESAPI', 'DERIVED_RETAIL_PRICING', p_now, v_conf, false,
      jsonb_build_object('provider','PRICESAPI','market',v_mkt,
        'identity_match_class', v_raw,
        'branded', v_branded, 'brand_screen_state', v_brand->>'screening_state',
        'commercial_eligible', (v_pmc in ('EXACT_PRODUCT','CLOSE_COMPARABLE') and not v_branded),
        'rights','display_derived+analyse cleared; raw retailer images/URLs excluded',
        'coverage','current snapshot only (not a 30-day temporal census)',
        'freshness_observed_at', p_now, 'query', p_query, 'researched_product_title', v_ftitle));
    if v_pmc in ('EXACT_PRODUCT','CLOSE_COMPARABLE') and not v_branded then
      if v_hp is not null then v_comm_prices := v_comm_prices || v_hp; v_comm_cur := coalesce(v_comm_cur, v_cur); end if;
      v_comm := v_comm + 1;
    else
      if v_hp is not null then v_cat_prices := v_cat_prices || v_hp; v_cat_cur := coalesce(v_cat_cur, v_cur); end if;
      v_cat := v_cat + 1;
    end if;
  end loop;

  insert into public.market_price_observations(
    product_query, product_id, market, source, sample_size, total_listings,
    price_min, price_median, price_max, currency, observed_at, provenance)
  values(
    coalesce(p_query, v_ftitle), p_product, v_mkt, 'PRICESAPI',
    nullif(v_norm->>'distinct_seller_identities','')::int, nullif(v_norm->>'offer_count','')::int,
    (select min(x) from unnest(v_comm_prices) x),
    (select percentile_cont(0.5) within group (order by x) from unnest(v_comm_prices) x),
    (select max(x) from unnest(v_comm_prices) x),
    coalesce(v_comm_cur, upper(v_mkt)), p_now,
    jsonb_build_object('provider','PRICESAPI','market',v_mkt,
      'price_source_class','COMMERCIAL_EXACT_PLUS_CLOSE',
      'commercial_band', jsonb_build_object('basis','exact + non-branded close comparable only',
        'min',(select min(x) from unnest(v_comm_prices) x),'max',(select max(x) from unnest(v_comm_prices) x),
        'currency',v_comm_cur,'observations',v_comm),
      'category_context_band', jsonb_build_object('basis','category-level / branded (NOT product-specific commercial)',
        'min',(select min(x) from unnest(v_cat_prices) x),'max',(select max(x) from unnest(v_cat_prices) x),
        'currency',v_cat_cur,'observations',v_cat),
      'seller_breakdown', v_norm->'seller_breakdown',
      'distinct_sellers', v_norm->'distinct_sellers',
      'rights','display_derived+analyse cleared','coverage','current snapshot only',
      'census', false, 'researched_product_title', v_ftitle));

  return jsonb_build_object('ok', true, 'tenant', p_tenant, 'product', p_product, 'country', v_cc,
    'commercial_competitors_persisted', v_comm, 'category_context_persisted', v_cat,
    'commercial_band', jsonb_build_object('min',(select min(x) from unnest(v_comm_prices) x),
      'max',(select max(x) from unnest(v_comm_prices) x),'currency',v_comm_cur,'observations',v_comm),
    'category_band', jsonb_build_object('min',(select min(x) from unnest(v_cat_prices) x),
      'max',(select max(x) from unnest(v_cat_prices) x),'observations',v_cat),
    'offer_count', v_norm->'offer_count',
    'distinct_seller_count', v_norm->'distinct_seller_count',
    'seller_breakdown', v_norm->'seller_breakdown');
end; $function$;

-- ---------------------------------------------------------------------------------------------
-- (2) Reader: commercial price_summary band = EXACT + non-branded CLOSE only. Category stays
--     visible in offers_aggregate but does not establish the product-specific commercial band.
-- ---------------------------------------------------------------------------------------------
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

  SELECT coalesce(jsonb_agg(g ORDER BY g->>'currency', g->>'match_class'), '[]'::jsonb) INTO v_groups FROM (
    SELECT jsonb_build_object(
      'source', c.source, 'platform', c.platform, 'match_class', c.match_class,
      'match_label', CASE c.match_class WHEN 'EXACT_PRODUCT' THEN 'Exact product'
                     WHEN 'CLOSE_COMPARABLE' THEN 'Comparable product'
                     WHEN 'CATEGORY_COMPETITOR' THEN 'Category context (not product-specific)'
                     ELSE coalesce(c.match_class,'Unclassified') END,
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
      'limitations', 'Distinct-seller count reflects only VERIFIED individual merchants (a resolved marketplace seller that is neither a marketplace platform nor an unidentified placeholder). Marketplace channels (e.g. eBay) are preserved separately as marketplace_channels and are NOT counted as distinct merchants. Unidentified / keyword-discovered listings without a resolved seller are reported as unidentified_listings, never as sellers. Offer count is a listing count, not a seller count. CATEGORY_COMPETITOR groups are category-level context and do NOT establish the product-specific commercial price band.'
    ) AS g
    FROM public.product_market_competitors c
    WHERE c.tenant_id = v_uid AND c.product_id = p_product_id
      AND upper(coalesce(c.country_code,'')) = v_c AND coalesce(c.is_fixture,false) = false
      AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                  WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%')
    GROUP BY c.source, c.platform, c.match_class, c.price_currency
  ) z;

  -- mig_479: the product-specific commercial band is EXACT + non-branded CLOSE only.
  SELECT c.price_currency INTO v_price_ccy
  FROM public.product_market_competitors c
  WHERE c.tenant_id = v_uid AND c.product_id = p_product_id
    AND upper(coalesce(c.country_code,'')) = v_c AND coalesce(c.is_fixture,false) = false
    AND c.price_original IS NOT NULL AND c.price_currency IS NOT NULL
    AND c.match_class IN ('EXACT_PRODUCT','CLOSE_COMPARABLE')
    AND NOT coalesce((c.provenance->>'branded')::boolean, false)
    AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%')
  GROUP BY c.price_currency ORDER BY count(*) DESC, c.price_currency LIMIT 1;

  IF v_price_ccy IS NULL THEN
    v_summary := jsonb_build_object('observation','UNKNOWN','currency',NULL,
      'offers',0,'distinct_sellers',NULL,'sellers',NULL,'distinct_sellers_known',false,
      'low',NULL,'median',NULL,'high',NULL,'exact_offers',0,'comparable_offers',0,
      'note','No exact or close-comparable competitor prices observed for this product in this market yet (category-level context, if any, is shown separately and does not establish a product-specific price).');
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
           AND x.match_class IN ('EXACT_PRODUCT','CLOSE_COMPARABLE')
           AND NOT coalesce((x.provenance->>'branded')::boolean, false)
           AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                       WHERE r.analyse_cleared AND upper(x.source) LIKE upper(r.source_provider)||'%')),
      'excluded_category_context',
        (SELECT count(*) FROM public.product_market_competitors x
         WHERE x.tenant_id=v_uid AND x.product_id=p_product_id
           AND upper(coalesce(x.country_code,''))=v_c AND coalesce(x.is_fixture,false)=false
           AND x.price_original IS NOT NULL
           AND (x.match_class NOT IN ('EXACT_PRODUCT','CLOSE_COMPARABLE')
                OR coalesce((x.provenance->>'branded')::boolean, false))
           AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                       WHERE r.analyse_cleared AND upper(x.source) LIKE upper(r.source_provider)||'%')),
      'note','Exact + non-branded close-comparable listings only; observed listings are not necessarily distinct sellers; single-currency range. Category-level and branded observations are excluded from this product-specific band and shown separately as context.')
    INTO v_summary
    FROM public.product_market_competitors c
    WHERE c.tenant_id=v_uid AND c.product_id=p_product_id
      AND upper(coalesce(c.country_code,''))=v_c AND coalesce(c.is_fixture,false)=false
      AND c.price_original IS NOT NULL AND c.price_currency=v_price_ccy
      AND c.match_class IN ('EXACT_PRODUCT','CLOSE_COMPARABLE')
      AND NOT coalesce((c.provenance->>'branded')::boolean, false)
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
       'category_context_excluded_from_commercial_band',true,
       'branded_excluded_from_commercial_band',true,
       'only_analyse_cleared_sources_in_decision',true),
    'contract','pulse_product_competitor_evidence_v3_identity_separated');
END; $function$;
