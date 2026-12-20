-- mig_528_be666_lean03_market_demand_competition.sql
-- BE666 Package D — LEAN.03 Country-Specific Demand & Competition (backend, reader-only).
--
-- Purpose
--   Consolidate the AUTHORISED stored evidence for ONE product in ONE country into a single
--   transparent market assessment: demand indicators, provider-reported sales/growth estimates
--   (labelled ESTIMATED, never verified), distinct observed sellers, competitor pricing,
--   competition intensity / saturation evidence, and the freshness / coverage limits.
--
-- Honesty & rights invariants
--   * Strict country isolation. Every read is scoped to (tenant, product, market). Seller counts,
--     demand, pricing, supplier economics and opportunity conclusions are NEVER transferred
--     between countries. A product may be saturated in one country and emerging in another.
--   * Provenance preserved per dimension: source + source_class (OBSERVED | ESTIMATED | UNKNOWN).
--     Provider-reported sales/growth are labelled ESTIMATED and are NOT independently verified.
--   * Subscriber-display gate reuses the canonical rights matrix (catalogue_source_rights):
--     a dimension is subscriber-displayable ONLY where its source has commercial_display_active
--     = TRUE. Restricted / uncleared / Google-derived / Clickstream / eBay / Meta evidence is
--     therefore EXCLUDED from the subscriber projection (currently all sources are withheld).
--   * Missing seller counts / prices stay UNKNOWN; never converted to zero.
--   * Returns RESEARCH_REQUIRED / INSUFFICIENT_EVIDENCE where authorised evidence is unavailable.
--   * Reader-only: no canonical scoring/gate change; does not weaken commercial acceptance.
--
-- Reused (unchanged):
--   product_market_evaluations (canonical per-country evaluation + evidence/provenance),
--   catalogue_source_rights (authoritative display-rights matrix),
--   fn_stage1_early_opportunity_state (rights-gated observed sellers + saturation),
--   fn_product_lifecycle_state (LEAN.02; lifecycle + distinct saturation dimension),
--   fn_saved_product_evidence_snapshot (freshness).
--
-- Contract: pulse_market_demand_competition_v1

CREATE OR REPLACE FUNCTION public.fn_market_demand_competition_assessment(
  p_tenant uuid,
  p_product uuid,
  p_market text,
  p_fresh_days integer DEFAULT 60,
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
  v_pme record;
  v_ev jsonb := '{}'::jsonb;
  v_dims jsonb := '[]'::jsonb;
  v_n_present int := 0;
  v_n_displayable int := 0;
  v_n_withheld int := 0;
  v_withheld jsonb := '[]'::jsonb;
  v_stage1 jsonb;
  v_sellers_distinct int;
  v_sat_repr text := 'UNKNOWN';
  v_high_sat boolean := false;
  v_lifecycle jsonb;
  v_snap jsonb;
  v_evi_as_of timestamptz;
  v_fresh boolean := false;
  v_assessment_status text;
  v_subscriber_status text;
  v_has_pme boolean := false;
BEGIN
  IF p_tenant IS NULL OR p_product IS NULL OR v_c IS NULL THEN
    RETURN jsonb_build_object('contract','pulse_market_demand_competition_v1','status','invalid',
      'reason','missing_tenant_product_or_market');
  END IF;

  -- Canonical per-country evaluation (latest; country-isolated)
  SELECT * INTO v_pme
  FROM public.product_market_evaluations
  WHERE tenant_id = p_tenant AND product_id = p_product
    AND upper(coalesce(country_code,'')) = v_c
  ORDER BY evaluation_ts DESC NULLS LAST, created_at DESC NULLS LAST
  LIMIT 1;
  v_has_pme := FOUND;
  IF v_has_pme THEN
    v_ev := coalesce(v_pme.evidence, '{}'::jsonb);
  END IF;

  -- Per-dimension descriptors with provenance + rights-gated subscriber-display status
  SELECT
    coalesce(jsonb_agg(d.descriptor ORDER BY d.ord), '[]'::jsonb),
    count(*) FILTER (WHERE (d.descriptor->>'present')::boolean),
    count(*) FILTER (WHERE d.descriptor->>'subscriber_display_status' = 'DISPLAYABLE'),
    count(*) FILTER (WHERE d.descriptor->>'subscriber_display_status' = 'WITHHELD_RIGHTS'),
    coalesce(jsonb_agg(jsonb_build_object('dimension',d.descriptor->>'dimension',
               'source',d.descriptor->>'source','reason','rights_not_cleared_for_subscriber_display')
             ) FILTER (WHERE d.descriptor->>'subscriber_display_status' = 'WITHHELD_RIGHTS'), '[]'::jsonb)
  INTO v_dims, v_n_present, v_n_displayable, v_n_withheld, v_withheld
  FROM (
    SELECT m.ord, jsonb_build_object(
      'dimension', m.label,
      'category', m.category,
      'present', (e.ev IS NOT NULL AND e.ev <> '{}'::jsonb
                  AND coalesce(e.ev->>'source_class','UNKNOWN') <> 'UNKNOWN'),
      'source', e.ev->>'source',
      'source_class', coalesce(e.ev->>'source_class','UNKNOWN'),
      'is_provider_estimate', (coalesce(e.ev->>'source_class','') = 'ESTIMATED'),
      'band', e.ev->>'band',
      'subscore', e.ev->>'subscore',
      'observed_advertisers', e.ev->'observed_advertisers',
      'note', e.ev->>'note',
      'rights_analyse_cleared', coalesce(r.analyse_cleared,false),
      'rights_commercial_display_active', coalesce(r.commercial_display_active,false),
      'subscriber_display_status', CASE
          WHEN e.ev IS NULL OR e.ev = '{}'::jsonb
               OR coalesce(e.ev->>'source_class','UNKNOWN') = 'UNKNOWN' THEN 'NO_EVIDENCE'
          WHEN coalesce(r.commercial_display_active,false) THEN 'DISPLAYABLE'
          ELSE 'WITHHELD_RIGHTS' END
    ) AS descriptor
    FROM (VALUES
      (1,'buyer_search_intent','search_demand','DEMAND'),
      (2,'demand_momentum','demand_signal','DEMAND'),
      (3,'advertising_activity','advertising_presence','COMPETITION'),
      (4,'observed_market_price','observed_price','PRICING')
    ) m(ord,key,label,category)
    LEFT JOIN LATERAL (SELECT v_ev->m.key AS ev) e ON true
    LEFT JOIN public.catalogue_source_rights r
      ON r.source_provider = upper(coalesce(e.ev->>'source',''))
  ) d;

  -- Stage-1 rights-gated observed sellers + saturation (explicit tenant; country-isolated)
  v_stage1 := public.fn_stage1_early_opportunity_state(p_tenant, p_product, v_c, v_fresh_days*24);
  v_sat_repr := coalesce(v_stage1#>>'{saturation_representation}','UNKNOWN');
  v_high_sat := coalesce((v_stage1#>>'{qualification,disqualifiers,observed_high_saturation}')::boolean, false);
  v_sellers_distinct := nullif(v_stage1#>>'{observed_sellers,provider_observed_distinct}','')::int;
  IF v_sellers_distinct IS NULL THEN
    v_sellers_distinct := nullif(v_stage1#>>'{observed_sellers,commerce_native_distinct}','')::int;
  END IF;

  -- LEAN.02 lifecycle (integration; distinct demand/saturation dimensions)
  v_lifecycle := public.fn_product_lifecycle_state(p_tenant, p_product, v_c, v_fresh_days, 21, p_now);

  -- Freshness
  v_snap := public.fn_saved_product_evidence_snapshot(p_tenant, p_product, v_c, v_fresh_days);
  v_evi_as_of := greatest(nullif(v_snap->>'evidence_as_of','')::timestamptz, v_pme.evaluation_ts);
  v_fresh := v_evi_as_of IS NOT NULL AND v_evi_as_of >= p_now - make_interval(days => v_fresh_days);

  -- Assessment status
  IF NOT v_has_pme THEN
    v_assessment_status := 'RESEARCH_REQUIRED';
  ELSIF coalesce(v_pme.evidence_confidence,'NONE') = 'NONE' AND v_n_present = 0 THEN
    v_assessment_status := 'INSUFFICIENT_EVIDENCE';
  ELSIF coalesce(v_pme.evidence_confidence,'NONE') IN ('LOW') OR v_n_present <= 1 THEN
    v_assessment_status := 'PARTIAL';
  ELSE
    v_assessment_status := 'EVIDENCE_PRESENT';
  END IF;

  -- Subscriber-display status (rights-gated projection)
  v_subscriber_status := CASE
    WHEN v_n_displayable > 0 THEN 'DISPLAYABLE_SUBSET'
    WHEN v_n_present > 0 THEN 'ALL_WITHHELD_RIGHTS'
    ELSE 'NONE'
  END;

  RETURN jsonb_build_object(
    'contract','pulse_market_demand_competition_v1',
    'status', CASE WHEN NOT v_has_pme THEN 'research_required' ELSE 'ok' END,
    'tenant_id', p_tenant,
    'product_id', p_product,
    'market', v_c,
    'market_currency', v_pme.market_currency,
    'assessment_status', v_assessment_status,
    'demand', jsonb_build_object(
      'indicators', (SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM jsonb_array_elements(v_dims) x WHERE x->>'category'='DEMAND'),
      'search_intent_band', v_ev#>>'{buyer_search_intent,band}',
      'provider_reported_estimates_labelled', true,
      'note','Provider-reported demand/volume is ESTIMATED (source_class), not independently verified.'
    ),
    'competition', jsonb_build_object(
      'observed_distinct_sellers', v_sellers_distinct,           -- NULL stays NULL (never zeroed)
      'sellers_count_known', (v_sellers_distinct IS NOT NULL),
      'saturation_representation', v_sat_repr,
      'observed_high_saturation', v_high_sat,
      'advertising', (SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM jsonb_array_elements(v_dims) x WHERE x->>'category'='COMPETITION'),
      'lifecycle_competition_saturation', v_lifecycle->'competition_saturation'
    ),
    'pricing', jsonb_build_object(
      'observed_price', (SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM jsonb_array_elements(v_dims) x WHERE x->>'category'='PRICING'),
      'currency', v_pme.market_currency,
      'single_currency_only', true,
      'note','Prices are country-local, single-currency; never transferred across markets.'
    ),
    'lifecycle', jsonb_build_object(
      'state', v_lifecycle->'lifecycle_state',
      'demand_lifecycle_state', v_lifecycle#>'{demand_lifecycle,state}'
    ),
    'evidence_dimensions', v_dims,
    'coverage', jsonb_build_object(
      'coverage', v_pme.coverage,
      'evidence_confidence', coalesce(v_pme.evidence_confidence,'NONE'),
      'market_decision', v_pme.market_decision,
      'evaluation_ts', v_pme.evaluation_ts,
      'latest_evidence_at', v_evi_as_of,
      'fresh', v_fresh,
      'freshness_window_days', v_fresh_days,
      'has_canonical_evaluation', v_has_pme
    ),
    'subscriber_display', jsonb_build_object(
      'status', v_subscriber_status,
      'displayable_count', v_n_displayable,
      'withheld_count', v_n_withheld,
      'present_count', v_n_present,
      'withheld', v_withheld,
      'note','Only dimensions whose source has commercial_display_active=TRUE are subscriber-displayable; all others are withheld (rights fail-closed).'
    ),
    'invariants', jsonb_build_object(
      'country_isolated', true,
      'never_transfer_sellers_demand_pricing_across_countries', true,
      'provider_estimated_labelled_not_verified', true,
      'restricted_provider_evidence_excluded_from_subscriber_display', true,
      'missing_counts_unknown_not_zero', true,
      'returns_research_required_or_insufficient_where_unavailable', true,
      'reader_only_no_scoring_or_gate_change', true,
      'does_not_weaken_commercial_acceptance', true
    ),
    'country_isolated', true,
    'evaluated_at', p_now
  );
END;
$fn$;

COMMENT ON FUNCTION public.fn_market_demand_competition_assessment(uuid,uuid,text,integer,timestamptz) IS
  'BE666 LEAN.03 (pulse_market_demand_competition_v1). Consolidates per-country demand + competition '
  'evidence with full provenance (source/source_class), rights-gated subscriber-display projection via '
  'catalogue_source_rights.commercial_display_active, distinct observed sellers (never zeroed), single-'
  'currency pricing, LEAN.02 lifecycle integration, and freshness/coverage limits. Country-isolated; '
  'research_required/insufficient where unavailable; reader-only; does not weaken commercial acceptance.';

REVOKE ALL ON FUNCTION public.fn_market_demand_competition_assessment(uuid,uuid,text,integer,timestamptz) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_market_demand_competition_assessment(uuid,uuid,text,integer,timestamptz) TO authenticated, service_role;
