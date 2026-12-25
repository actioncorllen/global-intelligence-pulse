-- mig_571: Evidence consistency + country comparison correction (GB adopted product)
--
-- Founder acceptance defects on the Product x Country comparison page for an adopted
-- GB product whose only evidence is the retained Kalodata provider estimate:
--   1 thumbnail missing       — single-arg reader flattened the self-hosted research image via
--                               fn_product_card_display_image (returns a non-http storage ref);
--                               the 3-arg reader already builds the correct SELF_HOSTED_SIGNED
--                               descriptor, so pass that through for the FE signed resolver.
--   2 default market = DE      — reader never told the FE the product's originating country;
--                               add product.home_market so the FE defaults to it (GB).
--   3 reference evidence hidden— single-arg reader built a market view ONLY for EVALUATED markets,
--                               so GB (reference-only, no deep evaluation) showed nothing.
--   4 evidence states         — add a 3-state evidence_state: EVALUATED / REFERENCE_AVAILABLE /
--                               INSUFFICIENT_FOR_QUALIFICATION / NO_EVIDENCE.
--   5 reporting window        — authoritative discovery window is last7Day
--                               (fn_kalodata_discovery_request date_range='last7Day'); My Research
--                               (LAST_7_DAYS) is correct, the catalogue "monthly" label is wrong.
--                               Persist reporting_window in the stored metrics/signal so BOTH
--                               surfaces read the same authoritative metadata.
--   6 provider-observed price — label the Kalodata price as a provider-observed estimate, distinct
--                               from verified local selling price / profitability inputs.
--   7 dates/source/stale      — surface evidence observed_at, source attribution, stale flag.
--   8 country isolation       — reference evidence attaches ONLY to the market its signal belongs
--                               to (value.market); GB evidence never appears for US/DE.
--
-- No fabricated evaluations, no promotion (band/score untouched), no paid calls, reuse existing
-- readers/resolvers/evidence.

-- ---------------------------------------------------------------------------
-- A) Authoritative reporting-window metadata (item 5): last7Day for Kalodata
--    product-native commerce metrics (the discovery date_range). Backfill stored
--    evidence so both the catalogue and My Research read the same metadata.
-- ---------------------------------------------------------------------------
UPDATE public.commerce_signals
   SET value = value || jsonb_build_object('reporting_window','LAST_7_DAYS')
 WHERE signal_type = 'COMMERCE_PRODUCT_NATIVE'
   AND lower(coalesce(value->>'source','')) = 'kalodata'
   AND NOT (value ? 'reporting_window');

UPDATE public.commerce_products
   SET extended = jsonb_set(extended, '{kalodata_metrics,reporting_window}', '"LAST_7_DAYS"'::jsonb, true)
 WHERE extended ? 'kalodata_metrics'
   AND lower(coalesce(extended->'kalodata_metrics'->>'source','')) = 'kalodata'
   AND NOT (extended->'kalodata_metrics' ? 'reporting_window');

-- Future adoptions: carry reporting_window into the restored signal too.
CREATE OR REPLACE FUNCTION public.fn_adopt_carry_metric_signal(
  p_uid uuid, p_pid uuid, p_catalogue_id uuid, p_market text, p_title text, p_km jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE
  v_mkt    text    := upper(btrim(coalesce(p_market,'')));
  v_price  numeric := nullif(p_km->>'selling_price','')::numeric;
  v_rev    numeric := nullif(p_km->>'revenue_gmv','')::numeric;
  v_units  numeric := nullif(p_km->>'sales_units','')::numeric;
  v_growth numeric := nullif(p_km->>'revenue_growth_rate','')::numeric;
  v_obs    timestamptz := nullif(p_km->>'observed_at','')::timestamptz;
  v_window text    := coalesce(nullif(p_km->>'reporting_window',''),'LAST_7_DAYS');
  v_dedup  text;
  v_price_rows int := 0;
  v_sig_rows   int := 0;
BEGIN
  IF p_uid IS NULL OR p_pid IS NULL OR v_mkt = '' THEN
    RETURN jsonb_build_object('carried', false, 'reason', 'missing_args');
  END IF;
  IF p_km IS NULL OR jsonb_typeof(p_km) <> 'object' THEN
    RETURN jsonb_build_object('carried', false, 'reason', 'no_metrics');
  END IF;

  IF v_price IS NOT NULL THEN
    UPDATE public.commerce_products
       SET observed_price = v_price,
           price_currency = coalesce(price_currency, nullif(p_km->>'currency',''))
     WHERE id = p_pid AND user_id = p_uid AND observed_price IS NULL;
    GET DIAGNOSTICS v_price_rows = ROW_COUNT;
  END IF;

  v_dedup := 'catalogue_adopt:' || p_catalogue_id::text || ':' || v_mkt || ':commerce_product_native';

  INSERT INTO public.commerce_signals(
    user_id, product_id, signal_type, value, evidence, dedup_key, confidence,
    visibility, observed_at, provenance, created_at, updated_at)
  VALUES (
    p_uid, p_pid, 'COMMERCE_PRODUCT_NATIVE',
    jsonb_build_object(
      'lane','COMMERCE', 'source','kalodata', 'market', v_mkt,
      'contract','pulse_discovery_signal_v1',
      'price', v_price, 'revenue', v_rev, 'sales_units', v_units,
      'revenue_growth_rate', v_growth,
      'reporting_window', v_window,
      'first_seen', nullif(p_km->>'launch_date',''),
      'product_identity', p_title,
      'metric_class', coalesce(p_km->>'metric_class','PROVIDER_ESTIMATE'),
      'source_class', coalesce(p_km->>'source_class','PLATFORM_REPORTED'),
      'cross_market_reference', false,
      'provenance', jsonb_build_object(
        'lane','COMMERCE','source','kalodata',
        'note','UNKNOWN fields are null, never 0; metrics are market-scoped; cross_market_reference is never local validation',
        'carried_from','catalogue_adopt_retained_metrics')),
    jsonb_build_array(jsonb_build_object(
      'claim','TikTok Shop product-native commerce signal (' || v_mkt || ') carried from shared-catalogue adoption; authorised provider estimate reused (never re-fetched or invented)',
      'provenance','PLATFORM_REPORTED', 'source_name','kalodata',
      'channel_revenue', p_km->'channel_revenue')),
    v_dedup, 0.6, 'TENANT_PRIVATE', coalesce(v_obs, now()),
    jsonb_build_object('signal','PLATFORM_REPORTED','carried_on_adopt',true,
      'catalogue_id', p_catalogue_id::text,
      'metric_class', coalesce(p_km->>'metric_class','PROVIDER_ESTIMATE')),
    now(), now())
  ON CONFLICT (user_id, dedup_key) DO NOTHING;
  GET DIAGNOSTICS v_sig_rows = ROW_COUNT;

  RETURN jsonb_build_object(
    'carried', (v_sig_rows > 0 OR v_price_rows > 0),
    'signal_inserted', (v_sig_rows > 0),
    'observed_price_set', (v_price_rows > 0),
    'dedup_key', v_dedup,
    'observed_at', v_obs,
    'reporting_window', v_window,
    'revenue_growth_rate', v_growth,
    'note','metric continuity restored from retained authorised provider estimate; original measurement window preserved');
END;
$fn$;

-- ---------------------------------------------------------------------------
-- B) Country explorer (member-facing single-arg reader): signed image, home
--    market, market-scoped reference evidence + 3-state. Country isolation kept.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_product_country_explorer(p_product_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_tenant uuid;
  v_core jsonb;
  v_countries jsonb := '[]'::jsonb;
  v_views jsonb := '[]'::jsonb;
  m jsonb;
  v_title text; v_category text; v_ext jsonb;
  v_conf text; v_score numeric; v_state text; v_dec text;
  v_missing jsonb; v_metrics jsonb; v_groups jsonb;
  v_price text; v_why text; v_plat text;
  v_ref_map jsonb := '{}'::jsonb; v_ref jsonb; v_mk text; v_cur text;
  v_evidence_state text; v_has_ref boolean; v_stale boolean; v_obs timestamptz;
  v_home text;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  v_tenant := v_uid;

  SELECT cp.title, cp.category, cp.extended INTO v_title, v_category, v_ext
  FROM public.commerce_products cp WHERE cp.id = p_product_id AND cp.user_id = v_tenant;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','not_found'); END IF;
  IF EXISTS (SELECT 1 FROM public.commerce_discovery_hidden h
             WHERE h.product_id = p_product_id AND h.tenant_id = v_tenant) THEN
    RETURN jsonb_build_object('status','not_found');
  END IF;

  v_core := public.fn_product_country_explorer(v_tenant, p_product_id, NULL);
  IF jsonb_typeof(v_core->'markets') <> 'array' THEN
    RETURN jsonb_build_object('status','temporary_failure');
  END IF;

  -- Market-scoped reference evidence (provider estimates), keyed by its OWN market only.
  -- Isolation: a GB signal is keyed under GB and can never attach to US/DE.
  SELECT coalesce(jsonb_object_agg(mk, ev), '{}'::jsonb) INTO v_ref_map FROM (
    SELECT upper(s.value->>'market') AS mk,
      jsonb_build_object(
        'revenue', max(nullif(s.value->>'revenue','')::numeric),
        'sales_units', max(nullif(s.value->>'sales_units','')::numeric),
        'revenue_growth_rate', max(nullif(s.value->>'revenue_growth_rate','')::numeric),
        'price', max(nullif(s.value->>'price','')::numeric),
        'observed_at', max(s.observed_at),
        'reporting_window', coalesce(max(s.value->>'reporting_window'),'LAST_7_DAYS'),
        'metric_class', coalesce(max(s.value->>'metric_class'),'PROVIDER_ESTIMATE'),
        'source', 'KALODATA') AS ev
    FROM public.commerce_signals s
    WHERE s.user_id = v_tenant AND s.product_id = p_product_id
      AND s.signal_type = 'COMMERCE_PRODUCT_NATIVE'
      AND lower(coalesce(s.value->>'source','')) = 'kalodata'
      AND nullif(s.value->>'market','') IS NOT NULL
    GROUP BY upper(s.value->>'market')
  ) q;

  -- Originating / home market (item 2): adopted market, else stored market, else the reference market.
  v_home := upper(coalesce(
    (SELECT d.country_code FROM public.product_opportunity_decisions d
      WHERE d.product_id=p_product_id AND d.tenant_id=v_tenant AND d.lifecycle_state='ADOPTED_RESEARCH'
      ORDER BY d.created_at DESC LIMIT 1),
    nullif(v_ext->>'market',''),
    (SELECT k FROM jsonb_object_keys(v_ref_map) k LIMIT 1)));

  FOR m IN SELECT * FROM jsonb_array_elements(v_core->'markets') LOOP
    v_state := m->>'evaluation_state';
    v_dec   := m->>'decision';
    v_conf  := m->>'confidence';
    v_mk    := upper(coalesce(m->>'country',''));
    v_cur   := m->>'currency';
    v_score := CASE WHEN coalesce(v_conf,'NONE') IN ('MEDIUM','HIGH') THEN (m->>'score')::numeric ELSE NULL END;
    v_ref   := v_ref_map->v_mk;                 -- reference evidence for THIS market only
    v_has_ref := (v_ref IS NOT NULL AND v_ref <> 'null'::jsonb);

    -- 3-state evidence_state (item 4)
    v_evidence_state := CASE
      WHEN v_state='EVALUATED' AND coalesce(v_conf,'NONE') IN ('MEDIUM','HIGH') THEN 'EVALUATED'
      WHEN v_state='EVALUATED' THEN 'INSUFFICIENT_FOR_QUALIFICATION'
      WHEN v_has_ref THEN 'REFERENCE_AVAILABLE'
      ELSE 'NO_EVIDENCE' END;

    v_countries := v_countries || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
      'country_code', m->>'country', 'country_name', m->>'name', 'currency', m->>'currency',
      'decision', v_dec, 'evaluation_state', v_state, 'evidence_state', v_evidence_state,
      'confidence', v_conf, 'opportunity_score', v_score,
      'is_home_market', (v_mk = v_home),
      'recommended', coalesce((m->>'is_recommended')::boolean,false),
      'within_user_markets', coalesce((m->>'within_selling_markets')::boolean,false))));

    IF v_state = 'EVALUATED' THEN
      v_missing := '[]'::jsonb;
      IF m->'buyer_intent' IS NULL OR m->'buyer_intent' = 'null'::jsonb THEN v_missing := v_missing || '["Search demand"]'::jsonb; END IF;
      IF m->'demand_momentum' IS NULL OR m->'demand_momentum' = 'null'::jsonb THEN v_missing := v_missing || '["Demand momentum"]'::jsonb; END IF;
      IF m->'marketplace_validation' IS NULL OR m->'marketplace_validation' = 'null'::jsonb THEN v_missing := v_missing || '["Seller evidence"]'::jsonb; END IF;
      IF m->'advertising_activity' IS NULL OR m->'advertising_activity' = 'null'::jsonb THEN v_missing := v_missing || '["Advertiser evidence"]'::jsonb; END IF;
      IF coalesce(m->'economics'->>'economics_state','UNKNOWN') = 'UNKNOWN' THEN v_missing := v_missing || '["Unit economics"]'::jsonb; END IF;
      IF coalesce(m->>'stock_state','UNKNOWN') = 'UNKNOWN' THEN v_missing := v_missing || '["Supplier stock"]'::jsonb; END IF;

      v_price := coalesce(m->'local_price'->>'display', m->'local_price'->>'amount',
                          m->'local_price'->>'value',   m->'local_price'->>'price');
      IF v_price IS NOT NULL AND v_price ~ '^[0-9]' THEN v_price := v_price || ' ' || coalesce(m->>'currency',''); END IF;

      v_plat := nullif(nullif(m->>'primary_platform','ANALYSIS_REQUIRED'),'');

      v_why := 'This verdict uses only '||coalesce(m->>'name', m->>'country')||' evidence; evidence from other countries is never transferred.';
      IF coalesce(v_conf,'NONE') NOT IN ('MEDIUM','HIGH') THEN
        v_why := v_why||' Evidence confidence is '||coalesce(v_conf,'NONE')||
          ', so no verified opportunity score is shown and this product is not yet a verified opportunity in this market. Missing intelligence is shown as unavailable — never assumed favourable.';
      END IF;

      v_metrics := jsonb_build_array(
        jsonb_build_object('key','demand','label','Search demand',
          'value', CASE WHEN m->'buyer_intent' IS NOT NULL AND m->'buyer_intent' <> 'null'::jsonb THEN 'Observed' END,
          'basis', CASE WHEN m->'buyer_intent' IS NOT NULL AND m->'buyer_intent' <> 'null'::jsonb THEN 'Country-local search-demand evidence on file' END),
        jsonb_build_object('key','saturation','label','Competition saturation',
          'value', CASE WHEN m->'competition_saturation_gap' IS NOT NULL AND m->'competition_saturation_gap' <> 'null'::jsonb THEN 'Observed' END,
          'basis', CASE WHEN m->'competition_saturation_gap' IS NOT NULL AND m->'competition_saturation_gap' <> 'null'::jsonb THEN 'Observed competition evidence for this country only' END),
        jsonb_build_object('key','sellers','label','Seller evidence',
          'value', CASE WHEN m->'marketplace_validation' IS NOT NULL AND m->'marketplace_validation' <> 'null'::jsonb THEN 'Observed' END,
          'basis', CASE WHEN m->'marketplace_validation' IS NOT NULL AND m->'marketplace_validation' <> 'null'::jsonb THEN 'Observed marketplace offers — a sample, never a national census' END),
        jsonb_build_object('key','headroom','label','Ad headroom',
          'value', CASE WHEN m->'advertising_activity' IS NOT NULL AND m->'advertising_activity' <> 'null'::jsonb THEN 'Observed' END,
          'basis', NULL),
        jsonb_build_object('key','stock','label','Supplier stock',
          'value', nullif(coalesce(m->>'stock_state','UNKNOWN'),'UNKNOWN'),
          'basis', CASE WHEN coalesce(m->>'stock_state','UNKNOWN') <> 'UNKNOWN' THEN 'Verified supplier stock state' END));

      v_groups := jsonb_build_array(jsonb_build_object(
        'key','evidence','label','Evidence coverage — this country only','metrics', v_metrics));
      IF coalesce(m->'economics'->>'economics_state','UNKNOWN') <> 'UNKNOWN' THEN
        v_groups := v_groups || jsonb_build_array(jsonb_build_object(
          'key','economics','label','Unit economics ('||coalesce(m->>'currency','local')||')',
          'metrics', jsonb_build_array(
            jsonb_build_object('key','selling_price','label','Verified selling price','value', m->'economics'->>'selling_price','basis','Verified profitability input'),
            jsonb_build_object('key','landed_cost','label','Landed cost','value', m->'economics'->>'landed_cost','basis',NULL),
            jsonb_build_object('key','break_even_cpa','label','Break-even CPA','value', m->'economics'->>'break_even_cpa','basis',NULL),
            jsonb_build_object('key','contribution','label','Contribution after reserve','value', m->'economics'->>'contribution_after_reserve','basis',NULL))));
      END IF;

      v_views := v_views || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
        'country_code', m->>'country', 'country_name', m->>'name', 'currency', m->>'currency',
        'decision', v_dec, 'evaluation_state', v_state, 'evidence_state', v_evidence_state,
        'opportunity_score', v_score, 'confidence', v_conf,
        'why_this_market', v_why,
        'limited_evidence_categories', v_missing,
        'local_price_display', v_price,
        'primary_platform', v_plat,
        'metric_groups', v_groups,
        'risks', coalesce(m->'risks','[]'::jsonb))));

    ELSIF v_has_ref THEN
      -- REFERENCE_AVAILABLE: show the market's OWN provider reference estimate (items 3,5,6,7).
      -- Not a verified evaluation; provider estimates distinct from verified inputs; GB-only.
      v_obs := nullif(v_ref->>'observed_at','')::timestamptz;
      v_stale := (v_obs IS NOT NULL AND v_obs < now() - interval '336 hours');
      v_price := CASE WHEN nullif(v_ref->>'price','') IS NULL THEN NULL
                      ELSE trim(to_char((v_ref->>'price')::numeric,'FM999,999,990.00'))||' '||coalesce(v_cur,'') END;

      v_views := v_views || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
        'country_code', m->>'country', 'country_name', m->>'name', 'currency', m->>'currency',
        'decision', 'UNKNOWN', 'evaluation_state', v_state, 'evidence_state', 'REFERENCE_AVAILABLE',
        'opportunity_score', NULL, 'confidence', NULL,
        'why_this_market',
          'Reference evidence from the originating discovery for '||coalesce(m->>'name',v_mk)||
          ' only — a full country evaluation has not been run, so this product is not a verified opportunity here. '||
          'Figures are Kalodata provider ESTIMATES over the last 7 days (not verified transactions) and are never transferred to other countries.',
        'reference_only', true,
        'evidence_observed_at', v_ref->>'observed_at',
        'evidence_source', v_ref->>'source',
        'reporting_window', v_ref->>'reporting_window',
        'is_stale', v_stale,
        -- provider-observed price, explicitly NOT a verified local selling price (item 6)
        'local_price_display', NULL,
        'provider_observed_price_display', v_price,
        'metric_groups', jsonb_build_array(jsonb_build_object(
          'key','reference','label','Provider reference evidence — '||coalesce(m->>'name',v_mk)||' only',
          'metrics', jsonb_build_array(
            jsonb_build_object('key','revenue','label','Est. revenue / GMV (last 7 days)',
              'value', CASE WHEN nullif(v_ref->>'revenue','') IS NULL THEN NULL
                            ELSE trim(to_char((v_ref->>'revenue')::numeric,'FM999,999,999,990.00'))||' '||coalesce(v_cur,'') END,
              'basis','Kalodata provider estimate · last 7 days · observed '||coalesce(left(v_ref->>'observed_at',10),'—')),
            jsonb_build_object('key','units','label','Estimated units sold (last 7 days)',
              'value', CASE WHEN nullif(v_ref->>'sales_units','') IS NULL THEN NULL
                            ELSE trim(to_char((v_ref->>'sales_units')::numeric,'FM999,999,990')) END,
              'basis','Kalodata provider estimate · last 7 days'),
            jsonb_build_object('key','growth','label','Revenue growth (last 7 days)',
              'value', CASE WHEN nullif(v_ref->>'revenue_growth_rate','') IS NULL THEN NULL
                            ELSE (CASE WHEN (v_ref->>'revenue_growth_rate')::numeric > 0 THEN '+' ELSE '' END)||
                                 trim(to_char((v_ref->>'revenue_growth_rate')::numeric,'FM999,990.00'))||'%' END,
              'basis','Kalodata provider estimate · 7-day revenue growth'),
            jsonb_build_object('key','observed_price','label','Provider-observed price',
              'value', v_price,
              'basis','Provider-observed price (Kalodata estimate) — NOT a verified local selling price; excluded from verified profitability inputs')))),
        'risks', '[]'::jsonb)));
    END IF;
  END LOOP;

  RETURN jsonb_build_object(
    'status','ok',
    'contract','pulse_country_explorer_member_v2_reference',
    'product', jsonb_strip_nulls(jsonb_build_object(
       'product_id', p_product_id, 'title', v_title,
       'home_market', v_home,
       -- Rights-aware image: pass through the 3-arg reader's resolver output so the FE can
       -- resolve a self-hosted CACHED research image via the signed endpoint (item 1).
       'image_url', v_core->>'cover',
       'image', v_core->'image',
       'image_status', v_core->>'image_status',
       'image_provenance', CASE WHEN v_core->'image' IS NOT NULL AND v_core->'image' <> 'null'::jsonb
          THEN coalesce(v_core->'image'->>'source_provider','PROVIDER')||' · research reference only' END,
       'category', CASE WHEN v_category IS NOT NULL THEN initcap(replace(v_category,'_',' ')) END)),
    'countries', v_countries,
    'views', v_views,
    'global_best_country_code', v_core->>'global_opportunity',
    'best_within_user_markets_country_code', v_core->>'best_available_within_selling_markets',
    'is_fixture', false,
    'safety', v_core->'safety',
    'country_isolation', v_core->>'country_isolation');
EXCEPTION WHEN OTHERS THEN RETURN jsonb_build_object('status','temporary_failure');
END; $function$;
