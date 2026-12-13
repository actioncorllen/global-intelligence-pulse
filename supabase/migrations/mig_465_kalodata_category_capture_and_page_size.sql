-- mig_465 — Kalodata category-hierarchy capture + page_size yield (Assignment F §3/§6/§10)
--
-- CONTEXT: Official Kalodata Open API docs (product/rank + category/rank + category/detail) confirm the
-- category hierarchy is returned as pri_cate_id / sec_cate_id / ter_cate_id (3 levels = category_level 1/2/3),
-- alongside master_image_url, delivery_type, product_region. This is corroborated by Strateloq's own stored
-- Product Detail blobs (extended->'kalodata_detail'), which carry exactly those fields.
--
-- DEMONSTRATED NON-CHARGEABLE DEFECT: fn_kalodata_ingest_candidates discarded the category hierarchy — it
-- hardcoded extended.category='tiktok_shop' and never read pri/sec/ter_cate_id, so none of the 164 persisted
-- discoveries carry a usable category id. FIX (additive, behaviour-preserving): capture the category hierarchy
-- + delivery_type + product_region into extended.kalodata_category_hierarchy when the product/rank response
-- carries them. The constant 'category'='tiktok_shop' source tag is left unchanged (other readers rely on it).
-- Image handling is already correct (fn_extract_cover_url covers master_image_url; fn_persist_reference_image
-- caches it REFERENCE_ONLY — 145/164 already imaged), so it is untouched.
--
-- YIELD (§10): credits are charged PER PAGE (kalodata_pilot_state.credit_per_page = 0.1), independent of
-- page_size (official max 100). Raising the base page_size 10 -> 25 returns a richer page at the SAME 0.1cr,
-- improving the fill quality of the (unchanged) candidate_limit promotion cap without changing the schedule
-- or the 4.2-credit ceiling. candidate_limit itself is left at 10 (bounded pilot preserved); raising it to 25
-- is a separate founder-approvable yield lever (credit-neutral; auto-research stays budget-gated fail-closed).
--
-- Reuses the existing integration + mig_456 override merge point. No new integration. No chargeable call.
-- Preserves generic-only screening, country isolation, PLATFORM_REPORTED estimate provenance, GB/US/DE pilot.

-- 1) Request builder: page_size 10 -> 25 (per-page credit unchanged; overrides still merge on top)
CREATE OR REPLACE FUNCTION public.fn_kalodata_discovery_request(p_market text, p_page_number integer DEFAULT 1)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare c record; v_page int := greatest(1, coalesce(p_page_number,1)); v_body jsonb;
begin
  select * into c from public.discovery_provider_market_config
    where provider='KALODATA' and market=upper(btrim(coalesce(p_market,''))) and supported and enabled;
  if not found then
    return jsonb_build_object('ok',false,'provider','KALODATA','market',upper(coalesce(p_market,'')),'reason','UNSUPPORTED_MARKET');
  end if;
  v_body := jsonb_build_object('region',c.region,'language',coalesce(c.language,'en-US'),'currency',c.currency,
      'date_range','last7Day','sort',jsonb_build_object('field','revenue_growth_rate','type','DESC'),
      'page_size',25,'page_number',v_page,'launch_date','<30','need_image',1)
    || coalesce(c.kalodata_request_overrides, '{}'::jsonb);
  return jsonb_build_object('ok',true,'provider','KALODATA','market',c.market,
    'region',c.region,'language',coalesce(c.language,'en-US'),'currency',c.currency,
    'endpoint','POST https://www.kalodata.com/openapi/v1/tiktok/product/rank',
    'auth','X-API-Key header (backend broker only; never in DB/logs/response)',
    'strategy','early_emerging','page_number',v_page,
    'request_body', v_body,
    'relevance_overrides_applied', (c.kalodata_request_overrides is not null),
    'note','early/emerging bias (revenue_growth_rate DESC + launch_date<30); page advances to avoid re-buying; need_image=1 (REFERENCE_ONLY research cover); page_size=25 (per-page credit 0.1 unchanged; max 100). Official documented params (category_ids/unit_price_range/revenue_range/delivery_type/need_all/need_extra) merge via per-market kalodata_request_overrides (mig_456, NULL=no change; founder sets VALIDATED params only). Candidates only; not opportunity; sales/GMV are PROVIDER ESTIMATES.',
    'contract','pulse_kalodata_request_v5_category_page25');
end; $function$;

-- 2) Ingestion: additive category-hierarchy capture (pri/sec/ter_cate_id + delivery_type + product_region)
CREATE OR REPLACE FUNCTION public.fn_kalodata_ingest_candidates(p_user_id uuid, p_market text, p_run_id uuid, p_candidate_limit integer, p_products jsonb, p_dry_run boolean DEFAULT false, p_suppress_auto_research boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_cfg record; v_run uuid := p_run_id; v_member uuid;
  v_cap int := greatest(1, least(coalesce(p_candidate_limit,10), 25));
  v_promoted jsonb := '[]'::jsonb; v_skipped jsonb := '[]'::jsonb;
  v_scanned int := 0; v_qualified int := 0; v_promoted_n int := 0;
  r record; v_raw jsonb; v_norm jsonb; v_name text; v_kid text; v_gate jsonb;
  v_pid uuid; v_ing jsonb; v_dedup text; v_existing uuid; v_auto jsonb; v_price numeric;
  v_cat jsonb;
BEGIN
  IF p_user_id IS NULL THEN RETURN jsonb_build_object('status','FAILED','reason','missing_user'); END IF;
  SELECT * INTO v_cfg FROM public.discovery_provider_market_config
    WHERE provider='KALODATA' AND market=v_mkt AND supported AND enabled;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('status','UNSUPPORTED_MARKET','provider','KALODATA','market',v_mkt,
      'note','Kalodata does not support this market in discovery_provider_market_config; no substitution, no contamination');
  END IF;
  IF jsonb_typeof(p_products) IS DISTINCT FROM 'array' THEN
    RETURN jsonb_build_object('status','PROVIDER_UNAVAILABLE','market',v_mkt,'note','no product array supplied by provider adapter');
  END IF;
  IF jsonb_array_length(p_products) = 0 THEN
    RETURN jsonb_build_object('status','SUCCESS_ZERO_CANDIDATES','market',v_mkt,'scanned',0,'promoted_count',0);
  END IF;
  IF v_run IS NULL AND NOT p_dry_run THEN
    SELECT id INTO v_member FROM public.member WHERE auth_user_id=p_user_id LIMIT 1;
    IF v_member IS NULL THEN RETURN jsonb_build_object('status','FAILED','reason','no_member'); END IF;
    v_run := gen_random_uuid();
    INSERT INTO public.discovery_runs (id, user_id, member_id, run_status, entry_mode, contract_version, raw_contract, created_at, completed_at)
    VALUES (v_run, p_user_id, v_member, 'completed', 'no_store_yet', 1,
      jsonb_build_object('discovery_source','kalodata','lane','COMMERCE','provider','KALODATA','market',v_mkt,
        'capability','PRODUCT_NATIVE_COMMERCE_DISCOVERY','contract','kalodata_commerce_discovery_v1'), now(), now());
  END IF;
  FOR r IN SELECT e FROM jsonb_array_elements(p_products) e LOOP
    EXIT WHEN v_promoted_n >= v_cap;
    v_scanned := v_scanned + 1;
    BEGIN
      v_name := btrim(coalesce(r.e->>'product_name',''));
      v_kid  := nullif(btrim(coalesce(r.e->>'product_id','')),'');
      IF v_name='' OR v_kid IS NULL THEN
        v_skipped := v_skipped || jsonb_build_array(jsonb_build_object('product_id',v_kid,'reason','missing_name_or_id')); CONTINUE; END IF;
      v_gate := public.fn_is_product_native_entity(v_name);
      IF (v_gate->>'verdict') <> 'ACCEPT' THEN
        v_skipped := v_skipped || jsonb_build_array(jsonb_build_object('product_id',v_kid,'product_name',v_name,'reason','not_product_entity','gate',v_gate->'reasons')); CONTINUE; END IF;
      v_qualified := v_qualified + 1;
      v_raw := jsonb_build_object('product_identity',v_name,'revenue',r.e->>'revenue',
        'revenue_growth_rate',r.e->>'revenue_growth_rate','sales_units',r.e->>'sales_volumn',
        'price',r.e->>'unit_price','first_seen',r.e->>'launch_date','cross_market_reference',false);
      v_norm := public.fn_discovery_signal_normalize('COMMERCE','kalodata',v_mkt,v_raw);
      v_price := CASE WHEN (r.e->>'unit_price') ~ '^-?[0-9]+(\.[0-9]+)?$' THEN (r.e->>'unit_price')::numeric END;
      -- F§3: capture the documented Kalodata category hierarchy (pri/sec/ter_cate_id) + delivery/region when present
      v_cat := jsonb_strip_nulls(jsonb_build_object(
        'pri_cate_id', nullif(btrim(coalesce(r.e->>'pri_cate_id','')),''),
        'sec_cate_id', nullif(btrim(coalesce(r.e->>'sec_cate_id','')),''),
        'ter_cate_id', nullif(btrim(coalesce(r.e->>'ter_cate_id','')),''),
        'delivery_type', nullif(btrim(coalesce(r.e->>'delivery_type','')),''),
        'product_region', nullif(btrim(coalesce(r.e->>'product_region', r.e->>'region','')),'')));
      IF p_dry_run THEN
        v_promoted := v_promoted || jsonb_build_array(jsonb_build_object('product_id',v_kid,'product_name',v_name,'normalized',v_norm,'category_hierarchy',v_cat,'dry_run',true));
        v_promoted_n := v_promoted_n + 1; CONTINUE;
      END IF;
      SELECT id INTO v_existing FROM public.commerce_products
        WHERE user_id=p_user_id AND extended->>'kalodata_product_id'=v_kid ORDER BY created_at LIMIT 1;
      v_ing := public.ingest_commerce_product(p_user_id, v_run,
        jsonb_build_object('title',v_name,'product_type','tiktok_shop_product','category','tiktok_shop',
          'source_store','kalodata','provenance','PLATFORM_REPORTED','is_physical_sellable','true',
          'candidate_acquisition_method','kalodata_product_rank','source_family','product_native_commerce',
          'market',v_mkt),'INFERRED','candidate');
      v_pid := nullif(v_ing->>'product_id','')::uuid;
      IF v_pid IS NULL THEN
        v_skipped := v_skipped || jsonb_build_array(jsonb_build_object('product_id',v_kid,'reason','promotion_'||coalesce(v_ing->>'status','failed'))); CONTINUE; END IF;
      UPDATE public.commerce_products
        SET identity_basis='platform_id',
            observed_price=coalesce(observed_price, v_price),
            price_currency=coalesce(price_currency, v_cfg.currency),
            extended = coalesce(extended,'{}'::jsonb) || jsonb_build_object(
              'kalodata_product_id', v_kid, 'kalodata_seller_id', nullif(btrim(coalesce(r.e->>'seller_id','')),''),
              'kalodata_seller_name', nullif(btrim(coalesce(r.e->>'seller_name','')),''),
              'provider_product_native','KALODATA')
              || CASE WHEN v_cat <> '{}'::jsonb THEN jsonb_build_object('kalodata_category_hierarchy', v_cat) ELSE '{}'::jsonb END
        WHERE id=v_pid;
      PERFORM public.fn_persist_reference_image(p_user_id, v_pid, v_mkt, 'KALODATA', v_kid, public.fn_extract_cover_url(r.e));
      PERFORM public.ingest_commerce_signal(p_user_id, v_pid, v_run, 'COMMERCE_PRODUCT_NATIVE',
        v_norm,
        jsonb_build_array(jsonb_build_object('claim','TikTok Shop product-native commerce signal ('||v_mkt||') from Kalodata product rank',
          'source_name','kalodata','provenance','PLATFORM_REPORTED',
          'channel_revenue', jsonb_strip_nulls(jsonb_build_object(
            'live_revenue', r.e->>'live_revenue','video_revenue', r.e->>'video_revenue','showcase_revenue', r.e->>'showcase_revenue')))),
        'PLATFORM_REPORTED', 0.6, now(), NULL,
        'kalodata:'||v_kid||':'||v_mkt||':commerce_product_native');
      IF EXISTS (SELECT 1 FROM public.monday_opportunity_registry WHERE tenant_id=p_user_id AND product_id=v_pid) THEN
        UPDATE public.monday_opportunity_registry SET active=true,
          markets = CASE WHEN EXISTS (SELECT 1 FROM jsonb_array_elements(markets) m WHERE m->>'country'=v_mkt)
                         THEN markets ELSE markets || jsonb_build_array(jsonb_build_object('country',v_mkt,'price_query',v_name)) END
          WHERE tenant_id=p_user_id AND product_id=v_pid;
      ELSE
        INSERT INTO public.monday_opportunity_registry (id, tenant_id, product_id, markets, active, created_at)
        VALUES (gen_random_uuid(), p_user_id, v_pid, jsonb_build_array(jsonb_build_object('country',v_mkt,'price_query',v_name)), true, now());
      END IF;
      IF p_suppress_auto_research THEN
        v_auto := jsonb_build_object('status','AUTO_RESEARCH_SUPPRESSED',
          'note','customer Refresh Discovery: deep per-candidate research not auto-initiated; available only via the existing separately-authorized, budget-gated research workflow; no paid research call');
      ELSE
        BEGIN v_auto := public.fn_auto_dispatch_candidate_research(p_user_id, v_pid, v_mkt);
        EXCEPTION WHEN OTHERS THEN v_auto := jsonb_build_object('status','auto_dispatch_error','error',left(SQLERRM,160)); END;
      END IF;
      v_promoted_n := v_promoted_n + 1;
      v_promoted := v_promoted || jsonb_build_array(jsonb_build_object(
        'kalodata_product_id',v_kid,'product_name',v_name,'product_id',v_pid,
        'dedup_status', CASE WHEN v_existing IS NULL THEN 'new' ELSE 'deduplicated' END,
        'observed_unit_price', v_price, 'category_hierarchy', v_cat, 'research_auto_dispatch', coalesce(v_auto->>'status','skipped'),
        'research_run_id', v_auto->>'run_id'));
    EXCEPTION WHEN OTHERS THEN
      v_skipped := v_skipped || jsonb_build_array(jsonb_build_object('product_id',v_kid,'reason','error:'||left(SQLERRM,140)));
    END;
  END LOOP;
  RETURN jsonb_build_object(
    'status', CASE WHEN v_promoted_n>0 THEN 'SUCCESS_WITH_CANDIDATES' ELSE 'SUCCESS_ZERO_CANDIDATES' END,
    'provider','KALODATA','lane','COMMERCE','market',v_mkt,'run_id',v_run,
    'scanned',v_scanned,'qualified',v_qualified,'promoted_count',v_promoted_n,
    'promoted',v_promoted,'skipped',v_skipped,'dry_run',p_dry_run,
    'auto_research_suppressed', p_suppress_auto_research,
    'note','Kalodata discovers product-native candidates only; each passes the existing eligibility + auto-research + concrete-resolution + evaluation gates; cover persisted as REFERENCE_ONLY primary image when the entitled rank response carries one; category hierarchy (pri/sec/ter_cate_id) captured when present. Provider record != concrete SKU; sales/GMV = provider ESTIMATES not verified transactions; UNKNOWN != 0; country-isolated.',
    'contract','pulse_kalodata_commerce_ingest_v2_category');
END; $function$;
