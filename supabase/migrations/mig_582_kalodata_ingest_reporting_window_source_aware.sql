-- mig_582 (Kalodata residual reporting-window integrity closure).
-- The ingestion path (fn_kalodata_ingest_candidates) could still emit window-less COMMERCE_PRODUCT_NATIVE signals
-- (it never stamped reporting_window; mig_580 only backfilled existing rows + fixed display). This is the smallest
-- SOURCE-AWARE correction: stamp the window from the AUTHORITATIVE Kalodata discovery request period —
-- fn_kalodata_discovery_request sends date_range=last7Day — honouring a per-market kalodata_request_overrides
-- date_range if one is ever configured, mapped to the canonical label. It is NOT an unconditional cross-source
-- default (only this Kalodata product-native path stamps it; fn_discovery_signal_normalize is untouched, so other
-- sources still carry UNKNOWN when a provider does not supply a period). A dry-run selftest guards future ingestion
-- with a synthetic fixture and no provider call.
create or replace function public.fn_kalodata_ingest_candidates(p_user_id uuid, p_market text, p_run_id uuid, p_candidate_limit integer, p_products jsonb, p_dry_run boolean DEFAULT false, p_suppress_auto_research boolean DEFAULT false)
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_cfg record; v_run uuid := p_run_id; v_member uuid;
  v_cap int := greatest(1, least(coalesce(p_candidate_limit,10), 25));
  v_promoted jsonb := '[]'::jsonb; v_skipped jsonb := '[]'::jsonb;
  v_scanned int := 0; v_qualified int := 0; v_promoted_n int := 0;
  r record; v_raw jsonb; v_norm jsonb; v_name text; v_kid text; v_gate jsonb;
  v_pid uuid; v_ing jsonb; v_dedup text; v_existing uuid; v_auto jsonb; v_price numeric;
  v_cat jsonb;
  v_metrics_core jsonb; v_metrics jsonb;
  v_window text;
BEGIN
  IF p_user_id IS NULL THEN RETURN jsonb_build_object('status','FAILED','reason','missing_user'); END IF;
  SELECT * INTO v_cfg FROM public.discovery_provider_market_config
    WHERE provider='KALODATA' AND market=v_mkt AND supported AND enabled;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('status','UNSUPPORTED_MARKET','provider','KALODATA','market',v_mkt,
      'note','Kalodata does not support this market in discovery_provider_market_config; no substitution, no contamination');
  END IF;
  -- authoritative request reporting period (date_range), source-aware; last7Day is the documented request default
  v_window := CASE lower(coalesce(v_cfg.kalodata_request_overrides->>'date_range','last7day'))
      WHEN 'last7day' THEN 'LAST_7_DAYS' WHEN 'last30day' THEN 'LAST_30_DAYS'
      WHEN 'last1day' THEN 'LAST_1_DAY' WHEN 'thisweek' THEN 'THIS_WEEK' WHEN 'thismonth' THEN 'THIS_MONTH'
      ELSE upper(v_cfg.kalodata_request_overrides->>'date_range') END;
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
      -- stamp the authoritative request reporting period onto the stored signal (and the dry-run echo)
      v_norm := v_norm || jsonb_build_object('reporting_window', v_window);
      v_price := CASE WHEN (r.e->>'unit_price') ~ '^-?[0-9]+(\.[0-9]+)?$' THEN (r.e->>'unit_price')::numeric END;
      v_cat := jsonb_strip_nulls(jsonb_build_object(
        'pri_cate_id', nullif(btrim(coalesce(r.e->>'pri_cate_id','')),''),
        'sec_cate_id', nullif(btrim(coalesce(r.e->>'sec_cate_id','')),''),
        'ter_cate_id', nullif(btrim(coalesce(r.e->>'ter_cate_id','')),''),
        'delivery_type', nullif(btrim(coalesce(r.e->>'delivery_type','')),''),
        'product_region', nullif(btrim(coalesce(r.e->>'product_region', r.e->>'region','')),'')));
      v_metrics_core := jsonb_strip_nulls(jsonb_build_object(
        'revenue_gmv',          v_norm->'revenue',
        'revenue_growth_rate',  v_norm->'revenue_growth_rate',
        'sales_units',          v_norm->'sales_units',
        'selling_price',        v_norm->'price',
        'launch_date',          nullif(btrim(coalesce(r.e->>'launch_date','')),''),
        'channel_revenue', nullif(jsonb_strip_nulls(jsonb_build_object(
            'live_revenue',     CASE WHEN (r.e->>'live_revenue')     ~ '^-?[0-9]+(\.[0-9]+)?$' THEN (r.e->>'live_revenue')::numeric END,
            'video_revenue',    CASE WHEN (r.e->>'video_revenue')    ~ '^-?[0-9]+(\.[0-9]+)?$' THEN (r.e->>'video_revenue')::numeric END,
            'showcase_revenue', CASE WHEN (r.e->>'showcase_revenue') ~ '^-?[0-9]+(\.[0-9]+)?$' THEN (r.e->>'showcase_revenue')::numeric END)), '{}'::jsonb)));
      v_metrics := CASE WHEN v_metrics_core <> '{}'::jsonb
        THEN v_metrics_core || jsonb_build_object(
            'market', v_mkt, 'currency', v_cfg.currency, 'source','kalodata',
            'source_class','PLATFORM_REPORTED', 'metric_class','PROVIDER_ESTIMATE',
            'estimate_note','Provider ESTIMATES, not verified transactions; UNKNOWN is null never 0; market-scoped; ranking position is not sales',
            'observed_at', to_char(now(),'YYYY-MM-DD"T"HH24:MI:SS.USOF'))
        ELSE '{}'::jsonb END;
      IF p_dry_run THEN
        v_promoted := v_promoted || jsonb_build_array(jsonb_build_object('product_id',v_kid,'product_name',v_name,'normalized',v_norm,'category_hierarchy',v_cat,'kalodata_metrics',v_metrics,'dry_run',true));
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
              || CASE WHEN v_metrics <> '{}'::jsonb THEN jsonb_build_object('kalodata_metrics', v_metrics) ELSE '{}'::jsonb END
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
        'observed_unit_price', v_price, 'category_hierarchy', v_cat,
        'metrics_captured', (v_metrics <> '{}'::jsonb), 'research_auto_dispatch', coalesce(v_auto->>'status','skipped'),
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
    'reporting_window', v_window,
    'note','Kalodata discovers product-native candidates only; each passes the existing eligibility + auto-research + concrete-resolution + evaluation gates; cover persisted as REFERENCE_ONLY primary image when the entitled rank response carries one; category hierarchy (pri/sec/ter_cate_id) captured when present; per-product provider-ESTIMATE metrics mirrored to commerce_products.extended.kalodata_metrics when supplied. reporting_window stamped from the authoritative request date_range (default last7Day -> LAST_7_DAYS). Provider record != concrete SKU; sales/GMV = provider ESTIMATES not verified transactions; UNKNOWN != 0; ranking position is not sales; country-isolated.',
    'contract','pulse_kalodata_commerce_ingest_v3_metrics');
END; $function$;

-- Regression guard: dry-run only, synthetic fixture, no provider call, no DB write.
create or replace function public.fn_kalodata_ingest_window_selftest()
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
declare r jsonb; w text; w_top text;
begin
  r := public.fn_kalodata_ingest_candidates(
        '00000000-0000-4000-8000-0000000000e1'::uuid, 'US', NULL, 5,
        jsonb_build_array(jsonb_build_object(
          'product_name','Stainless Steel Insulated Water Bottle 500ml','product_id','kd_window_selftest_1',
          'revenue','1234.5','sales_volumn','100','unit_price','12.34','launch_date','2026-12-20')),
        true, true);
  w := r->'promoted'->0->'normalized'->>'reporting_window';
  w_top := r->>'reporting_window';
  return jsonb_build_object('suite','kalodata_ingest_window',
    'pass', (w='LAST_7_DAYS' AND w_top='LAST_7_DAYS'),
    'signal_reporting_window', w, 'request_reporting_window', w_top,
    'status', r->>'status', 'promoted_count', r->>'promoted_count',
    'note','dry-run only: no provider call, no DB write; asserts the ingestion path stamps the authoritative request reporting period (date_range=last7Day -> LAST_7_DAYS) source-awarely.');
end; $function$;
