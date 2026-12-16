-- mig_497_dfsmax_dispatch_allow_amazon_clickstream
-- DFS-MAX (2026-12-16, BE638): extend the GOVERNED vault-backed dispatcher fn_dataforseo_execute_dispatch
-- so it can drive the two keyword-input demand ops wired by mig_496 + dataforseo-execute v19:
-- AMAZON_BULK_SEARCH_VOLUME (Amazon Labs) and CLICKSTREAM_BULK_SEARCH_VOLUME (independent clickstream panel).
--
-- WHY: mig_445/446 restored the governed server-side caller but hardcoded its operation allowlist to the
-- Google Ads ops (SEARCH_VOLUME / SEARCH_VOLUME_LIVE). When mig_496 added the Amazon/Clickstream/Trends ops
-- to the edge + authoriser, the dispatcher was NOT updated, so the only compliant path to the edge (it holds
-- the executor token in Vault; the engineering session must not read it) could not reach the new ops. This
-- adds exactly those two ops to the dispatcher allowlist. NOTHING ELSE CHANGES: founder-only gate
-- (fn_is_founder_uid), service_role-only EXECUTE, Vault-bound token (never returned), and the edge remaining
-- the sole spend chokepoint (it re-runs fn_dataforseo_pilot_consume budget enforcement + keyword-cap guard +
-- cost reconciliation on every call). No new budget system, no direct-provider path, no edge change.
--
-- TRENDS_EXPLORE and the item-priced Amazon ops are intentionally NOT added here: Trends is not in this pilot,
-- and the item-priced ops are not edge-wired yet (they need item/depth bounding before dispatch).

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
  if v_op not in ('SEARCH_VOLUME','SEARCH_VOLUME_LIVE','AMAZON_BULK_SEARCH_VOLUME','CLICKSTREAM_BULK_SEARCH_VOLUME') then
    raise exception 'operation_not_allowed: %', v_op using errcode = '22023';
  end if;
  v_mkt := upper(btrim(coalesce(p_market, '')));
  if v_mkt !~ '^[A-Z]{2}$' then
    raise exception 'market_invalid: %', v_mkt using errcode = '22023';
  end if;

  -- Edge base URL is NOT a secret: read it from server-side config.
  select url into v_base from public.server_integration_config where key = 'edge_gateway';
  if v_base is null or btrim(v_base) = '' then
    raise exception 'edge_gateway_unconfigured' using errcode = '22023';
  end if;

  -- Executor token is bound through VAULT (encrypted at rest). Used only to authenticate to the edge; never returned.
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

  return jsonb_build_object(
    'ok', true, 'net_request_id', v_req, 'operation', v_op, 'market', v_mkt, 'idempotency_key', v_idem,
    'contract', 'pulse_dataforseo_execute_dispatch_v3_vault_dfsmax',
    'note', 'Governed server-side dispatch to dataforseo-execute; token held in Vault (never exposed). '
         || 'Edge enforces fn_dataforseo_pilot_consume budget + keyword cap + cost reconciliation. '
         || 'Amazon Bulk SV + Clickstream Bulk SV are /live (synchronous); the result is in the edge HTTP '
         || 'response captured by pg_net (net._http_response) — not auto-ingested into evidence tables.');
end
$fn$;

revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb) from public;
revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb) from anon;
revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb) from authenticated;
grant execute on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb) to service_role;
