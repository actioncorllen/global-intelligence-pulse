-- mig_539_be669_ext07_portfolio_intelligence.sql
-- BE669 Package G — EXT.07 Product Portfolio Intelligence (backend, reader-only).
--
-- Extends the EXISTING saved-products / opportunity infrastructure (saved_products,
-- saved_product_monitor_events) to assess multiple (product, country) opportunities together. It
-- builds NO duplicate saved-products infra, monitoring engine, catalogue or scoring system; it
-- composes the existing engines per opportunity:
--   fn_market_comparison (canonical per-country row), fn_derive_concrete_product_identity,
--   fn_product_lifecycle_state (LEAN.02), fn_supplier_risk_intelligence (EXT.03),
--   fn_product_test_budget_planner (EXT.04, optional), fn_product_seasonal_intelligence (EXT.06, optional),
--   saved_product_monitor_events (existing early-warning alerts).
--
-- Portfolio buckets: READY_FOR_ASSESSMENT / NEEDS_SUPPLIER_RESEARCH / NEEDS_PROFITABILITY_RESEARCH /
--   UNRESOLVED_IDENTITY / MATERIAL_RISKS / DETERIORATING_EVIDENCE / SUITABLE_FOR_MONITORING /
--   INSUFFICIENT_EVIDENCE
--
-- Integrity invariants (§5):
--   * Local currencies preserved; economics grouped per currency; NO cross-currency absolute
--     aggregation without a dated FX input.
--   * Mutually-exclusive hypothetical scenarios are never summed as actual commitments; hypothetical
--     allocation is single-scenario, same-currency, clearly labelled, and authorises nothing.
--   * Verified evidence, user-entered assumptions and simulated economics are distinguished.
--   * Duplicate (product, country) pairs are de-duplicated so they cannot inflate summaries; comparable
--     products are never auto-merged as exact matches (each product_id is distinct).
--   * Canonical classifications / promotion gates preserved; reader-only; service_role only; tenant-scoped.
--
-- Contracts: pulse_portfolio_bucket_v1 (pure core), pulse_product_portfolio_v1 (reader)

-- ---------------------------------------------------------------------------
-- Pure portfolio-bucketing core (no table access)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_portfolio_opportunity_bucket(p_in jsonb)
RETURNS jsonb
LANGUAGE plpgsql
IMMUTABLE
SET search_path TO ''
AS $fn$
DECLARE
  v_identity boolean := coalesce((p_in->>'identity_resolved')::boolean,false);
  v_material boolean := coalesce((p_in->>'material_risk')::boolean,false);
  v_deteriorating boolean := coalesce((p_in->>'deteriorating')::boolean,false);
  v_supplier_gap boolean := coalesce((p_in->>'supplier_gap')::boolean,false);
  v_prof_unknown boolean := coalesce((p_in->>'profitability_unknown')::boolean,false);
  v_evidence_supported boolean := coalesce((p_in->>'evidence_supported')::boolean,false);
  v_monitorable boolean := coalesce((p_in->>'monitorable')::boolean,false);
  v_bucket text; v_reason text;
BEGIN
  IF NOT v_identity THEN v_bucket:='UNRESOLVED_IDENTITY'; v_reason:='exact product/variant identity not resolved';
  ELSIF v_material THEN v_bucket:='MATERIAL_RISKS'; v_reason:='confirmed supplier/operational risk present';
  ELSIF v_deteriorating THEN v_bucket:='DETERIORATING_EVIDENCE'; v_reason:='monitoring shows deteriorating evidence';
  ELSIF v_supplier_gap THEN v_bucket:='NEEDS_SUPPLIER_RESEARCH'; v_reason:='no verified supplier / supplier evidence insufficient';
  ELSIF v_prof_unknown THEN v_bucket:='NEEDS_PROFITABILITY_RESEARCH'; v_reason:='profitability evidence insufficient';
  ELSIF v_evidence_supported THEN v_bucket:='READY_FOR_ASSESSMENT'; v_reason:='canonical evidence supports further assessment';
  ELSIF v_monitorable THEN v_bucket:='SUITABLE_FOR_MONITORING'; v_reason:='some evidence present; suitable to monitor';
  ELSE v_bucket:='INSUFFICIENT_EVIDENCE'; v_reason:='insufficient evidence';
  END IF;
  RETURN jsonb_build_object('contract','pulse_portfolio_bucket_v1','bucket',v_bucket,'reason',v_reason);
END;
$fn$;

COMMENT ON FUNCTION public.fn_portfolio_opportunity_bucket(jsonb) IS
  'BE669 EXT.07 pure bucketing core (pulse_portfolio_bucket_v1). IMMUTABLE, no table access. Assigns a '
  'portfolio bucket from per-opportunity signals in a fixed priority (identity -> material risk -> '
  'deteriorating -> supplier -> profitability -> ready -> monitor -> insufficient).';

REVOKE ALL ON FUNCTION public.fn_portfolio_opportunity_bucket(jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_portfolio_opportunity_bucket(jsonb) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Reader (composes existing engines over saved opportunities; service_role only)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_product_portfolio_intelligence(
  p_tenant uuid,
  p_opportunities jsonb DEFAULT NULL,   -- array of {product, country}; NULL -> tenant saved_products
  p_portfolio_budget jsonb DEFAULT NULL,
  p_include_economics boolean DEFAULT false,
  p_include_seasonal boolean DEFAULT false,
  p_limit integer DEFAULT 25,
  p_now timestamptz DEFAULT now()
) RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE
  v_limit int := greatest(least(coalesce(p_limit,25),100),1);
  v_input_count int := 0;
  v_pairs jsonb := '[]'::jsonb;
  v_items jsonb := '[]'::jsonb;
  o jsonb; v_prod uuid; v_c text;
  v_cmp jsonb; v_row jsonb; idj jsonb; lc jsonb; srisk jsonb; seas jsonb; econ jsonb;
  v_identity boolean; v_material boolean; v_deteriorating boolean; v_supplier_gap boolean;
  v_prof_unknown boolean; v_evidence_supported boolean; v_monitorable boolean;
  v_has_alerts boolean; v_contrib numeric; v_bucket jsonb;
  v_n_ready int:=0; v_n_sup int:=0; v_n_prof int:=0; v_n_ident int:=0; v_n_mat int:=0; v_n_det int:=0; v_n_mon int:=0; v_n_insuf int:=0;
  v_ccy_group jsonb;
BEGIN
  IF p_tenant IS NULL THEN
    RETURN jsonb_build_object('contract','pulse_product_portfolio_v1','status','invalid','reason','missing_tenant');
  END IF;

  -- resolve + de-duplicate the opportunity set (exact (product,country) duplicates removed)
  IF p_opportunities IS NOT NULL AND jsonb_typeof(p_opportunities)='array' THEN
    v_input_count := jsonb_array_length(p_opportunities);
    SELECT coalesce(jsonb_agg(DISTINCT jsonb_build_object('product', (e->>'product'), 'country', upper(btrim(e->>'country')))), '[]'::jsonb)
      INTO v_pairs
    FROM jsonb_array_elements(p_opportunities) e
    WHERE nullif(btrim(e->>'product'),'') IS NOT NULL AND nullif(btrim(e->>'country'),'') IS NOT NULL;
  ELSE
    SELECT count(*) INTO v_input_count FROM public.saved_products WHERE user_id = p_tenant;
    SELECT coalesce(jsonb_agg(DISTINCT jsonb_build_object('product', product_id::text, 'country', upper(btrim(market)))), '[]'::jsonb)
      INTO v_pairs
    FROM public.saved_products WHERE user_id = p_tenant AND nullif(btrim(market),'') IS NOT NULL;
  END IF;

  FOR o IN SELECT t.val FROM jsonb_array_elements(v_pairs) WITH ORDINALITY t(val,ord) WHERE t.ord <= v_limit LOOP
    v_prod := nullif(o->>'product','')::uuid;
    v_c := upper(nullif(btrim(o->>'country'),''));
    CONTINUE WHEN v_prod IS NULL OR v_c IS NULL;

    v_cmp := public.fn_market_comparison(p_tenant, v_prod, ARRAY[v_c]);
    v_row := (SELECT r FROM jsonb_array_elements(coalesce(v_cmp->'rows','[]'::jsonb)) r WHERE upper(r->>'country')=v_c LIMIT 1);

    idj := public.fn_derive_concrete_product_identity(p_tenant, v_prod, v_c);
    v_identity := (coalesce(idj->>'concrete_state','') = 'CONCRETE_RESOLVED');

    lc := public.fn_product_lifecycle_state(p_tenant, v_prod, v_c, 60, 21, p_now);
    srisk := public.fn_supplier_risk_intelligence(p_tenant, v_prod, v_c, p_now);
    v_material := (srisk->>'supplier_risk_posture' = 'CONFIRMED_RISKS_PRESENT');
    v_supplier_gap := coalesce((srisk#>>'{integration,blocks_verified_launch}')::boolean,false)
                      OR coalesce((srisk->>'verified_supplier_count')::int,0) = 0;

    v_contrib := nullif(v_row#>>'{contribution_after_reserve}','')::numeric;
    v_prof_unknown := (v_contrib IS NULL AND (v_row#>>'{break_even_cpa}') IS NULL);

    -- existing early-warning alerts (read directly, tenant-scoped; no duplicate monitoring job)
    SELECT count(*) > 0,
           bool_or(dimension IN ('SCORE','DEMAND','COMPETITION','QUALIFICATION','DECISION')
             AND ( (nullif(to_value#>>'{}','') ~ '^-?[0-9]+(\.[0-9]+)?$' AND nullif(from_value#>>'{}','') ~ '^-?[0-9]+(\.[0-9]+)?$'
                    AND (to_value#>>'{}')::numeric < (from_value#>>'{}')::numeric)
                   OR summary ILIKE '%down%' OR summary ILIKE '%declin%' OR summary ILIKE '%drop%' OR summary ILIKE '%fell%' OR summary ILIKE '%weaken%'))
      INTO v_has_alerts, v_deteriorating
    FROM public.saved_product_monitor_events
    WHERE user_id = p_tenant AND product_id = v_prod AND upper(coalesce(market,'')) = v_c
      AND coalesce(evidence_as_of, created_at) >= p_now - interval '180 days';
    v_has_alerts := coalesce(v_has_alerts,false);
    v_deteriorating := coalesce(v_deteriorating,false);

    v_evidence_supported := (upper(coalesce(v_row->>'decision','')) = 'TEST'
                             AND upper(coalesce(v_row->>'confidence','NONE')) IN ('MEDIUM','HIGH')
                             AND coalesce((v_row->>'score_verified')::boolean,false));
    v_monitorable := (coalesce(v_row->>'evaluation_state','') = 'EVALUATED');

    seas := CASE WHEN p_include_seasonal THEN public.fn_product_seasonal_intelligence(p_tenant, v_prod, v_c, p_now) ELSE NULL END;

    econ := jsonb_build_object(
      'currency', v_row->>'currency',
      'local_price', v_row->'local_price',
      'break_even_cpa', v_row->'break_even_cpa',
      'contribution_after_reserve', v_row->'contribution_after_reserve',
      'evidence_class','VERIFIED_CANONICAL');
    IF p_include_economics THEN
      econ := econ || jsonb_build_object('hypothetical_test_budget',
        public.fn_product_test_budget_planner(p_tenant, v_prod, v_c, coalesce(p_portfolio_budget->'per_product','{}'::jsonb), p_now),
        'hypothetical_note','Simulated/user-entered economics; NOT verified and never summed across mutually-exclusive scenarios or across currencies.');
    END IF;

    v_bucket := public.fn_portfolio_opportunity_bucket(jsonb_build_object(
      'identity_resolved', v_identity, 'material_risk', v_material, 'deteriorating', v_deteriorating,
      'supplier_gap', v_supplier_gap, 'profitability_unknown', v_prof_unknown,
      'evidence_supported', v_evidence_supported, 'monitorable', v_monitorable));

    CASE v_bucket->>'bucket'
      WHEN 'READY_FOR_ASSESSMENT' THEN v_n_ready:=v_n_ready+1;
      WHEN 'NEEDS_SUPPLIER_RESEARCH' THEN v_n_sup:=v_n_sup+1;
      WHEN 'NEEDS_PROFITABILITY_RESEARCH' THEN v_n_prof:=v_n_prof+1;
      WHEN 'UNRESOLVED_IDENTITY' THEN v_n_ident:=v_n_ident+1;
      WHEN 'MATERIAL_RISKS' THEN v_n_mat:=v_n_mat+1;
      WHEN 'DETERIORATING_EVIDENCE' THEN v_n_det:=v_n_det+1;
      WHEN 'SUITABLE_FOR_MONITORING' THEN v_n_mon:=v_n_mon+1;
      ELSE v_n_insuf:=v_n_insuf+1;
    END CASE;

    v_items := v_items || jsonb_build_array(jsonb_build_object(
      'product_id', v_prod, 'country', v_c, 'bucket', v_bucket->>'bucket', 'bucket_reason', v_bucket->>'reason',
      'identity', jsonb_build_object('concrete_state', idj->>'concrete_state', 'resolved', v_identity,
                    'confidence', idj#>>'{concrete_identity,identity_confidence}'),
      'canonical', jsonb_build_object('decision', v_row->>'decision', 'confidence', coalesce(v_row->>'confidence','NONE'),
                     'score', v_row->'score', 'evaluation_state', v_row->>'evaluation_state'),
      'lifecycle', jsonb_build_object('state', lc->>'lifecycle_state', 'saturation', lc#>>'{competition_saturation,state}'),
      'demand_competition', jsonb_build_object('buyer_intent', v_row->'buyer_intent',
                              'research_evidence_state', v_row->>'research_evidence_state',
                              'competition_saturation_gap', v_row->'competition_saturation_gap'),
      'supplier_risk', jsonb_build_object('posture', srisk->>'supplier_risk_posture',
                         'material_risk', v_material, 'verified_supplier_count', srisk->'verified_supplier_count',
                         'blocks_verified_launch', srisk#>'{integration,blocks_verified_launch}'),
      'profitability', jsonb_build_object('break_even_cpa', v_row->'break_even_cpa',
                         'contribution_after_reserve', v_row->'contribution_after_reserve',
                         'profitability_unknown', v_prof_unknown),
      'monitoring', jsonb_build_object('has_alerts', v_has_alerts, 'deteriorating', v_deteriorating),
      'seasonal', CASE WHEN seas IS NULL THEN NULL ELSE jsonb_build_object('classification', seas#>'{seasonality,classification}', 'research_required', seas->'research_required') END,
      'economics', econ,
      'country_isolated', true));
  END LOOP;

  -- economics grouped per currency (never summed across currencies)
  SELECT coalesce(jsonb_agg(g), '[]'::jsonb) INTO v_ccy_group
  FROM (
    SELECT jsonb_build_object('currency', coalesce(it#>>'{economics,currency}','UNKNOWN'), 'item_count', count(*)) g
    FROM jsonb_array_elements(v_items) it
    GROUP BY coalesce(it#>>'{economics,currency}','UNKNOWN')
  ) q;

  RETURN jsonb_build_object(
    'contract','pulse_product_portfolio_v1',
    'status','ok',
    'tenant_id', p_tenant,
    'opportunity_source', CASE WHEN p_opportunities IS NOT NULL THEN 'caller_supplied' ELSE 'tenant_saved_products' END,
    'input_opportunities', v_input_count,
    'deduped_opportunities', jsonb_array_length(v_pairs),
    'duplicates_removed', greatest(v_input_count - jsonb_array_length(v_pairs), 0),
    'assessed_items', jsonb_array_length(v_items),
    'reused_engines', jsonb_build_array('saved_products','fn_market_comparison','fn_derive_concrete_product_identity',
       'fn_product_lifecycle_state(LEAN.02)','fn_supplier_risk_intelligence(EXT.03)','saved_product_monitor_events',
       'fn_product_test_budget_planner(EXT.04)','fn_product_seasonal_intelligence(EXT.06)'),
    'items', v_items,
    'summary', jsonb_build_object(
      'buckets', jsonb_build_object(
        'ready_for_assessment', v_n_ready,
        'needs_supplier_research', v_n_sup,
        'needs_profitability_research', v_n_prof,
        'unresolved_identity', v_n_ident,
        'material_risks', v_n_mat,
        'deteriorating_evidence', v_n_det,
        'suitable_for_monitoring', v_n_mon,
        'insufficient_evidence', v_n_insuf),
      'economics_by_currency', v_ccy_group,
      'economics_aggregation_note','Economics are grouped per currency and never summed across currencies without a dated FX input; mutually-exclusive hypothetical scenarios are never summed as commitments.'),
    'separation', jsonb_build_object(
      'verified_evidence','canonical fn_market_comparison / lifecycle / supplier',
      'user_entered','portfolio budget + test assumptions',
      'simulated','hypothetical test-budget economics (EXT.04/EXT.08)',
      'verified_is_authoritative', true),
    'authorizations', jsonb_build_object(
      'allocates_funds', false, 'purchases_products', false, 'executes_advertising', false,
      'initiates_paid_research', false, 'writes_verified_evidence', false, 'auto_promotion', false,
      'note','Portfolio and any hypothetical allocation are planning artefacts only; they authorise no expenditure or promotion.'),
    'invariants', jsonb_build_object(
      'reuses_saved_products_and_monitoring_no_duplicate_infra', true,
      'duplicate_product_market_pairs_deduplicated', true,
      'comparable_products_not_auto_merged_as_exact', true,
      'local_currency_preserved', true,
      'no_cross_currency_aggregation_without_dated_fx', true,
      'mutually_exclusive_scenarios_not_summed_as_commitments', true,
      'verified_user_entered_simulated_distinguished', true,
      'canonical_classifications_and_gates_preserved', true,
      'tenant_isolated', true, 'reader_only_no_scoring_change', true),
    'evaluated_at', p_now);
END;
$fn$;

COMMENT ON FUNCTION public.fn_product_portfolio_intelligence(uuid,jsonb,jsonb,boolean,boolean,integer,timestamptz) IS
  'BE669 EXT.07 reader (pulse_product_portfolio_v1). Composes saved_products + fn_market_comparison + '
  'identity + LEAN.02 lifecycle + EXT.03 supplier risk + saved_product_monitor_events + optional EXT.04 '
  'economics / EXT.06 seasonal to assess multiple opportunities. De-duplicates (product,country); groups '
  'economics per currency (no cross-currency sum without dated FX); never sums mutually-exclusive '
  'hypothetical scenarios; distinguishes verified/user-entered/simulated; authorises nothing; tenant-'
  'scoped; reader-only; service_role only.';

REVOKE ALL ON FUNCTION public.fn_product_portfolio_intelligence(uuid,jsonb,jsonb,boolean,boolean,integer,timestamptz) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_product_portfolio_intelligence(uuid,jsonb,jsonb,boolean,boolean,integer,timestamptz) TO service_role;
