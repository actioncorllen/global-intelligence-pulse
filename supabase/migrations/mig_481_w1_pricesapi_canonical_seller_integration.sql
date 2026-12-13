-- mig_481 (Assignment W, W1/W2/W3): complete the PricesAPI canonical integration gap.
--
-- GAP (established in Assignment V): fn_stage1_commerce_evidence computes
-- observed_sellers.provider_observed_distinct (the canonical GPD.08 "country seller count", consumed
-- by fn_ecommerce_product_intelligence_core -> Product Intelligence / country comparison / opportunity /
-- canonical decision) ONLY from commerce-native seller IDs (Kalodata/FastMoss). It never consumed the
-- qualifying PricesAPI observed sellers that already live, per-listing and identity-classified, in
-- product_market_competitors. PricesAPI was integrated to advance GPD.08/10/11; this completes the
-- connection between existing infrastructure. It is NOT a new engine: no new registry, scoring,
-- saturation or acquisition pathway. Reuses product_market_competitors, the per-listing match_class +
-- branded flag (U1), seller-identity preservation (U2), catalogue_source_rights clearance, and the
-- existing fn_stage1_commerce_evidence.
--
-- W2 seller-evidence integrity:
--  * Only QUALIFYING product-specific evidence contributes: match_class IN (EXACT_PRODUCT, CLOSE_COMPARABLE)
--    AND NOT branded/held-out. Category-only and branded/held-out listings are excluded (no transfer of
--    category/branded seller evidence to the generic product).
--  * Only ATTRIBUTABLE provider-observed sellers count. fn_pricesapi_observed_seller_key returns a
--    normalized dedup key for a named third-party seller or named retailer, and NULL for a bare
--    marketplace channel/domain (eBay, Amazon.de, Walmart) or a generic placeholder ("- Seller",
--    "listing", "unnamed offer"). Marketplace domains are never promoted to individual merchants, and
--    product titles are never counted (competitor_identity is the seller after U2, not the title).
--  * Deduplicated within source by attributable key. Cross-source (commerce-native seller IDs are a
--    different identity space from PricesAPI merchant names) identity is UNRESOLVABLE, so the two are
--    NOT blindly summed: when both are present the combined count is the conservative floor
--    greatest(native, pricesapi); otherwise it is the single non-zero count. Honest UNKNOWN (NULL) when
--    neither source yields an attributable seller.
--  * Preceding-30-day observation freshness is applied to the PricesAPI contribution.
--  * Country + tenant isolation preserved (tenant_id, country_code filters).
--  * Raw merchant identities are NEVER exposed: seller_ids continues to carry only commerce-native IDs;
--    the PricesAPI contribution is a COUNT only (names withheld).

-- ---------------------------------------------------------------------------------------------
-- (1) Attributable-observed-seller key helper (single-purpose; reuse, not an engine).
-- ---------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_pricesapi_observed_seller_key(p_identity text)
 RETURNS text
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO ''
AS $function$
declare
  v text; v2 text;
  ch text := 'ebay|amazon|aliexpress|alibaba|etsy|walmart|wish|temu|otto|kaufland|allegro|cdiscount|bol|fnac|shopee|lazada|rakuten|mercadolibre|mercado libre|idealo|kelkoo|google shopping';
begin
  v := lower(btrim(coalesce(p_identity,'')));
  v := regexp_replace(v, '\s+', ' ', 'g');
  if v = '' or v in ('listing','unnamed offer','seller','store','shop','official','official store','n/a','none','unknown','marketplace') then
    return null;
  end if;
  -- strip a leading marketplace-channel prefix: "walmart - X", "amazon.de - X", "ebay: X"
  v2 := btrim(regexp_replace(v, '^('||ch||')[a-z.]*\s*[-–:]\s*', ''));
  if v2 <> v then
    -- had a channel prefix; the remainder must be an attributable named seller, not a placeholder/channel
    if v2 = '' or v2 in ('seller','store','shop','official','official store','n/a','none','unknown','marketplace')
       or v2 ~ ('^('||ch||')([^a-z]|$)') then
      return null;
    end if;
    return v2;
  end if;
  -- no channel prefix: reject a bare marketplace channel/domain; otherwise it is an attributable named seller
  if v ~ ('^('||ch||')([^a-z]|$)') then
    return null;
  end if;
  return v;
end; $function$;

-- ---------------------------------------------------------------------------------------------
-- (2) fn_stage1_commerce_evidence: add the qualifying-PricesAPI observed-seller contribution.
--     Only the seller set + the observed_sellers object change; all other outputs are identical.
-- ---------------------------------------------------------------------------------------------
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

  -- commerce-native seller IDs (unchanged)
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

  -- W1: qualifying PricesAPI observed sellers from the canonical competitor table.
  -- Attributable sellers only (competitor_identity + provenance.offer_sellers), product-specific
  -- (exact + non-branded close), rights-cleared, <=30-day fresh, country + tenant isolated.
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
  ) q WHERE k IS NOT NULL;
  v_pa_scount := coalesce(array_length(v_pa_sellers,1),0);

  -- cross-source identity unresolved -> conservative floor (NOT a blind sum) when both present.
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
      'note','Attributable provider-OBSERVED sellers (names withheld): commerce-native seller IDs + qualifying PricesAPI competitor sellers (exact + non-branded close, rights-cleared, <=30d fresh, country+tenant isolated; bare marketplace channels/placeholders and category/branded listings excluded; cross-source identity unresolved -> conservative floor, not summed). UNKNOWN total stays UNKNOWN and never becomes "<5 sellers"; a low observed count never implies low saturation when coverage is inadequate; full saturation + confidence still owned by product_market_competitors and the canonical gates.'),
    'contract','pulse_stage1_commerce_evidence_v2_pricesapi_integrated');
END; $function$;

-- ---------------------------------------------------------------------------------------------
-- (3) Deterministic integration selftest (W3 positive + negative cases). Uses transaction-local
--     fixtures (is_fixture=false rows under dedicated fixture tenants/products), cleaned up at the end.
-- ---------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_pricesapi_canonical_integration_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 VOLATILE
 SET search_path TO ''
AS $function$
DECLARE
  v jsonb := '[]'::jsonb;
  t uuid := 'cafe0001-0000-4000-8000-0000000000a1';
  p uuid := 'cafe0001-0000-4000-8000-0000000000b1';  -- PricesAPI-only product
  p2 uuid := 'cafe0001-0000-4000-8000-0000000000b2'; -- cross-source product
  ev_us jsonb; ev_gb jsonb; ev_de jsonb; ev_p2 jsonb;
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

  -- helper classification (C1)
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

  -- US qualifying rows: Carroterr, Home Depot (x2 dup), + a row carrying offer_sellers [Shopmart Ltd, Garden Select]
  INSERT INTO public.product_market_competitors(tenant_id,product_id,country_code,competitor_kind,competitor_identity,
     match_class,price_original,price_currency,price_source_class,source,observed_at,is_fixture,provenance) VALUES
   (t,p,'US','MARKETPLACE_LISTING','Walmart - Carroterr','CLOSE_COMPARABLE',11.36,'USD','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["Walmart - Carroterr"]}'::jsonb),
   (t,p,'US','MARKETPLACE_LISTING','Home Depot','CLOSE_COMPARABLE',54.21,'USD','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["Home Depot"]}'::jsonb),
   (t,p,'US','MARKETPLACE_LISTING','Home Depot','CLOSE_COMPARABLE',53.00,'USD','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["Home Depot"]}'::jsonb),
   (t,p,'US','MARKETPLACE_LISTING','Shopmart Ltd','CLOSE_COMPARABLE',12.00,'USD','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["Shopmart Ltd","Garden Select"]}'::jsonb),
   -- exclusions: bare channel, placeholder, category, branded, stale
   (t,p,'US','MARKETPLACE_LISTING','eBay','CLOSE_COMPARABLE',13.00,'USD','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["eBay"]}'::jsonb),
   (t,p,'US','MARKETPLACE_LISTING','Walmart - Seller','CLOSE_COMPARABLE',14.00,'USD','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["Walmart - Seller"]}'::jsonb),
   (t,p,'US','MARKETPLACE_LISTING','Category Store','CATEGORY_COMPETITOR',15.00,'USD','CATEGORY_CONTEXT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["Category Store"]}'::jsonb),
   (t,p,'US','MARKETPLACE_LISTING','Branded Store','CLOSE_COMPARABLE',16.00,'USD','CATEGORY_CONTEXT_PRICE','PRICESAPI',now_ts,false,'{"branded":true,"offer_sellers":["Branded Store"]}'::jsonb),
   (t,p,'US','MARKETPLACE_LISTING','Stale Store','CLOSE_COMPARABLE',17.00,'USD','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts - interval '40 days',false,'{"branded":false,"offer_sellers":["Stale Store"]}'::jsonb),
   -- GB row: country isolation
   (t,p,'GB','MARKETPLACE_LISTING','London Shop','CLOSE_COMPARABLE',9.99,'GBP','COMPARABLE_PRODUCT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["London Shop"]}'::jsonb),
   -- DE rows: all excluded (branded + category + bare channel) -> insufficient
   (t,p,'DE','MARKETPLACE_LISTING','Amazon.de','CATEGORY_COMPETITOR',25.99,'EUR','CATEGORY_CONTEXT_PRICE','PRICESAPI',now_ts,false,'{"branded":false,"offer_sellers":["Amazon.de"]}'::jsonb),
   (t,p,'DE','MARKETPLACE_LISTING','DE Branded','CLOSE_COMPARABLE',26.00,'EUR','CATEGORY_CONTEXT_PRICE','PRICESAPI',now_ts,false,'{"branded":true,"offer_sellers":["DE Branded"]}'::jsonb);

  ev_us := public.fn_stage1_commerce_evidence(t,p,'US');
  ev_gb := public.fn_stage1_commerce_evidence(t,p,'GB');
  ev_de := public.fn_stage1_commerce_evidence(t,p,'DE');

  -- US attributable distinct = carroterr, home depot, shopmart ltd, garden select = 4
  v := v || jsonb_build_object('check','C2_us_qualifying_count_4','pass',
    ((ev_us#>>'{observed_sellers,provider_observed_distinct}')::int = 4
     AND (ev_us#>>'{observed_sellers,pricesapi_observed_distinct}')::int = 4
     AND ev_us#>>'{observed_sellers,cross_source}' = 'pricesapi_observed_only'
     AND (ev_us#>>'{observed_sellers,low_competition_signal}')::boolean = true),
    'got', ev_us->'observed_sellers');
  -- exclusions proven: channel/placeholder/category/branded/stale all left out (else count would be >4)
  v := v || jsonb_build_object('check','C3_exclusions_channel_placeholder_category_branded_stale','pass',
    ((ev_us#>>'{observed_sellers,provider_observed_distinct}')::int = 4));
  -- country isolation: GB=1 (London Shop), US sellers not present
  v := v || jsonb_build_object('check','C4_country_isolation_gb_1','pass',
    ((ev_gb#>>'{observed_sellers,provider_observed_distinct}')::int = 1),
    'got', ev_gb->'observed_sellers');
  -- insufficient: DE all-excluded -> UNKNOWN (NULL), not 0, not "<5"
  v := v || jsonb_build_object('check','C5_insufficient_de_unknown','pass',
    ((ev_de#>>'{observed_sellers,provider_observed_distinct}') IS NULL
     AND (ev_de#>>'{observed_sellers,low_competition_signal}') IS NULL),
    'got', ev_de->'observed_sellers');
  -- merchant identities withheld: seller_ids carries NO PricesAPI merchant names
  v := v || jsonb_build_object('check','C6_merchant_names_withheld','pass',
    ((ev_us#>>'{observed_sellers,merchant_identities_withheld}')::boolean = true
     AND NOT (ev_us#>'{observed_sellers,seller_ids}') @> '"carroterr"'::jsonb
     AND NOT (ev_us#>'{observed_sellers,seller_ids}') @> '"home depot"'::jsonb
     AND jsonb_array_length(ev_us#>'{observed_sellers,seller_ids}') = 0));

  -- cross-source product p2: 1 commerce-native seller + 2 PricesAPI attributable -> floor greatest(1,2)=2 (NOT 3)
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
     AND ev_p2#>>'{observed_sellers,cross_source}' = 'unresolved_conservative_floor_not_summed'),
    'got', ev_p2->'observed_sellers');

  DELETE FROM public.product_market_competitors WHERE tenant_id=t;
  DELETE FROM public.commerce_signals WHERE user_id=t;
  DELETE FROM public.commerce_products WHERE id IN (p,p2);
  DELETE FROM public.users WHERE id=t;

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
  RETURN jsonb_build_object('suite','pricesapi_canonical_integration','status','error','error',SQLERRM);
END; $function$;
