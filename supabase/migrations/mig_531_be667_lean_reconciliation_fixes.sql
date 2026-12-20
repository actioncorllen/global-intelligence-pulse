-- mig_531_be667_lean_reconciliation_fixes.sql
-- BE667 Package E §1 — Lean Strategy reconciliation & defect correction (supersedes parts of mig_528; mig_527/529 grants).
--
-- DEFECT A (rights gate, LEAN.03): the BE666 subscriber-display gate keyed on
--   catalogue_source_rights.commercial_display_active, which is FALSE for every source and would
--   INCORRECTLY suppress previously authorised Kalodata / CJ / PricesAPI (all display_derived_cleared=TRUE)
--   and mislabel the reason. The CANONICAL subscriber reader (fn_ecommerce_product_intelligence_core)
--   gates on analyse_cleared + display_derived_cleared, in three classes:
--     - analyse_cleared = FALSE                              -> NOT_AUTHORISED        (genuinely restricted)
--     - analyse_cleared = TRUE AND display_derived_cleared=FALSE -> DISPLAY_PENDING_RIGHTS (e.g. DataForSEO, GPD.01)
--     - analyse_cleared = TRUE AND display_derived_cleared=TRUE  -> DISPLAY_RIGHTS_CLEARED  (Kalodata/CJ/PricesAPI)
--   fn_market_demand_competition_assessment is re-aligned to this exact gate. This grants NO new
--   permission (it mirrors the canonical reader), preserves every genuinely restricted source, and
--   stops the false suppression. Rights-cleared != currently surfaced: actual customer display still
--   requires per-product release (customer_source_release) + the Jan-7 FE activation.
--
-- DEFECT B (execution grants): the BE666 readers take an explicit p_tenant and do NOT self-check
--   auth.uid(); Supabase default privileges had left EXECUTE granted to anon (and authenticated),
--   exposing tenant data to the unauthenticated/any-authenticated API role. Tightened to service_role
--   only, matching the wrapped fn_saved_product_evidence_snapshot (the tightest existing explicit-tenant
--   reader). Internal composition (one SECURITY DEFINER reader calling another) is unaffected (runs as
--   owner). Pure cores (no table access) keep authenticated+service_role but drop anon.
--
-- DEFECT C (migration ledger): mig_525/526/530 were applied via execute_sql and are deployed but absent
--   from supabase_migrations.schema_migrations. Reconciled by INSERTing ledger metadata rows WITHOUT
--   reapplying any DDL (handled in the BE667 reconciliation step, not here).

-- ---------------------------------------------------------------------------
-- DEFECT A — re-align LEAN.03 subscriber-display gate to the canonical rights classes
-- ---------------------------------------------------------------------------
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
  v_n_cleared int := 0;
  v_n_pending int := 0;
  v_n_notauth int := 0;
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

  -- Per-dimension descriptors with provenance + CANONICAL rights-class display gate
  SELECT
    coalesce(jsonb_agg(d.descriptor ORDER BY d.ord), '[]'::jsonb),
    count(*) FILTER (WHERE (d.descriptor->>'present')::boolean),
    count(*) FILTER (WHERE d.descriptor->>'display_rights' = 'DISPLAY_RIGHTS_CLEARED'),
    count(*) FILTER (WHERE d.descriptor->>'display_rights' = 'DISPLAY_PENDING_RIGHTS'),
    count(*) FILTER (WHERE d.descriptor->>'display_rights' = 'NOT_AUTHORISED'),
    coalesce(jsonb_agg(jsonb_build_object('dimension',d.descriptor->>'dimension',
               'source',d.descriptor->>'source','display_rights',d.descriptor->>'display_rights')
             ) FILTER (WHERE d.descriptor->>'display_rights' IN ('DISPLAY_PENDING_RIGHTS','NOT_AUTHORISED')), '[]'::jsonb)
  INTO v_dims, v_n_present, v_n_cleared, v_n_pending, v_n_notauth, v_withheld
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
      'rights_display_derived_cleared', coalesce(r.display_derived_cleared,false),
      -- CANONICAL gate (mirrors fn_ecommerce_product_intelligence_core)
      'display_rights', CASE
          WHEN e.ev IS NULL OR e.ev = '{}'::jsonb
               OR coalesce(e.ev->>'source_class','UNKNOWN') = 'UNKNOWN' THEN 'NO_EVIDENCE'
          WHEN NOT coalesce(r.analyse_cleared,false) THEN 'NOT_AUTHORISED'
          WHEN coalesce(r.display_derived_cleared,false) THEN 'DISPLAY_RIGHTS_CLEARED'
          ELSE 'DISPLAY_PENDING_RIGHTS' END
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

  v_stage1 := public.fn_stage1_early_opportunity_state(p_tenant, p_product, v_c, v_fresh_days*24);
  v_sat_repr := coalesce(v_stage1#>>'{saturation_representation}','UNKNOWN');
  v_high_sat := coalesce((v_stage1#>>'{qualification,disqualifiers,observed_high_saturation}')::boolean, false);
  v_sellers_distinct := nullif(v_stage1#>>'{observed_sellers,provider_observed_distinct}','')::int;
  IF v_sellers_distinct IS NULL THEN
    v_sellers_distinct := nullif(v_stage1#>>'{observed_sellers,commerce_native_distinct}','')::int;
  END IF;

  v_lifecycle := public.fn_product_lifecycle_state(p_tenant, p_product, v_c, v_fresh_days, 21, p_now);

  v_snap := public.fn_saved_product_evidence_snapshot(p_tenant, p_product, v_c, v_fresh_days);
  v_evi_as_of := greatest(nullif(v_snap->>'evidence_as_of','')::timestamptz, v_pme.evaluation_ts);
  v_fresh := v_evi_as_of IS NOT NULL AND v_evi_as_of >= p_now - make_interval(days => v_fresh_days);

  IF NOT v_has_pme THEN
    v_assessment_status := 'RESEARCH_REQUIRED';
  ELSIF coalesce(v_pme.evidence_confidence,'NONE') = 'NONE' AND v_n_present = 0 THEN
    v_assessment_status := 'INSUFFICIENT_EVIDENCE';
  ELSIF coalesce(v_pme.evidence_confidence,'NONE') IN ('LOW') OR v_n_present <= 1 THEN
    v_assessment_status := 'PARTIAL';
  ELSE
    v_assessment_status := 'EVIDENCE_PRESENT';
  END IF;

  v_subscriber_status := CASE
    WHEN v_n_cleared > 0 THEN 'DISPLAY_RIGHTS_CLEARED_SUBSET'
    WHEN v_n_present > 0 THEN 'ALL_WITHHELD'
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
      'observed_distinct_sellers', v_sellers_distinct,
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
      'display_rights_cleared_count', v_n_cleared,
      'display_pending_count', v_n_pending,
      'not_authorised_count', v_n_notauth,
      'present_count', v_n_present,
      'withheld', v_withheld,
      'gate','analyse_cleared + display_derived_cleared (canonical, mirrors fn_ecommerce_product_intelligence_core)',
      'note','display_rights describes RIGHTS only. DISPLAY_RIGHTS_CLEARED sources (e.g. Kalodata/CJ/PricesAPI) are permitted for derived display but actual customer surfacing additionally requires per-product release (customer_source_release) and the Jan-7 frontend activation. NOT_AUTHORISED and DISPLAY_PENDING_RIGHTS sources remain withheld.'
    ),
    'invariants', jsonb_build_object(
      'country_isolated', true,
      'never_transfer_sellers_demand_pricing_across_countries', true,
      'provider_estimated_labelled_not_verified', true,
      'subscriber_display_gate_matches_canonical_rights', true,
      'genuinely_restricted_sources_preserved', true,
      'no_new_permissions_granted', true,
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
  'BE666 LEAN.03 (pulse_market_demand_competition_v1); BE667 §1 gate fix. Subscriber-display gate now '
  'mirrors the canonical fn_ecommerce_product_intelligence_core rights classes (analyse_cleared + '
  'display_derived_cleared -> NOT_AUTHORISED / DISPLAY_PENDING_RIGHTS / DISPLAY_RIGHTS_CLEARED), so '
  'Kalodata/CJ/PricesAPI are no longer falsely suppressed and genuinely restricted sources are preserved. '
  'Reader-only; country-isolated; grants no new permission (rights-cleared still needs release + activation).';

-- ---------------------------------------------------------------------------
-- DEFECT B — tighten execution grants (service_role only for explicit-p_tenant readers)
-- ---------------------------------------------------------------------------
REVOKE EXECUTE ON FUNCTION public.fn_product_lifecycle_state(uuid,uuid,text,integer,integer,timestamptz) FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.fn_market_demand_competition_assessment(uuid,uuid,text,integer,timestamptz) FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.fn_research_next_action(uuid,uuid,text,integer,timestamptz) FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.fn_research_priority_queue(uuid,text,integer,integer,timestamptz) FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.fn_be666_lifecycle_research_selftest() FROM anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_product_lifecycle_state(uuid,uuid,text,integer,integer,timestamptz) TO service_role;
GRANT EXECUTE ON FUNCTION public.fn_market_demand_competition_assessment(uuid,uuid,text,integer,timestamptz) TO service_role;
GRANT EXECUTE ON FUNCTION public.fn_research_next_action(uuid,uuid,text,integer,timestamptz) TO service_role;
GRANT EXECUTE ON FUNCTION public.fn_research_priority_queue(uuid,text,integer,integer,timestamptz) TO service_role;
GRANT EXECUTE ON FUNCTION public.fn_be666_lifecycle_research_selftest() TO service_role;

-- Pure cores (no table access): drop anon, keep authenticated + service_role
REVOKE EXECUTE ON FUNCTION public.fn_lifecycle_classify(jsonb) FROM anon;
REVOKE EXECUTE ON FUNCTION public.fn_research_action_decide(jsonb) FROM anon;
