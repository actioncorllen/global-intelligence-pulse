-- mig_498_dfsmax_dispatch_canonical_6arg_allow
-- DFS-MAX (2026-12-16, BE638) CORRECTION: mig_497 extended the 5-arg fn_dataforseo_execute_dispatch overload,
-- but the CANONICAL dispatcher actually invoked in production is the 6-arg auto-ingest variant from mig_451
-- (p_product_keyword_map jsonb default null). Because that 6th arg has a default, any 5-arg call is AMBIGUOUS
-- (Postgres 42725), so the 5-arg overload has been effectively dead since mig_451. This migration:
--   (1) extends the CANONICAL 6-arg dispatcher op allowlist with AMAZON_BULK_SEARCH_VOLUME +
--       CLICKSTREAM_BULK_SEARCH_VOLUME (mig_496 edge/authoriser ops), and
--   (2) DROPS the stale 5-arg overload to remove the ambiguity.
-- Auto-ingest is UNCHANGED: only SEARCH_VOLUME_LIVE is enqueued for fn_dataforseo_search_volume_reap. The new
-- Amazon/Clickstream ops are dispatched but NOT auto-ingested (their /live result stays in net._http_response,
-- internal) — correct, since the search-volume ingest is Google-Ads-specific and the new evidence must stay
-- internal until commercial display rights are documented. Edge remains the sole spend chokepoint; founder-only
-- + Vault token + budget enforcement all unchanged.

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
  begin perform public.fn_dataforseo_search_volume_reap(50); exception when others then null; end;

  v_op := upper(btrim(coalesce(p_operation, '')));
  if v_op not in ('SEARCH_VOLUME','SEARCH_VOLUME_LIVE','AMAZON_BULK_SEARCH_VOLUME','CLICKSTREAM_BULK_SEARCH_VOLUME') then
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
           || '''dataforseo_executor_token''. No provider call was made; the edge budget authoriser remains the chokepoint.');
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

  -- Enqueue for automatic persistence. Only SEARCH_VOLUME_LIVE returns inline results the Google-Ads ingest
  -- consumes; Amazon/Clickstream ops are NOT enqueued (evidence stays in net._http_response, internal).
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
    'contract', 'pulse_dataforseo_execute_dispatch_v4_vault_autoingest_dfsmax',
    'note', 'Governed server-side dispatch; token in Vault (never exposed). Edge enforces budget + keyword cap '
         || '+ cost reconciliation. SEARCH_VOLUME_LIVE auto-ingested via fn_dataforseo_search_volume_reap; '
         || 'AMAZON_BULK_SEARCH_VOLUME + CLICKSTREAM_BULK_SEARCH_VOLUME dispatched but NOT auto-ingested '
         || '(result in net._http_response, internal — display rights not yet documented).');
end
$fn$;

revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb, jsonb) from public;
revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb, jsonb) from anon;
revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb, jsonb) from authenticated;
grant execute on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb, jsonb) to service_role;
