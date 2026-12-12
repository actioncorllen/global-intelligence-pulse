-- mig_451 — AWD.01 §A.1: AUTOMATIC persistence of authorized DataForSEO search-volume acquisitions.
-- NUMBERING NOTE (reconciled in AWD.01 Final Activation Readiness): this file was first authored as
-- mig_447_dataforseo_auto_ingest.sql, which COLLIDED with the pre-existing mig_447_awd_identity_class.sql.
-- The repo file is renumbered to 451 (next free after the 450 high-water mark) to remove the duplicate FILE
-- number. It was applied to production via the Supabase MCP under the migration NAME "mig_447_dataforseo_auto_ingest"
-- (timestamp-versioned in supabase_migrations.schema_migrations; the identity-class migrations were applied under
-- distinct names awd01_identity_class / awd01_identity_class_wrapper_wire, so there is NO deployment-history
-- name conflict). Content is unchanged from what was applied.
--
-- PROBLEM (observed in the 2026-12-12 $0.45 acquisition): the governed dispatcher fires the edge call
-- asynchronously via net.http_post and returns only a net_request_id. The DataForSEO demand response lands
-- in net._http_response, but NOTHING linked that async response to the product->keyword map, so an operator
-- had to run fn_dataforseo_search_volume_ingest by hand. (mig_446's dispatcher note "ingested by the edge
-- path" was aspirational — the edge sets dataforseo_merchant_dispatch.status='INGESTED' via record_cost but
-- never calls fn_dataforseo_search_volume_ingest, and could not: it runs under GLOBAL_TENANT with no map.)
--
-- FIX (reuse-first; NO new ingestion logic, NO new budget system, NO provider pathway):
--   1) a lightweight queue linking each dispatch's net_request_id -> its product_keyword_map + context;
--   2) a reaper that, for each COMPLETED net response, runs the EXISTING fn_dataforseo_search_volume_ingest
--      (dry_run=false) so ALL claim-safety is inherited unchanged:
--         - null/absent search_volume -> NULL (UNKNOWN), never 0  [A.4]
--         - demand_basis PRODUCT / PRODUCT_NO_VOLUME / CATEGORY_ONLY; category demand x0.35 and explicitly
--           "NOT product-specific monthly searches ... NOT sales/orders/revenue/conversion"  [A.4]
--         - Google-Ads competition stored as advertiser_competition / competition_index_avg, never as
--           seller saturation or product-specific ad competition  [A.3]
--   3) the drain runs on the EXISTING pg_cron scheduler every 5 min AND opportunistically at the start of the
--      next dispatch. The reaper reads net._http_response and persists ALREADY-PAID responses only — it NEVER
--      calls a provider and spends nothing (not a recurring spending commitment).
--
-- Preserves: atomic cost controls (edge remains the sole chokepoint; this touches no budget), idempotency
-- (queue keyed by net_request_id; ingest upserts on (user_id,dedup_key); FOR UPDATE SKIP LOCKED),
-- country isolation (market carried per row -> ingest dedup_key includes market), product->keyword mapping
-- (stored per row), tenant security (queue RLS-enabled no-policy; reaper/dispatcher SECURITY DEFINER only).
-- FAILED / NO_RESPONSE rows retain last_error for recovery (re-dispatch re-enters the gate; no silent respend).

-- 1) QUEUE -----------------------------------------------------------------------------------------------
create table if not exists public.dataforseo_execute_ingest_queue (
  net_request_id       bigint primary key,
  idempotency_key      text not null,
  user_id              uuid not null,
  market               text not null,
  operation_code       text not null,
  product_keyword_map  jsonb not null default '[]'::jsonb,
  status               text not null default 'DISPATCHED',
  attempts             int  not null default 0,
  http_status          int,
  provider_status_code int,
  ingest_result        jsonb,
  last_error           text,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  ingested_at          timestamptz,
  constraint dataforseo_execute_ingest_queue_status_chk
    check (status in ('DISPATCHED','INGESTED','FAILED','NO_RESPONSE','SKIPPED'))
);
create index if not exists idx_dfs_ingest_queue_status
  on public.dataforseo_execute_ingest_queue(status, created_at);

alter table public.dataforseo_execute_ingest_queue enable row level security;
revoke all on public.dataforseo_execute_ingest_queue from public;
revoke all on public.dataforseo_execute_ingest_queue from anon;
revoke all on public.dataforseo_execute_ingest_queue from authenticated;

-- 2) REAPER ----------------------------------------------------------------------------------------------
-- net._http_response.content holds the EDGE wrapper {ok,...,result:<raw DataForSEO response with tasks[]>}.
-- We ingest body->'result' (the raw DataForSEO response the ingest expects), not the wrapper. No spend.
create or replace function public.fn_dataforseo_search_volume_reap(p_max int default 50)
returns jsonb
language plpgsql
security definer
set search_path = public
as $fn$
declare
  q record; r record; v_body jsonb; v_payload jsonb; v_prov int; v_ing jsonb; v_map jsonb;
  v_seen int:=0; v_ingested int:=0; v_failed int:=0; v_waiting int:=0; v_noresp int:=0; v_skipped int:=0;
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
  end loop;

  return jsonb_build_object('ok',true,'contract','pulse_dataforseo_auto_ingest_reaper_v1',
    'seen',v_seen,'ingested',v_ingested,'failed',v_failed,'waiting',v_waiting,
    'no_response',v_noresp,'skipped',v_skipped);
end
$fn$;

revoke all on function public.fn_dataforseo_search_volume_reap(int) from public;
revoke all on function public.fn_dataforseo_search_volume_reap(int) from anon;
revoke all on function public.fn_dataforseo_search_volume_reap(int) from authenticated;
grant execute on function public.fn_dataforseo_search_volume_reap(int) to service_role;

-- 3) DISPATCHER (extend signature; backward compatible via trailing DEFAULT NULL) ------------------------
drop function if exists public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb);

create or replace function public.fn_dataforseo_execute_dispatch(
  p_user_id uuid, p_market text, p_operation text, p_keyword text, p_payload jsonb,
  p_product_keyword_map jsonb default null
) returns jsonb
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_base text; v_token text; v_req bigint; v_idem text; v_op text; v_mkt text; v_map jsonb;
begin
  if not public.fn_is_founder_uid(p_user_id) then
    raise exception 'founder_only' using errcode = '42501';
  end if;

  -- Drain any PRIOR completed dispatches into the existing ingest (no provider call, no spend).
  -- A reaper error must never block a new authorized dispatch.
  begin perform public.fn_dataforseo_search_volume_reap(50); exception when others then null; end;

  v_op := upper(btrim(coalesce(p_operation, '')));
  if v_op not in ('SEARCH_VOLUME','SEARCH_VOLUME_LIVE') then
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
      'note', 'Founder action required: store the DATAFORSEO_EXECUTOR_TOKEN value as a Vault secret named '
           || '''dataforseo_executor_token'' (Supabase Dashboard -> Project Settings -> Vault -> New secret, '
           || 'or select vault.create_secret(''<token>'', ''dataforseo_executor_token'', '
           || '''DataForSEO edge x-executor-token for governed server-side dispatch'')). '
           || 'No provider call was made; the edge budget authoriser remains the chokepoint.');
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

  -- Enqueue for automatic persistence. Only SEARCH_VOLUME_LIVE returns inline results the ingest consumes.
  v_map := case when jsonb_typeof(p_product_keyword_map)='array' then p_product_keyword_map else '[]'::jsonb end;
  if v_op = 'SEARCH_VOLUME_LIVE' then
    insert into public.dataforseo_execute_ingest_queue
      (net_request_id, idempotency_key, user_id, market, operation_code, product_keyword_map)
    values (v_req, v_idem, p_user_id, v_mkt, v_op, v_map)
    on conflict (net_request_id) do nothing;
  end if;

  return jsonb_build_object(
    'ok', true, 'net_request_id', v_req, 'operation', v_op, 'market', v_mkt, 'idempotency_key', v_idem,
    'auto_ingest', (v_op='SEARCH_VOLUME_LIVE'), 'product_keyword_map_count', jsonb_array_length(v_map),
    'contract', 'pulse_dataforseo_execute_dispatch_v3_vault_autoingest',
    'note', 'Governed server-side dispatch to dataforseo-execute; token held in Vault (never exposed). '
         || 'Edge enforces fn_dataforseo_pilot_consume budget + cost reconciliation. '
         || 'SEARCH_VOLUME_LIVE responses are AUTO-INGESTED by fn_dataforseo_search_volume_reap '
         || '(cron dataforseo-ingest-drain every 5 min, and drained at the next dispatch) through the existing '
         || 'fn_dataforseo_search_volume_ingest, using the supplied product_keyword_map. Supply '
         || 'p_product_keyword_map as [{"product_id":"<uuid>","keyword":"<kw>"}] for automatic attribution.');
end
$fn$;

revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb, jsonb) from public;
revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb, jsonb) from anon;
revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb, jsonb) from authenticated;
grant execute on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb, jsonb) to service_role;

-- 4) OBSERVABILITY (recovery/monitoring reuse) ----------------------------------------------------------
create or replace function public.fn_dataforseo_ingest_queue_health()
returns jsonb
language sql
stable
security definer
set search_path = public
as $fn$
  select jsonb_build_object(
    'contract','pulse_dataforseo_ingest_queue_health_v1',
    'by_status', coalesce((select jsonb_object_agg(status, n)
       from (select status, count(*) n from public.dataforseo_execute_ingest_queue group by status) s), '{}'::jsonb),
    'pending', (select count(*) from public.dataforseo_execute_ingest_queue where status='DISPATCHED'),
    'needs_recovery', (select count(*) from public.dataforseo_execute_ingest_queue where status in ('FAILED','NO_RESPONSE')),
    'oldest_pending', (select min(created_at) from public.dataforseo_execute_ingest_queue where status='DISPATCHED'));
$fn$;
revoke all on function public.fn_dataforseo_ingest_queue_health() from public;
revoke all on function public.fn_dataforseo_ingest_queue_health() from anon;
revoke all on function public.fn_dataforseo_ingest_queue_health() from authenticated;
grant execute on function public.fn_dataforseo_ingest_queue_health() to service_role;

-- 5) AUTOMATIC DRAIN via the EXISTING pg_cron scheduler (internal maintenance; reads already-paid responses;
--    NEVER calls a provider; spends nothing). cron.schedule upserts by jobname.
select cron.schedule('dataforseo-ingest-drain', '*/5 * * * *', 'SELECT public.fn_dataforseo_search_volume_reap(50)');
