-- mig_437 — PricesAPI integration bridge (PA-I.02 identity, PA-I.03 seller/data-quality, PA-I.04 pricing,
-- PA-I.05 competition/saturation inputs, PA-I.06 profitability input). Reuse-first: NO new tables, NO new
-- research engine, NO scheduler. Feeds the EXISTING engines (fn_resolve_supplier_identity,
-- fn_stage3b_market_pricing, fn_product_profitability_assessment, fn_stage1_early_opportunity_state) and the
-- EXISTING stores (market_price_observations, product_market_competitors). Rights: display_derived + analyse
-- cleared (catalogue_source_rights PRICESAPI); raw retailer images/descriptions excluded.

-- (PA-I.03) Normalize a PricesAPI search/snapshot payload: drop data-quality artifacts (the "interactive
-- autorotating image" placeholder + empty-title/empty-seller junk), deduplicate merchants by normalized
-- domain, and SEPARATE product_count / offer_count / distinct_seller_count. Pure; no writes.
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

-- (PA-I.02) Identity bind rule. Reuses the canonical resolver. A PricesAPI product may become an AUTHORITATIVE
-- binding to a Strateloq product_id ONLY when the resolver returns EXACT_PRODUCT (which itself requires a
-- SHARED PRODUCT IDENTIFIER). PricesAPI supplies NO GTIN/authoritative id, so in practice it resolves to at
-- most CLOSE_COMPARABLE -> candidate/comparable only, never authoritative. Different model numbers / similar
-- titles / category baskets are therefore never authoritative identities.
create or replace function public.fn_pricesapi_identity_bind(
  p_cand_title text, p_cand_ident text, p_sup_title text, p_sup_ref text, p_shared_identifier boolean default false)
returns jsonb language plpgsql stable as $function$
declare v jsonb; v_class text;
begin
  v := public.fn_resolve_supplier_identity(p_cand_title, null, p_cand_ident, p_sup_title, null, p_sup_ref, coalesce(p_shared_identifier,false));
  v_class := upper(coalesce(v->>'match_class',''));
  return jsonb_build_object(
    'match_class', v_class,
    'match_confidence', v->>'match_confidence',
    'bind_allowed', v_class = 'EXACT_PRODUCT',
    'pricesapi_evidence_class', case
        when v_class = 'EXACT_PRODUCT' then 'EXACT_PRODUCT_MATCH'
        when v_class = 'CLOSE_COMPARABLE' then 'COMPARABLE_PRODUCT'
        when v_class = 'AMBIGUOUS' then 'AMBIGUOUS_MATCH'
        else 'NO_MATCH' end,
    'note', case when v_class='EXACT_PRODUCT' then 'authoritative bind permitted (shared identifier present)'
                 else 'candidate/comparable only; NOT an authoritative product identity (PricesAPI has no GTIN)' end,
    'resolver', v);
end; $function$;

-- (PA-I.04/05/06) Shape normalized PricesAPI evidence into the competitor-evidence array the existing engines
-- consume (fn_stage3b_market_pricing / fn_product_profitability_assessment take p_competitors jsonb). Each entry
-- is retail competition with source=PRICESAPI, the engine match_class, local price+currency, country, observed
-- timestamp. EXACT-product price is kept distinct from comparable-product price via price_class. Selling price
-- only — NO supplier cost (profitability stays UNKNOWN without independent cost evidence).
create or replace function public.fn_pricesapi_to_competitors(
  p_market text, p_match_class text, p_payload jsonb, p_observed_at timestamptz default now())
returns jsonb language plpgsql stable as $function$
declare v_norm jsonb; v_prod jsonb; v_out jsonb := '[]'::jsonb; v_cc text := upper(btrim(coalesce(p_market,'')));
  v_price_class text;
begin
  v_norm := public.fn_pricesapi_normalize(p_payload);
  v_price_class := case when upper(coalesce(p_match_class,'')) in ('EXACT_PRODUCT','EXACT_PRODUCT_MATCH')
                        then 'EXACT_PRODUCT_PRICE' else 'COMPARABLE_PRODUCT_PRICE' end;
  for v_prod in select * from jsonb_array_elements(coalesce(v_norm->'products_clean','[]'::jsonb)) loop
    v_out := v_out || jsonb_build_object(
      'competitor_kind','retail',
      'source','PRICESAPI',
      'country_code', v_cc,
      'match_class', upper(coalesce(p_match_class,'COMPARABLE_PRODUCT')),
      'price_source_class', v_price_class,
      'price_original', v_prod->>'headline_price',
      'price_currency', v_prod->>'currency',
      'competitor_ref', v_prod->>'pid',
      'competitor_identity', v_prod->>'title',
      'observed_at', p_observed_at,
      'evidence_class','DERIVED_RETAIL_PRICING',
      'provenance', jsonb_build_object('provider','PRICESAPI','market',lower(v_cc),'rights','display_derived+analyse cleared'));
  end loop;
  return jsonb_build_object('country_code', v_cc, 'competitors', v_out,
    'offer_count', v_norm->'offer_count', 'distinct_seller_count', v_norm->'distinct_seller_count',
    'product_count', v_norm->'product_count', 'artifacts_removed', v_norm->'artifacts_removed',
    'price_min', v_norm->'price_min', 'price_median', v_norm->'price_median', 'price_max', v_norm->'price_max');
end; $function$;

-- Deterministic selftest for PA-I.02..06 bridge guarantees (no credits, no live calls).
create or replace function public.fn_pricesapi_integration_selftest()
returns jsonb language plpgsql stable as $function$
declare checks jsonb := '[]'::jsonb; passed int := 0; failed int := 0;
  fx jsonb; norm jsonb; bind_exact jsonb; bind_comp jsonb; bind_basket jsonb; comp jsonb; empty jsonb;
  procedure_ok boolean;
begin
  -- fixture payload: 1 artifact row + 2 real products; duplicate seller domain (currys.co.uk twice) to test dedup
  fx := jsonb_build_object('data', jsonb_build_object('products', jsonb_build_array(
    jsonb_build_object('title','An interactive autorotating 360 image showing the item','headline_price','39.96','headline_currency','GBP',
      'offers', jsonb_build_array(jsonb_build_object('seller','artifact','seller_url','https://x.com'))),
    jsonb_build_object('title','Bosch Dry 1000 10L Dehumidifier','headline_price','112.00','headline_currency','GBP','pid','177111',
      'offers', jsonb_build_array(
        jsonb_build_object('seller','Currys','seller_url','https://www.currys.co.uk/p/1'),
        jsonb_build_object('seller','Currys PC World','seller_url','https://currys.co.uk/p/2'),
        jsonb_build_object('seller','AO.com','seller_url','https://ao.com/p/3'))),
    jsonb_build_object('title','Bosch Dry 1000 Dehumidifier 2-in-1','headline_price','159.00','headline_currency','GBP','pid','177222',
      'offers', jsonb_build_array(jsonb_build_object('seller','Amazon UK','seller_url','https://www.amazon.co.uk/p/4')))
  )));
  norm := public.fn_pricesapi_normalize(fx);

  -- C1 artifact removed (1), product_count=2
  if (norm->>'artifacts_removed')::int = 1 and (norm->>'product_count')::int = 2 then passed:=passed+1;
     checks := checks || jsonb_build_object('check','C1_artifact_filtered_product_count','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','C1_artifact_filtered_product_count','ok',false,'got',norm); end if;

  -- C2 seller dedup: Currys + Currys PC World share domain currys.co.uk -> distinct domains = {currys.co.uk, ao.com, amazon.co.uk} = 3; offer_count=4
  if (norm->>'distinct_seller_count')::int = 3 and (norm->>'offer_count')::int = 4 then passed:=passed+1;
     checks := checks || jsonb_build_object('check','C2_seller_dedup_counts_separated','ok',true,'distinct',3,'offers',4);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','C2_seller_dedup_counts_separated','ok',false,'got',norm); end if;

  -- C3 price range min/median/max from {112,159}
  if (norm->>'price_min')::numeric = 112 and (norm->>'price_max')::numeric = 159 then passed:=passed+1;
     checks := checks || jsonb_build_object('check','C3_price_range','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','C3_price_range','ok',false,'got',norm); end if;

  -- C4 identity: shared identifier -> EXACT_PRODUCT -> bind_allowed
  bind_exact := public.fn_pricesapi_identity_bind('Bosch Dry 1000 Dehumidifier','gtin:4059952','Bosch Dry 1000 Dehumidifier','gtin:4059952',true);
  if (bind_exact->>'bind_allowed')::boolean = true and bind_exact->>'match_class'='EXACT_PRODUCT' then passed:=passed+1;
     checks := checks || jsonb_build_object('check','C4_exact_binds_with_shared_identifier','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','C4_exact_binds_with_shared_identifier','ok',false,'got',bind_exact); end if;

  -- C5 identity: PricesAPI-style (NO shared id), same title -> must NOT bind (comparable only)
  bind_comp := public.fn_pricesapi_identity_bind('Bosch Dry 1000 Dehumidifier',null,'Bosch Dry 1000 Dehumidifier',null,false);
  if (bind_comp->>'bind_allowed')::boolean = false then passed:=passed+1;
     checks := checks || jsonb_build_object('check','C5_no_shared_id_does_not_bind','ok',true,'class',bind_comp->>'match_class');
  else failed:=failed+1; checks := checks || jsonb_build_object('check','C5_no_shared_id_does_not_bind','ok',false,'got',bind_comp); end if;

  -- C6 identity: generic category basket -> never authoritative
  bind_basket := public.fn_pricesapi_identity_bind('heated neck and shoulder massager',null,'Breo N5 Mini Neck Massager',null,false);
  if (bind_basket->>'bind_allowed')::boolean = false then passed:=passed+1;
     checks := checks || jsonb_build_object('check','C6_category_basket_not_authoritative','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','C6_category_basket_not_authoritative','ok',false,'got',bind_basket); end if;

  -- C7 to_competitors: country stamped, source PRICESAPI, comparable price class when not exact; counts carried
  comp := public.fn_pricesapi_to_competitors('gb','COMPARABLE_PRODUCT',fx);
  if comp->>'country_code'='GB'
     and (select bool_and(c->>'source'='PRICESAPI' and c->>'country_code'='GB' and c->>'price_source_class'='COMPARABLE_PRODUCT_PRICE')
          from jsonb_array_elements(comp->'competitors') c)
     and (comp->>'distinct_seller_count')::int = 3 then passed:=passed+1;
     checks := checks || jsonb_build_object('check','C7_to_competitors_country_source_priceclass','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','C7_to_competitors_country_source_priceclass','ok',false,'got',comp); end if;

  -- C8 UNKNOWN preservation: empty payload -> zero products/offers/sellers, no fabrication
  empty := public.fn_pricesapi_normalize('{"data":{"products":[]}}'::jsonb);
  if (empty->>'product_count')::int = 0 and (empty->>'offer_count')::int = 0 and (empty->>'distinct_seller_count')::int = 0
     and empty->>'price_min' is null then passed:=passed+1;
     checks := checks || jsonb_build_object('check','C8_empty_preserves_unknown_no_fabrication','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','C8_empty_preserves_unknown_no_fabrication','ok',false,'got',empty); end if;

  -- C9 country isolation: a us payload must stamp US, never reuse gb
  if public.fn_pricesapi_to_competitors('us','COMPARABLE_PRODUCT',fx)->>'country_code' = 'US' then passed:=passed+1;
     checks := checks || jsonb_build_object('check','C9_country_isolation_stamp','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','C9_country_isolation_stamp','ok',false); end if;

  return jsonb_build_object('ok', failed=0, 'passed', passed, 'failed', failed,
    'contract','pulse_pricesapi_integration_selftest_v1', 'checks', checks, 'generated_at', now());
end; $function$;

-- Surface minimisation (PA-I.09): the integration bridge is internal/server-side only.
-- The identity-binding DECISION and the pure shaping helpers are not customer APIs; keep them
-- off anon/authenticated so no subscriber path can drive PricesAPI identity/ingestion logic.
revoke all on function public.fn_pricesapi_identity_bind(text,text,text,text,boolean) from public, anon, authenticated;
revoke all on function public.fn_pricesapi_normalize(jsonb) from public, anon, authenticated;
revoke all on function public.fn_pricesapi_to_competitors(text,text,jsonb,timestamptz) from public, anon, authenticated;
revoke all on function public.fn_pricesapi_integration_selftest() from public, anon, authenticated;
