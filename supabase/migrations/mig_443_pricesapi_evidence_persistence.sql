-- mig_443 — PricesAPI evidence persistence closeout.
--
-- CONTEXT / ROOT CAUSE (corrects the Package B §1 partial conclusion):
-- fn_pricesapi_normalize computes, per observation scope, product_count, offer_count and
-- distinct_seller_count (distinct seller DOMAINS deduplicated across all non-artifact products
-- in the payload — per-product counts are NOT summed). The ingest fn_pricesapi_ingest_observations
-- ALREADY persists these: market_price_observations.sample_size = distinct_seller_count and
-- .total_listings = offer_count, with provenance.price_source_class classifying comparable vs exact;
-- the same counts are captured in saved_product_monitor_state.last_snapshot for over-time comparison.
-- The evidence was therefore NOT lost. The real defect is that the research reader
-- fn_pricesapi_research_read reads only product_market_competitors (comparable product rows), so it
-- never surfaced the persisted seller/offer counts — mig_442 reported distinct_sellers/offers as
-- UNKNOWN overly conservatively. (The "7/6" seller figures quoted earlier were incorrect; the real
-- persisted values are e.g. humidifier US 14 sellers/14 offers, GB 13 sellers/20 offers.)
--
-- SMALLEST SAFE CORRECTION (reuse-first; no new table, no new pipeline, no provider call):
--  A) Ingest: retain comparable vs exact observations INDEPENDENTLY (scope the replace by
--     price_source_class so a comparable and an exact observation for the same product+market can
--     coexist), and record an explicit derived-aggregate block in market_price_observations.provenance.
--  B) Reader: expose the already-persisted metrics honestly, preserving mig_442's comparable_products
--     semantics — comparable_products, distinct_sellers (deduped observed), offers, and, only where an
--     EXACT observation exists (authoritative identity), exact_products / exact_product_sellers /
--     exact_product_offers; UNKNOWN where genuinely unavailable; with guardrails that forbid conflating
--     comparable products with sellers, offers with sellers, comparable sellers with exact sellers,
--     observed counts with a market census, and comparable competition with saturation.
--  C) Backfill the provenance aggregate block on existing observations from their own reliable columns.
--
-- No raw provider payloads, merchant identities beyond product titles, imagery or retailer URLs are
-- retained (unchanged). The monitoring trial's budget, expiry, schedule and authorization are untouched.
-- Idempotent.

-- ============================================================================
-- PART A — Ingest: independent comparable/exact retention + derived-aggregate provenance
-- ============================================================================
create or replace function public.fn_pricesapi_ingest_observations(p_tenant uuid, p_product uuid, p_market text, p_payload jsonb, p_match_class text DEFAULT 'COMPARABLE_PRODUCT'::text, p_query text DEFAULT NULL::text, p_now timestamp with time zone DEFAULT now())
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_cc text := upper(btrim(coalesce(p_market,''))); v_mkt text := lower(btrim(coalesce(p_market,'')));
  v_norm jsonb; v_shaped jsonb; v_comp jsonb; v_price_class text; v_ins int := 0; v_cur text;
  v_is_exact boolean := upper(coalesce(p_match_class,'')) in ('EXACT_PRODUCT','EXACT_PRODUCT_MATCH');
  v_pmc_match text;  -- constrained vocabulary: EXACT_PRODUCT | CATEGORY_COMPETITOR
  v_evclass text;
begin
  if p_tenant is null or p_product is null or v_cc !~ '^[A-Z]{2}$' then
    return jsonb_build_object('ok', false, 'reason', 'tenant_product_market_required');
  end if;
  v_norm := public.fn_pricesapi_normalize(p_payload);
  v_shaped := public.fn_pricesapi_to_competitors(v_mkt, p_match_class, p_payload, p_now);
  v_price_class := case when v_is_exact then 'EXACT_PRODUCT_PRICE' else 'COMPARABLE_PRODUCT_PRICE' end;
  v_pmc_match := case when v_is_exact then 'EXACT_PRODUCT' else 'CATEGORY_COMPETITOR' end;
  v_evclass := case when v_is_exact then 'EXACT_RETAIL_PRICING_PRICESAPI_DERIVED'
                    else 'COMPARABLE_RETAIL_PRICING_PRICESAPI_DERIVED' end;

  -- Retain comparable vs exact observations INDEPENDENTLY: replace only the same-class rows.
  delete from public.product_market_competitors
    where tenant_id=p_tenant and product_id=p_product and country_code=v_cc and source='PRICESAPI'
      and price_source_class = v_price_class;
  delete from public.market_price_observations
    where product_id=p_product and lower(market)=v_mkt and source='PRICESAPI'
      and coalesce(provenance->>'price_source_class', 'COMPARABLE_PRODUCT_PRICE') = v_price_class;

  for v_comp in select * from jsonb_array_elements(coalesce(v_shaped->'competitors','[]'::jsonb)) loop
    v_cur := coalesce(v_comp->>'price_currency', v_norm->'products_clean'->0->>'currency');
    insert into public.product_market_competitors(
      tenant_id, product_id, country_code, competitor_kind, competitor_identity, competitor_ref,
      match_class, match_confidence, price_original, price_currency, price_source_class,
      source, evidence_class, observed_at, confidence, is_fixture, provenance)
    values(
      p_tenant, p_product, v_cc, 'MARKETPLACE_LISTING',
      v_comp->>'competitor_identity', v_comp->>'competitor_ref',
      v_pmc_match,
      case when v_is_exact then 'HIGH' else 'MEDIUM' end,
      nullif(v_comp->>'price_original','')::numeric, v_cur, v_price_class,
      'PRICESAPI', 'DERIVED_RETAIL_PRICING', p_now,
      case when v_is_exact then 'HIGH' else 'MEDIUM' end,
      false,
      jsonb_build_object('provider','PRICESAPI','market',v_mkt,
        'pricesapi_class', case when v_is_exact then 'EXACT_PRODUCT_MATCH' else 'COMPARABLE_PRODUCT' end,
        'rights','display_derived+analyse cleared; raw retailer images/URLs excluded',
        'coverage','current snapshot only (not a 30-day temporal census)',
        'freshness_observed_at', p_now, 'query', p_query));
    v_ins := v_ins + 1;
  end loop;

  insert into public.market_price_observations(
    product_query, product_id, market, source, sample_size, total_listings,
    price_min, price_median, price_max, currency, observed_at, provenance)
  values(
    coalesce(p_query, (v_norm->'products_clean'->0->>'title')), p_product, v_mkt, 'PRICESAPI',
    nullif(v_norm->>'distinct_seller_count','')::int, nullif(v_norm->>'offer_count','')::int,
    nullif(v_norm->>'price_min','')::numeric, nullif(v_norm->>'price_median','')::numeric,
    nullif(v_norm->>'price_max','')::numeric,
    coalesce((v_norm->'products_clean'->0->>'currency'), upper(v_mkt)), p_now,
    jsonb_build_object('provider','PRICESAPI','market',v_mkt,'pmc_match_class',v_pmc_match,
      'price_source_class', v_price_class,
      'rights','display_derived+analyse cleared','coverage','current snapshot only',
      -- Explicit permitted derived-aggregate block (independent, honestly named):
      'aggregate', jsonb_build_object(
        'evidence_class', v_evclass,
        'is_exact', v_is_exact,
        'product_count', nullif(v_norm->>'product_count','')::int,
        'distinct_seller_count', nullif(v_norm->>'distinct_seller_count','')::int,
        'offer_count', nullif(v_norm->>'offer_count','')::int,
        'currency', coalesce((v_norm->'products_clean'->0->>'currency'), upper(v_mkt)),
        'observed_at', p_now,
        'observation_scope', 'single current snapshot per product+market+class',
        'dedup_method', 'distinct seller domains within observation scope; per-product counts NOT summed',
        'census', false)));

  return jsonb_build_object('ok', true, 'tenant', p_tenant, 'product', p_product, 'country', v_cc,
    'competitors_persisted', v_ins, 'pmc_match_class', v_pmc_match, 'product_count', v_norm->'product_count',
    'distinct_seller_count', v_norm->'distinct_seller_count', 'offer_count', v_norm->'offer_count',
    'price_min', v_norm->'price_min', 'price_max', v_norm->'price_max', 'price_source_class', v_price_class);
end; $function$;

-- ============================================================================
-- PART B — Reader: expose persisted metrics honestly (preserves mig_442 comparable semantics)
-- ============================================================================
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
  v_cmp_obs_at timestamptz;
begin
  if v_uid is null then return jsonb_build_object('status','unauthenticated'); end if;
  if p_product is null or v_cc !~ '^[A-Z]{2}$' then return jsonb_build_object('status','bad_request'); end if;
  v_ent := public.fn_entitlement_status();
  if coalesce((v_ent->>'active')::boolean, false) is not true then
    return jsonb_build_object('status','not_entitled','entitlement', v_ent,
      'note','PricesAPI-derived research requires an active entitlement'); end if;

  -- Tenant isolation: the research reader only serves products the caller owns.
  select true into v_owns from public.commerce_products where id = p_product and user_id = v_uid;
  v_owns := coalesce(v_owns,false);

  -- Comparable products (mig_442 semantics): one row per comparable product, tenant+product+country scoped.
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

  -- Persisted seller/offer aggregates from market_price_observations (ownership-guarded).
  if v_owns then
    select o.sample_size, o.total_listings, o.observed_at
      into v_cmp_sellers, v_cmp_offers, v_cmp_obs_at
      from public.market_price_observations o
      where o.product_id = p_product and lower(o.market) = v_mkt and o.source='PRICESAPI'
        and coalesce(o.provenance->>'price_source_class','COMPARABLE_PRODUCT_PRICE') = 'COMPARABLE_PRODUCT_PRICE'
      order by o.observed_at desc nulls last limit 1;
    select o.sample_size, o.total_listings
      into v_exact_sellers, v_exact_offers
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
    -- comparable metrics (each a DISTINCT concept):
    'comparable_products', v_cmp_products,
    'distinct_sellers', v_cmp_sellers,            -- distinct observed comparable-product sellers (deduped within observation); null = UNKNOWN
    'offers', v_cmp_offers,                        -- comparable-product offer count; null = UNKNOWN
    'comparable_price_min', v_min, 'comparable_price_median', v_med,
    'comparable_price_max', v_max, 'currency', v_cur,
    'comparable_products_list', v_rows,
    -- exact-product metrics (only where authoritative identity exists; else UNKNOWN):
    'exact_products', nullif(v_exact_products,0),
    'exact_product_sellers', v_exact_sellers,
    'exact_product_offers', v_exact_offers,
    -- honesty guardrails:
    'saturation', 'UNKNOWN',
    'saturation_note', 'Comparable retail competition alone does not establish overall market saturation.',
    'metric_basis', 'comparable_products counts distinct comparable PRODUCTS (one representative retail price each). '
      || 'distinct_sellers counts distinct observed seller domains for those comparable products, deduplicated within a single '
      || 'current snapshot (per-product counts are NOT summed); offers counts observed listings. These are NOT exact-product '
      || 'sellers and NOT a complete market census. exact_product_* are populated only where authoritative exact-product identity '
      || 'evidence was observed; otherwise UNKNOWN. Missing evidence is UNKNOWN and never implies a favourable competition assessment.',
    'observation', jsonb_build_object('observed_at', v_cmp_obs_at,
      'coverage','current snapshot only (not a 30-day temporal census)', 'is_market_census', false),
    'rights','display_derived+analyse cleared; raw retailer images/URLs excluded',
    'isolation','tenant + product + country scoped; subscribers cannot invoke provider acquisition');
end; $function$;

grant execute on function public.fn_pricesapi_research_read(uuid,text) to authenticated;

-- ============================================================================
-- PART C — Backfill derived-aggregate provenance on existing observations (reliable columns only)
-- ============================================================================
update public.market_price_observations o
set provenance = o.provenance || jsonb_build_object(
    'aggregate', jsonb_build_object(
      'evidence_class', case when coalesce(o.provenance->>'price_source_class','')='EXACT_PRODUCT_PRICE'
                             then 'EXACT_RETAIL_PRICING_PRICESAPI_DERIVED'
                             else 'COMPARABLE_RETAIL_PRICING_PRICESAPI_DERIVED' end,
      'is_exact', coalesce(o.provenance->>'price_source_class','')='EXACT_PRODUCT_PRICE',
      'distinct_seller_count', o.sample_size,   -- reliable: this IS the ingested deduped seller count
      'offer_count', o.total_listings,          -- reliable: this IS the ingested offer count
      'currency', o.currency,
      'observed_at', o.observed_at,
      'observation_scope', 'single current snapshot per product+market+class',
      'dedup_method', 'distinct seller domains within observation scope; per-product counts NOT summed',
      'backfilled', true, 'census', false))
where o.source='PRICESAPI' and o.provenance is not null and (o.provenance->'aggregate') is null;
