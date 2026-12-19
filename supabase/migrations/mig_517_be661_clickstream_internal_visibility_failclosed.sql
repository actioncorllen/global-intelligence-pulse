-- mig_517_be661_clickstream_internal_visibility_failclosed
-- Security correction to mig_516. No chargeable calls. Idempotent.
--
-- DEFECT (caught in mig_516 verification): the BEFORE INSERT trigger commerce_signals_visibility
-- (fn_stamp_commerce_visibility) FORCES visibility = 'GLOBAL_SAFE' for any row owned by the global
-- intelligence tenant, and 'TENANT_PRIVATE' otherwise. mig_516's clickstream writer owned rows under
-- the global tenant, so despite passing 'TENANT_PRIVATE' the 50 recovered CLICKSTREAM_DEMAND rows were
-- stamped GLOBAL_SAFE -> readable by subscribers via the commerce_signals_global_read RLS policy.
-- That contradicts "subscriber-facing Clickstream display DISABLED" (fail-closed rights).
--
-- FIX: clickstream demand is INTERNAL founder-only research. Own it under a NON-global FOUNDER tenant so
-- the same trigger stamps TENANT_PRIVATE => readable only by that founder (auth.uid()=user_id) and the
-- service role; never by subscribers (global_read requires the global uid; select_own requires a match).
-- The writer now derives the owner from p_user_id and FAIL-CLOSES if it is null, the global tenant, or a
-- non-founder uid. Nothing else changes (parsing, zero-vs-unknown, 12-month history, dedup, do-not-sum).
--
-- One-time cleanup: delete the 50 GLOBAL_SAFE clickstream rows mig_516 created; they are re-recovered
-- under the founder tenant immediately after this migration (full fidelity, from net._http_response, $0).

-- 1. Remove the mis-scoped (subscriber-readable) clickstream rows.
DELETE FROM public.commerce_signals
 WHERE signal_type='CLICKSTREAM_DEMAND'
   AND user_id = public.fn_global_intelligence_uid();

-- 2. Corrected writer: internal-only owner, fail-closed.
CREATE OR REPLACE FUNCTION public.fn_dataforseo_clickstream_ingest(
  p_user_id uuid, p_market text, p_response jsonb, p_product_keyword_map jsonb, p_dry_run boolean DEFAULT true)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $function$
DECLARE
  v_owner uuid := p_user_id;
  v_items jsonb;
  v_mkt  text := upper(btrim(coalesce(p_market,'')));
  v_results jsonb := '[]'::jsonb;
  v_nsig int := 0;
  v_pid uuid;
  v_kw text; v_item jsonb; v_sv int; v_avail text; v_hist jsonb;
  v_evid jsonb; v_head_kw text; v_head_vol int; v_total int;
  v_obs int; v_zero int; v_unavail int; v_head_hist jsonb;
  v_season jsonb; v_momentum jsonb; v_latest jsonb; v_dedup text; v_conf numeric;
  r_pid record; r_kw record;
BEGIN
  -- Fail-closed: internal-only. A global-tenant owner would be stamped GLOBAL_SAFE (subscriber-visible)
  -- by the commerce_signals_visibility trigger; a non-founder owner is not an internal research tenant.
  IF v_owner IS NULL OR v_owner = public.fn_global_intelligence_uid() OR NOT public.fn_is_founder_uid(v_owner) THEN
    RETURN jsonb_build_object('status','owner_not_permitted','contract','pulse_clickstream_ingest_v2',
      'note','clickstream demand is internal founder-only research; owner must be a non-global founder tenant so visibility is stamped TENANT_PRIVATE (never GLOBAL_SAFE/subscriber-visible)');
  END IF;

  v_items := p_response #> '{tasks,0,result,0,items}';
  IF v_items IS NULL OR jsonb_typeof(v_items) <> 'array' THEN
    RETURN jsonb_build_object('status','no_result','contract','pulse_clickstream_ingest_v2',
      'response_status', p_response->>'status_message'); END IF;
  IF jsonb_typeof(p_product_keyword_map) <> 'array' OR jsonb_array_length(p_product_keyword_map)=0 THEN
    RETURN jsonb_build_object('status','product_keyword_map_required'); END IF;

  FOR r_pid IN
    SELECT DISTINCT nullif(e->>'product_id','')::uuid AS pid
    FROM jsonb_array_elements(p_product_keyword_map) e
    WHERE nullif(e->>'product_id','') IS NOT NULL
  LOOP
    v_pid := r_pid.pid;
    IF NOT EXISTS (SELECT 1 FROM public.commerce_products WHERE id=v_pid) THEN
      v_results := v_results || jsonb_build_array(jsonb_build_object('product_id',v_pid,'status','product_not_found'));
      CONTINUE;
    END IF;

    v_evid := '[]'::jsonb; v_head_kw := NULL; v_head_vol := -1; v_total := 0;
    v_obs := 0; v_zero := 0; v_unavail := 0; v_head_hist := NULL;

    FOR r_kw IN
      SELECT DISTINCT lower(btrim(e->>'keyword')) AS kw
      FROM jsonb_array_elements(p_product_keyword_map) e
      WHERE nullif(e->>'product_id','')::uuid = v_pid AND coalesce(btrim(e->>'keyword'),'') <> ''
    LOOP
      v_kw := r_kw.kw;
      SELECT it INTO v_item FROM jsonb_array_elements(v_items) it
        WHERE lower(btrim(it->>'keyword')) = v_kw LIMIT 1;
      IF v_item IS NULL THEN
        v_avail := 'UNAVAILABLE'; v_sv := NULL; v_hist := '[]'::jsonb; v_unavail := v_unavail + 1;
      ELSIF (v_item->>'search_volume') ~ '^[0-9]+$' THEN
        v_sv := (v_item->>'search_volume')::int;
        v_hist := coalesce(v_item->'monthly_searches','[]'::jsonb);
        IF v_sv = 0 THEN v_avail := 'OBSERVED_ZERO'; v_zero := v_zero + 1;
        ELSE v_avail := 'OBSERVED'; v_obs := v_obs + 1; v_total := v_total + v_sv; END IF;
        IF v_sv > v_head_vol THEN v_head_vol := v_sv; v_head_kw := v_kw; v_head_hist := v_hist; END IF;
      ELSE
        v_avail := 'UNKNOWN'; v_sv := NULL; v_hist := coalesce(v_item->'monthly_searches','[]'::jsonb);
      END IF;
      v_evid := v_evid || jsonb_build_array(jsonb_build_object(
        'keyword', v_kw, 'search_volume', v_sv, 'availability', v_avail,
        'monthly_history', v_hist, 'provenance','PROVIDER_ESTIMATED'));
    END LOOP;

    IF jsonb_array_length(v_evid) = 0 THEN
      v_results := v_results || jsonb_build_array(jsonb_build_object('product_id',v_pid,'status','no_keywords_in_map'));
      CONTINUE;
    END IF;

    v_season   := public.fn_classify_seasonality(coalesce(v_head_hist,'[]'::jsonb));
    v_momentum := public.fn_search_momentum(coalesce(v_head_hist,'[]'::jsonb));
    v_latest := CASE WHEN jsonb_typeof(v_head_hist)='array' AND jsonb_array_length(v_head_hist)>0
                     THEN (v_head_hist->0) - 'search_volume' ELSE NULL END;
    v_conf := least(0.75, 0.35
      + CASE WHEN jsonb_typeof(v_head_hist)='array' AND jsonb_array_length(v_head_hist)>=6 THEN 0.20 ELSE 0 END
      + CASE WHEN v_obs >= 2 THEN 0.20 ELSE 0 END);

    v_dedup := 'clickstream:'||v_pid::text||':'||v_mkt||':clickstream_demand';

    IF NOT p_dry_run THEN
      INSERT INTO public.commerce_signals(
        user_id, product_id, source_run_id, signal_type, value, evidence, provenance, confidence,
        observed_at, source_event_at, dedup_key, visibility)
      VALUES (
        v_owner, v_pid, NULL, 'CLICKSTREAM_DEMAND',
        jsonb_build_object(
          'market', v_mkt, 'source_platform','DATAFORSEO_CLICKSTREAM',
          'endpoint','keywords_data/clickstream_data/bulk_search_volume/live',
          'dimension','CLICKSTREAM_SEARCH_DEMAND',
          'head_keyword', v_head_kw, 'head_search_volume', nullif(v_head_vol,-1),
          'observed_total_volume', v_total,
          'keyword_count', jsonb_array_length(v_evid),
          'observed_count', v_obs, 'observed_zero_count', v_zero, 'unavailable_count', v_unavail,
          'data_latest_period', v_latest,
          'seasonality', v_season, 'search_momentum', v_momentum,
          'claim_safety','independent clickstream panel search demand; provider-ESTIMATED (modelled/panel-derived); DISTINCT dimension -- DO NOT sum with Google-Ads/Amazon search demand or Kalodata social attention; internal founder-only research; subscriber display DISABLED pending upstream-provenance + calibration'),
        v_evid,
        jsonb_build_object(
          'source','DATAFORSEO_CLICKSTREAM',
          'endpoint','keywords_data/clickstream_data/bulk_search_volume/live',
          'derivation','CLICKSTREAM_PANEL_via_DATAFORSEO','volume','ESTIMATED',
          'dimension','CLICKSTREAM_SEARCH_DEMAND','do_not_sum', true,
          'display','DISABLED','rights','analyse_cleared=true; display flags FALSE; upstream provenance + calibration pending (mig_515)',
          'retention','internal_research'),
        v_conf, now(), NULL, v_dedup, 'TENANT_PRIVATE')
      ON CONFLICT (user_id, dedup_key) DO UPDATE SET
        value=excluded.value, evidence=excluded.evidence,
        provenance=coalesce(commerce_signals.provenance,'{}'::jsonb) || excluded.provenance,
        confidence=excluded.confidence, observed_at=now(), updated_at=now();
    END IF;

    v_nsig := v_nsig + 1;
    v_results := v_results || jsonb_build_array(jsonb_build_object(
      'product_id', v_pid, 'status','ok', 'head_keyword', v_head_kw,
      'head_search_volume', nullif(v_head_vol,-1),
      'observed', v_obs, 'observed_zero', v_zero, 'unavailable', v_unavail));
  END LOOP;

  RETURN jsonb_build_object('status','ok','dry_run',p_dry_run,'market',v_mkt,'owner',v_owner,
    'signals', v_nsig, 'results', v_results,
    'contract','pulse_clickstream_ingest_v2',
    'claim_safety','CLICKSTREAM panel search demand; provider-ESTIMATED; distinct dimension (never summed); internal founder-only, TENANT_PRIVATE, subscriber display disabled');
END; $function$;

REVOKE ALL ON FUNCTION public.fn_dataforseo_clickstream_ingest(uuid,text,jsonb,jsonb,boolean) FROM PUBLIC, anon, authenticated;
