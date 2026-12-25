-- mig_570: Catalogue-to-My-Research evidence continuity
--
-- Defect (founder acceptance test): after adopting a shared-catalogue product into
-- My research, the authorised Kalodata commercial intelligence (revenue, estimated
-- units sold, revenue growth, observed price, evidence dates, source attribution)
-- disappeared. Root cause: fn_catalogue_adopt carries extended.kalodata_metrics into
-- the private working copy (good) but NEVER restores the canonical
-- COMMERCE_PRODUCT_NATIVE row in commerce_signals, and never sets
-- commerce_products.observed_price. Every subscriber-facing reader (fn_product_explorer,
-- profitability, country explorer, evidence snapshot) sources commercial metrics from
-- commerce_signals / observed_price, so the adopted product surfaced via the
-- ADOPTED_RESEARCH branch but with every metric blank.
--
-- Fix (no new infrastructure, no new provider calls, no fabricated evidence):
--   1) fn_adopt_carry_metric_signal — a shared helper that, from the ALREADY-CARRIED
--      authorised metrics (extended.kalodata_metrics), restores the canonical
--      COMMERCE_PRODUCT_NATIVE commerce_signals row for the adopting tenant and sets
--      observed_price (only when unset — never clobbers a verified local price).
--      It preserves the ORIGINAL measurement instant (observed_at) and the ORIGINAL
--      7-day revenue growth figure (never substitutes a catalogue/opportunity growth).
--      Idempotent via the tenant-scoped (user_id, dedup_key) unique index.
--   2) fn_catalogue_adopt — calls the helper (new + re-adopt self-heal paths).
--   3) fn_reconcile_adopted_catalogue_metrics — backfills already-adopted products
--      using existing authorised evidence only.
--   4) fn_catalogue_adopt_metric_continuity_selftest — fixture-based regression.
--
-- Guarantees: tenant isolation (signal.user_id = adopting tenant, TENANT_PRIVATE,
-- dedup scoped per tenant); country scope (value.market); provider estimates stay
-- labelled PROVIDER_ESTIMATE / PLATFORM_REPORTED (distinct from verified local price);
-- NO promotion (opportunity band/score are owned by product_opportunity_decisions,
-- which this change never touches — adopted stays ADOPTED_RESEARCH / INSUFFICIENT).

-- ---------------------------------------------------------------------------
-- 1) Shared helper: restore the canonical commerce metric signal + observed price
-- ---------------------------------------------------------------------------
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
  v_growth numeric := nullif(p_km->>'revenue_growth_rate','')::numeric;  -- Kalodata 7-day revenue growth (original window)
  v_obs    timestamptz := nullif(p_km->>'observed_at','')::timestamptz;  -- original measurement instant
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

  -- Observed (provider-estimated) price: fill only when unset; never overwrite a
  -- subscriber's own verified local selling price.
  IF v_price IS NOT NULL THEN
    UPDATE public.commerce_products
       SET observed_price = v_price,
           price_currency = coalesce(price_currency, nullif(p_km->>'currency',''))
     WHERE id = p_pid AND user_id = p_uid AND observed_price IS NULL;
    GET DIAGNOSTICS v_price_rows = ROW_COUNT;
  END IF;

  -- Canonical COMMERCE_PRODUCT_NATIVE signal, reconstructed from the retained
  -- authorised metrics (reused — never re-fetched, never invented). UNKNOWN stays
  -- null (never 0). Idempotent on (user_id, dedup_key).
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
    'revenue_growth_rate', v_growth,
    'note','metric continuity restored from retained authorised provider estimate; original measurement window preserved');
END;
$fn$;

-- ---------------------------------------------------------------------------
-- 2) fn_catalogue_adopt — restore metric continuity on adopt (new + re-adopt)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_catalogue_adopt(p_catalogue_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_uid uuid := auth.uid(); v_active boolean; c public.platform_catalogue%rowtype; v_existing uuid; v_pid uuid; v_cleared boolean; v_carry jsonb; v_adopted boolean; v_img jsonb;
  v_src_ext jsonb; v_native jsonb; v_metric jsonb; v_km_carry jsonb;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  SELECT public.fn_entitlement_active(status,current_period_end) INTO v_active FROM public.account_entitlement WHERE auth_user_id=v_uid;
  IF coalesce(v_active,false) IS NOT TRUE THEN RETURN jsonb_build_object('status','not_entitled'); END IF;
  SELECT * INTO c FROM public.platform_catalogue WHERE id=p_catalogue_id AND withdrawn_at IS NULL;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','not_found_or_withdrawn'); END IF;
  SELECT display_derived_cleared INTO v_cleared FROM public.catalogue_source_rights WHERE source_provider=c.source_provider;
  IF coalesce(v_cleared,false) IS NOT TRUE THEN RETURN jsonb_build_object('status','rights_revoked','note','source display rights no longer cleared; cannot adopt'); END IF;

  BEGIN
    INSERT INTO public.users(id, email)
    SELECT v_uid, au.email FROM auth.users au WHERE au.id = v_uid
    ON CONFLICT (id) DO NOTHING;
  EXCEPTION WHEN OTHERS THEN NULL; END;

  SELECT id INTO v_existing FROM public.commerce_products
    WHERE user_id=v_uid AND extended->>'catalogue_source_id'=p_catalogue_id::text LIMIT 1;

  IF v_existing IS NOT NULL THEN
    v_pid := v_existing; v_adopted := false;
  ELSE
    SELECT extended INTO v_src_ext FROM public.commerce_products WHERE id = c.source_product_id;
    v_native := coalesce((SELECT jsonb_object_agg(k, val) FROM jsonb_each(coalesce(v_src_ext,'{}'::jsonb)) AS e(k,val)
      WHERE k IN ('kalodata_product_id','provider_product_native','kalodata_seller_id','kalodata_seller_name',
                  'source_store','source_family','candidate_acquisition_method','is_physical_sellable',
                  'kalodata_metrics','provenance','product_type')), '{}'::jsonb);

    INSERT INTO public.commerce_products(id,user_id,product_identity,identity_basis,title,provenance,product_role,visibility,extended,price_currency,first_observed_at,last_observed_at)
    VALUES (gen_random_uuid(), v_uid, 'catalogue:'||p_catalogue_id::text, 'platform_id', c.title,
      jsonb_build_object('src','platform_catalogue','catalogue_id',p_catalogue_id,'source_provider',c.source_provider),
      'candidate','TENANT_PRIVATE',
      v_native || jsonb_build_object('catalogue_source_id',p_catalogue_id::text,'catalogue_source_product_id',c.source_product_id::text,'market',c.market,'source_provider',c.source_provider,'platform_catalogue',true,'category',c.category),
      c.currency, now(), now())
    RETURNING id INTO v_pid;
    v_adopted := true;
    BEGIN
      v_carry := public.fn_adopt_carry_supplier_binding(v_uid, v_pid, c.source_product_id, c.market);
    EXCEPTION WHEN OTHERS THEN v_carry := jsonb_build_object('carried',false,'reason','carry_exception'); END;
  END IF;

  INSERT INTO public.product_opportunity_decisions(
    tenant_id, product_id, country_code, score_version,
    decision, lifecycle_state, opportunity_band, product_opportunity_score,
    coverage, overall_evidence_confidence, product_confidence,
    decision_reasons, provenance, is_fixture)
  VALUES (
    v_uid, v_pid, c.market, 'pod_v1',
    'RESEARCH', 'ADOPTED_RESEARCH', NULL, NULL,
    NULL, 'NONE', NULL,
    jsonb_build_array('Adopted from shared catalogue into private research'),
    jsonb_build_object('src','platform_catalogue_adopt','catalogue_id',p_catalogue_id::text,'source_provider',c.source_provider),
    false)
  ON CONFLICT (tenant_id, product_id, country_code, score_version) DO NOTHING;

  IF NOT EXISTS (SELECT 1 FROM public.product_opportunity_decisions
                 WHERE tenant_id=v_uid AND product_id=v_pid
                   AND country_code=c.market AND score_version='pod_v1') THEN
    RAISE EXCEPTION 'catalogue_adopt_research_decision_missing (product=%, market=%)', v_pid, c.market
      USING errcode='23514';
  END IF;

  -- Evidence continuity: restore the canonical commerce metric signal + observed price
  -- from the retained authorised metrics (idempotent; also self-heals a prior adoption).
  BEGIN
    SELECT extended->'kalodata_metrics' INTO v_km_carry FROM public.commerce_products WHERE id=v_pid AND user_id=v_uid;
    v_metric := public.fn_adopt_carry_metric_signal(v_uid, v_pid, p_catalogue_id, c.market, c.title, v_km_carry);
  EXCEPTION WHEN OTHERS THEN v_metric := jsonb_build_object('carried',false,'reason','metric_carry_exception'); END;

  BEGIN
    v_img := public.fn_adopt_carry_research_image(v_uid, v_pid, p_catalogue_id);
  EXCEPTION WHEN OTHERS THEN v_img := jsonb_build_object('carried',false,'reason','image_carry_exception'); END;

  IF NOT v_adopted THEN
    RETURN jsonb_build_object('status','ok','product_id',v_pid,'market',c.market,'adopted',false,
      'research_decision_ensured',true,'image_carry',v_img,
      'metric_continuity', v_metric,
      'contract','platform_catalogue_adopt_v6'); END IF;

  RETURN jsonb_build_object('status','ok','product_id',v_pid,'market',c.market,'adopted',true,
    'supplier_binding_carried', coalesce((v_carry->>'carried')::boolean,false), 'supplier_carry', v_carry,
    'native_identity_carried', (v_native ? 'kalodata_product_id'),
    'metric_continuity_carried', coalesce((v_metric->>'carried')::boolean,false), 'metric_continuity', v_metric,
    'research_decision_ensured', true, 'image_carry', v_img,
    'note','account-specific private working copy of a shared catalogue product; appears in My research as INSUFFICIENT_EVIDENCE private research (never auto-promoted); authoritative native identity + provider metrics reused from the source record (never invented); authorized provider commercial estimate (revenue/units/growth/observed price, original 7-day window) restored to the tenant commerce signal for display continuity; research decision unchanged (ADOPTED_RESEARCH, not a verified evaluation); authorized catalogue research image carried for display (reference-only)',
    'contract','platform_catalogue_adopt_v6');
END; $function$;

-- ---------------------------------------------------------------------------
-- 3) Reconcile already-adopted products (existing authorised evidence only)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_reconcile_adopted_catalogue_metrics()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE r record; v_n int := 0; v_sig int := 0; v_price int := 0; v_res jsonb;
BEGIN
  FOR r IN
    SELECT cp.id, cp.user_id, cp.title,
           cp.extended->>'catalogue_source_id' AS cat_id,
           upper(coalesce(cp.extended->>'market', cp.extended->'kalodata_metrics'->>'market','')) AS market,
           cp.extended->'kalodata_metrics' AS km
    FROM public.commerce_products cp
    WHERE cp.extended ? 'catalogue_source_id'
      AND cp.extended ? 'kalodata_metrics'
      AND upper(coalesce(cp.extended->>'market', cp.extended->'kalodata_metrics'->>'market','')) <> ''
      AND NOT EXISTS (
        SELECT 1 FROM public.commerce_signals s
        WHERE s.user_id=cp.user_id AND s.product_id=cp.id
          AND s.signal_type='COMMERCE_PRODUCT_NATIVE'
          AND lower(coalesce(s.value->>'source',''))='kalodata')
  LOOP
    v_res := public.fn_adopt_carry_metric_signal(r.user_id, r.id, r.cat_id::uuid, r.market, r.title, r.km);
    v_n := v_n + 1;
    IF coalesce((v_res->>'signal_inserted')::boolean,false) THEN v_sig := v_sig+1; END IF;
    IF coalesce((v_res->>'observed_price_set')::boolean,false) THEN v_price := v_price+1; END IF;
  END LOOP;
  RETURN jsonb_build_object('status','ok','candidates',v_n,'signals_inserted',v_sig,'prices_set',v_price,
    'note','backfilled commerce metric continuity for already-adopted catalogue products using retained authorised evidence only (no provider calls)');
END; $fn$;

-- ---------------------------------------------------------------------------
-- 4) Self-test (fixtures; cleaned up)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_catalogue_adopt_metric_continuity_selftest()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE
  v_t1 uuid := '00000000-0000-4000-a000-0000005700a1';  -- fixture tenant A
  v_t2 uuid := '00000000-0000-4000-a000-0000005700a2';  -- fixture tenant B
  v_p1 uuid := '00000000-0000-4000-a000-0000005700b1';  -- A's adopted product (missing signal)
  v_p2 uuid := '00000000-0000-4000-a000-0000005700b2';  -- B's adopted product (already has signal)
  v_cat uuid := '00000000-0000-4000-a000-0000005700c1'; -- fixture catalogue id
  v_obs timestamptz := '2026-12-08T15:53:10.877080+00'::timestamptz;
  v_km jsonb := jsonb_build_object(
    'market','GB','source','kalodata','launch_date','2026-11-21','observed_at','2026-12-08T15:53:10.877080+00',
    'revenue_gmv',44745.87,'sales_units',2977,'metric_class','PROVIDER_ESTIMATE','source_class','PLATFORM_REPORTED',
    'selling_price',15.03,'revenue_growth_rate',20.31,
    'channel_revenue', jsonb_build_object('live_revenue',26043.81,'video_revenue',18041.05,'showcase_revenue',661.02));
  v_res jsonb; v_res2 jsonb; v_recon jsonb;
  v_sig_cnt int; v_price numeric; v_obs_stored timestamptz; v_growth numeric; v_units numeric; v_rev numeric;
  v_cross int; v_decision_cnt int;
  v_fail text[] := ARRAY[]::text[];
BEGIN
  -- clean any prior fixtures (children first, then tenant rows)
  DELETE FROM public.commerce_signals WHERE user_id IN (v_t1,v_t2);
  DELETE FROM public.product_opportunity_decisions WHERE tenant_id IN (v_t1,v_t2);
  DELETE FROM public.commerce_products WHERE id IN (v_p1,v_p2);
  DELETE FROM public.users WHERE id IN (v_t1,v_t2);

  INSERT INTO public.users(id,email) VALUES
    (v_t1,'fixture-5700a1@selftest.invalid'),
    (v_t2,'fixture-5700a2@selftest.invalid')
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.commerce_products(id,user_id,product_identity,identity_basis,title,provenance,product_role,visibility,extended,price_currency,first_observed_at,last_observed_at)
  VALUES
    (v_p1,v_t1,'catalogue:'||v_cat::text,'platform_id','FIXTURE Warm Cozy A',jsonb_build_object('src','selftest_fixture'),'candidate','TENANT_PRIVATE',
      jsonb_build_object('catalogue_source_id',v_cat::text,'market','GB','kalodata_metrics',v_km),'GBP',now(),now()),
    (v_p2,v_t2,'catalogue:'||v_cat::text,'platform_id','FIXTURE Warm Cozy B',jsonb_build_object('src','selftest_fixture'),'candidate','TENANT_PRIVATE',
      jsonb_build_object('catalogue_source_id',v_cat::text,'market','GB','kalodata_metrics',v_km),'GBP',now(),now());

  -- B already has its signal (so reconcile must SKIP it)
  PERFORM public.fn_adopt_carry_metric_signal(v_t2, v_p2, v_cat, 'GB', 'FIXTURE Warm Cozy B', v_km);

  -- (a) helper restores signal + price for A
  v_res := public.fn_adopt_carry_metric_signal(v_t1, v_p1, v_cat, 'GB', 'FIXTURE Warm Cozy A', v_km);
  IF coalesce((v_res->>'signal_inserted')::boolean,false) IS NOT TRUE THEN v_fail := v_fail || 'A_signal_not_inserted'; END IF;
  IF coalesce((v_res->>'observed_price_set')::boolean,false) IS NOT TRUE THEN v_fail := v_fail || 'A_price_not_set'; END IF;

  -- (b) idempotent re-call: no second signal, no error
  v_res2 := public.fn_adopt_carry_metric_signal(v_t1, v_p1, v_cat, 'GB', 'FIXTURE Warm Cozy A', v_km);
  IF coalesce((v_res2->>'signal_inserted')::boolean,true) IS NOT FALSE THEN v_fail := v_fail || 'not_idempotent'; END IF;
  SELECT count(*) INTO v_sig_cnt FROM public.commerce_signals WHERE user_id=v_t1 AND product_id=v_p1 AND signal_type='COMMERCE_PRODUCT_NATIVE';
  IF v_sig_cnt <> 1 THEN v_fail := v_fail || ('signal_count_'||v_sig_cnt); END IF;

  -- (c) metrics preserved exactly (no substitution) + original measurement window
  SELECT observed_price INTO v_price FROM public.commerce_products WHERE id=v_p1;
  SELECT observed_at,
         nullif(value->>'revenue_growth_rate','')::numeric,
         nullif(value->>'sales_units','')::numeric,
         nullif(value->>'revenue','')::numeric
    INTO v_obs_stored, v_growth, v_units, v_rev
    FROM public.commerce_signals WHERE user_id=v_t1 AND product_id=v_p1 AND signal_type='COMMERCE_PRODUCT_NATIVE';
  IF v_price IS DISTINCT FROM 15.03 THEN v_fail := v_fail || 'price_mismatch'; END IF;
  IF v_obs_stored IS DISTINCT FROM v_obs THEN v_fail := v_fail || 'observed_at_not_preserved'; END IF;
  IF v_growth IS DISTINCT FROM 20.31 THEN v_fail := v_fail || 'growth_substituted'; END IF;
  IF v_units IS DISTINCT FROM 2977 THEN v_fail := v_fail || 'units_mismatch'; END IF;
  IF v_rev IS DISTINCT FROM 44745.87 THEN v_fail := v_fail || 'revenue_mismatch'; END IF;

  -- (d) tenant isolation: A's signal not visible under B's user_id
  SELECT count(*) INTO v_cross FROM public.commerce_signals WHERE user_id=v_t2 AND product_id=v_p1;
  IF v_cross <> 0 THEN v_fail := v_fail || 'tenant_isolation_breach'; END IF;

  -- (e) no promotion: helper creates NO opportunity decision (band/score stay absent)
  SELECT count(*) INTO v_decision_cnt FROM public.product_opportunity_decisions WHERE tenant_id=v_t1 AND product_id=v_p1;
  IF v_decision_cnt <> 0 THEN v_fail := v_fail || 'unexpected_decision_created'; END IF;

  -- (f) reconcile picks up only products missing the signal (A already fixed above -> 0 new)
  DELETE FROM public.commerce_signals WHERE user_id=v_t1 AND product_id=v_p1;  -- re-open A
  v_recon := public.fn_reconcile_adopted_catalogue_metrics();
  SELECT count(*) INTO v_sig_cnt FROM public.commerce_signals WHERE user_id=v_t1 AND product_id=v_p1 AND signal_type='COMMERCE_PRODUCT_NATIVE';
  IF v_sig_cnt <> 1 THEN v_fail := v_fail || 'reconcile_did_not_restore_A'; END IF;

  -- cleanup
  DELETE FROM public.commerce_signals WHERE user_id IN (v_t1,v_t2);
  DELETE FROM public.product_opportunity_decisions WHERE tenant_id IN (v_t1,v_t2);
  DELETE FROM public.commerce_products WHERE id IN (v_p1,v_p2);
  DELETE FROM public.users WHERE id IN (v_t1,v_t2);

  RETURN jsonb_build_object(
    'status', CASE WHEN array_length(v_fail,1) IS NULL THEN 'PASS' ELSE 'FAIL' END,
    'failures', coalesce(to_jsonb(v_fail), '[]'::jsonb),
    'checks', jsonb_build_array('helper_restores_signal_and_price','idempotent','metrics_preserved_original_window',
      'tenant_isolation','no_promotion','reconcile_scoped'),
    'contract','catalogue_adopt_metric_continuity_selftest_v1');
END; $fn$;
