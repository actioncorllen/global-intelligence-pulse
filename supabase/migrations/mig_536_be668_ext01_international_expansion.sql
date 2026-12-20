-- mig_536_be668_ext01_international_expansion.sql
-- BE668 Package F — EXT.01 International Expansion Intelligence (backend, reader-only).
--
-- Identifies potentially attractive ALTERNATIVE markets for one selected product across the
-- supported countries, composing EXISTING engines — it builds NO parallel market-comparison
-- engine, scoring system or product catalogue:
--   * fn_market_comparison            (GPD.21 cross-market engine) — per-country canonical rows
--   * fn_derive_concrete_product_identity  — per-market product/variant identity resolution
--   * fn_product_lifecycle_state      (LEAN.02) — per-country lifecycle + distinct saturation
--   * fn_research_next_action         (LEAN.08) — per-country next research action (planning only)
--   * fn_product_test_budget_planner  (EXT.04 -> EXT.08 simulator) — per-country test economics
--   canonical decision / confidence / score / break-even / contribution come straight from
--   fn_market_comparison (which itself reuses the canonical evaluation); no scoring change.
--
-- Honesty invariants:
--   * Each country assessed INDEPENDENTLY; evidence is NEVER transferred across countries.
--   * Comparable product != exact product: identity is resolved per market; where the exact
--     product/variant identity is unresolved the market is PRODUCT_IDENTITY_UNRESOLVED.
--   * Local currencies preserved; absolute monetary values are NEVER compared across currencies
--     (ranking uses only the currency-neutral canonical 0-100 score; a "best market" is declared
--     ONLY when >=1 market is an evidence-supported candidate, else null with a reason).
--   * An attractive market with incomplete evidence stays a research candidate.
--   * Hypothetical scenarios never overwrite verified evidence; planning triggers no provider
--     calls / reserves no funds / authorises no expenditure. Reader-only; service_role only.
--
-- Classifications: EVIDENCE_SUPPORTED_CANDIDATE / PROMISING_RESEARCH_REQUIRED /
--   ESTABLISHED_OR_COMPETITIVE / ECONOMICALLY_UNSUITABLE / INSUFFICIENT_EVIDENCE /
--   PRODUCT_IDENTITY_UNRESOLVED
--
-- Contracts: pulse_expansion_market_classify_v1 (pure core), pulse_international_expansion_v1 (reader)

-- ---------------------------------------------------------------------------
-- Pure per-market classification core (no table access)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_expansion_market_classify(p_in jsonb)
RETURNS jsonb
LANGUAGE plpgsql
IMMUTABLE
SET search_path TO ''
AS $fn$
DECLARE
  v_identity boolean := coalesce((p_in->>'identity_resolved')::boolean,false);
  v_has_eval boolean := coalesce((p_in->>'has_evaluation')::boolean,false);
  v_res_state text := upper(coalesce(p_in->>'research_evidence_state',''));
  v_decision text := upper(coalesce(p_in->>'decision',''));
  v_conf text := upper(coalesce(p_in->>'confidence','NONE'));
  v_score numeric := nullif(btrim(p_in->>'score'),'')::numeric;
  v_score_verified boolean := coalesce((p_in->>'score_verified')::boolean,false);
  v_lifecycle text := upper(coalesce(p_in->>'lifecycle_state',''));
  v_sat text := upper(coalesce(p_in->>'saturation_state',''));
  v_uneconomic boolean := coalesce((p_in->>'uneconomic')::boolean,false);
  v_cls text; v_cand boolean; v_reasons text[] := '{}';
BEGIN
  IF NOT v_identity THEN
    v_cls := 'PRODUCT_IDENTITY_UNRESOLVED'; v_cand := true;
    v_reasons := array_append(v_reasons,'exact product/variant identity not resolved for this market; resolve identity before market claims');
  ELSIF NOT v_has_eval THEN
    IF v_score IS NOT NULL OR v_decision <> '' THEN v_cls := 'PROMISING_RESEARCH_REQUIRED'; ELSE v_cls := 'INSUFFICIENT_EVIDENCE'; END IF;
    v_cand := true; v_reasons := array_append(v_reasons,'market not yet evaluated for this product');
  ELSIF v_decision = 'AVOID' OR v_uneconomic THEN
    v_cls := 'ECONOMICALLY_UNSUITABLE'; v_cand := false;
    v_reasons := array_append(v_reasons, CASE WHEN v_uneconomic THEN 'observed economics non-viable (negative contribution)' ELSE 'canonical decision AVOID' END);
  ELSIF v_sat = 'SATURATED' OR v_lifecycle = 'SATURATED' THEN
    v_cls := 'ESTABLISHED_OR_COMPETITIVE'; v_cand := false;
    v_reasons := array_append(v_reasons,'competition evidence indicates established/saturated market');
  ELSIF v_conf = 'NONE' OR v_res_state = 'INSUFFICIENT_EVIDENCE' THEN
    IF v_decision IN ('TEST','WATCH') OR v_score IS NOT NULL THEN v_cls := 'PROMISING_RESEARCH_REQUIRED'; ELSE v_cls := 'INSUFFICIENT_EVIDENCE'; END IF;
    v_cand := true; v_reasons := array_append(v_reasons,'evidence incomplete; remains a research candidate');
  ELSIF v_decision = 'TEST' AND v_conf IN ('MEDIUM','HIGH') AND v_score_verified THEN
    v_cls := 'EVIDENCE_SUPPORTED_CANDIDATE'; v_cand := true;
    v_reasons := array_append(v_reasons,'canonical TEST with MEDIUM/HIGH confidence and verified score');
  ELSIF v_decision IN ('TEST','WATCH') THEN
    v_cls := 'PROMISING_RESEARCH_REQUIRED'; v_cand := true;
    v_reasons := array_append(v_reasons,'positive signal but evidence not yet sufficient for a supported candidate');
  ELSE
    v_cls := 'INSUFFICIENT_EVIDENCE'; v_cand := true;
    v_reasons := array_append(v_reasons,'no sufficient positive evidence');
  END IF;

  RETURN jsonb_build_object(
    'contract','pulse_expansion_market_classify_v1',
    'classification', v_cls,
    'remains_research_candidate', v_cand,
    'canonical_decision', nullif(v_decision,''),
    'canonical_confidence', v_conf,
    'canonical_score', v_score,
    'reasons', to_jsonb(v_reasons),
    'invariants', jsonb_build_object(
      'reuses_canonical_classification', true,
      'no_best_market_when_insufficient_or_unresolved', true,
      'attractive_incomplete_stays_research_candidate', true));
END;
$fn$;

COMMENT ON FUNCTION public.fn_expansion_market_classify(jsonb) IS
  'BE668 EXT.01 pure classification core (pulse_expansion_market_classify_v1). IMMUTABLE, no table '
  'access. Maps canonical decision/confidence/score + lifecycle/saturation + identity + economics into '
  'the six expansion classifications; identity-unresolved and insufficient-evidence stay research candidates.';

REVOKE ALL ON FUNCTION public.fn_expansion_market_classify(jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_expansion_market_classify(jsonb) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Reader (composes existing engines; service_role only)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_international_expansion_intelligence(
  p_tenant uuid,
  p_product uuid,
  p_countries text[] DEFAULT NULL,
  p_include_research boolean DEFAULT true,
  p_include_economics boolean DEFAULT false,
  p_now timestamptz DEFAULT now()
) RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE
  v_countries text[];
  v_cmp jsonb;
  v_map jsonb := '{}'::jsonb;
  v_markets jsonb := '[]'::jsonb;
  c text; v_row jsonb; idj jsonb; lc jsonb; cls jsonb; rna jsonb; econ jsonb;
  v_identity_resolved boolean; v_identity_state text;
  v_uneconomic boolean; v_contrib numeric;
  v_best text := NULL; v_best_score numeric := NULL;
  v_n_candidate int := 0; v_n_promising int := 0; v_n_established int := 0;
  v_n_unsuitable int := 0; v_n_insufficient int := 0; v_n_identity int := 0;
  v_supported boolean;
BEGIN
  IF p_tenant IS NULL OR p_product IS NULL THEN
    RETURN jsonb_build_object('contract','pulse_international_expansion_v1','status','invalid',
      'reason','missing_tenant_or_product');
  END IF;

  IF p_countries IS NULL OR array_length(p_countries,1) IS NULL THEN
    SELECT array_agg(country_code ORDER BY country_code) INTO v_countries
    FROM public.ecommerce_market_universe WHERE ecommerce_eligible = true;
  ELSE
    SELECT array_agg(DISTINCT upper(btrim(x)) ORDER BY upper(btrim(x))) INTO v_countries
    FROM unnest(p_countries) x WHERE nullif(btrim(x),'') IS NOT NULL;
  END IF;

  -- REUSE the canonical cross-market comparison engine (one call; country-isolated)
  v_cmp := public.fn_market_comparison(p_tenant, p_product, v_countries);
  SELECT coalesce(jsonb_object_agg(upper(r->>'country'), r),'{}'::jsonb) INTO v_map
  FROM jsonb_array_elements(coalesce(v_cmp->'rows','[]'::jsonb)) r;

  FOREACH c IN ARRAY v_countries LOOP
    v_row := v_map->c;
    SELECT (ecommerce_eligible) INTO v_supported FROM public.ecommerce_market_universe WHERE country_code = c;
    v_supported := coalesce(v_supported,false);

    -- per-market identity (comparable != exact): resolved only when concrete identity is resolved
    idj := public.fn_derive_concrete_product_identity(p_tenant, p_product, c);
    v_identity_state := coalesce(idj->>'concrete_state','NO_CONCRETE_EVIDENCE');
    v_identity_resolved := (v_identity_state = 'CONCRETE_RESOLVED');

    -- per-market lifecycle (LEAN.02)
    lc := public.fn_product_lifecycle_state(p_tenant, p_product, c, 60, 21, p_now);

    v_contrib := nullif(v_row#>>'{contribution_after_reserve}','')::numeric;
    v_uneconomic := (v_contrib IS NOT NULL AND v_contrib < 0);

    cls := public.fn_expansion_market_classify(jsonb_build_object(
      'identity_resolved', v_identity_resolved,
      'has_evaluation', (coalesce(v_row->>'evaluation_state','') = 'EVALUATED'),
      'research_evidence_state', v_row->>'research_evidence_state',
      'decision', v_row->>'decision',
      'confidence', v_row->>'confidence',
      'score', v_row->>'score',
      'score_verified', coalesce((v_row->>'score_verified')::boolean,false),
      'lifecycle_state', lc->>'lifecycle_state',
      'saturation_state', lc#>>'{competition_saturation,state}',
      'uneconomic', v_uneconomic));

    -- per-market research planning (LEAN.08), optional
    rna := NULL;
    IF p_include_research THEN
      rna := public.fn_research_next_action(p_tenant, p_product, c, 30, p_now);
    END IF;

    -- per-market economics (local currency preserved); full test-budget optional
    econ := jsonb_build_object(
      'currency', v_row->>'currency',
      'local_price', v_row->'local_price',
      'break_even_cpa', v_row->'break_even_cpa',
      'contribution_after_reserve', v_row->'contribution_after_reserve',
      'cross_currency_absolute_comparison', false,
      'note','Local currency preserved; absolute monetary values are not compared across currencies.');
    IF p_include_economics THEN
      econ := econ || jsonb_build_object('test_budget', public.fn_product_test_budget_planner(p_tenant, p_product, c, '{}'::jsonb, p_now));
    END IF;

    CASE cls->>'classification'
      WHEN 'EVIDENCE_SUPPORTED_CANDIDATE' THEN v_n_candidate := v_n_candidate + 1;
      WHEN 'PROMISING_RESEARCH_REQUIRED' THEN v_n_promising := v_n_promising + 1;
      WHEN 'ESTABLISHED_OR_COMPETITIVE' THEN v_n_established := v_n_established + 1;
      WHEN 'ECONOMICALLY_UNSUITABLE' THEN v_n_unsuitable := v_n_unsuitable + 1;
      WHEN 'PRODUCT_IDENTITY_UNRESOLVED' THEN v_n_identity := v_n_identity + 1;
      ELSE v_n_insufficient := v_n_insufficient + 1;
    END CASE;

    -- best market: ONLY among evidence-supported candidates, ranked by currency-neutral score
    IF cls->>'classification' = 'EVIDENCE_SUPPORTED_CANDIDATE'
       AND nullif(v_row->>'score','') IS NOT NULL
       AND (v_best_score IS NULL OR (v_row->>'score')::numeric > v_best_score) THEN
      v_best := c; v_best_score := (v_row->>'score')::numeric;
    END IF;

    v_markets := v_markets || jsonb_build_array(jsonb_build_object(
      'country', c,
      'market_supported', v_supported,
      'classification', cls->>'classification',
      'remains_research_candidate', (cls->>'remains_research_candidate')::boolean,
      'classification_reasons', cls->'reasons',
      'identity', jsonb_build_object('concrete_state', v_identity_state, 'resolved', v_identity_resolved,
                    'confidence', idj#>>'{concrete_identity,identity_confidence}',
                    'note','Same selected product assessed per market; comparable-product evidence is never treated as exact-product evidence.'),
      'demand', jsonb_build_object('buyer_intent', v_row->'buyer_intent', 'research_evidence_state', v_row->>'research_evidence_state'),
      'lifecycle', jsonb_build_object('state', lc->>'lifecycle_state', 'demand_lifecycle', lc#>'{demand_lifecycle,state}'),
      'competition', jsonb_build_object('saturation_state', lc#>>'{competition_saturation,state}',
                       'observed_distinct_sellers', lc#>'{competition_saturation,observed_distinct_sellers}',
                       'competition_saturation_gap', v_row->'competition_saturation_gap',
                       'stock_state', v_row->'stock_state'),
      'economics', econ,
      'canonical', jsonb_build_object('decision', v_row->>'decision', 'confidence', v_row->>'confidence',
                     'score', v_row->'score', 'score_verified', coalesce((v_row->>'score_verified')::boolean,false),
                     'evaluation_state', v_row->>'evaluation_state'),
      'evidence_quality', jsonb_build_object('confidence', coalesce(v_row->>'confidence','NONE'),
                            'research_evidence_state', v_row->>'research_evidence_state',
                            'evaluation_state', v_row->>'evaluation_state'),
      'research_recommendation', CASE WHEN rna IS NULL THEN NULL ELSE jsonb_build_object(
          'recommended_next', rna->'recommended_next',
          'evidence_gaps', rna->'evidence_gaps',
          'planning_only', true) END,
      'country_isolated', true));
  END LOOP;

  RETURN jsonb_build_object(
    'contract','pulse_international_expansion_v1',
    'status','ok',
    'tenant_id', p_tenant,
    'product_id', p_product,
    'countries_assessed', to_jsonb(v_countries),
    'countries_count', array_length(v_countries,1),
    'reused_engines', jsonb_build_array('fn_market_comparison','fn_derive_concrete_product_identity',
       'fn_product_lifecycle_state(LEAN.02)','fn_research_next_action(LEAN.08)','fn_product_test_budget_planner(EXT.04)'),
    'markets', v_markets,
    'summary', jsonb_build_object(
      'evidence_supported_candidate', v_n_candidate,
      'promising_research_required', v_n_promising,
      'established_or_competitive', v_n_established,
      'economically_unsuitable', v_n_unsuitable,
      'insufficient_evidence', v_n_insufficient,
      'product_identity_unresolved', v_n_identity,
      'best_market', v_best,
      'best_market_score', v_best_score,
      'best_market_note', CASE WHEN v_best IS NULL
          THEN 'No best market declared: no evidence-supported candidate (evidence insufficient or product not reliably comparable).'
          ELSE 'Best market chosen among evidence-supported candidates by currency-neutral canonical score only.' END),
    'invariants', jsonb_build_object(
      'no_parallel_comparison_or_scoring_engine', true,
      'evidence_never_transferred_across_countries', true,
      'comparable_not_treated_as_exact', true,
      'local_currency_preserved', true,
      'no_cross_currency_absolute_comparison_without_dated_fx', true,
      'no_best_market_on_insufficient_or_unresolved', true,
      'attractive_incomplete_stays_research_candidate', true,
      'reuses_canonical_classification_and_gates', true,
      'planning_only_no_paid_execution', true,
      'reader_only_no_scoring_change', true),
    'authorizations', jsonb_build_object(
      'triggers_provider_calls', false,
      'reserves_funds', false,
      'authorizes_expenditure', false,
      'writes_verified_evidence', false,
      'auto_promotion', false),
    'country_isolated', true,
    'evaluated_at', p_now);
END;
$fn$;

COMMENT ON FUNCTION public.fn_international_expansion_intelligence(uuid,uuid,text[],boolean,boolean,timestamptz) IS
  'BE668 EXT.01 (pulse_international_expansion_v1). Composes fn_market_comparison + per-market identity '
  '(fn_derive_concrete_product_identity) + lifecycle (LEAN.02) + research planning (LEAN.08) + optional '
  'test economics (EXT.04) to assess expansion across the supported countries. No parallel engine; evidence '
  'never transferred across countries; comparable != exact; local currency preserved (no cross-currency '
  'absolute comparison); no best market on insufficient/unresolved evidence; planning only; service_role only.';

REVOKE ALL ON FUNCTION public.fn_international_expansion_intelligence(uuid,uuid,text[],boolean,boolean,timestamptz) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_international_expansion_intelligence(uuid,uuid,text[],boolean,boolean,timestamptz) TO service_role;
