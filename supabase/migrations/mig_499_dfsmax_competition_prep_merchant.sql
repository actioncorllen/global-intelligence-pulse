-- mig_499_dfsmax_competition_prep_merchant
-- DFS-MAX BE639 — PREPARE (no spend) the Amazon competition micro-pilot. Two additive, fail-closed changes:
--   (1) fn_dataforseo_operation_projected_micro: raise the Amazon Merchant per-op worst-case to $0.03 (30000)
--       so that, with the edge depth cap (maxDepth=100, dataforseo-execute v20), projected >= actual for a
--       live/advanced crawl. (Was $0.015; raised for a conservative upper bound.)
--   (2) fn_dataforseo_execute_dispatch (canonical 6-arg): add AMAZON_MERCHANT_PRODUCTS + AMAZON_MERCHANT_SELLERS
--       to the op allowlist so the governed path can drive the competition pilot when a budget is opened.
-- NOTHING is enabled: research_budget_config.enabled stays FALSE and no provider_call_budget is opened, so the
-- edge still fail-closes (PAID_DISABLED). The providers DATAFORSEO_AMAZON_MERCHANT are already allowlisted +
-- metered in fn_dataforseo_pilot_consume / _preauthorize / fn_provider_budget_try_consume (mig_496). The edge
-- remains the sole spend chokepoint. Auto-ingest unchanged (only SEARCH_VOLUME_LIVE enqueues).

-- (1) cost map
create or replace function public.fn_dataforseo_operation_projected_micro(p_operation_code text)
 returns bigint language sql immutable set search_path to '' as $fn$
  select case upper(btrim(coalesce(p_operation_code,'')))
    when 'MERCHANT_PRODUCTS'  then 75000
    when 'SEARCH_VOLUME'      then 60000
    when 'SEARCH_VOLUME_LIVE' then 90000
    when 'SELLERS'            then 10000
    when 'AMAZON_BULK_SEARCH_VOLUME'           then 36000
    when 'AMAZON_PRODUCT_COMPETITORS'          then 140000
    when 'AMAZON_RANKED_KEYWORDS'              then 140000
    when 'AMAZON_PRODUCT_RANK_OVERVIEW'        then 140000
    when 'AMAZON_PRODUCT_KEYWORD_INTERSECTION' then 140000
    when 'AMAZON_MERCHANT_PRODUCTS'            then 30000   -- $0.03 worst-case @ edge depth cap 100 (live/advanced)
    when 'AMAZON_MERCHANT_SELLERS'             then 30000
    when 'AMAZON_MERCHANT_ASIN'                then 30000
    when 'CLICKSTREAM_BULK_SEARCH_VOLUME'      then 36000
    when 'CLICKSTREAM_GLOBAL_SEARCH_VOLUME'    then 200000
    when 'TRENDS_EXPLORE'                      then 3000
    else 100000 end::bigint;
$fn$;

-- (2) dispatcher op allowlist (canonical 6-arg)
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
  if v_op = 'SEARCH_VOLUME_LIVE' then
    insert into public.dataforseo_execute_ingest_queue
      (net_request_id, idempotency_key, user_id, market, operation_code, product_keyword_map)
    values (v_req, v_idem, p_user_id, v_mkt, v_op, v_map)
    on conflict (net_request_id) do nothing;
  end if;

  return jsonb_build_object(
    'ok', true, 'net_request_id', v_req, 'operation', v_op, 'market', v_mkt, 'idempotency_key', v_idem,
    'auto_ingest', (v_op='SEARCH_VOLUME_LIVE'), 'product_keyword_map_count', jsonb_array_length(v_map),
    'contract', 'pulse_dataforseo_execute_dispatch_v5_vault_autoingest_dfsmax',
    'note', 'Governed server-side dispatch; token in Vault (never exposed). Edge enforces budget + keyword/depth cap + cost reconciliation. Amazon Merchant (products/sellers) + Amazon Bulk SV + Clickstream dispatched but NOT auto-ingested (result in net._http_response, internal).');
end
$fn$;

revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb, jsonb) from public;
revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb, jsonb) from anon;
revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb, jsonb) from authenticated;
grant execute on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb, jsonb) to service_role;
