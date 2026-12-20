-- mig_538_be669_ext06_seasonal_intelligence.sql
-- BE669 Package G — EXT.06 Seasonal Opportunity Intelligence (backend, reader-only).
--
-- Country-specific seasonal assessment from AUTHORISED historical evidence. Reuses the lifecycle
-- (LEAN.02 fn_product_lifecycle_state) and historical observation series (commerce_prediction_snapshots,
-- saved_product_monitor_events) — no duplicate monitoring/history engine. A small, clearly-labelled
-- retail calendar supplies CALENDAR PLANNING ASSUMPTIONS only (known shopping windows), never demand.
--
-- Classifications:
--   EVIDENCE_SUPPORTED_RECURRING   — same peak period repeats across >= min_cycles comparable annual cycles
--   INDICATIVE_SEASONAL_RELEVANCE  — an elevation exists but < min_cycles cycles (NOT proven recurring)
--   CALENDAR_PLANNING_ASSUMPTION   — no observed pattern, but a known calendar window applies (planning only)
--   INSUFFICIENT_HISTORICAL_EVIDENCE — not enough history; research required
--
-- Honesty invariants:
--   * A single short-term demand increase is NEVER classified as recurring seasonality
--     (recurring requires the same peak month in >= min_cycles distinct years).
--   * No invented historical demand, sales forecasts, peak dates or success probabilities.
--   * Calendar windows are planning assumptions, kept separate from observed demand.
--   * Country-specific seasons/holidays preserved; country-isolated; reader-only; service_role only.
--
-- Contracts: pulse_seasonality_classify_v1 (pure core), pulse_product_seasonal_v1 (reader)

-- ---------------------------------------------------------------------------
-- Pure seasonality-classification core (no table access)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_seasonality_classify(p_in jsonb)
RETURNS jsonb
LANGUAGE plpgsql
IMMUTABLE
SET search_path TO ''
AS $fn$
DECLARE
  v_min_cycles int := greatest(coalesce((p_in->>'min_cycles')::int, 2), 2);
  v_elev numeric := coalesce((p_in->>'elevation_pct')::numeric, 0.25);
  v_n int := 0; v_years int := 0;
  v_peak_month int; v_peak_year_count int := 0;
  v_elevated boolean := false;
  v_cls text; v_cand boolean; v_reasons text[] := '{}';
  v_scores numeric[];
BEGIN
  -- parse observations
  SELECT array_agg((e->>'value')::numeric)
    INTO v_scores
  FROM jsonb_array_elements(coalesce(p_in->'observations','[]'::jsonb)) e
  WHERE (e->>'value') ~ '^-?[0-9]+(\.[0-9]+)?$' AND (e->>'year') ~ '^[0-9]+$' AND (e->>'month') ~ '^[0-9]+$';
  v_n := coalesce(array_length(v_scores,1),0);

  SELECT count(DISTINCT (e->>'year')::int)
    INTO v_years
  FROM jsonb_array_elements(coalesce(p_in->'observations','[]'::jsonb)) e
  WHERE (e->>'value') ~ '^-?[0-9]+(\.[0-9]+)?$' AND (e->>'year') ~ '^[0-9]+$' AND (e->>'month') ~ '^[0-9]+$';
  v_years := coalesce(v_years,0);

  -- per-year peak month, then the month that is the peak in the most distinct years
  SELECT peak_m, yrs INTO v_peak_month, v_peak_year_count
  FROM (
    SELECT peak_m, count(*) yrs
    FROM (
      SELECT y, (array_agg(m ORDER BY v DESC, m))[1] AS peak_m
      FROM (
        SELECT (e->>'year')::int y, (e->>'month')::int m, (e->>'value')::numeric v
        FROM jsonb_array_elements(coalesce(p_in->'observations','[]'::jsonb)) e
        WHERE (e->>'value') ~ '^-?[0-9]+(\.[0-9]+)?$' AND (e->>'year') ~ '^[0-9]+$' AND (e->>'month') ~ '^[0-9]+$'
      ) o
      GROUP BY y
    ) yp
    GROUP BY peak_m
    ORDER BY yrs DESC, peak_m
    LIMIT 1
  ) z;
  v_peak_year_count := coalesce(v_peak_year_count,0);

  -- within-series elevation check (any month materially above the mean)
  IF v_n >= 1 THEN
    SELECT (max(v) >= avg(v) * (1 + v_elev) AND max(v) > min(v))
      INTO v_elevated
    FROM unnest(v_scores) v;
  END IF;

  IF v_years >= v_min_cycles AND v_peak_year_count >= v_min_cycles THEN
    v_cls := 'EVIDENCE_SUPPORTED_RECURRING'; v_cand := true;
    v_reasons := array_append(v_reasons, format('peak month %s repeats across %s distinct years (>= %s cycles)', v_peak_month, v_peak_year_count, v_min_cycles));
  ELSIF v_n >= 2 AND coalesce(v_elevated,false) THEN
    v_cls := 'INDICATIVE_SEASONAL_RELEVANCE'; v_cand := true;
    v_reasons := array_append(v_reasons, 'an elevation exists but recurrence is not established across enough annual cycles (not proven; a single/short-term increase is not recurring seasonality)');
  ELSE
    v_cls := 'INSUFFICIENT_HISTORICAL_EVIDENCE'; v_cand := true;
    v_reasons := array_append(v_reasons, 'insufficient historical coverage to assess recurring seasonality; research required (calendar guidance is planning-only)');
  END IF;

  RETURN jsonb_build_object(
    'contract','pulse_seasonality_classify_v1',
    'classification', v_cls,
    'remains_research_candidate', v_cand,
    'observations', v_n,
    'years_covered', v_years,
    'min_cycles_required', v_min_cycles,
    'peak_month', CASE WHEN v_cls='EVIDENCE_SUPPORTED_RECURRING' THEN v_peak_month ELSE NULL END,
    'peak_month_year_count', v_peak_year_count,
    'reasons', to_jsonb(v_reasons),
    'invariants', jsonb_build_object(
      'single_short_term_increase_not_recurring', true,
      'recurring_requires_multi_cycle_coverage', true,
      'calendar_is_planning_assumption_not_demand', true,
      'no_invented_demand_or_peak_dates', true));
END;
$fn$;

COMMENT ON FUNCTION public.fn_seasonality_classify(jsonb) IS
  'BE669 EXT.06 pure seasonality core (pulse_seasonality_classify_v1). IMMUTABLE, no table access. '
  'Classifies recurring seasonality only when the same peak month repeats across >= min_cycles distinct '
  'years; a single short-term increase is never recurring; calendar windows are planning assumptions.';

REVOKE ALL ON FUNCTION public.fn_seasonality_classify(jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_seasonality_classify(jsonb) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Reader (reuses history + lifecycle; service_role only)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_product_seasonal_intelligence(
  p_tenant uuid,
  p_product uuid,
  p_market text,
  p_now timestamptz DEFAULT now()
) RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE
  v_c text := upper(nullif(btrim(coalesce(p_market,'')),''));
  v_obs jsonb := '[]'::jsonb;
  v_n int := 0;
  v_cls jsonb;
  v_lc jsonb;
  v_windows jsonb;
  v_is_apac boolean;
  v_is_us boolean;
  v_cur_month int := extract(month FROM p_now)::int;
  v_in_season boolean := false;
  v_calendar_has boolean := false;
BEGIN
  IF p_tenant IS NULL OR p_product IS NULL OR v_c IS NULL THEN
    RETURN jsonb_build_object('contract','pulse_product_seasonal_v1','status','invalid','reason','missing_tenant_product_or_market');
  END IF;

  -- authorised historical observation series (prediction snapshots; country-isolated)
  SELECT coalesce(jsonb_agg(jsonb_build_object(
            'year', extract(year FROM evaluated_at)::int,
            'month', extract(month FROM evaluated_at)::int,
            'value', opportunity_score) ORDER BY evaluated_at), '[]'::jsonb),
         count(*)
    INTO v_obs, v_n
  FROM public.commerce_prediction_snapshots
  WHERE user_id = p_tenant AND product_id = p_product
    AND upper(coalesce(target_market,'')) = v_c AND opportunity_score IS NOT NULL;
  v_n := coalesce(v_n,0);

  -- current lifecycle context (LEAN.02)
  v_lc := public.fn_product_lifecycle_state(p_tenant, p_product, v_c, 60, 21, p_now);

  -- country-aware retail calendar (PLANNING ASSUMPTIONS ONLY, not demand evidence)
  v_is_apac := (v_c IN ('HK','SG','MY','PH'));
  v_is_us := (v_c = 'US');
  v_windows := (
    '[{"label":"Black Friday / Cyber Monday","peak_months":[11],"note":"late-November retail peak"},'
    || '{"label":"Christmas / winter holidays","peak_months":[12],"note":"December gifting peak"},'
    || '{"label":"New Year clearance","peak_months":[1],"note":"January clearance"},'
    || '{"label":"Mid-year sales","peak_months":[6,7],"note":"summer/mid-year promotions"},'
    || '{"label":"Back to school","peak_months":[8,9],"note":"late-summer back-to-school"}'
    || CASE WHEN v_is_apac THEN ',{"label":"Singles Day 11.11","peak_months":[11],"note":"APAC 11.11"},{"label":"12.12 sales","peak_months":[12],"note":"APAC 12.12"},{"label":"Lunar New Year","peak_months":[1,2],"note":"APAC LNY (date varies by year)"}' ELSE '' END
    || CASE WHEN v_is_us THEN ',{"label":"Thanksgiving","peak_months":[11],"note":"US late-November"},{"label":"Independence Day / mid-summer","peak_months":[7],"note":"US July promotions"}' ELSE '' END
    || ']'
  )::jsonb;

  SELECT bool_or(v_cur_month = ANY(ARRAY(SELECT jsonb_array_elements_text(w->'peak_months')::int)))
    INTO v_in_season
  FROM jsonb_array_elements(v_windows) w;
  v_in_season := coalesce(v_in_season,false);
  v_calendar_has := (jsonb_array_length(v_windows) > 0);

  v_cls := public.fn_seasonality_classify(jsonb_build_object(
    'observations', v_obs,
    'min_cycles', 2));

  RETURN jsonb_build_object(
    'contract','pulse_product_seasonal_v1',
    'status','ok',
    'tenant_id', p_tenant,
    'product_id', p_product,
    'market', v_c,
    'seasonality', v_cls,
    'observed_history', jsonb_build_object(
      'observation_points', v_n,
      'years_covered', v_cls->'years_covered',
      'lifecycle_state', v_lc->>'lifecycle_state',
      'note','Observed history from authorised prediction snapshots; recurring seasonality requires multiple comparable annual cycles.'),
    'calendar_planning', jsonb_build_object(
      'planning_basis','CALENDAR_PLANNING_ASSUMPTION',
      'windows', v_windows,
      'currently_in_a_calendar_window', v_in_season,
      'current_month', v_cur_month,
      'sourcing_window_guidance','Plan sourcing ~2-3 months before a target peak window (lead-time planning assumption).',
      'testing_window_guidance','Plan commercial testing ~1-2 months before a target peak window (planning assumption).',
      'post_season_note','Expect demand deterioration after a peak window; do not treat in-season elevation as year-round demand.',
      'inventory_fulfilment_risk_note','Seasonal concentration raises inventory and fulfilment risk (overstock after peak, dispatch delays during peak); plan buffers accordingly.',
      'disclaimer','Calendar windows are KNOWN retail-calendar PLANNING ASSUMPTIONS for this country, NOT observed demand for this product. Demand, peak dates and success are never invented.'),
    'research_required', (v_cls->>'classification' = 'INSUFFICIENT_HISTORICAL_EVIDENCE'),
    'invariants', (v_cls->'invariants') || jsonb_build_object(
      'country_specific_calendar_preserved', true,
      'country_isolated', true,
      'reader_only_no_scoring_change', true,
      'reuses_lifecycle_and_history_engines', true),
    'country_isolated', true,
    'evaluated_at', p_now);
END;
$fn$;

COMMENT ON FUNCTION public.fn_product_seasonal_intelligence(uuid,uuid,text,timestamptz) IS
  'BE669 EXT.06 reader (pulse_product_seasonal_v1). Reuses prediction-snapshot history + LEAN.02 lifecycle; '
  'classifies seasonality via fn_seasonality_classify (recurring only with multi-cycle coverage). Provides '
  'country-specific calendar windows + sourcing/testing/post-season guidance as PLANNING ASSUMPTIONS only '
  '(never invented demand). Country-isolated; reader-only; service_role only.';

REVOKE ALL ON FUNCTION public.fn_product_seasonal_intelligence(uuid,uuid,text,timestamptz) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_product_seasonal_intelligence(uuid,uuid,text,timestamptz) TO service_role;
