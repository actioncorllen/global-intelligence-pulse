-- mig_532_be667_ext03_supplier_risk.sql
-- BE667 Package E — EXT.03 Supplier Risk Intelligence (backend, reader-only).
--
-- Reuses the LEAN.04 engine fn_supplier_suitability_assessment (pulse_supplier_suitability_v1) and
-- the concrete supplier resolution row; it does NOT build a parallel supplier intelligence system and
-- does NOT recompute supplier evidence. It REORGANISES the already-produced evidence into an explicit
-- risk taxonomy across 11 dimensions, classifying each as:
--     CONFIRMED_RISK   — evidence positively indicates a risk/restriction
--     INDICATIVE_RISK  — a partial signal suggests possible risk (not confirmed)
--     UNKNOWN          — no evidence (NOT_PROBED / RESEARCH_REQUIRED / NOT_OBSERVABLE)
--     NO_RISK_OBSERVED — evidence present and does not indicate a risk
--
-- Honesty invariants:
--   * Missing supplier evidence is UNKNOWN — never presented as confirmed supplier failure or reliability.
--   * NO unsupported numeric risk probabilities (ordinal classes + evidence states only).
--   * Country- and variant-isolated (scoped to tenant+product+market; exact_variant_verified surfaced).
--   * Reader-only; no canonical scoring/gate change. A commercially attractive product with unresolved
--     supplier risk REMAINS a research candidate and is never auto-promoted to verified acceptance.
--
-- Contracts: pulse_supplier_risk_classify_v1 (pure core), pulse_supplier_risk_intel_v1 (reader)

-- ---------------------------------------------------------------------------
-- Pure risk-classification core (no table access)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_supplier_risk_classify(p_suit jsonb, p_verified_supplier_count integer DEFAULT 0)
RETURNS jsonb
LANGUAGE plpgsql
IMMUTABLE
SET search_path TO ''
AS $fn$
DECLARE
  sm jsonb := coalesce(p_suit->'supplier_match','{}'::jsonb);
  dims jsonb := coalesce(p_suit#>'{product_suitability,dimensions}','[]'::jsonb);
  av jsonb := coalesce(sm->'availability','{}'::jsonb);
  dl jsonb := coalesce(sm->'delivery','{}'::jsonb);
  ec jsonb := coalesce(sm->'economics','{}'::jsonb);
  rl jsonb := coalesce(sm->'reliability','{}'::jsonb);
  d_hw jsonb; d_fr jsonb; d_sr jsonb; d_ip jsonb;
  v_sm_state text := upper(coalesce(sm->>'state',''));
  v_vcount int := greatest(coalesce(p_verified_supplier_count,0),0);
  v_rows jsonb := '[]'::jsonb;
  v_conf text[] := '{}'; v_ind text[] := '{}'; v_unk text[] := '{}'; v_nor text[] := '{}';
  rc text; bs text;
  v_posture text;
BEGIN
  d_hw := (SELECT d FROM jsonb_array_elements(dims) d WHERE d->>'dimension'='handling_weight' LIMIT 1);
  d_fr := (SELECT d FROM jsonb_array_elements(dims) d WHERE d->>'dimension'='fragility_return_risk' LIMIT 1);
  d_sr := (SELECT d FROM jsonb_array_elements(dims) d WHERE d->>'dimension'='safety_regulatory' LIMIT 1);
  d_ip := (SELECT d FROM jsonb_array_elements(dims) d WHERE d->>'dimension'='ip_asset_restriction' LIMIT 1);

  -- 1. exact product & variant identity
  IF coalesce(sm->>'exact_variant_verified','')='true' THEN rc:='NO_RISK_OBSERVED'; bs:='exact variant verified';
  ELSIF v_sm_state <> '' AND v_sm_state <> 'NOT_SEARCHED' AND v_sm_state <> 'NONE' THEN rc:='INDICATIVE_RISK'; bs:='potential supplier present but exact variant not verified';
  ELSE rc:='UNKNOWN'; bs:='no supplier identity resolved'; END IF;
  v_rows := v_rows || jsonb_build_array(jsonb_build_object('dimension','exact_identity_variant','risk_class',rc,'basis',bs));

  -- 2. supplier verification
  IF v_sm_state LIKE '%NOT_VERIFIED%' THEN rc:='INDICATIVE_RISK'; bs:='potential supplier not verified';
  ELSIF v_sm_state LIKE 'VERIFIED%' THEN rc:='NO_RISK_OBSERVED'; bs:='verified supplier match';
  ELSE rc:='UNKNOWN'; bs:='no supplier search / state'; END IF;
  v_rows := v_rows || jsonb_build_array(jsonb_build_object('dimension','supplier_verification','risk_class',rc,'basis',bs,'evidence_sufficiency',sm->>'evidence_sufficiency'));

  -- 3. stock availability
  IF coalesce(av->>'known','')<>'true' THEN rc:='UNKNOWN'; bs:='stock not observed';
  ELSIF upper(coalesce(av->>'stock_state',''))='OUT_OF_STOCK'
        OR (av->>'quantity' IS NOT NULL AND (av->>'quantity')::numeric = 0) THEN rc:='CONFIRMED_RISK'; bs:='observed out of stock';
  ELSIF upper(coalesce(av->>'stock_state',''))='IN_STOCK' AND coalesce(av->>'warehouse_ready','')='true' THEN rc:='NO_RISK_OBSERVED'; bs:='in stock, warehouse-ready';
  ELSIF upper(coalesce(av->>'stock_state',''))='IN_STOCK' THEN rc:='INDICATIVE_RISK'; bs:='stock via factory/secondary inventory only (slower dispatch)';
  ELSE rc:='UNKNOWN'; bs:='stock state indeterminate'; END IF;
  v_rows := v_rows || jsonb_build_array(jsonb_build_object('dimension','stock_availability','risk_class',rc,'basis',bs,'evidence_state',av->>'stock_state'));

  -- 4. delivery feasibility
  IF coalesce(dl->>'known','')<>'true' THEN rc:='UNKNOWN'; bs:='no freight probe (absence is not negative evidence)';
  ELSIF coalesce(dl->>'supported','')='true' THEN rc:='NO_RISK_OBSERVED'; bs:='delivery supported to destination';
  ELSIF coalesce(dl->>'supported','')='false' THEN rc:='CONFIRMED_RISK'; bs:='probed: delivery not supported to destination';
  ELSE rc:='UNKNOWN'; bs:='delivery indeterminate'; END IF;
  v_rows := v_rows || jsonb_build_array(jsonb_build_object('dimension','delivery_feasibility','risk_class',rc,'basis',bs,'evidence_state',dl->>'state'));

  -- 5. shipping cost uncertainty
  IF coalesce(ec->>'present','')='true' THEN rc:='NO_RISK_OBSERVED'; bs:='shipping/landed cost evidence available';
  ELSE rc:='UNKNOWN'; bs:='shipping cost not established (uncertainty present; not a confirmed failure)'; END IF;
  v_rows := v_rows || jsonb_build_array(jsonb_build_object('dimension','shipping_cost_uncertainty','risk_class',rc,'basis',bs));

  -- 6. supplier reliability
  IF coalesce(rl->>'observable','')<>'true' THEN rc:='UNKNOWN'; bs:='reliability not observable from source (NOT converted to failure)';
  ELSIF upper(coalesce(rl->>'state','')) LIKE '%POOR%' OR upper(coalesce(rl->>'state','')) LIKE '%DISPUTE%' THEN rc:='INDICATIVE_RISK'; bs:='observed reliability concern';
  ELSE rc:='NO_RISK_OBSERVED'; bs:='reliability observable, no concern indicated'; END IF;
  v_rows := v_rows || jsonb_build_array(jsonb_build_object('dimension','supplier_reliability','risk_class',rc,'basis',bs,'evidence_state',rl->>'state'));

  -- 7. handling & fragility
  IF coalesce(d_fr->>'indicative','')='true' THEN rc:='INDICATIVE_RISK'; bs:='fragility/return-risk indicated';
  ELSIF upper(coalesce(d_hw->>'handling_class','')) IN ('HEAVY','OVERSIZED','BULKY','FRAGILE') THEN rc:='INDICATIVE_RISK'; bs:='non-standard handling class';
  ELSIF coalesce(d_fr->>'state','')='RESEARCH_REQUIRED' OR d_fr IS NULL THEN rc:='UNKNOWN'; bs:='fragility not established';
  ELSIF coalesce(d_hw->>'known','')='true' AND upper(coalesce(d_hw->>'handling_class',''))='STANDARD' THEN rc:='NO_RISK_OBSERVED'; bs:='standard handling; no fragility signal';
  ELSE rc:='UNKNOWN'; bs:='handling/fragility indeterminate'; END IF;
  v_rows := v_rows || jsonb_build_array(jsonb_build_object('dimension','handling_fragility','risk_class',rc,'basis',bs,'handling_class',d_hw->>'handling_class'));

  -- 8. returns & fulfilment risk
  IF coalesce(av->>'known','')='true' AND coalesce(av->>'warehouse_ready','')='false' THEN rc:='INDICATIVE_RISK'; bs:='no warehouse-ready stock -> slower dispatch / fulfilment risk';
  ELSIF coalesce(d_fr->>'indicative','')='true' THEN rc:='INDICATIVE_RISK'; bs:='elevated return risk indicated';
  ELSIF coalesce(d_fr->>'state','')='RESEARCH_REQUIRED' OR d_fr IS NULL THEN rc:='UNKNOWN'; bs:='returns/fulfilment risk not established';
  ELSIF coalesce(av->>'warehouse_ready','')='true' THEN rc:='NO_RISK_OBSERVED'; bs:='warehouse-ready; no return-risk signal';
  ELSE rc:='UNKNOWN'; bs:='returns/fulfilment indeterminate'; END IF;
  v_rows := v_rows || jsonb_build_array(jsonb_build_object('dimension','returns_fulfilment_risk','risk_class',rc,'basis',bs));

  -- 9. safety & regulatory
  IF upper(coalesce(d_sr->>'state','')) LIKE '%RESTRICT%' OR upper(coalesce(d_sr->>'state','')) LIKE '%FLAG%' THEN rc:='CONFIRMED_RISK'; bs:='observed safety/regulatory restriction';
  ELSIF coalesce(d_sr->>'state','')='RESEARCH_REQUIRED' OR d_sr IS NULL THEN rc:='UNKNOWN'; bs:='safety/regulatory not established (review before commercial testing)';
  ELSIF coalesce(d_sr->>'known','')='true' THEN rc:='NO_RISK_OBSERVED'; bs:='no safety/regulatory restriction observed';
  ELSE rc:='UNKNOWN'; bs:='safety/regulatory indeterminate'; END IF;
  v_rows := v_rows || jsonb_build_array(jsonb_build_object('dimension','safety_regulatory','risk_class',rc,'basis',bs,'evidence_state',d_sr->>'state'));

  -- 10. intellectual property restriction
  IF upper(coalesce(d_ip->>'brand_state','')) LIKE '%BRAND%' OR upper(coalesce(d_ip->>'brand_state','')) LIKE '%IP%' THEN rc:='CONFIRMED_RISK'; bs:='branded / IP-restricted identity';
  ELSIF d_ip IS NOT NULL AND coalesce(d_ip->>'supplier_asset_reuse_cleared','')='false' THEN rc:='CONFIRMED_RISK'; bs:='supplier assets not licensed for reuse — own creative required';
  ELSIF upper(coalesce(d_ip->>'brand_state',''))='GENERIC_OK' THEN rc:='NO_RISK_OBSERVED'; bs:='generic (non-branded); no IP identity restriction';
  ELSE rc:='UNKNOWN'; bs:='IP status not established'; END IF;
  v_rows := v_rows || jsonb_build_array(jsonb_build_object('dimension','ip_restriction','risk_class',rc,'basis',bs,'brand_state',d_ip->>'brand_state','supplier_asset_reuse_cleared',d_ip->'supplier_asset_reuse_cleared'));

  -- 11. single verified supplier dependence
  IF v_vcount = 0 THEN rc:='UNKNOWN'; bs:='no verified supplier resolved';
  ELSIF v_vcount = 1 THEN rc:='INDICATIVE_RISK'; bs:='dependence on a single verified supplier';
  ELSE rc:='NO_RISK_OBSERVED'; bs:='multiple verified suppliers available'; END IF;
  v_rows := v_rows || jsonb_build_array(jsonb_build_object('dimension','single_supplier_dependence','risk_class',rc,'basis',bs,'verified_supplier_count',v_vcount));

  -- tally
  SELECT array_agg(x->>'dimension') FILTER (WHERE x->>'risk_class'='CONFIRMED_RISK'),
         array_agg(x->>'dimension') FILTER (WHERE x->>'risk_class'='INDICATIVE_RISK'),
         array_agg(x->>'dimension') FILTER (WHERE x->>'risk_class'='UNKNOWN'),
         array_agg(x->>'dimension') FILTER (WHERE x->>'risk_class'='NO_RISK_OBSERVED')
    INTO v_conf, v_ind, v_unk, v_nor
  FROM jsonb_array_elements(v_rows) x;
  v_conf := coalesce(v_conf,'{}'); v_ind := coalesce(v_ind,'{}'); v_unk := coalesce(v_unk,'{}'); v_nor := coalesce(v_nor,'{}');

  v_posture := CASE
    WHEN array_length(v_conf,1) > 0 THEN 'CONFIRMED_RISKS_PRESENT'
    WHEN array_length(v_ind,1) > 0 THEN 'INDICATIVE_RISKS_PRESENT'
    WHEN array_length(v_unk,1) > 0 THEN 'SUPPLIER_RISK_RESEARCH_REQUIRED'
    ELSE 'NO_MATERIAL_RISK_OBSERVED' END;

  RETURN jsonb_build_object(
    'contract','pulse_supplier_risk_classify_v1',
    'supplier_risk_posture', v_posture,
    'dimensions', v_rows,
    'confirmed_risks', to_jsonb(v_conf),
    'indicative_risks', to_jsonb(v_ind),
    'unknown', to_jsonb(v_unk),
    'no_risk_observed', to_jsonb(v_nor),
    'counts', jsonb_build_object(
      'confirmed', coalesce(array_length(v_conf,1),0),
      'indicative', coalesce(array_length(v_ind,1),0),
      'unknown', coalesce(array_length(v_unk,1),0),
      'no_risk_observed', coalesce(array_length(v_nor,1),0)),
    'invariants', jsonb_build_object(
      'missing_evidence_is_unknown_not_failure', true,
      'no_numeric_probabilities', true,
      'ordinal_classes_only', true,
      'separates_confirmed_indicative_unknown', true)
  );
END;
$fn$;

COMMENT ON FUNCTION public.fn_supplier_risk_classify(jsonb,integer) IS
  'BE667 EXT.03 pure risk core (pulse_supplier_risk_classify_v1). IMMUTABLE, no table access. Maps '
  'fn_supplier_suitability_assessment evidence into 11 ordinal risk dimensions (CONFIRMED/INDICATIVE/'
  'UNKNOWN/NO_RISK_OBSERVED). Missing evidence -> UNKNOWN (never confirmed failure); no numeric probabilities.';

REVOKE ALL ON FUNCTION public.fn_supplier_risk_classify(jsonb,integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_supplier_risk_classify(jsonb,integer) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Reader (reuses LEAN.04 engine + concrete resolution; service_role only)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_supplier_risk_intelligence(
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
  v_suit jsonb;
  v_core jsonb;
  v_candidates int := 0;
  v_verified int := 0;
  v_exact_variant boolean := false;
  v_sm_state text;
BEGIN
  IF p_tenant IS NULL OR p_product IS NULL OR v_c IS NULL THEN
    RETURN jsonb_build_object('contract','pulse_supplier_risk_intel_v1','status','invalid',
      'reason','missing_tenant_product_or_market');
  END IF;

  -- REUSE LEAN.04 engine (no recompute, no parallel system)
  v_suit := public.fn_supplier_suitability_assessment(p_tenant, p_product, v_c);
  IF v_suit IS NULL OR v_suit->>'contract' IS DISTINCT FROM 'pulse_supplier_suitability_v1' THEN
    RETURN jsonb_build_object('contract','pulse_supplier_risk_intel_v1','status','suitability_unavailable',
      'tenant_id',p_tenant,'product_id',p_product,'market',v_c,'suitability_raw',v_suit);
  END IF;

  -- verified / candidate supplier counts (country-isolated) for single-supplier dependence
  SELECT coalesce(jsonb_array_length(coalesce(r.candidates_considered,'[]'::jsonb)),0),
         CASE WHEN coalesce(r.bound,false) AND r.selected_supplier_product_id IS NOT NULL THEN 1 ELSE 0 END
    INTO v_candidates, v_verified
  FROM public.commerce_concrete_supplier_resolution r
  WHERE r.tenant_id = p_tenant AND r.opportunity_product_id = p_product AND upper(coalesce(r.market,'')) = v_c
  ORDER BY r.created_at DESC NULLS LAST
  LIMIT 1;
  v_candidates := coalesce(v_candidates,0);
  v_verified := coalesce(v_verified,0);

  v_exact_variant := coalesce((v_suit#>>'{supplier_match,exact_variant_verified}')::boolean,false);
  v_sm_state := v_suit#>>'{supplier_match,state}';

  v_core := public.fn_supplier_risk_classify(v_suit, v_verified);

  RETURN jsonb_build_object(
    'contract','pulse_supplier_risk_intel_v1',
    'status','ok',
    'tenant_id', p_tenant,
    'product_id', p_product,
    'market', v_c,
    'reused_engine','fn_supplier_suitability_assessment (pulse_supplier_suitability_v1)',
    'supplier_state', v_sm_state,
    'exact_variant_verified', v_exact_variant,
    'verified_supplier_count', v_verified,
    'candidates_considered', v_candidates,
    'supplier_risk_posture', v_core->'supplier_risk_posture',
    'dimensions', v_core->'dimensions',
    'confirmed_risks', v_core->'confirmed_risks',
    'indicative_risks', v_core->'indicative_risks',
    'unknown', v_core->'unknown',
    'no_risk_observed', v_core->'no_risk_observed',
    'counts', v_core->'counts',
    'integration', jsonb_build_object(
      'remains_research_candidate', true,
      'verified_supplier_acceptance_satisfied',
        ((v_core#>>'{counts,confirmed}')::int = 0 AND (v_core#>>'{counts,unknown}')::int = 0 AND v_verified >= 1),
      'blocks_verified_launch',
        ((v_core#>>'{counts,confirmed}')::int > 0 OR (v_core#>>'{counts,unknown}')::int > 0 OR v_verified = 0),
      'auto_promotion', false,
      'note','An attractive product with unresolved supplier risk stays a research candidate; supplier risk never auto-promotes to verified commercial acceptance and never authorises expenditure.'),
    'invariants', (v_core->'invariants') || jsonb_build_object(
      'country_isolated', true,
      'variant_isolated', true,
      'reuses_lean04_no_parallel_system', true,
      'reader_only_no_scoring_change', true),
    'country_isolated', true,
    'evaluated_at', p_now
  );
END;
$fn$;

COMMENT ON FUNCTION public.fn_supplier_risk_intelligence(uuid,uuid,text,timestamptz) IS
  'BE667 EXT.03 reader (pulse_supplier_risk_intel_v1). Reuses the LEAN.04 fn_supplier_suitability_assessment '
  'engine + concrete resolution row; classifies 11 supplier-risk dimensions as CONFIRMED/INDICATIVE/UNKNOWN/'
  'NO_RISK_OBSERVED (missing evidence -> UNKNOWN, never failure; no numeric probabilities). Country- and '
  'variant-isolated; service_role only; reader-only; attractive+unresolved-risk stays a research candidate.';

REVOKE ALL ON FUNCTION public.fn_supplier_risk_intelligence(uuid,uuid,text,timestamptz) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_supplier_risk_intelligence(uuid,uuid,text,timestamptz) TO service_role;
