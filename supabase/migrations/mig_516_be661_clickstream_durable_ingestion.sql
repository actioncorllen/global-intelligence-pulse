-- mig_516_be661_clickstream_durable_ingestion
-- Clickstream persistence fix (post-pilot technical closeout). No chargeable calls. Idempotent.
--
-- DEFECT (demonstrated by the 2026-12-16 + 2026-12-19 pilots): CLICKSTREAM_BULK_SEARCH_VOLUME /live
-- results were dispatched but never persisted -- they land only in net._http_response (pg_net), which
-- prunes within hours, so every paid clickstream call's evidence was lost.
--
-- FIX (reuse-first, no parallel system): persist clickstream demand into the EXISTING demand-evidence
-- store, public.commerce_signals, exactly as SEARCH_DEMAND does -- but under a DISTINCT signal_type
-- ('CLICKSTREAM_DEMAND') and a distinct dedup_key prefix ('clickstream:') so the two demand dimensions
-- are never conflated or summed, and the Google-Ads SEARCH_DEMAND consumers never pick up clickstream.
--   1. fn_dataforseo_clickstream_ingest  -- new writer (parses tasks[0].result[0].items[])
--   2. fn_dataforseo_search_volume_reap  -- CREATE OR REPLACE: route clickstream ops to (1); SV_LIVE unchanged
--   3. fn_dataforseo_execute_dispatch    -- CREATE OR REPLACE: also enqueue clickstream ops for auto-ingest
--
-- RIGHTS / SECURITY (unchanged, fail-closed):
--   * visibility='TENANT_PRIVATE' on the GLOBAL tenant => readable ONLY by service role (not GLOBAL_SAFE,
--     so commerce_signals_global_read does not expose it; not auth.uid()=user_id for any subscriber).
--     Subscriber-facing clickstream display stays DISABLED.
--   * provenance labels volume ESTIMATED (panel-derived), dimension CLICKSTREAM_SEARCH_DEMAND, do_not_sum=true,
--     display=DISABLED, and preserves the upstream-provenance + calibration caveats (mig_515).
--   * NO restricted Google-derived pathway is touched; the Google SEARCH_DEMAND writer is unchanged.
--   * Canonical opportunity scoring / promotion gates are NOT modified (no consumer reads CLICKSTREAM_DEMAND).
--
-- ZERO vs UNKNOWN: an item present with search_volume 0 => OBSERVED_ZERO; a map keyword absent from the
-- provider response => UNAVAILABLE; a present item with non-numeric volume => UNKNOWN. Never fabricated.
-- IDEMPOTENCY: UNIQUE(user_id, dedup_key) + ON CONFLICT DO UPDATE => re-ingest updates in place, no dupes.

-- ---------------------------------------------------------------------------
-- 1. New clickstream writer
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_dataforseo_clickstream_ingest(
  p_user_id uuid, p_market text, p_response jsonb, p_product_keyword_map jsonb, p_dry_run boolean DEFAULT true)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $function$
DECLARE
  v_gid uuid := public.fn_global_intelligence_uid();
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
  v_items := p_response #> '{tasks,0,result,0,items}';
  IF v_items IS NULL OR jsonb_typeof(v_items) <> 'array' THEN
    RETURN jsonb_build_object('status','no_result','contract','pulse_clickstream_ingest_v1',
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
        v_gid, v_pid, NULL, 'CLICKSTREAM_DEMAND',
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
          'claim_safety','independent clickstream panel search demand; provider-ESTIMATED (modelled/panel-derived); DISTINCT dimension -- DO NOT sum with Google-Ads/Amazon search demand or Kalodata social attention; internal research only; subscriber display DISABLED pending upstream-provenance + calibration'),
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

  RETURN jsonb_build_object('status','ok','dry_run',p_dry_run,'market',v_mkt,
    'signals', v_nsig, 'results', v_results,
    'contract','pulse_clickstream_ingest_v1',
    'claim_safety','CLICKSTREAM panel search demand; provider-ESTIMATED; distinct dimension (never summed); internal-only, subscriber display disabled');
END; $function$;

REVOKE ALL ON FUNCTION public.fn_dataforseo_clickstream_ingest(uuid,text,jsonb,jsonb,boolean) FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Reaper: route clickstream ops to the new writer (SEARCH_VOLUME_LIVE unchanged)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_dataforseo_search_volume_reap(p_max integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  q record; r record; v_body jsonb; v_payload jsonb; v_prov int; v_ing jsonb; v_map jsonb;
  v_seen int:=0; v_ingested int:=0; v_failed int:=0; v_waiting int:=0; v_noresp int:=0; v_skipped int:=0; v_retry int:=0;
begin
  for q in
    select * from public.dataforseo_execute_ingest_queue
     where status = 'DISPATCHED'
     order by created_at
     limit greatest(1, coalesce(p_max,50))
     for update skip locked
  loop
    v_seen := v_seen + 1;
    select id, status_code, content, timed_out, error_msg, created
      into r from net._http_response where id = q.net_request_id;

    if not found then
      if q.created_at < now() - interval '20 minutes' then
        update public.dataforseo_execute_ingest_queue
           set status='NO_RESPONSE', attempts=attempts+1, updated_at=now(),
               last_error='no net._http_response for net_request_id (not yet returned, or pg_net TTL-expired) — re-dispatch to recover'
         where net_request_id=q.net_request_id;
        v_noresp := v_noresp + 1;
      else
        update public.dataforseo_execute_ingest_queue set attempts=attempts+1, updated_at=now()
         where net_request_id=q.net_request_id;
        v_waiting := v_waiting + 1;
      end if;
      continue;
    end if;

    begin v_body := nullif(r.content,'')::jsonb; exception when others then v_body := null; end;
    v_prov := case when v_body ? 'provider_status_code' and (v_body->>'provider_status_code') ~ '^[0-9]+$'
                   then (v_body->>'provider_status_code')::int else null end;

    begin
      if coalesce(r.status_code,0) = 200 and v_body is not null and (v_body->>'ok') = 'true' then
        v_payload := v_body->'result';
        v_map := q.product_keyword_map;
        if v_payload is null or jsonb_typeof(v_payload #> '{tasks,0,result}') <> 'array' then
          update public.dataforseo_execute_ingest_queue
             set status='SKIPPED', http_status=r.status_code, provider_status_code=v_prov,
                 attempts=attempts+1, updated_at=now(),
                 last_error='edge ok but no ingestable DataForSEO result (idempotent replay or empty tasks)'
           where net_request_id=q.net_request_id;
          v_skipped := v_skipped + 1;
        elsif jsonb_typeof(v_map) <> 'array' or jsonb_array_length(v_map) = 0 then
          update public.dataforseo_execute_ingest_queue
             set status='SKIPPED', http_status=r.status_code, provider_status_code=v_prov,
                 attempts=attempts+1, updated_at=now(),
                 last_error='provider OK but no product_keyword_map supplied; demand not attributable to a product'
           where net_request_id=q.net_request_id;
          v_skipped := v_skipped + 1;
        else
          if q.operation_code in ('CLICKSTREAM_BULK_SEARCH_VOLUME','CLICKSTREAM_GLOBAL_SEARCH_VOLUME') then
            v_ing := public.fn_dataforseo_clickstream_ingest(q.user_id, q.market, v_payload, v_map, false);
          else
            v_ing := public.fn_dataforseo_search_volume_ingest(q.user_id, q.market, v_payload, v_map, false);
          end if;
          update public.dataforseo_execute_ingest_queue
             set status='INGESTED', http_status=r.status_code, provider_status_code=v_prov,
                 ingest_result=v_ing, attempts=attempts+1, updated_at=now(), ingested_at=now(), last_error=null
           where net_request_id=q.net_request_id;
          v_ingested := v_ingested + 1;
        end if;
      else
        update public.dataforseo_execute_ingest_queue
           set status='FAILED', http_status=r.status_code, provider_status_code=v_prov,
               attempts=attempts+1, updated_at=now(),
               last_error=left(coalesce(r.error_msg, v_body->>'reason', v_body->>'status_message', r.content, 'unknown provider/edge error'),500)
         where net_request_id=q.net_request_id;
        v_failed := v_failed + 1;
      end if;
    exception when others then
      update public.dataforseo_execute_ingest_queue
         set status = case when attempts + 1 >= 5 then 'FAILED' else 'DISPATCHED' end,
             attempts = attempts + 1, http_status = r.status_code, provider_status_code = v_prov,
             updated_at = now(),
             last_error = left('ingest_error (retryable from stored response, no re-paid call): ' || coalesce(sqlerrm,'unknown'), 500)
       where net_request_id = q.net_request_id;
      if q.attempts + 1 >= 5 then v_failed := v_failed + 1; else v_retry := v_retry + 1; end if;
    end;
  end loop;

  return jsonb_build_object('ok',true,'contract','pulse_dataforseo_auto_ingest_reaper_v3_clickstream',
    'seen',v_seen,'ingested',v_ingested,'failed',v_failed,'waiting',v_waiting,
    'no_response',v_noresp,'skipped',v_skipped,'ingest_retry',v_retry);
end
$function$;

-- ---------------------------------------------------------------------------
-- 3. Dispatcher: also enqueue clickstream ops so future calls auto-persist (additive; gates unchanged)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_dataforseo_execute_dispatch(p_user_id uuid, p_market text, p_operation text, p_keyword text, p_payload jsonb, p_product_keyword_map jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_base text; v_token text; v_req bigint; v_idem text; v_op text; v_mkt text; v_map jsonb;
begin
  if not public.fn_is_founder_uid(p_user_id) then
    raise exception 'founder_only' using errcode = '42501';
  end if;

  begin perform public.fn_dataforseo_search_volume_reap(50); exception when others then null; end;

  v_op := upper(btrim(coalesce(p_operation, '')));
  if v_op not in ('SEARCH_VOLUME','SEARCH_VOLUME_LIVE','AMAZON_BULK_SEARCH_VOLUME','CLICKSTREAM_BULK_SEARCH_VOLUME',
                  'AMAZON_MERCHANT_PRODUCTS','AMAZON_MERCHANT_SELLERS') then
    raise exception 'operation_not_allowed: %', v_op using errcode = '22023';
  end if;
  v_mkt := upper(btrim(coalesce(p_market, '')));
  if v_mkt !~ '^[A-Z]{2}$' then
    raise exception 'market_invalid: %', v_mkt using errcode = '22023';
  end if;

  select url into v_base from public.server_integration_config where key = 'edge_gateway';
  if v_base is null or btrim(v_base) = '' then
    raise exception 'edge_gateway_unconfigured' using errcode = '22023';
  end if;

  select decrypted_secret into v_token
    from vault.decrypted_secrets
   where name = 'dataforseo_executor_token';
  if v_token is null or btrim(v_token) = '' then
    return jsonb_build_object(
      'ok', false, 'reason', 'executor_binding_unconfigured',
      'note', 'Founder action required: store the DATAFORSEO_EXECUTOR_TOKEN value as a Vault secret named ''dataforseo_executor_token''. No provider call was made; the edge budget authoriser remains the chokepoint.');
  end if;

  v_idem := 'p5-' || lower(v_mkt) || '-'
         || left(regexp_replace(lower(coalesce(p_keyword, 'kw')), '[^a-z0-9]+', '-', 'g'), 40)
         || '-' || to_char(now(), 'YYYYMMDDHH24MISS');

  select net.http_post(
    url := rtrim(v_base, '/') || '/functions/v1/dataforseo-execute',
    body := jsonb_build_object(
      'operation', v_op, 'market', v_mkt, 'idempotency_key', v_idem,
      'keyword', p_keyword, 'payload', p_payload),
    params := '{}'::jsonb,
    headers := jsonb_build_object('content-type', 'application/json', 'x-executor-token', v_token),
    timeout_milliseconds := 50000
  ) into v_req;

  v_map := case when jsonb_typeof(p_product_keyword_map)='array' then p_product_keyword_map else '[]'::jsonb end;
  if v_op in ('SEARCH_VOLUME_LIVE','CLICKSTREAM_BULK_SEARCH_VOLUME','CLICKSTREAM_GLOBAL_SEARCH_VOLUME') then
    insert into public.dataforseo_execute_ingest_queue
      (net_request_id, idempotency_key, user_id, market, operation_code, product_keyword_map)
    values (v_req, v_idem, p_user_id, v_mkt, v_op, v_map)
    on conflict (net_request_id) do nothing;
  end if;

  return jsonb_build_object(
    'ok', true, 'net_request_id', v_req, 'operation', v_op, 'market', v_mkt, 'idempotency_key', v_idem,
    'auto_ingest', (v_op in ('SEARCH_VOLUME_LIVE','CLICKSTREAM_BULK_SEARCH_VOLUME','CLICKSTREAM_GLOBAL_SEARCH_VOLUME')),
    'product_keyword_map_count', jsonb_array_length(v_map),
    'contract', 'pulse_dataforseo_execute_dispatch_v6_vault_autoingest_clickstream',
    'note', 'Governed server-side dispatch; token in Vault (never exposed). Edge enforces budget + keyword/depth cap + cost reconciliation. SEARCH_VOLUME_LIVE and CLICKSTREAM_BULK/GLOBAL_SEARCH_VOLUME are enqueued for durable auto-ingest when a product_keyword_map is supplied (clickstream -> fn_dataforseo_clickstream_ingest, distinct CLICKSTREAM_DEMAND dimension, internal-only). Amazon Merchant (products/sellers) + Amazon Bulk SV still dispatched but NOT auto-ingested (result in net._http_response, internal).');
end
$function$;
