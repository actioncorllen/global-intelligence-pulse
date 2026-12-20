-- mig_529_be666_lean08_research_optimization.sql
-- BE666 Package D — LEAN.08 Research Cost Optimization (backend, planning-only).
--
-- Purpose
--   Prioritise the most valuable NEXT research action for a product in a country, and rank a
--   country-specific research queue — WITHOUT executing any paid provider call. Extends the
--   existing fn_candidate_research_priority (attractiveness/headroom) with an evidence-gap,
--   freshness, duplicate-prevention, rights-eligibility, cost-estimate and budget-aware layer.
--
-- Architecture (pure-core + reader-wrapper, as LEAN.02):
--   * fn_research_action_decide(jsonb) -- PURE IMMUTABLE decision core (no table access).
--       Resolves one candidate action to a decision + explicit reason + value, given the gap,
--       freshness, recent-run, rights-eligibility and budget facts. Exercised directly by the
--       selftest across every branch (no fixtures, zero residue).
--   * fn_research_next_action(...)  -- STABLE SECURITY DEFINER wrapper: gathers evidence gaps
--       (fn_saved_product_evidence_snapshot), attractiveness (fn_candidate_research_priority),
--       screen posture (fn_progressive_product_screen), budget state (fn_research_budget_state),
--       recent runs (commerce_research_run) and provider rights (catalogue_source_rights.analyse_cleared),
--       then delegates each candidate action to the pure core and ranks them.
--   * fn_research_priority_queue(...) -- ranks a tenant's products in ONE market by next-action value.
--
-- Hard constraints (directive §5/§8)
--   * PLANNING ONLY. This never executes a paid provider call and never reserves/consumes budget;
--     it is STABLE/read-only and touches no spend ledger. Expenditure locks are preserved.
--   * Reuse stored evidence before acquisition; prevent duplicate research; freshness-aware;
--     country-specific; cost estimated before any (separately authorised) paid execution;
--     budget-aware prioritisation; rights-aware provider eligibility (analyse_cleared);
--     explicit deferred-research reasons.
--   * No canonical scoring/gate change.
--
-- Contracts: pulse_research_action_decision_v1 (core), pulse_research_next_action_v1 (reader),
--            pulse_research_priority_queue_v1 (queue)

-- ---------------------------------------------------------------------------
-- Pure decision core
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_research_action_decide(p_in jsonb)
RETURNS jsonb
LANGUAGE plpgsql
IMMUTABLE
SET search_path TO ''
AS $fn$
DECLARE
  v_gap_open boolean := coalesce((p_in->>'gap_open')::boolean, false);           -- needs research (absent OR stale)
  v_fresh_satisfied boolean := coalesce((p_in->>'satisfied_fresh')::boolean, false); -- present AND fresh -> reuse
  v_recent_run boolean := coalesce((p_in->>'recent_run_within_window')::boolean, false);
  v_eligible boolean := coalesce((p_in->>'eligible_provider_exists')::boolean, false);
  v_budget_enabled boolean := coalesce((p_in->>'budget_enabled')::boolean, false);
  v_market_auth boolean := coalesce((p_in->>'market_authorized')::boolean, false);
  v_remaining numeric := coalesce((p_in->>'remaining_micro')::numeric, 0);
  v_cost numeric := coalesce((p_in->>'expected_cost_micro')::numeric, 0);
  v_per_run_cap numeric := coalesce((p_in->>'per_run_cap_micro')::numeric, 0);
  v_attract int := greatest(least(coalesce((p_in->>'attractiveness')::int,1),3),1);
  v_weight int := greatest(least(coalesce((p_in->>'gap_weight')::int,1),3),1);
  v_decision text;
  v_reason text;
  v_within_budget boolean;
  v_value numeric;
BEGIN
  v_within_budget := v_budget_enabled AND v_market_auth
                     AND v_cost <= v_per_run_cap AND v_remaining >= v_cost;

  IF v_fresh_satisfied THEN
    v_decision := 'REUSE_EXISTING'; v_reason := 'fresh_stored_evidence_reused';
  ELSIF NOT v_gap_open THEN
    v_decision := 'NO_ACTION_NEEDED'; v_reason := 'gap_already_covered';
  ELSIF v_recent_run THEN
    v_decision := 'DEFER'; v_reason := 'duplicate_recent_research';
  ELSIF NOT v_eligible THEN
    v_decision := 'BLOCKED_RIGHTS'; v_reason := 'no_rights_eligible_provider';
  ELSIF NOT v_budget_enabled THEN
    v_decision := 'DEFER'; v_reason := 'budget_disabled';
  ELSIF NOT v_market_auth THEN
    v_decision := 'DEFER'; v_reason := 'market_not_authorized_for_spend';
  ELSIF v_cost > v_per_run_cap THEN
    v_decision := 'DEFER'; v_reason := 'exceeds_per_run_cap';
  ELSIF v_remaining < v_cost THEN
    v_decision := 'DEFER'; v_reason := 'insufficient_remaining_budget';
  ELSE
    v_decision := 'RECOMMEND'; v_reason := 'within_budget_and_rights';
  END IF;

  -- value ranks the action's worth independent of its gating decision
  v_value := v_attract * 10 + v_weight * 3;

  RETURN jsonb_build_object(
    'contract','pulse_research_action_decision_v1',
    'decision', v_decision,
    'reason', v_reason,
    'value', v_value,
    'within_budget', v_within_budget,
    'planning_only', true,
    'auto_execute', false
  );
END;
$fn$;

COMMENT ON FUNCTION public.fn_research_action_decide(jsonb) IS
  'BE666 LEAN.08 pure decision core (pulse_research_action_decision_v1). IMMUTABLE, no table access. '
  'Resolves one candidate research action to decision + explicit reason + value from gap/freshness/'
  'recent-run/rights/budget facts. Reuse-before-acquisition, dedup, rights and budget gating; planning only.';

REVOKE ALL ON FUNCTION public.fn_research_action_decide(jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_research_action_decide(jsonb) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Next-best research action (reader; planning only)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_research_next_action(
  p_tenant uuid,
  p_product uuid,
  p_market text,
  p_fresh_days integer DEFAULT 30,
  p_now timestamptz DEFAULT now()
) RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE
  v_c text := upper(nullif(btrim(coalesce(p_market,'')),''));
  v_fresh_days int := greatest(coalesce(p_fresh_days,30), 1);
  v_snap jsonb;
  v_reliable boolean := false;
  v_has_demand boolean; v_has_seller boolean; v_has_adv boolean; v_has_supplier boolean;
  v_attract_json jsonb;
  v_attract_tier text := 'LOW';
  v_attract int := 1;
  v_screen jsonb;
  v_posture text;
  v_excluded boolean := false;
  v_budget jsonb;
  v_budget_enabled boolean := false;
  v_remaining numeric := 0;
  v_per_run_cap numeric := 0;
  v_cost numeric := 0;
  v_auth_market text;
  v_auth_product uuid;
  v_recent_run boolean := false;
  v_actions jsonb := '[]'::jsonb;
  v_recommended jsonb;
BEGIN
  IF p_tenant IS NULL OR p_product IS NULL OR v_c IS NULL THEN
    RETURN jsonb_build_object('contract','pulse_research_next_action_v1','status','invalid',
      'reason','missing_tenant_product_or_market');
  END IF;

  -- evidence gap map (reused snapshot; country-isolated)
  v_snap := public.fn_saved_product_evidence_snapshot(p_tenant, p_product, v_c, v_fresh_days);
  v_reliable := coalesce((v_snap->>'reliable')::boolean, false);
  v_has_demand := coalesce((v_snap->>'has_demand')::boolean, false);
  v_has_seller := coalesce((v_snap->>'has_seller_evidence')::boolean, false);
  v_has_adv := coalesce((v_snap->>'has_advertiser_evidence')::boolean, false);
  v_has_supplier := coalesce((v_snap->>'has_bound_supplier')::boolean, false);

  -- attractiveness (reused LEAN.08 base)
  v_attract_json := public.fn_candidate_research_priority(p_product, v_c);
  v_attract_tier := coalesce(v_attract_json->>'research_priority','LOW');
  v_attract := CASE v_attract_tier WHEN 'HIGH' THEN 3 WHEN 'MEDIUM' THEN 2 ELSE 1 END;

  -- screen posture (reused Package B); excluded products get no research recommendation
  v_screen := public.fn_progressive_product_screen(p_tenant, p_product, v_c);
  v_posture := coalesce(v_screen->>'priority_signal','UNKNOWN');
  v_excluded := (v_posture = 'EXCLUDED');

  -- budget state (reused; READ-ONLY — never reserve/consume)
  v_budget := public.fn_research_budget_state();
  v_budget_enabled := coalesce((v_budget->>'enabled')::boolean, false);
  v_remaining := coalesce((v_budget->>'remaining_micro')::numeric, 0);
  v_per_run_cap := coalesce((v_budget->>'per_run_cap_micro')::numeric, 0);
  v_cost := coalesce((v_budget->>'per_run_worstcase_micro')::numeric, v_per_run_cap); -- conservative pre-execution estimate
  v_auth_market := v_budget->>'authorized_market';
  v_auth_product := nullif(v_budget->>'authorized_product_id','')::uuid;

  -- duplicate-research prevention: recent run for this product+market within window
  v_recent_run := EXISTS (
    SELECT 1 FROM public.commerce_research_run r
    WHERE r.tenant_id = p_tenant AND r.product_id = p_product
      AND upper(coalesce(r.market,'')) = v_c
      AND coalesce(r.freshness_at, r.completed_at, r.started_at, r.created_at)
          >= p_now - make_interval(days => v_fresh_days)
  );

  -- build + decide candidate actions (unless product excluded)
  IF NOT v_excluded THEN
    SELECT jsonb_agg(
      jsonb_build_object(
        'action', a.action,
        'evidence_category', a.category,
        'target_gap', a.label,
        'gap_present', (NOT a.present),                 -- evidence absent
        'gap_open', NOT (a.present AND v_reliable),      -- needs research (absent OR stale)
        'satisfied_fresh', (a.present AND v_reliable),
        'eligible_providers', a.eligible_providers,
        'estimated_cost_micro', v_cost,
        'freshness_window_days', v_fresh_days,
        'attractiveness_tier', v_attract_tier
      ) || public.fn_research_action_decide(jsonb_build_object(
        'gap_open', NOT (a.present AND v_reliable),
        'satisfied_fresh', (a.present AND v_reliable),
        'recent_run_within_window', v_recent_run,
        'eligible_provider_exists', a.eligible,
        'budget_enabled', v_budget_enabled,
        'market_authorized', (v_auth_market IS NULL OR v_auth_market = v_c)
                              AND (v_auth_product IS NULL OR v_auth_product = p_product),
        'remaining_micro', v_remaining,
        'expected_cost_micro', v_cost,
        'per_run_cap_micro', v_per_run_cap,
        'attractiveness', v_attract,
        'gap_weight', a.weight
      ))
      ORDER BY a.ord
    )
    INTO v_actions
    FROM (
      SELECT x.ord, x.action, x.category, x.label, x.weight, x.present, x.providers,
             (SELECT coalesce(jsonb_agg(sp.source_provider ORDER BY sp.source_provider), '[]'::jsonb)
                FROM public.catalogue_source_rights sp
               WHERE sp.source_provider = ANY(x.providers) AND sp.analyse_cleared = true) AS eligible_providers,
             EXISTS (SELECT 1 FROM public.catalogue_source_rights sp
                      WHERE sp.source_provider = ANY(x.providers) AND sp.analyse_cleared = true) AS eligible
      FROM (VALUES
        (1,'ACQUIRE_DEMAND_EVIDENCE','SEARCH_DEMAND','demand_evidence', 3, v_has_demand, ARRAY['DATAFORSEO','DATAFORSEO_CLICKSTREAM']),
        (2,'RESOLVE_SUPPLIER','SUPPLIER','supplier_resolution', 3, v_has_supplier, ARRAY['CJ','ALIEXPRESS']),
        (3,'ACQUIRE_COMPETITOR_EVIDENCE','COMPETITOR','competitor_seller_pricing', 2, v_has_seller, ARRAY['DATAFORSEO_MERCHANT','PRICESAPI','BRIGHTDATA']),
        (4,'ACQUIRE_ADVERTISING_EVIDENCE','ADVERTISING','advertising_evidence', 1, v_has_adv, ARRAY['META_AD_LIBRARY'])
      ) x(ord,action,category,label,weight,present,providers)
    ) a;
  END IF;

  v_actions := coalesce(v_actions, '[]'::jsonb);

  -- recommended next: highest-value RECOMMEND; else highest-value actionable gap (with its blocking reason)
  SELECT x INTO v_recommended
  FROM jsonb_array_elements(v_actions) x
  WHERE x->>'decision' = 'RECOMMEND'
  ORDER BY (x->>'value')::numeric DESC, (x->>'target_gap')
  LIMIT 1;

  IF v_recommended IS NULL THEN
    SELECT x INTO v_recommended
    FROM jsonb_array_elements(v_actions) x
    WHERE (x->>'gap_open')::boolean = true
      AND x->>'decision' IN ('DEFER','BLOCKED_RIGHTS')
    ORDER BY (x->>'value')::numeric DESC, (x->>'target_gap')
    LIMIT 1;
  END IF;

  RETURN jsonb_build_object(
    'contract','pulse_research_next_action_v1',
    'status','ok',
    'tenant_id', p_tenant,
    'product_id', p_product,
    'market', v_c,
    'screen_posture', v_posture,
    'product_excluded', v_excluded,
    'attractiveness', jsonb_build_object('tier', v_attract_tier, 'headroom_class', v_attract_json->>'headroom_class'),
    'evidence_gaps', jsonb_build_object(
      'demand', NOT v_has_demand, 'competitor_seller', NOT v_has_seller,
      'advertising', NOT v_has_adv, 'supplier', NOT v_has_supplier,
      'evidence_reliable_fresh', v_reliable, 'evidence_as_of', v_snap->'evidence_as_of'),
    'candidate_actions', v_actions,
    'recommended_next', CASE WHEN v_excluded THEN
        jsonb_build_object('action','NONE','decision','NO_ACTION_NEEDED','reason','product_excluded_from_discovery')
      WHEN v_recommended IS NULL THEN
        jsonb_build_object('action','NONE','decision','NO_ACTION_NEEDED','reason','no_open_gap')
      ELSE v_recommended END,
    'expenditure_controls', jsonb_build_object(
      'budget_enabled', v_budget_enabled,
      'authorized_market', v_auth_market,
      'authorized_product_id', v_auth_product,
      'remaining_micro', v_remaining,
      'per_run_cap_micro', v_per_run_cap,
      'estimated_cost_micro', v_cost,
      'recent_run_within_window', v_recent_run,
      'auto_execute', false,
      'planning_only', true,
      'budget_state_contract', v_budget->>'contract'),
    'invariants', jsonb_build_object(
      'planning_only_no_paid_execution', true,
      'preserves_expenditure_locks', true,
      'reuses_stored_evidence_before_acquisition', true,
      'duplicate_research_prevented', true,
      'freshness_aware', true,
      'rights_aware_provider_eligibility', true,
      'budget_aware_prioritization', true,
      'explicit_deferred_reasons', true,
      'country_specific', true,
      'reader_only_no_scoring_change', true),
    'country_isolated', true,
    'evaluated_at', p_now
  );
END;
$fn$;

COMMENT ON FUNCTION public.fn_research_next_action(uuid,uuid,text,integer,timestamptz) IS
  'BE666 LEAN.08 next-best research action (pulse_research_next_action_v1). Reuses evidence snapshot, '
  'fn_candidate_research_priority, progressive screen posture, budget state, recent runs and source rights; '
  'delegates gating to fn_research_action_decide. PLANNING ONLY — never executes paid calls or reserves budget. '
  'Reuse-before-acquisition, duplicate prevention, freshness/rights/budget aware, explicit deferred reasons, country-specific.';

REVOKE ALL ON FUNCTION public.fn_research_next_action(uuid,uuid,text,integer,timestamptz) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_research_next_action(uuid,uuid,text,integer,timestamptz) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Country-specific research priority queue (planning only)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_research_priority_queue(
  p_tenant uuid,
  p_market text,
  p_limit integer DEFAULT 20,
  p_fresh_days integer DEFAULT 30,
  p_now timestamptz DEFAULT now()
) RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE
  v_c text := upper(nullif(btrim(coalesce(p_market,'')),''));
  v_limit int := greatest(least(coalesce(p_limit,20), 100), 1);
  v_queue jsonb;
BEGIN
  IF p_tenant IS NULL OR v_c IS NULL THEN
    RETURN jsonb_build_object('contract','pulse_research_priority_queue_v1','status','invalid',
      'reason','missing_tenant_or_market');
  END IF;

  -- Pre-rank candidate products by the stored opportunity score (cheap proxy) BEFORE computing
  -- the expensive next-action, so the queue is a genuine top-N priority queue, not an arbitrary sample.
  SELECT coalesce(jsonb_agg(row ORDER BY (row->'recommended_next'->>'value')::numeric DESC NULLS LAST,
                            row->>'product_id'), '[]'::jsonb)
  INTO v_queue
  FROM (
    SELECT public.fn_research_next_action(p_tenant, c.product_id, v_c, p_fresh_days, p_now) AS row
    FROM (
      SELECT product_id, max(coalesce(market_opportunity_score,0)) AS s
      FROM public.product_market_evaluations
      WHERE tenant_id = p_tenant AND upper(coalesce(country_code,'')) = v_c
      GROUP BY product_id
      ORDER BY s DESC NULLS LAST, product_id
      LIMIT v_limit
    ) c
  ) q
  WHERE (row->'recommended_next'->>'action') IS DISTINCT FROM 'NONE';

  RETURN jsonb_build_object(
    'contract','pulse_research_priority_queue_v1',
    'status','ok',
    'tenant_id', p_tenant,
    'market', v_c,
    'limit', v_limit,
    'queue', coalesce(v_queue,'[]'::jsonb),
    'queued_count', jsonb_array_length(coalesce(v_queue,'[]'::jsonb)),
    'invariants', jsonb_build_object(
      'planning_only_no_paid_execution', true,
      'country_specific', true,
      'ranked_by_next_action_value', true,
      'reader_only_no_scoring_change', true),
    'country_isolated', true,
    'evaluated_at', p_now
  );
END;
$fn$;

COMMENT ON FUNCTION public.fn_research_priority_queue(uuid,text,integer,integer,timestamptz) IS
  'BE666 LEAN.08 country-specific research priority queue (pulse_research_priority_queue_v1). Ranks a '
  'tenant''s products in ONE market by fn_research_next_action value. Planning only; country-isolated; reader-only.';

REVOKE ALL ON FUNCTION public.fn_research_priority_queue(uuid,text,integer,integer,timestamptz) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_research_priority_queue(uuid,text,integer,integer,timestamptz) TO authenticated, service_role;
