-- mig_453 — AWD.01 Final Activation Readiness §2: harden the DataForSEO auto-ingest reaper so FAILED
-- ingestion recovers WITHOUT repeating a paid provider call, and a single poison row cannot roll back the
-- whole batch. CREATE OR REPLACE only (fn_dataforseo_search_volume_reap from mig_451); no schema/table change.
--
-- WHY: mig_451's reaper ran the whole drain in one transaction. A throw inside the EXISTING
-- fn_dataforseo_search_volume_ingest (rare — it is defensively coded to return status strings, but a cast
-- error is possible) would abort the transaction, rolling back rows already marked INGESTED in the same run
-- and leaving the throwing row DISPATCHED to throw again forever. This wraps each row in its own exception
-- block: a transient ingest error keeps the row DISPATCHED (so the NEXT drain re-ingests from the response
-- STILL held in net._http_response — a free re-read, NO new provider call) and only after an attempt cap is
-- it marked FAILED for investigation. Good rows in the same batch always commit. No behavior change on the
-- success / edge-error / no-map / replay paths. Idempotency, country isolation, map attribution unchanged.

create or replace function public.fn_dataforseo_search_volume_reap(p_max int default 50)
returns jsonb
language plpgsql
security definer
set search_path = public
as $fn$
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

    -- Per-row isolation: an ingest-side exception marks THIS row for a free retry (response stays in
    -- net._http_response) without rolling back other rows or re-paying the provider.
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
          v_ing := public.fn_dataforseo_search_volume_ingest(q.user_id, q.market, v_payload, v_map, false);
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
      -- Ingest-side error: keep DISPATCHED for a free retry from the stored response; cap attempts so a
      -- genuine poison row is eventually parked as FAILED for investigation (no provider re-call either way).
      update public.dataforseo_execute_ingest_queue
         set status = case when attempts + 1 >= 5 then 'FAILED' else 'DISPATCHED' end,
             attempts = attempts + 1, http_status = r.status_code, provider_status_code = v_prov,
             updated_at = now(),
             last_error = left('ingest_error (retryable from stored response, no re-paid call): ' || coalesce(sqlerrm,'unknown'), 500)
       where net_request_id = q.net_request_id;
      if q.attempts + 1 >= 5 then v_failed := v_failed + 1; else v_retry := v_retry + 1; end if;
    end;
  end loop;

  return jsonb_build_object('ok',true,'contract','pulse_dataforseo_auto_ingest_reaper_v2_perrow',
    'seen',v_seen,'ingested',v_ingested,'failed',v_failed,'waiting',v_waiting,
    'no_response',v_noresp,'skipped',v_skipped,'ingest_retry',v_retry);
end
$fn$;

revoke all on function public.fn_dataforseo_search_volume_reap(int) from public;
revoke all on function public.fn_dataforseo_search_volume_reap(int) from anon;
revoke all on function public.fn_dataforseo_search_volume_reap(int) from authenticated;
grant execute on function public.fn_dataforseo_search_volume_reap(int) to service_role;
