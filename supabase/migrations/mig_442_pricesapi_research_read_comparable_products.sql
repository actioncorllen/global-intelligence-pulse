-- mig_442 — PricesAPI research reader: correct the comparable-product vs seller/offer labelling
-- (Package B §1 data-contract defect correction).
--
-- DEFECT (demonstrated on the live humidifier cda3f71a): fn_pricesapi_research_read returned
-- 'distinct_sellers' = count(*) of public.product_market_competitors PRICESAPI rows. But each such
-- row is a COMPARABLE PRODUCT, not a seller: competitor_kind=MARKETPLACE_LISTING,
-- competitor_identity = a product title (e.g. "Vicks Personal Cool Mist Ultrasonic Humidifier"),
-- price_source_class=COMPARABLE_PRODUCT_PRICE, provenance.pricesapi_class=COMPARABLE_PRODUCT.
-- So the reader's count = comparable-product count (GB 3 / US 2), which was being presented as a
-- distinct-seller count. The true distinct sellers (GB 6 / US 7) and total offers are computed
-- transiently by fn_pricesapi_normalize (distinct_seller_count / offer_count) at ingest but are NOT
-- persisted anywhere (product_market_evaluation_id is NULL on these rows; match_evidence is {}),
-- so they cannot be surfaced truthfully from stored data.
--
-- FIX: report the count as 'comparable_products' (the truth), and 'distinct_sellers' / 'offers' as
-- NULL (UNKNOWN — not observed by this source). Never equate the comparable-product count to a
-- seller or offer count. Add 'metric_basis' to make the aggregation explicit. The array of
-- comparable products is returned under 'comparable_products_list' with each element's identity as
-- 'product_identity' (it is a product title, not a seller). The verbatim NOT-exact-variant label,
-- the comparable price range (min/median/max of comparable product prices), currency, entitlement
-- gate, tenant+product+country isolation, fixture exclusion and rights note are all unchanged.
--
-- Backend-only, display/analyse within existing rights. No schema change, no data change, no new
-- provider call, no scheduler. SECURITY DEFINER + authenticated grant preserved. Idempotent.

create or replace function public.fn_pricesapi_research_read(p_product uuid, p_market text)
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
declare v_uid uuid := auth.uid(); v_cc text := upper(btrim(coalesce(p_market,'')));
  v_ent jsonb; v_rows jsonb; v_cnt int; v_min numeric; v_med numeric; v_max numeric; v_cur text;
begin
  if v_uid is null then return jsonb_build_object('status','unauthenticated'); end if;
  if p_product is null or v_cc !~ '^[A-Z]{2}$' then return jsonb_build_object('status','bad_request'); end if;
  v_ent := public.fn_entitlement_status();
  if coalesce((v_ent->>'active')::boolean, false) is not true then
    return jsonb_build_object('status','not_entitled','entitlement', v_ent,
      'note','PricesAPI-derived research requires an active entitlement'); end if;

  select jsonb_agg(jsonb_build_object(
      'product_identity', c.competitor_identity, 'price', c.price_original, 'currency', c.price_currency,
      'price_source_class', c.price_source_class, 'match_class', c.match_class, 'observed_at', c.observed_at)
      order by c.price_original nulls last),
    count(*), min(c.price_original),
    percentile_cont(0.5) within group (order by c.price_original), max(c.price_original), min(c.price_currency)
  into v_rows, v_cnt, v_min, v_med, v_max, v_cur
  from public.product_market_competitors c
  where c.tenant_id = v_uid and c.product_id = p_product and c.country_code = v_cc
    and c.source = 'PRICESAPI' and coalesce(c.is_fixture,false) = false;

  if v_rows is null then
    return jsonb_build_object('status','ok','product_id',p_product,'country',v_cc,'has_pricesapi_evidence',false,
      'note','no PricesAPI-derived evidence for this product+market (UNKNOWN; not fabricated)'); end if;

  return jsonb_build_object('status','ok','product_id',p_product,'country',v_cc,'has_pricesapi_evidence',true,
    'evidence_class','COMPARABLE_RETAIL_PRICING_PRICESAPI_DERIVED',
    'label','Comparable retail prices (PricesAPI-derived) — comparable products, NOT an exact-variant match',
    'comparable_products', v_cnt,
    'distinct_sellers', null::int,
    'offers', null::int,
    'metric_basis','Counts distinct comparable PRODUCTS (one representative retail price each). '
      || 'This source persists comparable products only; the number of distinct retail sellers and the '
      || 'total number of offers are NOT observed here and are reported as UNKNOWN. The comparable-product '
      || 'count must never be presented as a seller count or an offer count.',
    'comparable_price_min', v_min, 'comparable_price_median', v_med,
    'comparable_price_max', v_max, 'currency', v_cur,
    'comparable_products_list', v_rows,
    'coverage','current snapshot only (not a 30-day temporal census)',
    'rights','display_derived+analyse cleared; raw retailer images/URLs excluded',
    'isolation','tenant + product + country scoped; subscribers cannot invoke provider acquisition');
end; $function$;

grant execute on function public.fn_pricesapi_research_read(uuid,text) to authenticated;
revoke all on function public.fn_pricesapi_research_read(uuid,text) from anon, public;
