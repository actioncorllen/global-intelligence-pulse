-- mig_445 — Package 5: restore GOVERNED, server-side DataForSEO execution without exposing credentials.
-- Applied to prod via Supabase MCP as migration "p5_dataforseo_execute_dispatch_governed" (2026-12-12).
--
-- WHY: the hardened budget-enforcing edge `dataforseo-execute` (mig/BE290) authenticates callers with a
-- standalone x-executor-token (edge secret). Unlike CJ/Kalodata (which the governed broker
-- fn_invoke_provider_broker / fn_cj_execute_dispatch drive via the edge_gateway service key + x-pulse-nonce),
-- DataForSEO had NO governed server-side caller holding that token — so the only way to dispatch was a human
-- sending the token by hand. This adds the missing governed caller, mirroring fn_cj_execute_dispatch, so the
-- founder need not manually dispatch each request. It introduces NO edge change, NO new nonce subsystem, and
-- NO direct-provider pathway: the edge remains the sole chokepoint (it re-runs fn_dataforseo_pilot_consume
-- budget enforcement + cost reconciliation on every call).
--
-- The executor token is held in server-side config (server_integration_config key 'dataforseo_executor'.secret),
-- which only the founder populates (the token is an edge secret the engineering session must not read). Until
-- it is bound, the dispatcher fail-closes with 'executor_binding_unconfigured' and makes no provider call.

create or replace function public.fn_dataforseo_execute_dispatch(
  p_user_id uuid, p_market text, p_operation text, p_keyword text, p_payload jsonb
) returns jsonb
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_base text; v_token text; v_req bigint; v_idem text; v_op text; v_mkt text;
begin
  if not public.fn_is_founder_uid(p_user_id) then
    raise exception 'founder_only' using errcode = '42501';
  end if;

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

  select secret into v_token from public.server_integration_config where key = 'dataforseo_executor';
  if v_token is null or btrim(v_token) = '' then
    return jsonb_build_object(
      'ok', false, 'reason', 'executor_binding_unconfigured',
      'note', 'Founder action required: set server_integration_config.secret for key=''dataforseo_executor'' '
           || 'to the DATAFORSEO_EXECUTOR_TOKEN value so this governed dispatcher can authenticate to the edge. '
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

  return jsonb_build_object(
    'ok', true, 'net_request_id', v_req, 'operation', v_op, 'market', v_mkt, 'idempotency_key', v_idem,
    'contract', 'pulse_dataforseo_execute_dispatch_v1_governed',
    'note', 'Governed server-side dispatch to dataforseo-execute; token held server-side (never exposed). '
         || 'Edge enforces fn_dataforseo_pilot_consume budget + cost reconciliation; '
         || 'SEARCH_VOLUME_LIVE result is ingested by the edge path (fn_dataforseo_search_volume_ingest).');
end
$fn$;

revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb) from public;
revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb) from anon;
revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb) from authenticated;
grant execute on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb) to service_role;

insert into public.server_integration_config(key, url, secret)
select 'dataforseo_executor',
       (select url from public.server_integration_config where key = 'edge_gateway'),
       null
where not exists (select 1 from public.server_integration_config where key = 'dataforseo_executor');
