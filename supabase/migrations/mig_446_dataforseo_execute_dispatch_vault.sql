-- mig_446 — Package 5 §1 security correction: bind the DataForSEO executor token through Supabase VAULT
-- (encrypted at rest) instead of a plaintext row in server_integration_config.
-- Applied to prod via Supabase MCP as migration "p5_dataforseo_execute_dispatch_vault" (2026-12-12).
--
-- WHY THIS SUPERSEDES mig_445's STORAGE CHOICE:
-- mig_445 restored the missing GOVERNED server-side dispatcher so the founder need not hand-send the edge
-- executor token. That design is correct; only the credential-AT-REST location is improved here.
--
-- Security review (metadata only; no secret value was ever read) established:
--   * server_integration_config: RLS enabled, NO policies, NO grants to anon/authenticated/public -> only
--     postgres (owner) + service_role (RLS-bypass) can read it; NOT PostgREST/API-exposed. Safe at rest.
--   * fn_dataforseo_execute_dispatch: owner postgres, SECURITY DEFINER, search_path=public pinned,
--     EXECUTE = service_role + postgres only. The caller-supplied p_user_id + service_role-only EXECUTE is
--     IDENTICAL to the already-in-production governed dispatcher fn_cj_execute_dispatch(p_user_id uuid, ...),
--     so the uid parameter is not a new/weaker control: a less-privileged role cannot invoke it at all,
--     and the real controls are the service_role-only grant + the edge spend chokepoint.
--   * The edge `dataforseo-execute` authenticates callers ONLY via x-executor-token (no service-key/nonce
--     pathway like CJ), so a DB-originated governed dispatch MUST hold a copy of that token in a DB-readable
--     store. That copy is inherent to the architecture; the only open question is WHERE it lives.
--
-- DECISION (founder §1: "Prefer an existing secure Vault-backed binding where supported. Do not
-- unnecessarily duplicate a plaintext credential."): bind through Vault. Vault is present AND is already
-- this project's established pattern for provider automation secrets (vault secret 'pricesapi_automation_secret',
-- read by fn in mig_440/mig_441 via `select decrypted_secret from vault.decrypted_secrets where name=...`).
-- vault.decrypted_secrets grants postgres:SELECT, so this SECURITY DEFINER function (owner postgres) can read
-- the token at runtime; the decrypted value flows ONLY into the edge request header and is never returned.
--
-- NO edge change, NO new nonce subsystem, NO direct-provider pathway: the edge remains the sole chokepoint
-- (it re-runs fn_dataforseo_pilot_consume budget enforcement + cost reconciliation on every call). Until the
-- founder binds the Vault secret, the dispatcher fail-closes with 'executor_binding_unconfigured'.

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

  -- Edge base URL is NOT a secret: read it from server-side config.
  select url into v_base from public.server_integration_config where key = 'edge_gateway';
  if v_base is null or btrim(v_base) = '' then
    raise exception 'edge_gateway_unconfigured' using errcode = '22023';
  end if;

  -- Executor token is bound through VAULT (encrypted at rest), mirroring the pricesapi_automation_secret
  -- pattern. The decrypted value is used only to authenticate to the edge and is never returned.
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

  return jsonb_build_object(
    'ok', true, 'net_request_id', v_req, 'operation', v_op, 'market', v_mkt, 'idempotency_key', v_idem,
    'contract', 'pulse_dataforseo_execute_dispatch_v2_vault',
    'note', 'Governed server-side dispatch to dataforseo-execute; token held in Vault (never exposed). '
         || 'Edge enforces fn_dataforseo_pilot_consume budget + cost reconciliation; '
         || 'SEARCH_VOLUME_LIVE result is ingested by the edge path (fn_dataforseo_search_volume_ingest).');
end
$fn$;

revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb) from public;
revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb) from anon;
revoke all on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb) from authenticated;
grant execute on function public.fn_dataforseo_execute_dispatch(uuid, text, text, text, jsonb) to service_role;

-- Remove the plaintext placeholder row mig_445 seeded: the token is now bound through Vault, so no plaintext
-- duplicate slot should remain in server_integration_config. (Row holds NULL secret; safe to delete.)
delete from public.server_integration_config where key = 'dataforseo_executor';
