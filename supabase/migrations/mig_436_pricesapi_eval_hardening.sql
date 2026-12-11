-- mig_436 — PricesAPI evaluation security hardening (PA final commercial validation §2).
-- NUMBERING NOTE (PA-I.01 collision reconciliation, 2026-12-11): first authored as mig_433_pricesapi_eval_hardening
-- and applied to production under that migration NAME, which numerically collided with the pre-existing
-- mig_433_get_own_saved_product_images. Renumbered in the repo to mig_436 to restore unique ordering. All
-- objects are idempotent (CREATE OR REPLACE / CREATE INDEX IF NOT EXISTS) so re-application under the new name
-- is a no-op; no production objects change and no genuine history is deleted.
-- NECESSARY corrections only; reuses existing provider_call_budget + provider_call_ledger (NO new tables):
--   (1) credit-aware ATOMIC reserve/reconcile — the existing fn_provider_budget_try_consume is +1-only
--       (request-count) and excludes PRICESAPI, so it cannot meter variable credit amounts; the edge's
--       prior read-modify-write reconcile was not atomic. These functions make reserve + reconcile
--       row-lock atomic and ceiling-safe (approved N can never become N+1) for the credit-metered provider.
--   (2) SINGLE-USE NONCE replay protection — a client-supplied x-pulse-nonce is recorded once; reuse is
--       rejected. The partial UNIQUE INDEX is the hard guarantee under concurrency.
-- Credit metering stays isolated to PRICESAPI rows and does NOT touch request-based accounting for other
-- providers (verified: no triggers, no cross-provider SUM of consumed_calls, provider-scoped primitive).

-- (2) Single-use nonce enforcement for PRICESAPI evaluation calls (hard replay guarantee).
create unique index if not exists ux_provider_call_ledger_pricesapi_eval_nonce
  on public.provider_call_ledger ((detail->>'eval_nonce'))
  where provider = 'PRICESAPI' and (detail ? 'eval_nonce');

-- (1a) Atomic, ceiling-safe, founder-bound credit reserve with single-use nonce.
create or replace function public.fn_pricesapi_budget_reserve(
  p_budget_id uuid, p_amount int, p_nonce text, p_market text default null)
returns jsonb
language plpgsql security definer set search_path to ''
as $function$
declare v_id uuid; v_rem int; v_uid uuid; v_active boolean; v_not_expired boolean;
begin
  if p_amount is null or p_amount < 0 then
    return jsonb_build_object('allowed',false,'reason','bad_amount'); end if;
  if p_nonce is null or btrim(p_nonce) = '' then
    return jsonb_build_object('allowed',false,'reason','nonce_required'); end if;
  -- soft replay pre-check (the unique index below is the atomic hard guarantee)
  if exists(select 1 from public.provider_call_ledger
             where provider='PRICESAPI' and detail->>'eval_nonce' = p_nonce) then
    return jsonb_build_object('allowed',false,'reason','replay_detected'); end if;
  -- atomic ceiling-safe reserve: only a founder-owned, active, non-expired budget with room reserves
  update public.provider_call_budget b
     set consumed_calls = b.consumed_calls + p_amount, last_consumed_at = now()
   where b.id = (
     select id from public.provider_call_budget
      where id = p_budget_id and provider='PRICESAPI' and active
        and (expires_at is null or expires_at > now())
        and consumed_calls + p_amount <= max_calls
        and public.fn_is_founder_uid(user_id)
      for update limit 1)
  returning b.id, (b.max_calls - b.consumed_calls), b.user_id into v_id, v_rem, v_uid;
  if v_id is not null then
    begin
      insert into public.provider_call_ledger(provider,user_id,market,budget_id,enforced,detail)
      values ('PRICESAPI', v_uid, nullif(upper(btrim(coalesce(p_market,''))),''), v_id, true,
        jsonb_build_object('origin','eval_reserve','stage','reserve','reserved',p_amount,
          'remaining',v_rem,'eval_nonce',p_nonce,'reserved_at',now(),
          'contract','pulse_pricesapi_eval_v1'));
    exception when unique_violation then
      -- concurrent same-nonce lost the race: undo the reserve, report replay
      update public.provider_call_budget set consumed_calls = consumed_calls - p_amount where id = v_id;
      return jsonb_build_object('allowed',false,'reason','replay_detected');
    end;
    return jsonb_build_object('allowed',true,'budget_id',v_id,'reserved',p_amount,'remaining',v_rem);
  end if;
  -- classify the refusal (fail-closed)
  select active, (expires_at is null or expires_at > now())
    into v_active, v_not_expired
    from public.provider_call_budget where id = p_budget_id and provider='PRICESAPI';
  if not found then return jsonb_build_object('allowed',false,'reason','budget_not_found'); end if;
  if v_active is not true then return jsonb_build_object('allowed',false,'reason','budget_inactive'); end if;
  if v_not_expired is not true then return jsonb_build_object('allowed',false,'reason','budget_expired'); end if;
  return jsonb_build_object('allowed',false,'reason','budget_would_exceed_ceiling','requested',p_amount);
end;
$function$;

-- (1b) Atomic reconcile: adjust consumed by (actual - reserved); fold outcome into the reserve ledger row.
create or replace function public.fn_pricesapi_budget_reconcile(
  p_budget_id uuid, p_nonce text, p_reserved int, p_actual int, p_detail jsonb default '{}'::jsonb)
returns jsonb
language plpgsql security definer set search_path to ''
as $function$
declare v_consumed int;
begin
  update public.provider_call_budget
     set consumed_calls = greatest(0, consumed_calls - coalesce(p_reserved,0) + coalesce(p_actual,0)),
         last_consumed_at = now()
   where id = p_budget_id and provider='PRICESAPI'
  returning consumed_calls into v_consumed;
  update public.provider_call_ledger
     set detail = detail || jsonb_build_object('stage','executed','cost_credits',coalesce(p_actual,0),
          'reconciled_at',now()) || coalesce(p_detail,'{}'::jsonb)
   where provider='PRICESAPI' and detail->>'eval_nonce' = p_nonce;
  return jsonb_build_object('ok', v_consumed is not null, 'consumed', v_consumed);
end;
$function$;

-- service_role only (edge uses service role); fail-closed to anon/authenticated.
revoke all on function public.fn_pricesapi_budget_reserve(uuid,int,text,text) from public, anon, authenticated;
revoke all on function public.fn_pricesapi_budget_reconcile(uuid,text,int,int,jsonb) from public, anon, authenticated;
