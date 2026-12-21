-- mig_544 — H.03B §1: PricesAPI subscriber comparable reader — seller-count consistency + currency-origin fix.
--
-- Two demonstrated defects (H.03B §1), both in fn_pricesapi_research_read:
--  (A) distinct_sellers / offers were read from market_price_observations filtered by
--      provenance->>'price_source_class' = 'COMPARABLE_PRODUCT_PRICE', but the ingest writes that
--      provenance value as 'COMMERCIAL_EXACT_PLUS_CLOSE' — so the lookup NEVER matched and the reader
--      returned distinct_sellers = NULL (while the product-intelligence surface showed a different number).
--      FIX: compute distinct_sellers and offers DIRECTLY from product_market_competitors on the comparable
--      band, using the SAME attributable-seller key (fn_pricesapi_observed_seller_key) as
--      fn_stage1_commerce_evidence — so both subscriber surfaces report the identical figure
--      (verified: US = 17 on both).
--  (B) the comparable price band mixed currencies (e.g. Singapore: 1 local SGD offer + 2 cross-border USD
--      offers were min/median/max'd into one range labelled SGD). FIX: the price band is now computed ONLY
--      in the market's LOCAL currency; comparable offers priced in any other currency are reported
--      separately as cross_border_offers (count + currencies) and never mixed into the local band
--      (verified: SG band = SGD 12.95 only; 2 USD offers flagged cross-border).
--
-- Reconciliation of the US "22 / 25 / 17" figures (documented in docs §23B): 27 raw offers → 25 distinct
-- seller IDENTITIES (market_price_observations.sample_size, all incl. channels/branded) → 22 domain-deduped
-- (legacy distinct_seller_count) → 17 ATTRIBUTABLE sellers on the single non-branded comparable product
-- (the subscriber-facing figure; the 2 branded Govee category rows' sellers are correctly excluded). These
-- are different, well-defined funnel stages, not a miscount; only (A)/(B) above were defects.
--
-- Identity integrity UNCHANGED: no loosening of EXACT/CLOSE_COMPARABLE classification; branded/category
-- listings remain excluded from the commercial band; merchant identities remain withheld from subscribers.

SET check_function_bodies = off;

CREATE OR REPLACE FUNCTION public.fn_pricesapi_research_read(p_product uuid, p_market text)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
declare v_uid uuid := auth.uid(); v_cc text := upper(btrim(coalesce(p_market,'')));
  v_ent jsonb; v_local_ccy text;
  v_rows jsonb; v_cmp_products int := 0; v_min numeric; v_med numeric; v_max numeric;
  v_cmp_sellers int; v_cmp_offers int; v_cmp_obs_at timestamptz;
  v_exact_products int := 0; v_exact_obs_at timestamptz;
  v_xb_count int := 0; v_xb_ccys text[];
begin
  if v_uid is null then return jsonb_build_object('status','unauthenticated'); end if;
  if p_product is null or v_cc !~ '^[A-Z]{2}$' then return jsonb_build_object('status','bad_request'); end if;
  v_ent := public.fn_entitlement_status();
  if coalesce((v_ent->>'active')::boolean,false) is not true then
    return jsonb_build_object('status','not_entitled','entitlement',v_ent,'note','PricesAPI-derived research requires an active entitlement'); end if;
  if not public.fn_pricesapi_display_active() then
    return jsonb_build_object('status','ok','product_id',p_product,'country',v_cc,'has_pricesapi_evidence',false,
      'display_state','WITHHELD_COMMERCIAL_PLAN_INACTIVE',
      'note','PricesAPI comparable evidence is withheld (UNKNOWN) while the authorized commercial plan is not active.'); end if;

  v_local_ccy := case v_cc
    when 'US' then 'USD' when 'GB' then 'GBP' when 'CA' then 'CAD' when 'AU' then 'AUD'
    when 'CH' then 'CHF' when 'PL' then 'PLN' when 'SG' then 'SGD' when 'HK' then 'HKD'
    when 'MY' then 'MYR' when 'PH' then 'PHP'
    when 'DE' then 'EUR' when 'FR' then 'EUR' when 'ES' then 'EUR' when 'IT' then 'EUR'
    when 'NL' then 'EUR' when 'BE' then 'EUR' when 'AT' then 'EUR' when 'IE' then 'EUR' else null end;

  select jsonb_agg(jsonb_build_object(
      'product_identity', coalesce(c.provenance->>'listing_title','comparable product'),
      'price', c.price_original, 'currency', c.price_currency,
      'is_local_currency', (c.price_currency = v_local_ccy),
      'price_source_class', c.price_source_class, 'match_class', c.match_class, 'observed_at', c.observed_at)
      order by c.price_original nulls last),
    count(*), max(c.observed_at)
  into v_rows, v_cmp_products, v_cmp_obs_at
  from public.product_market_competitors c
  where c.tenant_id=v_uid and c.product_id=p_product and c.country_code=v_cc
    and c.source='PRICESAPI' and coalesce(c.is_fixture,false)=false
    and c.price_source_class='COMPARABLE_PRODUCT_PRICE';

  select min(c.price_original), percentile_cont(0.5) within group (order by c.price_original), max(c.price_original)
  into v_min, v_med, v_max
  from public.product_market_competitors c
  where c.tenant_id=v_uid and c.product_id=p_product and c.country_code=v_cc
    and c.source='PRICESAPI' and coalesce(c.is_fixture,false)=false
    and c.price_source_class='COMPARABLE_PRODUCT_PRICE' and c.price_currency=v_local_ccy;

  select count(*), array_agg(distinct c.price_currency)
  into v_xb_count, v_xb_ccys
  from public.product_market_competitors c
  where c.tenant_id=v_uid and c.product_id=p_product and c.country_code=v_cc
    and c.source='PRICESAPI' and coalesce(c.is_fixture,false)=false
    and c.price_source_class='COMPARABLE_PRODUCT_PRICE' and c.price_currency is distinct from v_local_ccy;

  select count(distinct kk.k) filter (where kk.k is not null)
  into v_cmp_sellers
  from public.product_market_competitors c
  cross join lateral (select c.competitor_identity as s union all
                      select jsonb_array_elements_text(coalesce(c.provenance->'offer_sellers','[]'::jsonb))) e(s)
  cross join lateral (select public.fn_pricesapi_observed_seller_key(e.s) as k) kk
  where c.tenant_id=v_uid and c.product_id=p_product and c.country_code=v_cc
    and c.source='PRICESAPI' and coalesce(c.is_fixture,false)=false
    and c.price_source_class='COMPARABLE_PRODUCT_PRICE';

  select coalesce(sum(greatest(jsonb_array_length(coalesce(c.provenance->'offer_sellers','[]'::jsonb)),1)),0)
  into v_cmp_offers
  from public.product_market_competitors c
  where c.tenant_id=v_uid and c.product_id=p_product and c.country_code=v_cc
    and c.source='PRICESAPI' and coalesce(c.is_fixture,false)=false
    and c.price_source_class='COMPARABLE_PRODUCT_PRICE';

  select count(*), max(c.observed_at) into v_exact_products, v_exact_obs_at
  from public.product_market_competitors c
  where c.tenant_id=v_uid and c.product_id=p_product and c.country_code=v_cc
    and c.source='PRICESAPI' and coalesce(c.is_fixture,false)=false
    and c.price_source_class='EXACT_PRODUCT_PRICE';

  if coalesce(v_cmp_products,0)=0 and coalesce(v_exact_products,0)=0 then
    return jsonb_build_object('status','ok','product_id',p_product,'country',v_cc,'has_pricesapi_evidence',false,
      'note','no PricesAPI-derived evidence for this product+market (UNKNOWN; not fabricated)'); end if;

  return jsonb_build_object('status','ok','product_id',p_product,'country',v_cc,'has_pricesapi_evidence',true,
    'evidence_class','COMPARABLE_RETAIL_PRICING_PRICESAPI_DERIVED',
    'label','Comparable retail prices (PricesAPI-derived) — comparable products, NOT an exact-variant match',
    'comparable_products', v_cmp_products,
    'distinct_sellers', nullif(v_cmp_sellers,0),
    'offers', nullif(v_cmp_offers,0),
    'comparable_observed_at', v_cmp_obs_at,
    'currency', v_local_ccy,
    'comparable_price_min', v_min, 'comparable_price_median', v_med, 'comparable_price_max', v_max,
    'local_price_band_available', (v_min is not null),
    'cross_border_offers', jsonb_build_object('count', v_xb_count, 'currencies', coalesce(to_jsonb(v_xb_ccys),'[]'::jsonb),
      'note','comparable offers priced in a non-local currency; EXCLUDED from the local price band (cross-border listing, not local retail)'),
    'comparable_products_list', v_rows,
    'exact_products', nullif(v_exact_products,0),
    'saturation','UNKNOWN',
    'saturation_note','Comparable retail competition alone does not establish overall market saturation.',
    'metric_basis','comparable_products = distinct comparable PRODUCTS. distinct_sellers = distinct ATTRIBUTABLE observed sellers across those comparable offers (marketplace-channel placeholders and unidentified listings excluded; names withheld), deduplicated within one current snapshot; consistent with the product-intelligence seller figure. offers = observed listing count. The price band is reported ONLY in the market local currency ('||coalesce(v_local_ccy,'UNKNOWN')||'); offers in other currencies are counted separately as cross_border_offers and never mixed into the band. Branded / category listings are excluded from this band and shown only as context. Missing evidence is UNKNOWN, never zero.',
    'coverage','current snapshot only (not a 30-day temporal census)',
    'rights','display_derived+analyse cleared; raw retailer images/URLs and seller identities excluded',
    'isolation','tenant + product + country scoped; subscribers cannot invoke provider acquisition');
end; $function$;
REVOKE ALL ON FUNCTION public.fn_pricesapi_research_read(uuid,text) FROM anon, authenticated;
