-- mig_522_be664_lean_progressive_screening.sql
-- BE664 Package B — Intelligent Product Screening (LEAN.01 / LEAN.04 / LEAN.07)
--
-- REUSE-FIRST. This migration adds ONLY thin, read-only composing readers over the
-- existing discovery / opportunity / evidence-confidence / supplier / profitability
-- engines. It introduces NO parallel scoring engine, NO duplicate product catalogue
-- and NO independent research pipeline. Canonical scoring and production promotion
-- gates are unchanged and remain the ceiling.
--
-- LEAN.07 (attractiveness vs confidence) is already implemented across fn_opportunity_band,
-- fn_evidence_confidence, fn_ecommerce_evidence_grade and fn_ecommerce_opportunity_labels
-- (which already separates the two dimensions and flags label_evidence_mismatch). This
-- migration adds one thin explicit classifier (research candidate vs verified winner),
-- SUBORDINATE to the existing production gate — it recalibrates nothing.
--
-- Reused engines: fn_discovery_product_hidden, fn_is_branded_or_ip_sensitive,
-- fn_market_candidacy_screen, fn_stage1_early_opportunity_state, fn_product_supplier_state,
-- fn_supplier_stock_state, fn_supplier_delivery_state, fn_supplier_reliability_state,
-- fn_supplier_evidence_sufficiency, fn_resolve_supplier_economics,
-- fn_product_profitability_assessment, fn_opportunity_band, fn_ecommerce_opportunity_labels,
-- product_market_evaluations (stored canonical decision), catalogue_source_rights.

BEGIN;

-- =====================================================================================
-- LEAN.07 — explicit opportunity research posture (attractiveness x evidence confidence)
-- Subordinate to the production gate; reuses existing band + labels; no recalibration.
-- =====================================================================================
CREATE OR REPLACE FUNCTION public.fn_opportunity_research_posture(
  p_score numeric,
  p_evidence_confidence_level text,
  p_production_gate_eligible boolean DEFAULT false,
  p_recommended_class text DEFAULT NULL)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO ''
AS $function$
DECLARE
  v_band jsonb := public.fn_opportunity_band(p_score);
  v_ord int := nullif(v_band->>'ordinal','')::int;
  v_conf text := upper(coalesce(p_evidence_confidence_level,'NONE'));
  v_labels jsonb := public.fn_ecommerce_opportunity_labels(v_band->>'band', v_conf);
  v_posture text;
BEGIN
  IF coalesce(p_production_gate_eligible,false) THEN
    v_posture := 'VERIFIED_HIGH_POTENTIAL';              -- only the production gate grants this
  ELSIF p_score IS NULL OR v_ord IS NULL THEN
    v_posture := 'INSUFFICIENT_EVIDENCE';
  ELSIF v_ord >= 3 AND v_conf = 'HIGH' THEN
    v_posture := 'EVIDENCE_BACKED_CANDIDATE';            -- attractive + strongly evidenced, gate not yet passed
  ELSIF v_ord >= 3 THEN
    v_posture := 'RESEARCH_CANDIDATE';                   -- attractive but evidence insufficient -> research, NOT winner
  ELSIF v_ord = 2 THEN
    v_posture := 'DEVELOPING_WATCH';
  ELSE
    v_posture := 'LOW_PRIORITY';
  END IF;

  RETURN jsonb_build_object(
    'posture', v_posture,
    'is_verified_winner', (v_posture = 'VERIFIED_HIGH_POTENTIAL'),
    'attractiveness', jsonb_build_object('band', v_band->>'band', 'ordinal', v_ord, 'score', p_score),
    'evidence_confidence', jsonb_build_object('level', v_conf),
    'labels', v_labels,
    'production_gate_eligible', coalesce(p_production_gate_eligible,false),
    'recommended_class', p_recommended_class,
    'invariants', jsonb_build_object(
       'attractiveness_and_confidence_are_separate', true,
       'attractive_but_unverified_is_research_candidate_not_winner', true,
       'verified_winner_requires_production_gate', true,
       'unknown_is_never_zero', true,
       'not_a_probability_of_commercial_success', true),
    'contract','pulse_opportunity_research_posture_v1',
    'note','Opportunity attractiveness (band from score) and evidence confidence are separate dimensions. VERIFIED_HIGH_POTENTIAL is granted ONLY by the existing production eligibility gate; this classifier never promotes on attractiveness alone and generates no success probability.');
END; $function$;

-- =====================================================================================
-- LEAN.04 — supplier suitability assessment
-- Separates GENERAL product suitability (supplier-agnostic) from VERIFIED supplier match.
-- Reuses existing supplier sub-state engines; adds fail-closed handling/weight, dimensions,
-- fragility/return-risk, safety/regulatory and IP/asset-restriction dimensions. Claims
-- nothing (availability/delivery/specs/exact-match) without evidence; missing -> UNKNOWN /
-- RESEARCH_REQUIRED. No provider calls.
-- =====================================================================================
CREATE OR REPLACE FUNCTION public.fn_supplier_suitability_assessment(
  p_tenant uuid, p_product uuid, p_market text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_market,'US')));
  v_sstate jsonb; v_src text; v_pid text; v_sstate_name text;
  v_row record; v_sup jsonb; v_text text; v_cat text;
  v_stock jsonb; v_delivery jsonb; v_reliability jsonb; v_econ jsonb;
  v_weight numeric; v_dims jsonb; v_dims_present boolean := false;
  v_brand jsonb; v_rights record;
  v_handling jsonb; v_fragility jsonb; v_safety jsonb; v_ip jsonb;
  v_prod_state text; v_match_state text; v_suff text;
  v_frag_hit boolean; v_safe_hit boolean;
BEGIN
  IF p_tenant IS NULL THEN
    RETURN jsonb_build_object('error','tenant_required','contract','pulse_supplier_suitability_v1');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.commerce_products WHERE id=p_product AND user_id=p_tenant) THEN
    RETURN jsonb_build_object('error','PRODUCT_NOT_FOUND','contract','pulse_supplier_suitability_v1');
  END IF;

  SELECT title, category, description INTO v_text, v_cat, v_row
    FROM public.commerce_products WHERE id=p_product AND user_id=p_tenant;
  v_text := lower(coalesce(v_text,'')); v_cat := lower(coalesce(v_cat,''));

  -- verified supplier match side (reuse canonical 4-state reader)
  v_sstate := public.fn_product_supplier_state(p_tenant, p_product, v_mkt);
  v_sstate_name := v_sstate->>'state';
  v_src := lower(coalesce(v_sstate#>>'{candidate,source}',''));
  v_pid := v_sstate#>>'{candidate,supplier_product_id}';

  -- pull candidate supplier row (if any) for evidence-bearing dimensions
  IF v_pid IS NOT NULL THEN
    SELECT * INTO v_row FROM public.commerce_supplier_products
      WHERE lower(source)=v_src AND source_product_id=v_pid
      ORDER BY last_seen_at DESC NULLS LAST LIMIT 1;
  END IF;

  IF v_pid IS NOT NULL AND FOUND THEN
    v_weight := v_row.weight_grams;
    v_sup := jsonb_build_object(
      'source', v_src,
      'supplier_cost', v_row.supplier_cost, 'cost_currency', v_row.cost_currency,
      'stock', coalesce(v_row.raw->'stock', v_row.supplier_enrichment->'stock', '{}'::jsonb),
      'rating', coalesce(v_row.raw->>'rating', v_row.supplier_enrichment->>'rating'),
      'rating_count', coalesce(v_row.raw->>'rating_count', v_row.supplier_enrichment->>'rating_count'));
    -- dimensions from raw/enrichment if present
    v_dims := coalesce(v_row.raw->'dimensions', v_row.supplier_enrichment->'dimensions',
                       v_row.raw->'package_size', v_row.supplier_enrichment->'package_size');
    v_dims_present := (v_dims IS NOT NULL AND v_dims <> 'null'::jsonb AND v_dims <> '{}'::jsonb);
    v_stock := public.fn_supplier_stock_state(v_sup);
    v_delivery := public.fn_supplier_delivery_state(v_row.shipping_country_codes, NULL, v_mkt, NULL);
    v_reliability := public.fn_supplier_reliability_state(v_sup);
  ELSE
    v_sup := '{}'::jsonb;
    v_stock := public.fn_supplier_stock_state('{}'::jsonb);
    v_delivery := public.fn_supplier_delivery_state(NULL, NULL, v_mkt, NULL);
    v_reliability := public.fn_supplier_reliability_state('{}'::jsonb);
  END IF;

  v_econ := public.fn_resolve_supplier_economics(p_product, v_mkt);

  -- ---- GENERAL product-suitability dimensions (supplier-agnostic, fail-closed) ----
  -- handling / weight
  IF v_weight IS NOT NULL THEN
    v_handling := jsonb_build_object('dimension','handling_weight','state','OBSERVED','known',true,
      'weight_grams', v_weight,
      'handling_class', CASE WHEN v_weight <= 500 THEN 'LIGHT' WHEN v_weight <= 2000 THEN 'STANDARD' ELSE 'HEAVY' END,
      'note','supplier-reported shipping weight');
  ELSE
    v_handling := jsonb_build_object('dimension','handling_weight','state','RESEARCH_REQUIRED','known',false,
      'note','no supplier weight on record; handling/weight not established');
  END IF;

  -- dimensions
  v_dims := CASE WHEN v_dims_present
    THEN jsonb_build_object('dimension','dimensions','state','OBSERVED','known',true,'dimensions',v_dims)
    ELSE jsonb_build_object('dimension','dimensions','state','RESEARCH_REQUIRED','known',false,
           'note','no structured product dimensions available') END;

  -- fragility / return risk (indicative keyword heuristic only; never a cleared verdict)
  v_frag_hit := (v_text ~ '(glass|ceramic|porcelain|fragile|mirror|light ?bulb|bulb|vase|crystal|liquid|aquarium)'
                 OR v_cat ~ '(glass|ceramic|mirror|lighting)');
  v_fragility := jsonb_build_object('dimension','fragility_return_risk',
    'state', CASE WHEN v_frag_hit THEN 'RISK_INDICATED' ELSE 'RESEARCH_REQUIRED' END,
    'known', false,
    'indicative', v_frag_hit,
    'note', CASE WHEN v_frag_hit
      THEN 'keyword indicators suggest possible fragility/return risk; requires confirmation (indicative only, not verified)'
      ELSE 'no fragility/return-risk evidence; not established' END);

  -- safety / regulatory (indicative keyword heuristic only; never "cleared")
  v_safe_hit := (v_text ~ '(battery|batteries|lithium|power|electrical|plug|mains|charger|cosmetic|skincare|serum|cream|lotion|supplement|food|edible|ingest|children|kids|toddler|baby|toy|candle|aerosol|flammable|laser|medical)'
                 OR v_cat ~ '(electronic|beauty|health|food|toy|baby|children)');
  v_safety := jsonb_build_object('dimension','safety_regulatory',
    'state', CASE WHEN v_safe_hit THEN 'REGULATORY_REVIEW_INDICATED' ELSE 'RESEARCH_REQUIRED' END,
    'known', false,
    'indicative', v_safe_hit,
    'note', CASE WHEN v_safe_hit
      THEN 'category/keywords indicate possible safety/regulatory considerations; requires review (indicative only, never a clearance)'
      ELSE 'no safety/regulatory evidence; not established — requires review before commercial testing' END);

  -- IP / commercial-asset restriction (reuse brand screen + source rights)
  v_brand := public.fn_is_branded_or_ip_sensitive(coalesce((SELECT title FROM public.commerce_products WHERE id=p_product),''));
  SELECT commercial_redistribution_cleared, reuse_creative_cleared, display_derived_cleared
    INTO v_rights FROM public.catalogue_source_rights WHERE upper(source_provider)=upper(v_src);
  v_ip := jsonb_build_object('dimension','ip_asset_restriction',
    'state', CASE WHEN coalesce((v_brand->>'flagged')::boolean,false) THEN 'BRANDED_OR_IP' ELSE 'GENERIC_OK' END,
    'known', true,
    'brand_state', v_brand->>'brand_state',
    'supplier_source', nullif(v_src,''),
    'supplier_asset_reuse_cleared', coalesce(v_rights.reuse_creative_cleared,false),
    'note','brand/IP screen + supplier asset reuse rights; supplier assets are not commercially reusable unless explicitly cleared');

  -- overall general suitability state (fail-closed)
  v_prod_state := CASE
    WHEN coalesce((v_brand->>'flagged')::boolean,false) THEN 'RESTRICTED_BRANDED_OR_IP'
    WHEN v_safe_hit OR v_frag_hit THEN 'REVIEW_REQUIRED'
    WHEN v_weight IS NOT NULL THEN 'SUITABLE_GENERIC_PENDING_REVIEW'
    ELSE 'RESEARCH_REQUIRED' END;

  -- supplier match side summary + evidence sufficiency (reuse)
  v_match_state := v_sstate_name;
  v_suff := public.fn_supplier_evidence_sufficiency(jsonb_build_object(
     'economics', jsonb_build_object('known', (v_econ IS NOT NULL AND coalesce(v_econ->>'state','') NOT IN ('UNKNOWN','',''))),
     'delivery', jsonb_build_object('known', coalesce((v_delivery->>'known')::boolean,false)),
     'reliability', jsonb_build_object('known', coalesce((v_reliability->>'known')::boolean,false)),
     'authenticity', jsonb_build_object('known', coalesce((v_sstate#>>'{candidate,exact_verified}')::boolean,false))));

  RETURN jsonb_build_object(
    'contract','pulse_supplier_suitability_v1',
    'market', v_mkt, 'product_id', p_product,
    'product_suitability', jsonb_build_object(
       'state', v_prod_state,
       'dimensions', jsonb_build_array(v_handling, v_dims, v_fragility, v_safety, v_ip),
       'note','general product suitability is supplier-agnostic and is NOT a verified supplier match; indicators are indicative, never clearances'),
    'supplier_match', jsonb_build_object(
       'state', v_match_state,
       'label', v_sstate->>'label',
       'exact_variant_verified', coalesce((v_sstate#>>'{candidate,exact_verified}')::boolean,false),
       'availability', v_stock,
       'delivery', v_delivery,
       'reliability', v_reliability,
       'economics', v_econ,
       'evidence_sufficiency', v_suff,
       'view_supplier_allowed', coalesce((v_sstate->>'view_supplier_allowed')::boolean,false),
       'note','verified supplier match is OPTIONAL for discovery/research; requires authoritative exact-product (+variant) identity and a working official supplier link'),
    'separation','general product suitability and verified supplier matching are distinct; neither implies the other',
    'claims_policy','no availability/delivery/specification/exact-match is asserted without supporting evidence; missing evidence is UNKNOWN or RESEARCH_REQUIRED',
    'cost', jsonb_build_object('external_api_calls',0));
END; $function$;

-- =====================================================================================
-- LEAN.01 — progressive product screening (6-stage funnel over existing engines)
-- Read-only. Prioritises before expensive research; records per-stage outcome, reason,
-- evidence gaps and recommended next research action. Missing evidence -> PROVISIONAL /
-- RESEARCH_REQUIRED (never auto-reject); hard EXCLUDE only for ineligibility (branded/IP,
-- hidden) or absence of the product. Country-isolated. SUBORDINATE to production gates:
-- Stage 6 reads the existing canonical decision (product_market_evaluations) and never
-- manufactures a high-potential verdict.
-- =====================================================================================
CREATE OR REPLACE FUNCTION public.fn_progressive_product_screen(
  p_tenant uuid, p_product uuid, p_country text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_country,'')));
  v_title text; v_exists boolean;
  v_hidden boolean; v_brand jsonb;
  v_suit jsonb; v_prodsuit text;
  v_early jsonb; v_estate text;
  v_sstate jsonb; v_match text;
  v_profit jsonb; v_pstate text;
  v_eval record; v_has_eval boolean := false;
  v_posture jsonb;
  v_stages jsonb := '[]'::jsonb;
  v_furthest int := 0; v_excluded boolean := false;
  v_s1 jsonb; v_s2 jsonb; v_s3 jsonb; v_s4 jsonb; v_s5 jsonb; v_s6 jsonb;
  v_prio text;
BEGIN
  IF p_tenant IS NULL OR v_mkt='' THEN
    RETURN jsonb_build_object('error','tenant_and_country_required','contract','pulse_progressive_screen_v1');
  END IF;
  SELECT title, true INTO v_title, v_exists FROM public.commerce_products WHERE id=p_product AND user_id=p_tenant;
  IF NOT coalesce(v_exists,false) THEN
    RETURN jsonb_build_object('error','PRODUCT_NOT_FOUND_OR_NOT_OWNED','market',v_mkt,'contract','pulse_progressive_screen_v1');
  END IF;

  -- STAGE 1 — discovery & basic eligibility
  v_hidden := public.fn_discovery_product_hidden(p_tenant, p_product);
  v_brand  := public.fn_is_branded_or_ip_sensitive(coalesce(v_title,''));
  IF v_hidden THEN
    v_s1 := jsonb_build_object('stage',1,'name','Discovery & basic eligibility','outcome','EXCLUDED',
      'reason','product is hidden/suppressed for this tenant','evidence_gaps',jsonb_build_array(),
      'next_research_action','none — product de-listed from discovery');
    v_excluded := true;
  ELSIF coalesce((v_brand->>'flagged')::boolean,false) THEN
    v_s1 := jsonb_build_object('stage',1,'name','Discovery & basic eligibility','outcome','EXCLUDED',
      'reason','branded / IP-sensitive — ineligible for generic-only active discovery',
      'brand', v_brand->'matched',
      'evidence_gaps',jsonb_build_array(),
      'next_research_action','exclude from active discovery (generic-only policy)');
    v_excluded := true;
  ELSE
    v_s1 := jsonb_build_object('stage',1,'name','Discovery & basic eligibility','outcome','PASS',
      'reason','generic, not hidden — eligible for screening','evidence_gaps',jsonb_build_array(),
      'next_research_action','proceed to suitability & feasibility');
    v_furthest := 1;
  END IF;
  v_stages := v_stages || jsonb_build_array(v_s1);

  IF NOT v_excluded THEN
    -- STAGE 2 — product suitability & commercial feasibility (reuse suitability reader)
    v_suit := public.fn_supplier_suitability_assessment(p_tenant, p_product, v_mkt);
    v_prodsuit := v_suit#>>'{product_suitability,state}';
    v_s2 := jsonb_build_object('stage',2,'name','Product suitability & commercial feasibility',
      'outcome', CASE
        WHEN v_prodsuit = 'RESTRICTED_BRANDED_OR_IP' THEN 'EXCLUDED'
        WHEN v_prodsuit IN ('REVIEW_REQUIRED','RESEARCH_REQUIRED') THEN 'PROVISIONAL'
        ELSE 'PASS' END,
      'reason', 'general product suitability = '||coalesce(v_prodsuit,'UNKNOWN'),
      'product_suitability', v_suit->'product_suitability',
      'evidence_gaps', (SELECT coalesce(jsonb_agg(d->>'dimension'),'[]'::jsonb)
                        FROM jsonb_array_elements(v_suit#>'{product_suitability,dimensions}') d
                        WHERE d->>'state' IN ('RESEARCH_REQUIRED')),
      'next_research_action', CASE
        WHEN v_prodsuit='RESTRICTED_BRANDED_OR_IP' THEN 'exclude — branded/IP'
        ELSE 'gather handling/dimensions/fragility/safety evidence where missing' END);
    IF (v_s2->>'outcome')='EXCLUDED' THEN v_excluded := true; ELSE v_furthest := 2; END IF;
    v_stages := v_stages || jsonb_build_array(v_s2);
  END IF;

  IF NOT v_excluded THEN
    -- STAGE 3 — country-specific demand & competition evidence (reuse early-opportunity state)
    v_early := public.fn_stage1_early_opportunity_state(p_tenant, p_product, v_mkt, 336);
    v_estate := v_early->>'early_opportunity_state';
    v_s3 := jsonb_build_object('stage',3,'name','Country-specific demand & competition evidence',
      'outcome', CASE
        WHEN v_estate IN ('QUALIFIED_FOR_SUPPLIER_RESOLUTION','RESEARCH_PRIORITY') THEN 'PASS'
        WHEN v_estate = 'EMERGING' THEN 'PROVISIONAL'
        ELSE 'RESEARCH_REQUIRED' END,
      'reason','early opportunity state = '||coalesce(v_estate,'UNKNOWN')||' (country-isolated, rights-gated)',
      'early_opportunity_state', v_estate,
      'qualifying_family_count', v_early->'qualifying_family_count',
      'present_family_count', v_early->'present_family_count',
      'evidence_gaps', CASE WHEN coalesce((v_early->>'qualifying_family_count')::int,0) < 2
                            THEN jsonb_build_array('independent_qualifying_evidence_families') ELSE jsonb_build_array() END,
      'next_research_action', CASE
        WHEN v_estate IN ('DISCOVERED','EMERGING') THEN 'gather additional independent country demand/competition evidence'
        ELSE 'proceed to identity & supplier assessment' END);
    v_furthest := 3;
    v_stages := v_stages || jsonb_build_array(v_s3);

    -- STAGE 4 — product identity & supplier assessment (reuse supplier state + suitability)
    v_sstate := public.fn_product_supplier_state(p_tenant, p_product, v_mkt);
    v_match := v_sstate->>'state';
    v_s4 := jsonb_build_object('stage',4,'name','Product identity & supplier assessment',
      'outcome', CASE
        WHEN v_match='VERIFIED_SUPPLIER' THEN 'PASS'
        WHEN v_match='POTENTIAL_SUPPLIER_NOT_VERIFIED' THEN 'PROVISIONAL'
        ELSE 'RESEARCH_REQUIRED' END,
      'reason','supplier state = '||coalesce(v_match,'UNKNOWN')||' (suitability separate from verified match)',
      'supplier_match_state', v_match,
      'supplier_suitability', v_suit->'supplier_match',
      'evidence_gaps', CASE WHEN v_match <> 'VERIFIED_SUPPLIER'
                            THEN jsonb_build_array('authoritative_exact_identity','official_supplier_link') ELSE jsonb_build_array() END,
      'next_research_action', CASE
        WHEN v_match='VERIFIED_SUPPLIER' THEN 'proceed to profitability research eligibility'
        ELSE 'resolve authoritative exact product/variant identity + official supplier link' END);
    v_furthest := 4;
    v_stages := v_stages || jsonb_build_array(v_s4);

    -- STAGE 5 — profitability research eligibility (reuse profitability assessment; honest UNKNOWN)
    v_profit := public.fn_product_profitability_assessment(p_tenant, p_product, v_mkt, NULL, NULL, NULL, NULL, false, now());
    v_pstate := coalesce(v_profit->>'profitability_state','PROFITABILITY_UNKNOWN');
    v_s5 := jsonb_build_object('stage',5,'name','Profitability research eligibility',
      'outcome', CASE
        WHEN v_pstate IN ('MEETS_TARGET','STRONG') THEN 'PASS'
        WHEN v_pstate='THIN' THEN 'PROVISIONAL'
        WHEN v_pstate='UNECONOMIC' THEN 'NEGATIVE_EVIDENCE'
        ELSE 'RESEARCH_REQUIRED' END,
      'reason','profitability state = '||v_pstate||' (estimated, pre-commitment; never realized profit)',
      'profitability_state', v_pstate,
      'evidence_gaps', CASE WHEN v_pstate='PROFITABILITY_UNKNOWN'
                            THEN jsonb_build_array('verified_supplier_cost','shipping_landed_cost','observed_local_price') ELSE jsonb_build_array() END,
      'next_research_action', CASE
        WHEN v_pstate='PROFITABILITY_UNKNOWN' THEN 'obtain verified supplier cost + landed/shipping + observed local price'
        WHEN v_pstate='UNECONOMIC' THEN 'reliable negative economics — deprioritise'
        ELSE 'proceed to commercial testing consideration' END);
    v_furthest := 5;
    v_stages := v_stages || jsonb_build_array(v_s5);

    -- STAGE 6 — commercial testing consideration (reuse STORED canonical decision; subordinate to gate)
    SELECT market_decision, market_opportunity_score, evidence_confidence, gate_state
      INTO v_eval FROM public.product_market_evaluations
      WHERE product_id=p_product AND country_code=v_mkt AND (tenant_id=p_tenant OR is_fixture)
      ORDER BY evaluation_ts DESC NULLS LAST LIMIT 1;
    v_has_eval := FOUND;
    v_posture := public.fn_opportunity_research_posture(
      CASE WHEN v_has_eval THEN v_eval.market_opportunity_score ELSE NULL END,
      CASE WHEN v_has_eval THEN v_eval.evidence_confidence ELSE NULL END,
      CASE WHEN v_has_eval THEN coalesce((v_eval.gate_state->>'eligible')::boolean,false) ELSE false END,
      CASE WHEN v_has_eval THEN v_eval.market_decision ELSE NULL END);
    v_s6 := jsonb_build_object('stage',6,'name','Commercial testing consideration',
      'outcome', CASE
        WHEN NOT v_has_eval THEN 'RESEARCH_REQUIRED'
        WHEN coalesce((v_eval.gate_state->>'eligible')::boolean,false) THEN 'PASS'
        ELSE 'PROVISIONAL' END,
      'reason', CASE WHEN v_has_eval
        THEN 'canonical market decision = '||coalesce(v_eval.market_decision,'UNKNOWN')||'; production gate eligible = '||coalesce((v_eval.gate_state->>'eligible')::text,'false')
        ELSE 'no canonical market evaluation stored yet for this country' END,
      'market_decision', CASE WHEN v_has_eval THEN v_eval.market_decision ELSE NULL END,
      'research_posture', v_posture,
      'evidence_gaps', CASE WHEN NOT v_has_eval THEN jsonb_build_array('canonical_market_evaluation') ELSE jsonb_build_array() END,
      'next_research_action', CASE
        WHEN NOT v_has_eval THEN 'run the canonical country evaluation for this product/market'
        WHEN coalesce((v_eval.gate_state->>'eligible')::boolean,false) THEN 'eligible for commercial-test consideration under existing production gate'
        ELSE 'remains a research candidate — production gate not satisfied' END);
    v_furthest := 6;
    v_stages := v_stages || jsonb_build_array(v_s6);
  END IF;

  -- priority signal (cheap; reuse early state if computed, else eligibility)
  v_prio := CASE
    WHEN v_excluded THEN 'EXCLUDED'
    WHEN v_estate IN ('QUALIFIED_FOR_SUPPLIER_RESOLUTION','RESEARCH_PRIORITY') THEN 'HIGH'
    WHEN v_estate='EMERGING' THEN 'MEDIUM'
    ELSE 'LOW' END;

  RETURN jsonb_build_object(
    'contract','pulse_progressive_screen_v1',
    'tenant_scoped', true, 'product_id', p_product, 'country', v_mkt,
    'stages', v_stages,
    'furthest_stage_reached', v_furthest,
    'excluded', v_excluded,
    'priority_signal', v_prio,
    'research_posture', v_posture,
    'cost', jsonb_build_object('external_api_calls',0),
    'invariants', jsonb_build_object(
      'missing_evidence_is_research_not_rejection', true,
      'hard_exclude_only_for_ineligibility', true,
      'country_isolated', true,
      'subordinate_to_production_gates', true,
      'no_product_quota', true,
      'no_manufactured_candidates', true,
      'verified_high_potential_only_via_production_gate', true,
      'unknown_is_never_zero', true),
    'note','Progressive screening composes existing eligibility, early-opportunity, supplier and profitability engines plus the stored canonical decision. It prioritises research effort and never promotes a product to a verified high-potential opportunity outside the existing production gate.');
END; $function$;

COMMIT;
