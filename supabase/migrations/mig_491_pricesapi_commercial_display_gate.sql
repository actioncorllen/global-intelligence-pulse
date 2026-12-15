-- mig_491 — PricesAPI commercial-display gate (L07 zero-credit completion, Task 1)
-- Enforce: PricesAPI-derived evidence is DISPLAYED to paying subscribers ONLY while the
-- authorized commercial plan is active. Retention of independently-derived intelligence
-- (PA.02) does NOT grant commercial display rights. Fail-closed: default OFF; withheld
-- during the 18 Dec -> 7 Jan dormant period and until the $49 Developer plan activates
-- (pinned 7 Jan 2027). Reuses the existing catalogue_source_rights enforcement table.
-- Prepared/consolidated in commit 5ad8cfa (docs §L07-B-FE-CONSOLIDATED item 4a / §L07-PRICESAPI-PLAN-CONFIRMED §3-4).
-- No provider call, no commercial activation, no new integration.

-- 1. Display-active flag on the existing rights table (default OFF = fail-closed).
ALTER TABLE public.catalogue_source_rights
  ADD COLUMN IF NOT EXISTS commercial_display_active boolean NOT NULL DEFAULT false;

-- Explicit dormant state for PricesAPI (paid plan not yet active; pinned 7 Jan 2027).
UPDATE public.catalogue_source_rights
   SET commercial_display_active = false, updated_at = now()
 WHERE source_provider = 'PRICESAPI';

-- 2. Reusable gate helper: display permitted only when the plan is active AND the
--    standing derived-display rights hold. Owner-run (SECURITY DEFINER); callers are
--    the SECURITY DEFINER readers below.
CREATE OR REPLACE FUNCTION public.fn_pricesapi_display_active()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT COALESCE(
    (SELECT commercial_display_active AND display_derived_cleared AND provider_display_grant
       FROM public.catalogue_source_rights
      WHERE source_provider = 'PRICESAPI'),
    false);
$function$;
REVOKE ALL ON FUNCTION public.fn_pricesapi_display_active() FROM anon, authenticated;

-- 3. Gate the dedicated subscriber comparable reader: withhold when display inactive.
CREATE OR REPLACE FUNCTION public.fn_pricesapi_research_read(p_product uuid, p_market text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_uid uuid := auth.uid(); v_cc text := upper(btrim(coalesce(p_market,''))); v_mkt text := lower(btrim(coalesce(p_market,'')));
  v_ent jsonb; v_owns boolean := false;
  v_rows jsonb; v_cmp_products int; v_min numeric; v_med numeric; v_max numeric; v_cur text;
  v_exact_products int := 0;
  v_cmp_sellers int; v_cmp_offers int; v_exact_sellers int; v_exact_offers int;
  v_cmp_obs_at timestamptz; v_exact_obs_at timestamptz;
begin
  if v_uid is null then return jsonb_build_object('status','unauthenticated'); end if;
  if p_product is null or v_cc !~ '^[A-Z]{2}$' then return jsonb_build_object('status','bad_request'); end if;
  v_ent := public.fn_entitlement_status();
  if coalesce((v_ent->>'active')::boolean, false) is not true then
    return jsonb_build_object('status','not_entitled','entitlement', v_ent,
      'note','PricesAPI-derived research requires an active entitlement'); end if;

  -- mig_491 commercial-display gate: fail-closed withhold while the PricesAPI commercial
  -- plan is inactive (dormant period / pre-paid-activation). Retention != display rights.
  if not public.fn_pricesapi_display_active() then
    return jsonb_build_object('status','ok','product_id',p_product,'country',v_cc,
      'has_pricesapi_evidence',false,
      'display_state','WITHHELD_COMMERCIAL_PLAN_INACTIVE',
      'note','PricesAPI comparable evidence is withheld (UNKNOWN) while the authorized commercial plan is not active. Retention of independently-derived intelligence does not grant commercial display to paying subscribers.');
  end if;

  select true into v_owns from public.commerce_products where id = p_product and user_id = v_uid;
  v_owns := coalesce(v_owns,false);

  select jsonb_agg(jsonb_build_object(
      'product_identity', coalesce(c.provenance->>'listing_title','comparable product'),
      'price', c.price_original, 'currency', c.price_currency,
      'price_source_class', c.price_source_class, 'match_class', c.match_class, 'observed_at', c.observed_at)
      order by c.price_original nulls last),
    count(*), min(c.price_original),
    percentile_cont(0.5) within group (order by c.price_original), max(c.price_original), min(c.price_currency)
  into v_rows, v_cmp_products, v_min, v_med, v_max, v_cur
  from public.product_market_competitors c
  where c.tenant_id = v_uid and c.product_id = p_product and c.country_code = v_cc
    and c.source = 'PRICESAPI' and coalesce(c.is_fixture,false) = false
    and c.price_source_class = 'COMPARABLE_PRODUCT_PRICE';

  select count(*) into v_exact_products
  from public.product_market_competitors c
  where c.tenant_id = v_uid and c.product_id = p_product and c.country_code = v_cc
    and c.source = 'PRICESAPI' and coalesce(c.is_fixture,false) = false
    and c.price_source_class = 'EXACT_PRODUCT_PRICE';

  if v_owns then
    select o.sample_size, o.total_listings, o.observed_at
      into v_cmp_sellers, v_cmp_offers, v_cmp_obs_at
      from public.market_price_observations o
      where o.product_id = p_product and lower(o.market) = v_mkt and o.source='PRICESAPI'
        and coalesce(o.provenance->>'price_source_class','COMPARABLE_PRODUCT_PRICE') = 'COMPARABLE_PRODUCT_PRICE'
      order by o.observed_at desc nulls last limit 1;
    select o.sample_size, o.total_listings, o.observed_at
      into v_exact_sellers, v_exact_offers, v_exact_obs_at
      from public.market_price_observations o
      where o.product_id = p_product and lower(o.market) = v_mkt and o.source='PRICESAPI'
        and coalesce(o.provenance->>'price_source_class','') = 'EXACT_PRODUCT_PRICE'
      order by o.observed_at desc nulls last limit 1;
  end if;

  if v_rows is null and v_exact_products = 0 then
    return jsonb_build_object('status','ok','product_id',p_product,'country',v_cc,'has_pricesapi_evidence',false,
      'note','no PricesAPI-derived evidence for this product+market (UNKNOWN; not fabricated)'); end if;

  return jsonb_build_object('status','ok','product_id',p_product,'country',v_cc,'has_pricesapi_evidence',true,
    'evidence_class','COMPARABLE_RETAIL_PRICING_PRICESAPI_DERIVED',
    'label','Comparable retail prices (PricesAPI-derived) — comparable products, NOT an exact-variant match',
    'comparable_products', v_cmp_products,
    'distinct_sellers', v_cmp_sellers,
    'offers', v_cmp_offers,
    'comparable_observed_at', v_cmp_obs_at,
    'comparable_price_min', v_min, 'comparable_price_median', v_med,
    'comparable_price_max', v_max, 'currency', v_cur,
    'comparable_products_list', v_rows,
    'exact_products', nullif(v_exact_products,0),
    'exact_product_sellers', v_exact_sellers,
    'exact_product_offers', v_exact_offers,
    'exact_observed_at', v_exact_obs_at,
    'saturation', 'UNKNOWN',
    'saturation_note', 'Comparable retail competition alone does not establish overall market saturation.',
    'metric_basis', 'comparable_products counts distinct comparable PRODUCTS (one representative retail price each). '
      || 'distinct_sellers counts distinct observed seller domains for those comparable products, deduplicated within a single '
      || 'current snapshot (per-product counts are NOT summed); offers counts observed listings. These are NOT exact-product '
      || 'sellers and NOT a complete market census. exact_product_* are populated only where authoritative exact-product identity '
      || 'was observed; otherwise UNKNOWN. Missing evidence is UNKNOWN and never implies a favourable competition assessment. '
      || 'Comparable metrics share comparable_observed_at; exact metrics share exact_observed_at — never combine the two snapshots. '
      || 'Branded / brand-IP-held-out and category-level listings are excluded from this comparable band and shown only as context.',
    'coverage','current snapshot only (not a 30-day temporal census)',
    'observation', jsonb_build_object('observed_at', v_cmp_obs_at, 'exact_observed_at', v_exact_obs_at,
      'coverage','current snapshot only (not a 30-day temporal census)', 'is_market_census', false),
    'rights','display_derived+analyse cleared; raw retailer images/URLs and seller identifiers excluded',
    'isolation','tenant + product + country scoped; subscribers cannot invoke provider acquisition');
end; $function$;

-- 4. Gate the seller-evidence chokepoint feeding the subscriber Product Intelligence core:
--    exclude PricesAPI observed sellers while display inactive (propagates to
--    fn_stage1_early_opportunity_state -> fn_ecommerce_product_intelligence_core).
CREATE OR REPLACE FUNCTION public.fn_stage1_commerce_evidence(p_tenant uuid, p_product uuid, p_country text, p_freshness_hours integer DEFAULT 336)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_country,'')));
  v_fresh int := coalesce(p_freshness_hours, 336);
  cm record; v_units numeric; v_rev numeric; v_cnt int; v_providers text[];
  v_price numeric; v_ccy text; v_ebay boolean; v_sellers text[]; v_scount int;
  v_pa_sellers text[]; v_pa_scount int; v_combined int;
BEGIN
  IF v_fresh <= 0 THEN v_fresh := 336; END IF;

  SELECT count(*) AS c,
         max(nullif(s.value->>'sales_units','')::numeric) AS u,
         max(nullif(s.value->>'revenue','')::numeric) AS r,
         array_agg(DISTINCT s.value->>'source') AS provs
    INTO cm
  FROM public.commerce_signals s
  WHERE s.product_id=p_product AND s.signal_type='COMMERCE_PRODUCT_NATIVE'
    AND coalesce(s.value->>'market','')=v_mkt
    AND s.observed_at > now() - make_interval(hours => v_fresh);
  v_cnt := coalesce(cm.c,0); v_units := cm.u; v_rev := cm.r;
  v_providers := coalesce(cm.provs, ARRAY[]::text[]);

  SELECT observed_price, price_currency INTO v_price, v_ccy FROM public.commerce_products WHERE id=p_product;
  SELECT EXISTS(
    SELECT 1 FROM public.market_price_observations mpo
    JOIN public.monday_opportunity_registry r ON r.product_id=p_product
    CROSS JOIN LATERAL jsonb_array_elements(r.markets) m
    WHERE m->>'country'=v_mkt AND mpo.market=v_mkt AND mpo.source='EBAY_BROWSE'
      AND mpo.product_query = m->>'price_query' AND coalesce(mpo.total_listings,0) >= 2
  ) INTO v_ebay;

  SELECT array_agg(DISTINCT sid) INTO v_sellers FROM (
    SELECT nullif(btrim(e->'seller'->>'seller_id'),'') AS sid
      FROM public.commerce_signals s CROSS JOIN LATERAL jsonb_array_elements(coalesce(s.evidence,'[]'::jsonb)) e
      WHERE s.product_id=p_product AND s.signal_type='COMMERCE_PRODUCT_NATIVE' AND coalesce(s.value->>'market','')=v_mkt
    UNION
    SELECT nullif(btrim(extended->>'fastmoss_seller_id'),'') FROM public.commerce_products WHERE id=p_product
    UNION
    SELECT nullif(btrim(extended->>'kalodata_seller_id'),'') FROM public.commerce_products WHERE id=p_product
  ) q WHERE sid IS NOT NULL;
  v_scount := coalesce(array_length(v_sellers,1),0);

  -- mig_491 commercial-display gate: PricesAPI observed sellers (a customer-facing derived
  -- surface) are included ONLY while the PricesAPI commercial plan is active. While inactive
  -- the whole PricesAPI leg is withheld (fail-closed) -> pricesapi_observed_distinct = NULL.
  SELECT array_agg(DISTINCT k) INTO v_pa_sellers FROM (
    SELECT public.fn_pricesapi_observed_seller_key(x.seller) AS k
    FROM public.product_market_competitors c
    CROSS JOIN LATERAL (
      SELECT c.competitor_identity AS seller
      UNION ALL
      SELECT jsonb_array_elements_text(coalesce(c.provenance->'offer_sellers','[]'::jsonb))
    ) x
    WHERE c.tenant_id = p_tenant AND c.product_id = p_product
      AND upper(coalesce(c.country_code,'')) = v_mkt
      AND c.source = 'PRICESAPI' AND coalesce(c.is_fixture,false) = false
      AND c.match_class IN ('EXACT_PRODUCT','CLOSE_COMPARABLE')
      AND NOT coalesce((c.provenance->>'branded')::boolean, false)
      AND coalesce(c.observed_at, c.price_observed_at) >= now() - interval '30 days'
      AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                  WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%')
      AND public.fn_pricesapi_display_active()
  ) q WHERE k IS NOT NULL;
  v_pa_scount := coalesce(array_length(v_pa_sellers,1),0);

  v_combined := CASE WHEN v_scount > 0 AND v_pa_scount > 0 THEN greatest(v_scount, v_pa_scount)
                     ELSE v_scount + v_pa_scount END;

  RETURN jsonb_build_object(
    'country', v_mkt,
    'commerce_momentum', jsonb_build_object(
      'present', (v_cnt>0), 'short_window_units', v_units, 'short_window_revenue', v_rev,
      'signal_count', v_cnt, 'providers', to_jsonb(v_providers),
      'class','EMERGING_COMMERCE_MOMENTUM',
      'sufficiency','NOT_SUFFICIENT_ALONE_FOR_STRONG',
      'note','short-window units/GMV/newness establish RESEARCH_PRIORITY/EMERGING only; never STRONG/WINNER alone'),
    'local_price', CASE WHEN v_price IS NULL THEN jsonb_build_object('class','UNKNOWN','note','no provider-observed local price')
      ELSE jsonb_build_object('class','LOCAL_OBSERVED_PRICE','amount',v_price,'currency',v_ccy,
        'validated_local_market_price', v_ebay,
        'note', CASE WHEN v_ebay THEN 'multi-listing local market validation present (eBay)'
                     ELSE 'single provider-observed listing; LOCAL_OBSERVED, NOT VALIDATED_LOCAL_MARKET_PRICE (needs multi-seller/multi-source confirmation)' END) END,
    'observed_sellers', jsonb_build_object(
      'provider_observed_distinct', CASE WHEN v_combined=0 THEN NULL ELSE v_combined END,
      'seller_ids', to_jsonb(coalesce(v_sellers,ARRAY[]::text[])), 'deduplicated', true,
      'low_competition_signal', CASE WHEN v_combined=0 THEN NULL ELSE (v_combined < 5) END,
      'commerce_native_distinct', CASE WHEN v_scount=0 THEN NULL ELSE v_scount END,
      'pricesapi_observed_distinct', CASE WHEN v_pa_scount=0 THEN NULL ELSE v_pa_scount END,
      'observed_by_source', jsonb_build_object('commerce_native', v_scount, 'pricesapi_observed', v_pa_scount),
      'cross_source', CASE WHEN v_scount>0 AND v_pa_scount>0 THEN 'unresolved_conservative_floor_not_summed'
                           WHEN v_pa_scount>0 THEN 'pricesapi_observed_only'
                           WHEN v_scount>0 THEN 'commerce_native_only' ELSE 'none' END,
      'freshness_window_days', 30,
      'merchant_identities_withheld', true,
      'note','Attributable provider-OBSERVED sellers (names withheld): commerce-native seller IDs + qualifying PricesAPI competitor sellers (exact + non-branded close, rights-cleared, <=30d fresh, country+tenant isolated; bare marketplace channels/placeholders and category/branded listings excluded; cross-source identity unresolved -> conservative floor, not summed; PricesAPI leg withheld entirely while commercial display is inactive). UNKNOWN total stays UNKNOWN and never becomes "<5 sellers"; a low observed count never implies low saturation when coverage is inadequate; full saturation + confidence still owned by product_market_competitors and the canonical gates.'),
    'contract','pulse_stage1_commerce_evidence_v2_pricesapi_integrated');
END; $function$;

-- 5. Keep the canonical integration selftest green: it verifies the PricesAPI seller
--    COUNTING logic (which requires display active), so it enables the flag for its
--    computation checks and restores it; C8 adds a positive proof that the gate withholds
--    when inactive.
CREATE OR REPLACE FUNCTION public.fn_pricesapi_canonical_integration_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
DECLARE
  v jsonb := '[]'::jsonb;
  t uuid := 'cafe0001-0000-4000-8000-0000000000a1';
  p uuid := 'cafe0001-0000-4000-8000-0000000000b1';
  p2 uuid := 'cafe0001-0000-4000-8000-0000000000b2';
  ev_us jsonb; ev_gb jsonb; ev_de jsonb; ev_p2 jsonb; ev_gated jsonb;
  now_ts timestamptz := now();
BEGIN
  DELETE FROM public.product_market_competitors WHERE tenant_id=t;
  DELETE FROM public.commerce_signals WHERE user_id=t;
  DELETE FROM public.commerce_products WHERE id IN (p,p2);
  DELETE FROM public.users WHERE id=t;
  INSERT INTO public.users(id,email) VALUES (t,'w-selftest@invalid.local');
  INSERT INTO public.commerce_products(id,user_id,title,category,identity_basis,product_identity,provenance)
    VALUES (p,t,'W selftest product','gadgets','platform_id','w_p1','{}'::jsonb),
           (p2,t,'W selftest product 2','gadgets','platform_id','w_p2','{}'::jsonb);

  -- mig_491: enable PricesAPI commercial display for the counting checks (C2..C7).
  UPDATE public.catalogue_source_rights SET commercial_display_active=true WHERE source_provider='PRICESAPI';

  v := v || jsonb_build_object('check','C1_attributable_helper','pass',
    (public.fn_pricesapi_observed_seller_key('Walmart - Carroterr')='carroterr'
     AND public.fn_pricesapi_observed_seller_key('Walmart - PrimePicks Co.Ltd')='primepicks co.ltd'
     AND public.fn_pricesapi_observed_seller_key('Home Depot')='home depot'
     AND public.fn_pricesapi_observed_seller_key('Brightstore')='brightstore'
     AND public.fn_pricesapi_observed_seller_key('Walmart - Seller') IS NULL
     AND public.fn_pricesapi_observed_seller_key('Amazon.de - Amazon.de-Seller') IS NULL
     AND public.fn_pricesapi_observed_seller_key('eBay') IS NULL
     AND public.fn_pricesapi_observed_seller_key('Amazon.de') IS NULL
     AND public.fn_pricesapi_observed_seller_key('listing') IS NULL
     AND public.fn_pricesapi_observed_seller_key('') IS NULL));

  INSERT INTO public.product_market_competitors(tenant_id,product_id,country_code,competitor_kind,competitor_identity,
     match_class,price_original,price_currency,price_source_class,source,observed_at,is_fixture,provenance) VALUES
   (t,p,'US','MARKETPLACE_LISTING','Walmart - Carroterr','CLOSE_COMPARABLE',11.36,'USD','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["Walmart - Carroterr"]}'::jsonb),
   (t,p,'US','MARKETPLACE_LISTING','Home Depot','CLOSE_COMPARABLE',54.21,'USD','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["Home Depot"]}'::jsonb),
   (t,p,'US','MARKETPLACE_LISTING','Home Depot','CLOSE_COMPARABLE',53.00,'USD','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["Home Depot"]}'::jsonb),
   (t,p,'US','MARKETPLACE_LISTING','Shopmart Ltd','CLOSE_COMPARABLE',12.00,'USD','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["Shopmart Ltd","Garden Select"]}'::jsonb),
   (t,p,'US','MARKETPLACE_LISTING','eBay','CLOSE_COMPARABLE',13.00,'USD','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["eBay"]}'::jsonb),
   (t,p,'US','MARKETPLACE_LISTING','Walmart - Seller','CLOSE_COMPARABLE',14.00,'USD','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["Walmart - Seller"]}'::jsonb),
   (t,p,'US','MARKETPLACE_LISTING','Category Store','CATEGORY_COMPETITOR',15.00,'USD','CATEGORY_CONTEXT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["Category Store"]}'::jsonb),
   (t,p,'US','MARKETPLACE_LISTING','Branded Store','CLOSE_COMPARABLE',16.00,'USD','CATEGORY_CONTEXT_PRICE','PRICESAPI',now_ts,false,'{"branded":true,"offer_sellers":["Branded Store"]}'::jsonb),
   (t,p,'US','MARKETPLACE_LISTING','Stale Store','CLOSE_COMPARABLE',17.00,'USD','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts - interval '40 days',false,'{"branded":false,"offer_sellers":["Stale Store"]}'::jsonb),
   (t,p,'GB','MARKETPLACE_LISTING','London Shop','CLOSE_COMPARABLE',9.99,'GBP','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["London Shop"]}'::jsonb),
   (t,p,'DE','MARKETPLACE_LISTING','Amazon.de','CATEGORY_COMPETITOR',25.99,'EUR','CATEGORY_CONTEXT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["Amazon.de"]}'::jsonb),
   (t,p,'DE','MARKETPLACE_LISTING','DE Branded','CLOSE_COMPARABLE',26.00,'EUR','CATEGORY_CONTEXT_PRICE','PRICESAPI',now_ts,false,'{"branded":true,"offer_sellers":["DE Branded"]}'::jsonb);

  ev_us := public.fn_stage1_commerce_evidence(t,p,'US');
  ev_gb := public.fn_stage1_commerce_evidence(t,p,'GB');
  ev_de := public.fn_stage1_commerce_evidence(t,p,'DE');

  v := v || jsonb_build_object('check','C2_us_qualifying_count_4','pass',
    ((ev_us#>>'{observed_sellers,provider_observed_distinct}')::int = 4
     AND (ev_us#>>'{observed_sellers,pricesapi_observed_distinct}')::int = 4
     AND ev_us#>>'{observed_sellers,cross_source}' = 'pricesapi_observed_only'
     AND (ev_us#>>'{observed_sellers,low_competition_signal}')::boolean = true), 'got', ev_us->'observed_sellers');
  v := v || jsonb_build_object('check','C3_exclusions_channel_placeholder_category_branded_stale','pass',
    ((ev_us#>>'{observed_sellers,provider_observed_distinct}')::int = 4));
  v := v || jsonb_build_object('check','C4_country_isolation_gb_1','pass',
    ((ev_gb#>>'{observed_sellers,provider_observed_distinct}')::int = 1), 'got', ev_gb->'observed_sellers');
  v := v || jsonb_build_object('check','C5_insufficient_de_unknown','pass',
    ((ev_de#>>'{observed_sellers,provider_observed_distinct}') IS NULL
     AND (ev_de#>>'{observed_sellers,low_competition_signal}') IS NULL), 'got', ev_de->'observed_sellers');
  v := v || jsonb_build_object('check','C6_merchant_names_withheld','pass',
    ((ev_us#>>'{observed_sellers,merchant_identities_withheld}')::boolean = true
     AND NOT (ev_us#>'{observed_sellers,seller_ids}') @> '"carroterr"'::jsonb
     AND NOT (ev_us#>'{observed_sellers,seller_ids}') @> '"home depot"'::jsonb
     AND jsonb_array_length(ev_us#>'{observed_sellers,seller_ids}') = 0));

  INSERT INTO public.commerce_signals(user_id,product_id,signal_type,value,evidence,observed_at,provenance,dedup_key)
    VALUES (t,p2,'COMMERCE_PRODUCT_NATIVE',
      jsonb_build_object('market','US','source','KALODATA'),
      jsonb_build_array(jsonb_build_object('seller', jsonb_build_object('seller_id','NAT_1'))), now_ts,
      '{}'::jsonb, 'w-selftest-p2-nat1');
  INSERT INTO public.product_market_competitors(tenant_id,product_id,country_code,competitor_kind,competitor_identity,
     match_class,price_original,price_currency,price_source_class,source,observed_at,is_fixture,provenance) VALUES
   (t,p2,'US','MARKETPLACE_LISTING','Carroterr','CLOSE_COMPARABLE',11.00,'USD','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["Carroterr","Home Depot"]}'::jsonb);
  ev_p2 := public.fn_stage1_commerce_evidence(t,p2,'US');
  v := v || jsonb_build_object('check','C7_cross_source_conservative_floor_not_summed','pass',
    ((ev_p2#>>'{observed_sellers,commerce_native_distinct}')::int = 1
     AND (ev_p2#>>'{observed_sellers,pricesapi_observed_distinct}')::int = 2
     AND (ev_p2#>>'{observed_sellers,provider_observed_distinct}')::int = 2
     AND ev_p2#>>'{observed_sellers,cross_source}' = 'unresolved_conservative_floor_not_summed'), 'got', ev_p2->'observed_sellers');

  -- mig_491 C8: with commercial display INACTIVE the PricesAPI leg is withheld (fail-closed).
  UPDATE public.catalogue_source_rights SET commercial_display_active=false WHERE source_provider='PRICESAPI';
  ev_gated := public.fn_stage1_commerce_evidence(t,p,'US');
  v := v || jsonb_build_object('check','C8_display_gate_withholds_when_inactive','pass',
    ((ev_gated#>>'{observed_sellers,pricesapi_observed_distinct}') IS NULL
     AND (ev_gated#>>'{observed_sellers,provider_observed_distinct}') IS NULL
     AND public.fn_pricesapi_display_active() = false), 'got', ev_gated->'observed_sellers');

  DELETE FROM public.product_market_competitors WHERE tenant_id=t;
  DELETE FROM public.commerce_signals WHERE user_id=t;
  DELETE FROM public.commerce_products WHERE id IN (p,p2);
  DELETE FROM public.users WHERE id=t;
  -- Leave the real flag in its correct dormant state.
  UPDATE public.catalogue_source_rights SET commercial_display_active=false WHERE source_provider='PRICESAPI';

  RETURN jsonb_build_object('suite','pricesapi_canonical_integration',
    'contract','pulse_w1_pricesapi_canonical_integration_v1',
    'total', jsonb_array_length(v),
    'passed', (SELECT count(*) FROM jsonb_array_elements(v) x WHERE (x->>'pass')::boolean),
    'failed', (SELECT count(*) FROM jsonb_array_elements(v) x WHERE NOT coalesce((x->>'pass')::boolean,false)),
    'all_pass', NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v) x WHERE NOT coalesce((x->>'pass')::boolean,false)),
    'results', v);
EXCEPTION WHEN OTHERS THEN
  DELETE FROM public.product_market_competitors WHERE tenant_id=t;
  DELETE FROM public.commerce_signals WHERE user_id=t;
  DELETE FROM public.commerce_products WHERE id IN (p,p2);
  DELETE FROM public.users WHERE id=t;
  UPDATE public.catalogue_source_rights SET commercial_display_active=false WHERE source_provider='PRICESAPI';
  RETURN jsonb_build_object('suite','pricesapi_canonical_integration','status','error','error',SQLERRM);
END; $function$;
