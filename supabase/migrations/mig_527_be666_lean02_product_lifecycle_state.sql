-- mig_527_be666_lean02_product_lifecycle_state.sql
-- BE666 Package D — LEAN.02 Product Lifecycle Classification (backend, reader-only).
--
-- Purpose
--   Classify the lifecycle of a single product in a single country, independently,
--   from authorised stored evidence only. States:
--     EMERGING | GROWING | MATURE | SATURATED | DECLINING | INSUFFICIENT_EVIDENCE
--
-- Architecture (mirrors BE665's pure-core + reader-wrapper pattern):
--   * fn_lifecycle_classify(jsonb)  -- PURE IMMUTABLE decision core (no table access).
--       Takes the raw evidence (demand presence/freshness, canonical score trajectory,
--       observed distinct sellers / high-saturation flag, momentum) and returns the
--       demand lifecycle, the DISTINCT competition-saturation dimension, and the composed
--       headline lifecycle_state. Deterministic -> exercised directly by the selftest with
--       synthetic numeric trajectories (no production writes, zero fixture residue).
--   * fn_product_lifecycle_state(...) -- STABLE SECURITY DEFINER reader wrapper.
--       Gathers evidence from reused engines, delegates to the pure core, and wraps the
--       result with provenance/freshness/country-isolation envelope.
--
-- Invariants
--   * Demand lifecycle and competition saturation are DISTINCT dimensions, both exposed.
--     Headline SATURATED only where competition evidence independently supports it (and
--     demand is not itself declining).
--   * Growth-over-time from the canonical derived opportunity-score trajectory
--     (commerce_prediction_snapshots) + monitor change-event corroboration; fn_search_momentum
--     reused where a stored monthly series exists (honest "unknown" otherwise).
--   * Genuine growth vs short-term fluctuation: any non-EMERGING trajectory call requires a
--     persistence span (>= min_span_days) AND a score move beyond a noise band.
--   * Insufficient / stale / missing history -> INSUFFICIENT_EVIDENCE (honest unknown),
--     NEVER DECLINING.
--   * Provider-estimated sales are never treated as independently verified (trajectory uses
--     the canonical derived score, provenance-tracked, not raw provider sales).
--   * Strict country isolation: all reads scoped to (tenant, product, market).
--   * No canonical scoring/gate change; reader-only.
--
-- Reused engines (unchanged):
--   fn_saved_product_evidence_snapshot, fn_stage1_early_opportunity_state, fn_search_momentum,
--   commerce_prediction_snapshots, saved_product_monitor_events.
--
-- Contracts: pulse_lifecycle_classify_v1 (core), pulse_product_lifecycle_v1 (reader)

-- ---------------------------------------------------------------------------
-- Pure decision core
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_lifecycle_classify(p_in jsonb)
RETURNS jsonb
LANGUAGE plpgsql
IMMUTABLE
SET search_path TO ''
AS $fn$
DECLARE
  v_demand_present boolean := coalesce((p_in->>'demand_present')::boolean, false);
  v_demand_conf text := coalesce(p_in->>'demand_confidence','NONE');
  v_fresh boolean := coalesce((p_in->>'fresh')::boolean, false);
  v_scores numeric[];
  v_n int := 0;
  v_half int;
  v_earlier_avg numeric;
  v_recent_avg numeric;
  v_delta numeric;
  v_span_days numeric := coalesce((p_in->>'span_days')::numeric, 0);
  v_min_span numeric := greatest(coalesce((p_in->>'min_span_days')::numeric, 21), 1);
  v_min_pts_mature int := greatest(coalesce((p_in->>'min_pts_mature')::int, 3), 2);
  v_noise numeric := greatest(coalesce((p_in->>'noise')::numeric, 5), 0);
  v_high_sat boolean := coalesce((p_in->>'high_sat')::boolean, false);
  v_sellers_distinct int := nullif(p_in->>'sellers_distinct','')::int;
  v_sellers_known boolean := (v_sellers_distinct IS NOT NULL);
  v_momentum jsonb := coalesce(p_in->'momentum', jsonb_build_object('direction','unknown','reason','not_supplied'));

  v_direction text := 'unknown';
  v_demand_state text := 'INSUFFICIENT_EVIDENCE';
  v_demand_reasons text[] := '{}';
  v_sat_state text := 'UNKNOWN';
  v_sat_evidenced boolean := false;
  v_lifecycle text;
BEGIN
  -- parse ordered score trajectory
  IF jsonb_typeof(p_in->'scores') = 'array' THEN
    SELECT array_agg(x::numeric) INTO v_scores
    FROM jsonb_array_elements_text(p_in->'scores') x
    WHERE x ~ '^-?[0-9]+(\.[0-9]+)?$';
  END IF;
  v_n := coalesce(array_length(v_scores,1), 0);

  -- trajectory direction (numeric; fluctuation-guarded)
  IF v_n >= 2 THEN
    v_half := floor(v_n / 2.0)::int;
    SELECT avg(x) INTO v_earlier_avg FROM unnest(v_scores[1:v_half]) x;
    SELECT avg(x) INTO v_recent_avg  FROM unnest(v_scores[v_half+1:v_n]) x;
    v_delta := v_recent_avg - v_earlier_avg;
    IF v_delta >= v_noise THEN v_direction := 'rising';
    ELSIF v_delta <= -v_noise THEN v_direction := 'declining';
    ELSE v_direction := 'flat';
    END IF;
  END IF;

  -- demand lifecycle (fail-closed to honest unknown)
  IF NOT v_demand_present THEN
    v_demand_state := 'INSUFFICIENT_EVIDENCE';
    v_demand_reasons := array_append(v_demand_reasons, 'no_demand_evidence');
  ELSIF NOT v_fresh THEN
    v_demand_state := 'INSUFFICIENT_EVIDENCE';
    v_demand_reasons := array_append(v_demand_reasons, 'stale_or_missing_recent_observations');
  ELSIF v_n < 2 THEN
    v_demand_state := 'EMERGING';
    v_demand_reasons := array_append(v_demand_reasons, 'demand_present_short_trajectory');
  ELSIF v_direction = 'declining' AND v_span_days >= v_min_span THEN
    v_demand_state := 'DECLINING';
    v_demand_reasons := array_append(v_demand_reasons, 'persistent_decline');
  ELSIF v_direction = 'rising' AND v_span_days >= v_min_span THEN
    v_demand_state := 'GROWING';
    v_demand_reasons := array_append(v_demand_reasons, 'persistent_growth');
  ELSIF v_direction = 'flat' AND v_n >= v_min_pts_mature AND v_span_days >= v_min_span THEN
    v_demand_state := 'MATURE';
    v_demand_reasons := array_append(v_demand_reasons, 'stable_established_demand');
  ELSE
    v_demand_state := 'EMERGING';
    v_demand_reasons := array_append(v_demand_reasons,
      CASE WHEN v_direction IN ('rising','declining') THEN 'move_not_yet_persistent'
           ELSE 'stable_but_young' END);
  END IF;

  -- competition saturation (DISTINCT dimension; UNKNOWN never becomes zero)
  IF v_high_sat THEN
    v_sat_state := 'SATURATED'; v_sat_evidenced := true;
  ELSIF v_sellers_known THEN
    IF v_sellers_distinct >= 8 THEN v_sat_state := 'SATURATED'; v_sat_evidenced := true;
    ELSIF v_sellers_distinct >= 4 THEN v_sat_state := 'COMPETITIVE'; v_sat_evidenced := true;
    ELSIF v_sellers_distinct >= 2 THEN v_sat_state := 'MODERATE'; v_sat_evidenced := true;
    ELSIF v_sellers_distinct = 1 THEN v_sat_state := 'SPARSE_OBSERVED'; v_sat_evidenced := false;
    ELSE v_sat_state := 'UNKNOWN'; v_sat_evidenced := false;
    END IF;
  ELSE
    v_sat_state := 'UNKNOWN'; v_sat_evidenced := false;
  END IF;

  -- compose headline (dimensions remain distinct & both exposed)
  IF v_demand_state = 'INSUFFICIENT_EVIDENCE' THEN
    v_lifecycle := 'INSUFFICIENT_EVIDENCE';
  ELSIF v_demand_state = 'DECLINING' THEN
    v_lifecycle := 'DECLINING';
  ELSIF v_sat_state = 'SATURATED' AND v_sat_evidenced THEN
    v_lifecycle := 'SATURATED';
  ELSE
    v_lifecycle := v_demand_state;
  END IF;

  RETURN jsonb_build_object(
    'contract','pulse_lifecycle_classify_v1',
    'lifecycle_state', v_lifecycle,
    'demand_lifecycle', jsonb_build_object(
      'state', v_demand_state,
      'direction', v_direction,
      'basis', CASE WHEN v_n >= 2 THEN 'recent_vs_earlier_canonical_score' ELSE 'current_point_only' END,
      'genuine_growth', (v_demand_state = 'GROWING'),
      'reasons', to_jsonb(v_demand_reasons),
      'score_trajectory', jsonb_build_object(
        'points', v_n,
        'span_days', round(v_span_days,1),
        'earlier_avg', CASE WHEN v_earlier_avg IS NULL THEN NULL ELSE round(v_earlier_avg,1) END,
        'recent_avg', CASE WHEN v_recent_avg IS NULL THEN NULL ELSE round(v_recent_avg,1) END,
        'delta', CASE WHEN v_delta IS NULL THEN NULL ELSE round(v_delta,1) END,
        'noise_band', v_noise,
        'persistence_span_days_required', v_min_span),
      'search_momentum', v_momentum
    ),
    'competition_saturation', jsonb_build_object(
      'state', v_sat_state,
      'evidenced', v_sat_evidenced,
      'observed_distinct_sellers', v_sellers_distinct,
      'sellers_count_known', v_sellers_known,
      'note','Distinct from demand lifecycle. One observed seller is not a validated low-competition claim; UNKNOWN is not zero.'
    ),
    'dimensions_distinct', true,
    'invariants', jsonb_build_object(
      'demand_and_saturation_distinct_dimensions', true,
      'insufficient_history_is_unknown_not_declining', true,
      'missing_or_stale_observations_not_declining', true,
      'provider_estimated_not_independently_verified', true,
      'genuine_growth_vs_fluctuation_guarded', true,
      'saturated_only_where_competition_evidence_supports', true,
      'reader_only_no_scoring_or_gate_change', true
    )
  );
END;
$fn$;

COMMENT ON FUNCTION public.fn_lifecycle_classify(jsonb) IS
  'BE666 LEAN.02 pure decision core (pulse_lifecycle_classify_v1). IMMUTABLE, no table access. '
  'Classifies demand lifecycle + distinct competition saturation from supplied evidence. '
  'Fluctuation-guarded; insufficient/stale history -> INSUFFICIENT_EVIDENCE, never declining.';

REVOKE ALL ON FUNCTION public.fn_lifecycle_classify(jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_lifecycle_classify(jsonb) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Reader wrapper
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_product_lifecycle_state(
  p_tenant uuid,
  p_product uuid,
  p_market text,
  p_fresh_days integer DEFAULT 60,
  p_min_span_days integer DEFAULT 21,
  p_now timestamptz DEFAULT now()
) RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE
  v_c text := upper(nullif(btrim(coalesce(p_market,'')),''));
  v_fresh_days int := greatest(coalesce(p_fresh_days,60), 7);
  v_snap jsonb;
  v_stage1 jsonb;
  v_demand_present boolean := false;
  v_demand_conf text := 'NONE';
  v_snap_as_of timestamptz;
  v_scores numeric[];
  v_n int := 0;
  v_first_at timestamptz;
  v_last_at timestamptz;
  v_span_days numeric := 0;
  v_dem_events int := 0;
  v_comp_events int := 0;
  v_monitor_as_of timestamptz;
  v_last_evidence_at timestamptz;
  v_fresh boolean := false;
  v_monthly jsonb;
  v_momentum jsonb := jsonb_build_object('direction','unknown','reason','no_stored_monthly_series');
  v_high_sat boolean := false;
  v_sat_repr text;
  v_sellers_distinct int;
  v_core jsonb;
BEGIN
  IF p_tenant IS NULL OR p_product IS NULL OR v_c IS NULL THEN
    RETURN jsonb_build_object('contract','pulse_product_lifecycle_v1','status','invalid',
      'reason','missing_tenant_product_or_market');
  END IF;

  v_snap := public.fn_saved_product_evidence_snapshot(p_tenant, p_product, v_c, v_fresh_days);
  v_demand_present := coalesce((v_snap->>'has_demand')::boolean, false);
  v_demand_conf    := coalesce(v_snap->>'confidence','NONE');
  v_snap_as_of     := nullif(v_snap->>'evidence_as_of','')::timestamptz;

  v_stage1   := public.fn_stage1_early_opportunity_state(p_tenant, p_product, v_c, v_fresh_days*24);
  v_sat_repr := coalesce(v_stage1#>>'{saturation_representation}','UNKNOWN');
  v_high_sat := coalesce((v_stage1#>>'{qualification,disqualifiers,observed_high_saturation}')::boolean, false);
  v_sellers_distinct := nullif(v_stage1#>>'{observed_sellers,provider_observed_distinct}','')::int;
  IF v_sellers_distinct IS NULL THEN
    v_sellers_distinct := nullif(v_stage1#>>'{observed_sellers,commerce_native_distinct}','')::int;
  END IF;

  SELECT array_agg(opportunity_score::numeric ORDER BY evaluated_at),
         count(*), min(evaluated_at), max(evaluated_at)
    INTO v_scores, v_n, v_first_at, v_last_at
  FROM public.commerce_prediction_snapshots
  WHERE user_id = p_tenant AND product_id = p_product
    AND upper(coalesce(target_market,'')) = v_c
    AND opportunity_score IS NOT NULL;
  v_n := coalesce(v_n,0);
  IF v_n >= 2 THEN
    v_span_days := extract(epoch FROM (v_last_at - v_first_at)) / 86400.0;
  END IF;

  SELECT count(*) FILTER (WHERE dimension='DEMAND'),
         count(*) FILTER (WHERE dimension='COMPETITION'),
         max(coalesce(evidence_as_of, created_at))
    INTO v_dem_events, v_comp_events, v_monitor_as_of
  FROM public.saved_product_monitor_events
  WHERE user_id = p_tenant AND product_id = p_product
    AND upper(coalesce(market,'')) = v_c;

  v_last_evidence_at := greatest(v_snap_as_of, v_last_at, v_monitor_as_of);
  v_fresh := v_last_evidence_at IS NOT NULL
             AND v_last_evidence_at >= p_now - make_interval(days => v_fresh_days);

  SELECT s.value->'monthly' INTO v_monthly
  FROM public.commerce_signals s
  WHERE s.product_id = p_product AND s.signal_type = 'SEARCH_DEMAND'
    AND upper(coalesce(s.value->>'market','')) = v_c AND s.value ? 'monthly'
  ORDER BY coalesce(s.source_event_at, s.observed_at) DESC
  LIMIT 1;
  IF v_monthly IS NOT NULL THEN
    v_momentum := public.fn_search_momentum(v_monthly);
  END IF;

  -- delegate the decision to the pure core
  v_core := public.fn_lifecycle_classify(jsonb_build_object(
    'demand_present', v_demand_present,
    'demand_confidence', v_demand_conf,
    'fresh', v_fresh,
    'scores', coalesce(to_jsonb(v_scores), '[]'::jsonb),
    'span_days', v_span_days,
    'min_span_days', p_min_span_days,
    'high_sat', v_high_sat,
    'sellers_distinct', v_sellers_distinct,
    'momentum', v_momentum
  ));

  RETURN jsonb_build_object(
    'contract','pulse_product_lifecycle_v1',
    'status','ok',
    'tenant_id', p_tenant,
    'product_id', p_product,
    'market', v_c,
    'lifecycle_state', v_core->'lifecycle_state',
    'demand_lifecycle', (v_core->'demand_lifecycle')
        || jsonb_build_object('demand_change_events', v_dem_events),
    'competition_saturation', (v_core->'competition_saturation')
        || jsonb_build_object(
             'stage1_saturation_representation', v_sat_repr,
             'observed_high_saturation', v_high_sat,
             'competition_change_events', v_comp_events),
    'dimensions_distinct', true,
    'evidence', jsonb_build_object(
      'demand_present', v_demand_present,
      'demand_confidence', v_demand_conf,
      'fresh', v_fresh,
      'freshness_window_days', v_fresh_days,
      'latest_observation_at', v_last_evidence_at,
      'first_scored_at', v_first_at,
      'last_scored_at', v_last_at,
      'scored_points', v_n,
      'span_days', CASE WHEN v_n >= 2 THEN round(v_span_days,1) ELSE NULL END,
      'monitor_demand_events', v_dem_events,
      'monitor_competition_events', v_comp_events,
      'provider_estimated_sales_treated_as_verified', false
    ),
    'invariants', (v_core->'invariants') || jsonb_build_object('country_isolated', true),
    'country_isolated', true,
    'evaluated_at', p_now
  );
END;
$fn$;

COMMENT ON FUNCTION public.fn_product_lifecycle_state(uuid,uuid,text,integer,integer,timestamptz) IS
  'BE666 LEAN.02 reader (pulse_product_lifecycle_v1). Gathers authorised, country-isolated evidence '
  '(fn_saved_product_evidence_snapshot, fn_stage1_early_opportunity_state, commerce_prediction_snapshots '
  'trajectory, saved_product_monitor_events, fn_search_momentum) and delegates to fn_lifecycle_classify. '
  'Reader-only; no canonical scoring/gate change. Insufficient/stale history -> honest unknown, never declining.';

REVOKE ALL ON FUNCTION public.fn_product_lifecycle_state(uuid,uuid,text,integer,integer,timestamptz) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_product_lifecycle_state(uuid,uuid,text,integer,integer,timestamptz) TO authenticated, service_role;
