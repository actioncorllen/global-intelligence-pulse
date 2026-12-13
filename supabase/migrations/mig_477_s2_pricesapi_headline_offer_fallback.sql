-- mig_477 (Assignment S, S2/S4): PricesAPI normalize — offer-level price fallback.
-- Applied to production 2026-12-13 (supabase migration version 20261213180747).
--
-- Demonstrated defect: when a product's headline_price is absent, real offer-level
-- retail prices were dropped from the aggregate band AND from per-competitor rows
-- (fn_pricesapi_to_competitors uses products_clean.headline_price). This understated
-- genuine product-specific competitor prices (GPD.10) and the comparable band
-- (e.g. a DE 550ml diffuser offer at EUR 25.99 and a US pot-lid offer at USD 9.37
-- were persisted as NULL price).
-- Fix is ADDITIVE and backward-compatible: it only activates when headline_price is
-- null/empty, choosing the most competitive (minimum) offer price and its currency.
-- Seller-domain dedup logic is unchanged.
CREATE OR REPLACE FUNCTION public.fn_pricesapi_normalize(p_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
AS $function$
declare v_products jsonb; v_prod jsonb; v_offers jsonb; v_offer jsonb;
  v_sellers text[] := '{}'; v_dom text; v_prod_count int := 0; v_offer_count int := 0;
  v_artifacts int := 0; v_prices numeric[] := '{}'; v_hp numeric; v_cur text; v_clean jsonb := '[]'::jsonb;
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
    -- mig_477 fallback: derive representative price from offers when headline is absent
    if v_hp is null then
      begin
        select min(nullif(o->>'price','')::numeric)
          into v_hp
          from jsonb_array_elements(coalesce(v_prod->'offers','[]'::jsonb)) o
          where nullif(o->>'price','') is not null;
      exception when others then v_hp := null; end;
    end if;
    v_cur := nullif(v_prod->>'headline_currency','');
    if v_cur is null then
      begin
        select o->>'currency'
          into v_cur
          from jsonb_array_elements(coalesce(v_prod->'offers','[]'::jsonb)) o
          where nullif(o->>'price','') is not null
          order by nullif(o->>'price','')::numeric asc
          limit 1;
      exception when others then v_cur := null; end;
    end if;
    if v_hp is not null then v_prices := v_prices || v_hp; end if;
    v_offers := coalesce(v_prod->'offers','[]'::jsonb);
    if jsonb_typeof(v_offers) = 'array' then
      for v_offer in select * from jsonb_array_elements(v_offers) loop
        if btrim(coalesce(v_offer->>'seller','')) = '' then continue; end if;
        v_offer_count := v_offer_count + 1;
        v_dom := lower(coalesce(nullif(v_offer->>'seller_url',''), v_offer->>'seller'));
        v_dom := regexp_replace(v_dom, '^https?://','');
        v_dom := regexp_replace(v_dom, '^www\.','');
        v_dom := split_part(v_dom, '/', 1);
        if v_dom <> all(v_sellers) then v_sellers := v_sellers || v_dom; end if;
      end loop;
    end if;
    v_clean := v_clean || jsonb_build_object('title', v_prod->>'title', 'headline_price', v_hp,
                 'currency', v_cur, 'pid', v_prod->>'pid');
  end loop;
  return jsonb_build_object(
    'product_count', v_prod_count,
    'offer_count', v_offer_count,
    'distinct_seller_count', coalesce(array_length(v_sellers,1),0),
    'distinct_sellers', to_jsonb(v_sellers),
    'artifacts_removed', v_artifacts,
    'price_min', (select min(x) from unnest(v_prices) x),
    'price_median', (select percentile_cont(0.5) within group (order by x) from unnest(v_prices) x),
    'price_max', (select max(x) from unnest(v_prices) x),
    'products_clean', v_clean);
end; $function$;
