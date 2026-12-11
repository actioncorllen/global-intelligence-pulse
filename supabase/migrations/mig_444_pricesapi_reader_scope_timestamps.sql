-- mig_444 — PricesAPI research reader: expose per-group observation timestamps + restore top-level coverage.
--
-- Supports Package C §1 ("product, seller and offer counts displayed together must have compatible
-- observation scopes and timestamps; do not combine unrelated snapshots"). The comparable metrics all
-- come from one comparable snapshot (verified: observation.observed_at == comparable rows' observed_at);
-- the exact metrics come from a separate exact snapshot. This adds `exact_observed_at` so the frontend
-- can label the exact-product group with ITS own timestamp (not the comparable one), and restores a
-- top-level `coverage` key (mig_443 moved it inside `observation`, which blanked the Package A/B FE
-- coverage note). No behaviour change to the counts; mig_442/mig_443 semantics preserved. Idempotent.

create or replace function public.fn_pricesapi_research_read(p_product uuid, p_market text)
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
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

  select true into v_owns from public.commerce_products where id = p_product and user_id = v_uid;
  v_owns := coalesce(v_owns,false);

  select jsonb_agg(jsonb_build_object(
      'product_identity', c.competitor_identity, 'price', c.price_original, 'currency', c.price_currency,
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
      || 'Comparable metrics share comparable_observed_at; exact metrics share exact_observed_at — never combine the two snapshots.',
    'coverage','current snapshot only (not a 30-day temporal census)',
    'observation', jsonb_build_object('observed_at', v_cmp_obs_at, 'exact_observed_at', v_exact_obs_at,
      'coverage','current snapshot only (not a 30-day temporal census)', 'is_market_census', false),
    'rights','display_derived+analyse cleared; raw retailer images/URLs excluded',
    'isolation','tenant + product + country scoped; subscribers cannot invoke provider acquisition');
end; $function$;

grant execute on function public.fn_pricesapi_research_read(uuid,text) to authenticated;
