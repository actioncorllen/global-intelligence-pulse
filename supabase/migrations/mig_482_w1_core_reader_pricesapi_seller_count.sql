-- mig_482 (Assignment W, W1/W3 completion): connect the canonical PricesAPI observed-seller
-- count through to the customer-facing Product Intelligence reader.
--
-- Context / demonstrated gap:
--   mig_481 extended fn_stage1_commerce_evidence so observed_sellers.provider_observed_distinct
--   now also reflects qualifying PricesAPI observations in product_market_competitors. That live
--   value is already surfaced by fn_stage1_early_opportunity_state (it returns
--   'observed_sellers', ce->'observed_sellers'). The customer core
--   fn_ecommerce_product_intelligence_core ALREADY calls fn_stage1_early_opportunity_state live
--   (into v_early), but it read the observed seller COUNT from the *persisted*
--   product_market_evaluations.evidence snapshot (v_ev), which for the PricesAPI products carries
--   no observed_sellers key at all. Result: the integration did not reach the customer reader.
--
-- Smallest safe correction (reuse-first, no new engine/registry/scoring/saturation/acquisition):
--   Source the observed seller count from the LIVE canonical commerce evidence already computed in
--   v_early, and MERGE conservatively with the persisted snapshot so the DataForSEO / BrightData
--   ingest path (which writes observed_sellers.provider_observed_distinct into
--   product_market_evaluations.evidence) is never regressed:
--     - prefer live when persisted is absent,
--     - keep persisted when live is absent,
--     - when BOTH are present, take the GREATER single-source floor (the established conservative
--       cross-source rule used inside fn_stage1_commerce_evidence: never blindly add across sources).
--   The observed_sellers output object is enriched additively (existing keys count / observation_kind
--   / sources_checked / observed_at retained) with the canonical breakdown and the count source, so
--   the W2 distinctions (commerce-native vs provider-observed, cross-source, merchant identities
--   withheld, 30-day freshness window) reach the reader. Raw merchant identities are never exposed.
--
-- No change to how evidence is persisted, no change to scoring, no change to any other reader.
-- Country + tenant isolation is preserved (v_early is computed for the requested v_mkt/tenant).

CREATE OR REPLACE FUNCTION public.fn_ecommerce_product_intelligence_core(p_tenant uuid, p_product_id uuid, p_market text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_exists boolean;
  v_early jsonb; v_sources jsonb;
  v_ev jsonb; v_eval_ts timestamptz; v_cov numeric;
  v_fams jsonb := '[]'::jsonb; f jsonb;
  v_fam text; v_src_cat text; v_src_state text; v_src_name text; v_state text;
  v_sr record; v_supplier jsonb; v_has_res boolean := false;
  v_adv int; v_sellers int;
  -- mig_482: live/persisted merge for the observed seller count
  v_sellers_live int; v_sellers_persisted int; v_os_live jsonb; v_sellers_src text;
  v_ci jsonb; v_cstate text; v_persisted boolean; v_resolved_at timestamptz; v_der jsonb;
  v_pi jsonb; v_pi_state text;
  -- BE263 rights enforcement
  v_uncleared text[]; v_fams_g jsonb := '[]'::jsonb; g jsonb; v_fsrc text;
  v_adv_gated int; v_adv_kind text;
  -- GPD.06 (mig_362): customer-display gate for analyse-cleared-but-not-display-derived sources
  v_display_pending text[];
BEGIN
  IF p_tenant IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF v_mkt = '' THEN RETURN jsonb_build_object('status','market_required'); END IF;

  SELECT true INTO v_exists FROM public.commerce_products
   WHERE id = p_product_id AND user_id = p_tenant;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','product_not_found_for_tenant'); END IF;

  v_early   := public.fn_stage1_early_opportunity_state(p_tenant, p_product_id, v_mkt);
  v_sources := public.fn_ecommerce_research_source_states(p_tenant, p_product_id, v_mkt);

  SELECT e.evidence, e.evaluation_ts, e.coverage
    INTO v_ev, v_eval_ts, v_cov
    FROM public.product_market_evaluations e
   WHERE e.tenant_id = p_tenant AND e.product_id = p_product_id AND e.country_code = v_mkt
     AND coalesce(e.is_fixture,false) = false
   ORDER BY e.evaluation_ts DESC NULLS LAST, e.created_at DESC LIMIT 1;
  v_ev := coalesce(v_ev, '{}'::jsonb);

  FOR f IN SELECT * FROM jsonb_array_elements(coalesce(v_early->'evidence_families','[]'::jsonb)) LOOP
    v_fam := f->>'family';
    v_src_cat := CASE v_fam
      WHEN 'ADVERTISING_EMERGENCE'   THEN 'ADVERTISING'
      WHEN 'SEARCH_DEMAND'           THEN 'SEARCH_DEMAND'
      WHEN 'COMMUNITY_SOCIAL'        THEN 'COMMUNITY'
      WHEN 'MARKETPLACE_VALIDATION'  THEN 'MARKETPLACE'
      ELSE NULL END;
    v_src_state := (SELECT s->>'state'  FROM jsonb_array_elements(v_sources) s WHERE s->>'evidence_category' = v_src_cat LIMIT 1);
    v_src_name  := (SELECT s->>'source' FROM jsonb_array_elements(v_sources) s WHERE s->>'evidence_category' = v_src_cat LIMIT 1);
    v_state := public.fn_ecommerce_family_state((f->>'present')::boolean, (f->>'qualifying')::boolean, v_src_state);
    v_fams := v_fams || jsonb_build_array(jsonb_build_object(
      'family', v_fam, 'state', v_state,
      'present', coalesce((f->>'present')::boolean, false),
      'qualifying', coalesce((f->>'qualifying')::boolean, false),
      'strength', coalesce(f->'strength','null'::jsonb),
      'rule', f->>'rule',
      'contributes_to_qualification', coalesce((f->>'qualifying')::boolean, false),
      'observed_detail', coalesce(f->'strength','null'::jsonb),
      'source', coalesce(v_src_name, CASE WHEN v_fam='COMMERCE_MOMENTUM' THEN 'COMMERCE' ELSE NULL END),
      'source_state', v_src_state,
      'observed_at', v_eval_ts));
  END LOOP;

  SELECT r.concrete_state, r.concrete_identity AS concrete_identity_j, r.identity_result, r.bound,
         jsonb_array_length(coalesce(r.candidates_considered,'[]'::jsonb)) AS n_cand,
         r.selected_supplier, r.selected_supplier_product_id, r.selected_sku, r.selected_variant,
         r.provenance, r.created_at, r.bound_at
    INTO v_sr
    FROM public.commerce_concrete_supplier_resolution r
   WHERE r.tenant_id = p_tenant AND r.opportunity_product_id = p_product_id AND r.market = v_mkt;
  IF NOT FOUND THEN
    v_supplier := jsonb_build_object('status','NOT_SEARCHED','bound',false);
  ELSE
    v_has_res := true;
    v_supplier := jsonb_build_object(
      'status', v_sr.identity_result, 'concrete_state', v_sr.concrete_state,
      'identity_result', v_sr.identity_result, 'bound', v_sr.bound,
      'candidates_considered', v_sr.n_cand, 'supplier', v_sr.selected_supplier,
      'selected_supplier_product_id', v_sr.selected_supplier_product_id,
      'selected_sku', v_sr.selected_sku, 'selected_variant', v_sr.selected_variant,
      'variant_state', CASE WHEN v_sr.bound AND v_sr.selected_variant IS NULL THEN 'SUPPLIER_VARIANT_RESOLUTION_PENDING'
                            WHEN v_sr.bound THEN 'SUPPLIER_VARIANT_RESOLVED' ELSE NULL END,
      'provenance', v_sr.provenance, 'created_at', v_sr.created_at, 'bound_at', v_sr.bound_at,
      'last_checked', v_sr.created_at);
  END IF;

  IF v_has_res THEN
    v_ci := v_sr.concrete_identity_j; v_cstate := v_sr.concrete_state; v_persisted := true; v_resolved_at := v_sr.created_at;
  ELSE
    v_der := public.fn_derive_concrete_product_identity(p_tenant, p_product_id, v_mkt);
    IF coalesce(v_der->>'ok','false') = 'true' THEN v_ci := v_der->'concrete_identity'; v_cstate := v_der->>'concrete_state';
    ELSE v_ci := NULL; v_cstate := coalesce(v_der->>'concrete_state','NO_CONCRETE_EVIDENCE'); END IF;
    v_persisted := false; v_resolved_at := NULL;
  END IF;
  v_pi_state := CASE
    WHEN v_cstate = 'CONCRETE_RESOLVED' AND v_persisted THEN 'CONCRETE_IDENTITY_RESOLVED'
    WHEN v_cstate = 'CONCRETE_RESOLVED' THEN 'CONCRETE_IDENTITY_AVAILABLE'
    WHEN v_cstate = 'CONCRETE_PRODUCT_AMBIGUOUS' THEN 'CONCRETE_IDENTITY_AMBIGUOUS'
    ELSE 'NO_CONCRETE_IDENTITY' END;
  IF v_pi_state = 'NO_CONCRETE_IDENTITY' THEN v_ci := NULL; END IF;
  v_pi := jsonb_build_object(
    'state', v_pi_state, 'resolution_persisted', v_persisted, 'concrete_state', v_cstate,
    'canonical_identity', v_ci->>'concrete_phrase',
    'label', coalesce(v_ci->>'canonical_name', v_ci->>'concrete_phrase'),
    'canonical_attributes', coalesce(v_ci->'canonical_attributes','[]'::jsonb),
    'attributes', jsonb_build_object(
      'distinguishing', coalesce(v_ci->'distinguishing_attributes','[]'::jsonb),
      'variant', coalesce(v_ci->'variant_attributes','[]'::jsonb),
      'subtype', coalesce(v_ci->'subtype','[]'::jsonb),
      'source_language_tokens', coalesce(v_ci->'source_language_tokens','[]'::jsonb)),
    'confidence', v_ci->>'identity_confidence',
    'identity_fingerprint', v_ci->>'identity_fingerprint',
    'provenance', jsonb_build_object(
      'source', CASE WHEN v_persisted THEN 'stage2_resolution_row' ELSE 'derived_on_read' END,
      'evidence_sources', coalesce(v_ci->'evidence_sources','null'::jsonb)),
    'resolved_at', v_resolved_at,
    'note','Authoritative concrete product identity resolved BEFORE supplier search. state=CONCRETE_IDENTITY_RESOLVED only when a durable Stage-2 resolution row exists with concrete_state=CONCRETE_RESOLVED; never inferred from the fact that a supplier search occurred. Distinct from the listing supplier-link identity badge.');

  v_adv     := nullif(v_ev->'advertising_activity'->>'observed_advertisers','')::int;

  -- mig_482: observed seller count = conservative merge of the LIVE canonical commerce evidence
  -- (v_early -> fn_stage1_commerce_evidence, now PricesAPI-integrated) with the persisted snapshot.
  v_os_live           := v_early->'observed_sellers';
  v_sellers_live      := nullif(v_os_live->>'provider_observed_distinct','')::int;
  v_sellers_persisted := nullif(v_ev->'observed_sellers'->>'provider_observed_distinct','')::int;
  IF v_sellers_live IS NOT NULL AND v_sellers_persisted IS NOT NULL THEN
    v_sellers    := greatest(v_sellers_live, v_sellers_persisted);
    v_sellers_src := 'LIVE_AND_PERSISTED_GREATEST';
  ELSIF v_sellers_live IS NOT NULL THEN
    v_sellers    := v_sellers_live;
    v_sellers_src := 'LIVE_COMMERCE_EVIDENCE';
  ELSIF v_sellers_persisted IS NOT NULL THEN
    v_sellers    := v_sellers_persisted;
    v_sellers_src := 'PERSISTED_EVALUATION';
  ELSE
    v_sellers    := NULL;
    v_sellers_src := 'NONE';
  END IF;

  -- BE263 rights-enforcement post-pass: gate evidence families + derived counts from sources
  -- that lack analyse_cleared. Retain for audit; exclude from customer-facing analysis/display.
  SELECT array_agg(upper(source_provider)) INTO v_uncleared
    FROM public.catalogue_source_rights WHERE analyse_cleared = false;
  -- mig_362: a source cleared to ANALYSE but NOT to display derived results (display_derived_cleared=false,
  -- e.g. DATAFORSEO pending the GPD.01 decision) is retained + used internally but WITHHELD from customer display.
  SELECT array_agg(upper(source_provider)) INTO v_display_pending
    FROM public.catalogue_source_rights WHERE analyse_cleared = true AND coalesce(display_derived_cleared,false) = false;
  FOR g IN SELECT * FROM jsonb_array_elements(v_fams) LOOP
    v_fsrc := upper(coalesce(g->>'source',''));
    IF v_fsrc <> '' AND v_uncleared IS NOT NULL AND v_fsrc = ANY(v_uncleared) THEN
      g := jsonb_set(g,'{state}', to_jsonb('NOT_AUTHORISED'::text));
      g := jsonb_set(g,'{qualifying}', 'false'::jsonb);
      g := jsonb_set(g,'{contributes_to_qualification}', 'false'::jsonb);
      g := jsonb_set(g,'{strength}', 'null'::jsonb);
      g := jsonb_set(g,'{observed_detail}', 'null'::jsonb);
      g := jsonb_set(g,'{rights_note}', to_jsonb('source analyse_cleared=false; retained for audit, excluded from customer-facing analysis/display'::text));
    ELSIF v_fsrc <> '' AND v_display_pending IS NOT NULL AND v_fsrc = ANY(v_display_pending) THEN
      g := jsonb_set(g,'{state}', to_jsonb('DISPLAY_PENDING_RIGHTS'::text));
      g := jsonb_set(g,'{qualifying}', 'false'::jsonb);
      g := jsonb_set(g,'{contributes_to_qualification}', 'false'::jsonb);
      g := jsonb_set(g,'{strength}', 'null'::jsonb);
      g := jsonb_set(g,'{observed_detail}', 'null'::jsonb);
      g := jsonb_set(g,'{rights_note}', to_jsonb('source analyse-cleared for internal analysis only; customer display of derived results pending rights clearance (display_derived_cleared=false; GPD.01)'::text));
    END IF;
    v_fams_g := v_fams_g || jsonb_build_array(g);
  END LOOP;
  IF v_uncleared IS NOT NULL AND 'META_AD_LIBRARY' = ANY(v_uncleared) THEN
    v_adv_gated := NULL; v_adv_kind := 'NOT_AUTHORISED';
  ELSE
    v_adv_gated := v_adv; v_adv_kind := CASE WHEN v_adv IS NOT NULL THEN 'OBSERVED' ELSE 'UNKNOWN' END;
  END IF;

  RETURN jsonb_build_object(
    'status','ok', 'product_id', p_product_id, 'market', v_mkt,
    'lifecycle', jsonb_build_object(
      'early_opportunity_state', v_early->>'early_opportunity_state',
      'qualifying_family_count', coalesce((v_early->>'qualifying_family_count')::int,0),
      'present_family_count', coalesce((v_early->>'present_family_count')::int,0),
      'stage1_supplier_resolution_qualified', coalesce((v_early->'qualification'->>'stage1_opportunity_qualified')::boolean,false),
      'commercially_validated', coalesce((v_early->'qualification'->>'commercially_validated')::boolean,false),
      'disqualifiers', v_early->'qualification'->'disqualifiers'),
    'product_identity', v_pi,
    'evidence_families', v_fams_g,
    'supplier_resolution', v_supplier,
    'observed_counts', jsonb_build_object(
      'observed_advertisers', jsonb_build_object('count', v_adv_gated,
        'observation_kind', v_adv_kind,
        'sources_checked', jsonb_build_array('META_AD_LIBRARY'), 'observed_at', v_eval_ts),
      'observed_sellers', jsonb_build_object('count', v_sellers,
        'observation_kind', CASE WHEN v_sellers IS NOT NULL THEN 'OBSERVED' ELSE 'UNKNOWN' END,
        'sources_checked', jsonb_build_array('PROVIDER_OBSERVED'), 'observed_at', v_eval_ts,
        -- mig_482 additive breakdown: canonical seller evidence, merchant identities never exposed
        'count_source', v_sellers_src,
        'merchant_identities_withheld', true,
        'persisted_provider_observed_distinct', v_sellers_persisted,
        'live_commerce_evidence', CASE WHEN v_os_live IS NOT NULL THEN jsonb_build_object(
          'provider_observed_distinct', v_sellers_live,
          'commerce_native_distinct', v_os_live->'commerce_native_distinct',
          'pricesapi_observed_distinct', v_os_live->'pricesapi_observed_distinct',
          'observed_by_source', v_os_live->'observed_by_source',
          'cross_source', v_os_live->'cross_source',
          'freshness_window_days', v_os_live->'freshness_window_days',
          'low_competition_signal', v_os_live->'low_competition_signal') ELSE NULL END,
        'note','Observed seller COUNT only (aggregate attributable provider-observed sellers); raw merchant identities are never exposed to subscribers. Cross-source counts are merged conservatively (greater single-source floor; never blindly added). A low count is NOT evidence of low saturation when coverage is inadequate.')),
    'rights_enforcement', jsonb_build_object(
      'policy','retain_distinct_from_analyse_display',
      'uncleared_sources', coalesce(to_jsonb(v_uncleared), '[]'::jsonb),
      'display_pending_sources', coalesce(to_jsonb(v_display_pending), '[]'::jsonb),
      'note','Evidence families and derived counts from sources without analyse_cleared are presented as NOT_AUTHORISED. Families from sources cleared to analyse but not to display derived results (display_derived_cleared=false, e.g. DataForSEO pending GPD.01) are presented as DISPLAY_PENDING_RIGHTS: retained and used for internal analysis, withheld from customer-facing display. A successful prior API response does not establish permission for commercial display.'),
    'early_opportunity', jsonb_build_object('state', v_early->>'early_opportunity_state', 'source_contract', v_early->>'contract'),
    'freshness', jsonb_build_object('evaluation_ts', v_eval_ts, 'freshness_hours', 336,
      'stale', (v_eval_ts IS NOT NULL AND v_eval_ts < now() - interval '336 hours')),
    'observed_counts_note','Observed across checked sources only; NOT an exhaustive country total.',
    'contract','pulse_ecommerce_product_intelligence_v2');
END;
$function$;
