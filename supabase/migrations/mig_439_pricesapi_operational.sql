-- mig_439 — PricesAPI OPERATIONAL layer (PA-R.02 persist, PA-R.03 pipeline/identity, PA-R.04 reader,
-- PA-R.01 automated-research authorization). Reuse-first: NO new evidence tables — persists into the EXISTING
-- market_price_observations + product_market_competitors; feeds the EXISTING evaluation/pricing/profitability
-- engines; the EXISTING fn_own_product_country_explorer surfaces the resulting evaluation. Rights: PricesAPI
-- display_derived + analyse cleared; raw retailer images/URLs/descriptions NOT persisted or exposed.

-- ─── PA-R.02/03: idempotent ingestion into existing stores ───────────────────────────────────────────────
-- Persists one normalized PricesAPI observation set for (tenant, product, market):
--   • product_market_competitors: one row per de-duplicated clean product (retail competitor), tenant+country
--     scoped, exact-vs-comparable preserved, source=PRICESAPI, evidence_class=DERIVED_RETAIL_PRICING,
--     is_fixture=false, provenance w/ freshness+coverage. NO raw image/URL persisted.
--   • market_price_observations: one aggregate row (price_min/median/max, distinct sellers, offer count).
-- Idempotent: replaces prior PRICESAPI rows for the same (tenant, product, country) — never duplicates.
create or replace function public.fn_pricesapi_ingest_observations(
  p_tenant uuid, p_product uuid, p_market text, p_payload jsonb,
  p_match_class text default 'COMPARABLE_PRODUCT', p_query text default null, p_now timestamptz default now())
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v_cc text := upper(btrim(coalesce(p_market,''))); v_mkt text := lower(btrim(coalesce(p_market,'')));
  v_norm jsonb; v_shaped jsonb; v_comp jsonb; v_price_class text; v_ins int := 0; v_cur text;
begin
  if p_tenant is null or p_product is null or v_cc !~ '^[A-Z]{2}$' then
    return jsonb_build_object('ok', false, 'reason', 'tenant_product_market_required');
  end if;
  v_norm := public.fn_pricesapi_normalize(p_payload);
  v_shaped := public.fn_pricesapi_to_competitors(v_mkt, p_match_class, p_payload, p_now);
  v_price_class := case when upper(coalesce(p_match_class,'')) in ('EXACT_PRODUCT','EXACT_PRODUCT_MATCH')
                        then 'EXACT_PRODUCT_PRICE' else 'COMPARABLE_PRODUCT_PRICE' end;

  -- Idempotent replace: drop prior PRICESAPI evidence for this tenant+product+country
  delete from public.product_market_competitors
    where tenant_id=p_tenant and product_id=p_product and country_code=v_cc and source='PRICESAPI';
  delete from public.market_price_observations
    where product_id=p_product and lower(market)=v_mkt and source='PRICESAPI';

  -- Insert one competitor row per clean product (de-duplicated upstream by normalize)
  for v_comp in select * from jsonb_array_elements(coalesce(v_shaped->'competitors','[]'::jsonb)) loop
    v_cur := coalesce(v_comp->>'price_currency', v_norm->'products_clean'->0->>'currency');
    insert into public.product_market_competitors(
      tenant_id, product_id, country_code, competitor_kind, competitor_identity, competitor_ref,
      match_class, match_confidence, price_original, price_currency, price_source_class,
      source, evidence_class, observed_at, confidence, is_fixture, provenance)
    values(
      p_tenant, p_product, v_cc, 'retail',
      v_comp->>'competitor_identity', v_comp->>'competitor_ref',
      upper(coalesce(p_match_class,'COMPARABLE_PRODUCT')),
      case when v_price_class='EXACT_PRODUCT_PRICE' then 'HIGH' else 'MEDIUM' end,
      nullif(v_comp->>'price_original','')::numeric, v_cur, v_price_class,
      'PRICESAPI', 'DERIVED_RETAIL_PRICING', p_now,
      case when v_price_class='EXACT_PRODUCT_PRICE' then 'HIGH' else 'MEDIUM' end,
      false,
      jsonb_build_object('provider','PRICESAPI','market',v_mkt,
        'rights','display_derived+analyse cleared; raw retailer images/URLs excluded',
        'coverage','current snapshot only (not a 30-day temporal census)',
        'freshness_observed_at', p_now, 'query', p_query));
    v_ins := v_ins + 1;
  end loop;

  -- Insert one aggregate market-price observation (seller-deduped; prices never invented)
  insert into public.market_price_observations(
    product_query, product_id, market, source, sample_size, total_listings,
    price_min, price_median, price_max, currency, observed_at, provenance)
  values(
    coalesce(p_query, (v_norm->'products_clean'->0->>'title')), p_product, v_mkt, 'PRICESAPI',
    nullif(v_norm->>'distinct_seller_count','')::int, nullif(v_norm->>'offer_count','')::int,
    nullif(v_norm->>'price_min','')::numeric, nullif(v_norm->>'price_median','')::numeric,
    nullif(v_norm->>'price_max','')::numeric,
    coalesce((v_norm->'products_clean'->0->>'currency'), upper(v_mkt)), p_now,
    jsonb_build_object('provider','PRICESAPI','market',v_mkt,'match_class',upper(coalesce(p_match_class,'COMPARABLE_PRODUCT')),
      'price_source_class', v_price_class,
      'rights','display_derived+analyse cleared','coverage','current snapshot only'));

  return jsonb_build_object('ok', true, 'tenant', p_tenant, 'product', p_product, 'country', v_cc,
    'competitors_persisted', v_ins, 'product_count', v_norm->'product_count',
    'distinct_seller_count', v_norm->'distinct_seller_count', 'offer_count', v_norm->'offer_count',
    'price_min', v_norm->'price_min', 'price_max', v_norm->'price_max',
    'match_class', upper(coalesce(p_match_class,'COMPARABLE_PRODUCT')), 'price_source_class', v_price_class);
end; $function$;

revoke all on function public.fn_pricesapi_ingest_observations(uuid,uuid,text,jsonb,text,text,timestamptz) from public, anon, authenticated;

-- ─── PA-R.03: model/MPN corroboration EXACT path (GTIN is NOT the only authoritative mechanism) ──────────
-- EXACT only when a VERIFIED manufacturer model/MPN (supplied from the product's OWN authoritative evidence,
-- p_verified_model) is corroborated as a DISCRETE normalized token in the candidate title/identifier — NOT a
-- title-similarity match. If no verified model, or it is not corroborated, resolution stays COMPARABLE/UNKNOWN
-- via the existing resolver (identity is never weakened; title-only never binds).
create or replace function public.fn_pricesapi_identity_bind_model(
  p_cand_title text, p_cand_ident text, p_sup_title text, p_sup_ref text, p_verified_model text default null)
returns jsonb language plpgsql stable set search_path to '' as $function$
declare v_model text := upper(regexp_replace(coalesce(p_verified_model,''),'[^a-z0-9]','','gi'));
  v_hay text := upper(regexp_replace(concat_ws(' ', coalesce(p_cand_title,''), coalesce(p_cand_ident,'')),'[^a-z0-9 ]','','gi'));
  v_tok text; v_corroborated boolean := false; v_bind jsonb;
begin
  -- A model is corroborated only if it is >=4 chars AND appears as a discrete token (word-boundary) in the
  -- candidate — i.e. the candidate genuinely carries the same manufacturer model, not merely a similar title.
  if length(v_model) >= 4 then
    v_tok := regexp_replace(v_hay, '[^a-z0-9]', ' ', 'gi');
    -- corroborated only if the verified model appears as a DISCRETE whitespace-delimited token
    -- (model is already alphanumeric-only after the strip above; no regex metachars remain)
    if (' '||v_tok||' ') like ('% '||v_model||' %') then
      v_corroborated := true;
    end if;
  end if;
  v_bind := public.fn_pricesapi_identity_bind(p_cand_title, p_cand_ident, p_sup_title, p_sup_ref, v_corroborated);
  return v_bind || jsonb_build_object(
    'verified_model_supplied', nullif(v_model,''),
    'model_corroborated', v_corroborated,
    'identity_mechanism', case when v_corroborated then 'VERIFIED_MODEL_MPN_CORROBORATION' else 'NONE (comparable/unknown)' end,
    'note', case when v_corroborated
      then 'EXACT permitted: a verified manufacturer model/MPN is corroborated as a discrete token in the candidate (independent-evidence identity, not title-only)'
      else 'no verified model corroboration -> comparable/unknown; title-only never binds' end);
end; $function$;

revoke all on function public.fn_pricesapi_identity_bind_model(text,text,text,text,text) from public, anon, authenticated;

-- ─── PA-R.04: rights-gated subscriber reader for persisted PricesAPI-derived intelligence ────────────────
-- Runs as the authenticated subscriber (auth.uid()): strict tenant + product + market isolation, entitlement
-- checked, returns ONLY derived comparable intelligence (labelled comparable-not-exact) — no raw retailer
-- URLs/images, no provider credentials, no founder-only execution. Subscribers NEVER invoke acquisition.
create or replace function public.fn_pricesapi_research_read(p_product uuid, p_market text)
returns jsonb language plpgsql stable security definer set search_path to '' as $function$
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
      'competitor_identity', c.competitor_identity, 'price', c.price_original, 'currency', c.price_currency,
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
    'distinct_sellers', v_cnt, 'comparable_price_min', v_min, 'comparable_price_median', v_med,
    'comparable_price_max', v_max, 'currency', v_cur, 'competitors', v_rows,
    'rights','display_derived+analyse cleared; raw retailer images/URLs excluded',
    'isolation','tenant + product + country scoped; subscribers cannot invoke provider acquisition');
end; $function$;

grant execute on function public.fn_pricesapi_research_read(uuid,text) to authenticated;

-- ─── PA-R.01: separate server-controlled AUTOMATED-RESEARCH authorization ────────────────────────────────
-- A DISTINCT authorization principal (NOT the founder's personal eval token): provider_call_budget row tagged
-- market='AUTOMATION', with its own bounded sub-ceiling (counted within the cumulative 1,500). The adapter v7
-- authorizes x-pulse-automation against this row's approval_key. Created active for verification; it is
-- deactivated at trial teardown (the secret is held in-session only, like the eval token).
insert into public.provider_call_budget(provider, user_id, market, approval_key, max_calls, consumed_calls, active, note, expires_at)
select 'PRICESAPI', '7c8ddf9d-172c-4a89-a402-bb7066228b61', 'AUTOMATION',
  '84524ae6db0450ad2a9166880ea49a2e76df5402ee20bca1606c6da3ef3fb7a2', 100, 0, true,
  'PA-R.01 automated-research authorization (separate server-controlled principal; distinct from founder eval token); bounded 100-credit sub-ceiling within the 1,500 cumulative ceiling',
  now() + interval '8 days'
where not exists (select 1 from public.provider_call_budget where provider='PRICESAPI' and market='AUTOMATION');

-- ─── Operational selftest ────────────────────────────────────────────────────────────────────────────────
create or replace function public.fn_pricesapi_operational_selftest()
returns jsonb language plpgsql stable set search_path to '' as $function$
declare checks jsonb := '[]'::jsonb; passed int := 0; failed int := 0;
  bind_exact jsonb; bind_none jsonb; bind_fuzzy jsonb; auto_rows int;
begin
  -- M1: model corroboration -> EXACT (verified model present as discrete token in candidate)
  bind_exact := public.fn_pricesapi_identity_bind_model('Ninja CREAMi NC300UK Ice Cream Maker', null,
    'Ninja CREAMi Ice Cream Maker', null, 'NC300UK');
  if (bind_exact->>'model_corroborated')::boolean = true and bind_exact->>'match_class' = 'EXACT_PRODUCT'
     and (bind_exact->>'bind_allowed')::boolean = true then passed:=passed+1;
     checks := checks || jsonb_build_object('check','M1_verified_model_corroborates_exact','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','M1_verified_model_corroborates_exact','ok',false,'got',bind_exact); end if;

  -- M2: no verified model -> NOT exact (comparable)
  bind_none := public.fn_pricesapi_identity_bind_model('Ninja CREAMi Ice Cream Maker', null,
    'Ninja CREAMi Ice Cream Maker', null, null);
  if (bind_none->>'bind_allowed')::boolean = false and (bind_none->>'model_corroborated')::boolean = false
     then passed:=passed+1; checks := checks || jsonb_build_object('check','M2_no_model_not_exact','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','M2_no_model_not_exact','ok',false,'got',bind_none); end if;

  -- M3: model supplied but NOT present in candidate (different model) -> NOT exact (no title-only/forced bind)
  bind_fuzzy := public.fn_pricesapi_identity_bind_model('Ninja CREAMi Deluxe NC501UK', null,
    'Ninja CREAMi NC300UK', null, 'NC300UK');
  if (bind_fuzzy->>'model_corroborated')::boolean = false and (bind_fuzzy->>'bind_allowed')::boolean = false
     then passed:=passed+1; checks := checks || jsonb_build_object('check','M3_wrong_model_not_corroborated','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','M3_wrong_model_not_corroborated','ok',false,'got',bind_fuzzy); end if;

  -- M4: automated-research authorization row exists, active, distinct market tag, bounded ceiling
  select count(*) into auto_rows from public.provider_call_budget
    where provider='PRICESAPI' and market='AUTOMATION' and active=true and max_calls=100;
  if auto_rows = 1 then passed:=passed+1; checks := checks || jsonb_build_object('check','M4_automation_authorization_present','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','M4_automation_authorization_present','ok',false,'rows',auto_rows); end if;

  -- M5: reader + ingest functions exist with correct security + grants (reader authenticated; ingest not)
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
       where n.nspname='public' and p.proname='fn_pricesapi_research_read' and p.prosecdef)
     and exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
       where n.nspname='public' and p.proname='fn_pricesapi_ingest_observations' and p.prosecdef)
     then passed:=passed+1; checks := checks || jsonb_build_object('check','M5_reader_and_ingest_security_definer','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','M5_reader_and_ingest_security_definer','ok',false); end if;

  return jsonb_build_object('ok', failed=0, 'passed', passed, 'failed', failed,
    'contract','pulse_pricesapi_operational_selftest_v1','checks', checks, 'generated_at', now());
end; $function$;

revoke all on function public.fn_pricesapi_operational_selftest() from public, anon, authenticated;
