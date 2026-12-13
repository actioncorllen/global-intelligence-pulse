-- mig_470 (Assignment I3): Kalodata sales/GMV per-product metrics persistence.
-- =====================================================================
-- DEMONSTRATED OMISSION (H4): the Kalodata ingestion extracts provider
-- ESTIMATES (revenue/GMV, est. sales units, revenue growth rate, selling
-- price, launch date, and the live/video/showcase channel-revenue split)
-- from each raw rank row and writes them into the COMMERCE_PRODUCT_NATIVE
-- commerce_signal (value = fn_discovery_signal_normalize output, with the
-- normalizer's "UNKNOWN is null, never 0" discipline) — but it never
-- mirrored those fields onto commerce_products.extended. A per-product read
-- of commerce_products therefore showed NO sales/GMV, even though the data
-- was acquired and retained in the signal.
--
-- FIX (existing pipeline; provider-supplied fields ONLY; no re-acquisition):
--  1. fn_kalodata_ingest_candidates v3: add a kalodata_metrics object to the
--     commerce_products.extended write, derived from the already-computed
--     v_norm (identical to the signal value) plus the channel-revenue split,
--     labelled source_class=PLATFORM_REPORTED / metric_class=PROVIDER_ESTIMATE,
--     market-scoped, observed_at timestamped. jsonb_strip_nulls drops every
--     field the provider did not supply (UNKNOWN != 0). Ranking position is
--     NEVER stored as sales. Also surfaced in the dry-run promoted entry.
--  2. fn_kalodata_backfill_product_metrics: reuse RETAINED evidence (the
--     existing COMMERCE_PRODUCT_NATIVE signals) to populate the same
--     kalodata_metrics snapshot on existing products. This is reuse of
--     already-acquired, retained provider evidence — NOT a repeat historical
--     acquisition and NOT a new provider call ($0, no credit).
--  3. fn_kalodata_product_metrics_selftest: self-cleaning dry-run assertion.
--
-- Country isolation: every metrics object carries its own market; signals are
-- market-scoped; backfill reads only the product's own market signal.
-- Estimate labelling: PROVIDER_ESTIMATE + estimate_note on every object.
-- =====================================================================

-- 1) Forward capture: fn_kalodata_ingest_candidates v3 (metrics persistence) --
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
  v_metrics_core jsonb; v_metrics jsonb;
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
      v_cat := jsonb_strip_nulls(jsonb_build_object(
        'pri_cate_id', nullif(btrim(coalesce(r.e->>'pri_cate_id','')),''),
        'sec_cate_id', nullif(btrim(coalesce(r.e->>'sec_cate_id','')),''),
        'ter_cate_id', nullif(btrim(coalesce(r.e->>'ter_cate_id','')),''),
        'delivery_type', nullif(btrim(coalesce(r.e->>'delivery_type','')),''),
        'product_region', nullif(btrim(coalesce(r.e->>'product_region', r.e->>'region','')),'')));
      -- Per-product provider-ESTIMATE metrics snapshot (provider-supplied only).
      -- Values come from v_norm (identical to the signal value, with the
      -- normalizer's numeric guards / UNKNOWN=null) + the channel-revenue split.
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
    'note','Kalodata discovers product-native candidates only; each passes the existing eligibility + auto-research + concrete-resolution + evaluation gates; cover persisted as REFERENCE_ONLY primary image when the entitled rank response carries one; category hierarchy (pri/sec/ter_cate_id) captured when present; per-product provider-ESTIMATE metrics (revenue/GMV, est. sales units, revenue growth, selling price, launch date, channel split) mirrored to commerce_products.extended.kalodata_metrics when supplied. Provider record != concrete SKU; sales/GMV = provider ESTIMATES not verified transactions; UNKNOWN != 0; ranking position is not sales; country-isolated.',
    'contract','pulse_kalodata_commerce_ingest_v3_metrics');
END; $function$;

-- 2) Backfill from RETAINED evidence (no re-acquisition, no provider call) ----
CREATE OR REPLACE FUNCTION public.fn_kalodata_backfill_product_metrics(p_user_id uuid, p_product_id uuid DEFAULT NULL, p_overwrite boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_scanned int := 0; v_updated int := 0; v_skipped int := 0; v_no_signal int := 0;
  p record; v_sig record; v_core jsonb; v_metrics jsonb; v_mkt text;
BEGIN
  IF p_user_id IS NULL THEN RETURN jsonb_build_object('status','FAILED','reason','missing_user'); END IF;
  FOR p IN
    SELECT id, extended
    FROM public.commerce_products
    WHERE user_id=p_user_id
      AND coalesce(extended->>'provider_product_native','')='KALODATA'
      AND (p_product_id IS NULL OR id=p_product_id)
      AND (p_overwrite OR (extended->'kalodata_metrics') IS NULL)
  LOOP
    v_scanned := v_scanned + 1;
    -- Latest retained product-native commerce signal for THIS product (market-isolated).
    SELECT value, evidence, observed_at INTO v_sig
      FROM public.commerce_signals
      WHERE product_id=p.id AND signal_type='COMMERCE_PRODUCT_NATIVE'
      ORDER BY observed_at DESC LIMIT 1;
    IF NOT FOUND THEN v_no_signal := v_no_signal + 1; CONTINUE; END IF;
    v_mkt := upper(btrim(coalesce(v_sig.value->>'market', p.extended->>'market', '')));
    v_core := jsonb_strip_nulls(jsonb_build_object(
      'revenue_gmv',         v_sig.value->'revenue',
      'revenue_growth_rate', v_sig.value->'revenue_growth_rate',
      'sales_units',         v_sig.value->'sales_units',
      'selling_price',       v_sig.value->'price',
      'launch_date',         nullif(btrim(coalesce(v_sig.value->>'first_seen','')),''),
      'channel_revenue', nullif(jsonb_strip_nulls(jsonb_build_object(
          'live_revenue',     CASE WHEN ((v_sig.evidence->0->'channel_revenue')->>'live_revenue')     ~ '^-?[0-9]+(\.[0-9]+)?$' THEN ((v_sig.evidence->0->'channel_revenue')->>'live_revenue')::numeric END,
          'video_revenue',    CASE WHEN ((v_sig.evidence->0->'channel_revenue')->>'video_revenue')    ~ '^-?[0-9]+(\.[0-9]+)?$' THEN ((v_sig.evidence->0->'channel_revenue')->>'video_revenue')::numeric END,
          'showcase_revenue', CASE WHEN ((v_sig.evidence->0->'channel_revenue')->>'showcase_revenue') ~ '^-?[0-9]+(\.[0-9]+)?$' THEN ((v_sig.evidence->0->'channel_revenue')->>'showcase_revenue')::numeric END)), '{}'::jsonb)));
    IF v_core = '{}'::jsonb THEN v_skipped := v_skipped + 1; CONTINUE; END IF;
    v_metrics := v_core || jsonb_build_object(
      'market', v_mkt, 'source','kalodata',
      'source_class','PLATFORM_REPORTED', 'metric_class','PROVIDER_ESTIMATE',
      'estimate_note','Provider ESTIMATES, not verified transactions; UNKNOWN is null never 0; market-scoped; ranking position is not sales',
      'observed_at', to_char(v_sig.observed_at,'YYYY-MM-DD"T"HH24:MI:SS.USOF'),
      'backfilled_from','retained_commerce_signal');
    UPDATE public.commerce_products
      SET extended = coalesce(extended,'{}'::jsonb) || jsonb_build_object('kalodata_metrics', v_metrics)
      WHERE id=p.id;
    v_updated := v_updated + 1;
  END LOOP;
  RETURN jsonb_build_object('status','OK','scope',CASE WHEN p_product_id IS NULL THEN 'all_kalodata' ELSE p_product_id::text END,
    'scanned',v_scanned,'updated',v_updated,'skipped_no_metrics',v_skipped,'skipped_no_signal',v_no_signal,
    'overwrite',p_overwrite,
    'note','Reuse of RETAINED COMMERCE_PRODUCT_NATIVE evidence only; no provider call, no credit, no re-acquisition; provider-supplied fields only; market-isolated.');
END; $function$;

-- 3) Self-cleaning dry-run selftest -------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_kalodata_product_metrics_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_founder uuid; v_res jsonb; v_entry jsonb; v_metrics jsonb; v_empty jsonb;
  v_checks jsonb := '[]'::jsonb; v_all boolean := true;
BEGIN
  SELECT auth_user_id INTO v_founder FROM public.founder_principals WHERE active ORDER BY created_at LIMIT 1;
  IF v_founder IS NULL THEN RETURN jsonb_build_object('status','NO_FOUNDER'); END IF;
  -- Dry-run ingest with a synthetic product-native row carrying provider estimates.
  v_res := public.fn_kalodata_ingest_candidates(
    v_founder, 'US', NULL, 1,
    jsonb_build_array(jsonb_build_object(
      'product_name','Stainless Steel Insulated Water Bottle 32oz',
      'product_id','SELFTEST_METRICS_0001',
      'revenue','184250.50','revenue_growth_rate','22.4','sales_volumn','4120',
      'unit_price','29.95','launch_date','2026-11-18',
      'live_revenue','5120.10','video_revenue','0','showcase_revenue','179130.40')),
    true, true);
  v_entry := v_res->'promoted'->0;
  v_metrics := v_entry->'kalodata_metrics';
  -- A) dry-run yielded a candidate
  v_checks := v_checks || jsonb_build_array(jsonb_build_object('check','dry_run_candidate','pass',(v_res->>'promoted_count')='1'));
  v_all := v_all AND ((v_res->>'promoted_count')='1');
  -- B) metrics object carries the core provider estimates
  v_checks := v_checks || jsonb_build_array(jsonb_build_object('check','revenue_gmv',   'pass',(v_metrics->>'revenue_gmv')='184250.50'));
  v_checks := v_checks || jsonb_build_array(jsonb_build_object('check','sales_units',    'pass',(v_metrics->>'sales_units')='4120'));
  v_checks := v_checks || jsonb_build_array(jsonb_build_object('check','selling_price',  'pass',(v_metrics->>'selling_price')='29.95'));
  v_checks := v_checks || jsonb_build_array(jsonb_build_object('check','growth_rate',    'pass',(v_metrics->>'revenue_growth_rate')='22.4'));
  v_checks := v_checks || jsonb_build_array(jsonb_build_object('check','launch_date',    'pass',(v_metrics->>'launch_date')='2026-11-18'));
  v_checks := v_checks || jsonb_build_array(jsonb_build_object('check','metric_class',   'pass',(v_metrics->>'metric_class')='PROVIDER_ESTIMATE'));
  v_checks := v_checks || jsonb_build_array(jsonb_build_object('check','market_scoped',  'pass',(v_metrics->>'market')='US'));
  v_checks := v_checks || jsonb_build_array(jsonb_build_object('check','channel_split',  'pass',((v_metrics->'channel_revenue')->>'showcase_revenue')='179130.40'));
  -- C) video_revenue 0 is a provider-supplied 0 (kept), not dropped as UNKNOWN
  v_checks := v_checks || jsonb_build_array(jsonb_build_object('check','provider_zero_kept','pass',((v_metrics->'channel_revenue')->>'video_revenue')='0'));
  v_all := v_all AND (v_metrics->>'revenue_gmv')='184250.50' AND (v_metrics->>'sales_units')='4120'
    AND (v_metrics->>'selling_price')='29.95' AND (v_metrics->>'revenue_growth_rate')='22.4'
    AND (v_metrics->>'launch_date')='2026-11-18' AND (v_metrics->>'metric_class')='PROVIDER_ESTIMATE'
    AND (v_metrics->>'market')='US' AND ((v_metrics->'channel_revenue')->>'showcase_revenue')='179130.40'
    AND ((v_metrics->'channel_revenue')->>'video_revenue')='0';
  -- D) a row with NO provider metrics yields NO metrics object (UNKNOWN != fabricated)
  v_res := public.fn_kalodata_ingest_candidates(
    v_founder, 'US', NULL, 1,
    jsonb_build_array(jsonb_build_object(
      'product_name','Ceramic Non-Stick Frying Pan 10 inch','product_id','SELFTEST_METRICS_0002')),
    true, true);
  v_empty := v_res->'promoted'->0->'kalodata_metrics';
  v_checks := v_checks || jsonb_build_array(jsonb_build_object('check','no_metrics_when_absent','pass',(v_empty = '{}'::jsonb)));
  v_all := v_all AND (v_empty = '{}'::jsonb);
  -- Dry-run writes nothing: nothing to clean up.
  RETURN jsonb_build_object('status', CASE WHEN v_all THEN 'OK' ELSE 'FAILED' END,
    'all_pass', v_all, 'checks', v_checks, 'self_cleaning','dry_run_no_writes');
END; $function$;

REVOKE ALL ON FUNCTION public.fn_kalodata_backfill_product_metrics(uuid,uuid,boolean) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.fn_kalodata_product_metrics_selftest() FROM PUBLIC, anon;
