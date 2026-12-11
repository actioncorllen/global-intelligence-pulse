-- mig_438 — PricesAPI integration-bridge corrections discovered during PA-I.09 live end-to-end acceptance.
-- Idempotent. Two changes, both verified against REAL live PricesAPI payloads (Ninja CREAMi GB/US, garlic press GB):
--
-- (1) Artifact filter broadened. mig_437 matched the placeholder title with the brittle literal
--     '%interactive autorotating image%'. A live US payload contained
--     "An interactive autorotating 180 image showing the item ..." — the "180 " between
--     "autorotating" and "image" defeated the brittle match and the fake product slipped through.
--     Broadened to '%interactive autorotating%image%' so the placeholder is filtered regardless of
--     the variable middle token (180/360/none). Proven: the live US payload now yields
--     artifacts_removed=1, product_count=2.
--
-- (2) Surface minimisation. The bridge is internal/server-side only; the identity-binding decision
--     and the pure shaping helpers are not customer APIs. EXECUTE is revoked from anon/authenticated
--     so no subscriber path can drive PricesAPI identity/ingestion logic. (identity_bind was already
--     revoked in mig_437; normalize/to_competitors/selftest are revoked here too.)
--
-- No new tables, scheduler or engine. No production data change (bridge emits transforms only; no
-- PricesAPI rows were ever written to market_price_observations / product_market_competitors).

create or replace function public.fn_pricesapi_normalize(p_payload jsonb)
returns jsonb language plpgsql immutable as $function$
declare v_products jsonb; v_prod jsonb; v_offers jsonb; v_offer jsonb;
  v_sellers text[] := '{}'; v_dom text; v_prod_count int := 0; v_offer_count int := 0;
  v_artifacts int := 0; v_prices numeric[] := '{}'; v_hp numeric; v_clean jsonb := '[]'::jsonb;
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
                 'currency', v_prod->>'headline_currency', 'pid', v_prod->>'pid');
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

revoke all on function public.fn_pricesapi_normalize(jsonb) from public, anon, authenticated;
revoke all on function public.fn_pricesapi_to_competitors(text,text,jsonb,timestamptz) from public, anon, authenticated;
revoke all on function public.fn_pricesapi_integration_selftest() from public, anon, authenticated;
