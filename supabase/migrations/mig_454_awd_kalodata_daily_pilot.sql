-- mig_454 — AWD.01 Final Activation Readiness §1: bounded GB/US/DE daily Kalodata discovery pilot.
-- (Markets corrected 2026-12-12: SG replaced with DE per founder; SG stays a supported Kalodata market,
--  removed from the PILOT only. 1 rank page/market/day · 0.3 cr/day · 14-day · 4.2-cr ceiling unchanged.)
-- PREPARED, NOT ACTIVATED: the state row defaults active=false and NO cron is scheduled here, so defining
-- these objects dispatches nothing and spends nothing. Founder activation = set active=true + pilot dates +
-- pilot_start_balance (from a free balance read) and schedule the cron (see runbook in doc §AWD.01-ACT).
--
-- REUSE-FIRST: the wrapper only orchestrates EXISTING governed mechanisms per day —
--   fn_discovery_is_stopped() (emergency stop) · fn_provider_budget_open('KALODATA',...) + atomic
--   fn_provider_budget_try_consume (hard per-market cap: approved N can never become N+1) ·
--   fn_kalodata_run_discovery (→ kalodata-discovery edge; single-use nonce idempotency; dedup via
--   discovery_dispatch_suppression; failure recovery via mark_discovery_failed + refund). It adds ONLY the
--   pilot-specific controls the assignment requires: 14-day expiry, a 50%-of-authorized-budget escalation
--   gate driven by the ACTUAL synced balance (with an est-spend counter as fallback), and per-run yield.
-- Discovery-only: NO detail enrichment here (enrichment is a separate, justified, dedup-first step), so
-- "deduplicate before enrichment" holds by construction. Kalodata is NOT gated on DataForSEO.

create table if not exists public.kalodata_pilot_state (
  singleton            boolean primary key default true check (singleton),
  active               boolean not null default false,
  pilot_markets        text[]  not null default array['GB','US','DE'],  -- SG replaced with DE per founder (2026-12-12); SG remains a supported Kalodata market, removed from the PILOT only
  pages_per_market     int     not null default 1,
  candidate_limit      int     not null default 10,
  credit_per_page      numeric not null default 0.1,
  pilot_start_balance  numeric,
  pilot_start_date     date,
  pilot_end_date       date,
  escalate_fraction    numeric not null default 0.5,
  est_credits_spent    numeric not null default 0,
  last_balance         numeric,
  last_balance_at      timestamptz,
  note                 text,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now()
);
insert into public.kalodata_pilot_state(singleton, note)
  values (true, 'prepared 2026-12-12; markets GB/US/DE (SG replaced with DE per founder); inactive until founder activation')
  on conflict (singleton) do nothing;
alter table public.kalodata_pilot_state enable row level security;
revoke all on public.kalodata_pilot_state from public;
revoke all on public.kalodata_pilot_state from anon;
revoke all on public.kalodata_pilot_state from authenticated;

-- Record a free balance read (from kalodata-credit-balance broker) so the floor gate uses the ACTUAL balance.
create or replace function public.fn_awd_kalodata_pilot_sync_balance(p_balance numeric)
returns jsonb language plpgsql security definer set search_path = public as $fn$
begin
  update public.kalodata_pilot_state
     set last_balance = p_balance, last_balance_at = now(), updated_at = now()
   where singleton;
  return jsonb_build_object('ok', true, 'last_balance', p_balance, 'at', now());
end $fn$;
revoke all on function public.fn_awd_kalodata_pilot_sync_balance(numeric) from public;
revoke all on function public.fn_awd_kalodata_pilot_sync_balance(numeric) from anon;
revoke all on function public.fn_awd_kalodata_pilot_sync_balance(numeric) from authenticated;
grant execute on function public.fn_awd_kalodata_pilot_sync_balance(numeric) to service_role;

create or replace function public.fn_awd_kalodata_daily_pilot(p_anon_key text default null, p_dry_run boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $fn$
declare
  s public.kalodata_pilot_state%rowtype;
  v_founder uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61';
  v_floor numeric; v_page int; m text; v_budget jsonb; v_run jsonb; v_results jsonb := '[]'::jsonb;
begin
  select * into s from public.kalodata_pilot_state where singleton;
  if not found or not s.active then
    return jsonb_build_object('status','PILOT_INACTIVE','note','pilot not activated; no budget opened, no dispatch, no spend');
  end if;
  if public.fn_discovery_is_stopped() then
    return jsonb_build_object('status','EMERGENCY_STOP','note','global discovery stop engaged; no dispatch');
  end if;
  if s.pilot_end_date is not null and current_date > s.pilot_end_date then
    if not p_dry_run then update public.kalodata_pilot_state set active=false, updated_at=now() where singleton; end if;
    return jsonb_build_object('status','PILOT_EXPIRED','pilot_end_date',s.pilot_end_date,'note','14-day pilot window elapsed; auto-deactivated');
  end if;
  -- 50%-of-authorized-budget escalation, driven by ACTUAL synced balance (fallback: est-spend counter)
  v_floor := s.escalate_fraction * coalesce(s.pilot_start_balance, 0);
  if coalesce(s.pilot_start_balance,0) > 0 and (
       (s.last_balance is not null and s.last_balance <= v_floor)
       or (s.est_credits_spent >= v_floor)
     ) then
    return jsonb_build_object('status','BALANCE_FLOOR_ESCALATE','pilot_start_balance',s.pilot_start_balance,
      'floor', v_floor, 'last_balance', s.last_balance, 'est_credits_spent', s.est_credits_spent,
      'note','half of the authorized budget consumed; founder escalation required before further spend — no dispatch');
  end if;

  v_page := 1 + greatest(0, (current_date - coalesce(s.pilot_start_date, current_date)));  -- rotate page by day

  if p_dry_run then
    return jsonb_build_object('status','WOULD_DISPATCH','dry_run',true,'markets',s.pilot_markets,
      'pages_per_market',s.pages_per_market,'page',v_page,'candidate_limit',s.candidate_limit,
      'est_credits_this_run', s.credit_per_page * s.pages_per_market * array_length(s.pilot_markets,1),
      'note','gates passed; dry-run performed NO budget open and NO provider call');
  end if;

  foreach m in array s.pilot_markets loop
    v_budget := public.fn_provider_budget_open('KALODATA', v_founder, m, s.pages_per_market, 'awd-daily-pilot', 90);
    v_run := public.fn_kalodata_run_discovery(v_founder, m, s.candidate_limit, p_anon_key, v_page);
    v_results := v_results || jsonb_build_array(jsonb_build_object('market',m,'page',v_page,
      'budget_id', v_budget->>'budget_id', 'run_status', coalesce(v_run->>'status', v_run->>'ok')));
  end loop;
  update public.kalodata_pilot_state
     set est_credits_spent = est_credits_spent + s.credit_per_page * s.pages_per_market * array_length(s.pilot_markets,1),
         updated_at = now()
   where singleton;

  return jsonb_build_object('status','DISPATCHED','markets',s.pilot_markets,'page',v_page,'results',v_results,
    'est_credits_spent',(select est_credits_spent from public.kalodata_pilot_state where singleton),
    'note','discovery-only; dedup + idempotency + failure-recovery enforced inside fn_kalodata_run_discovery');
end $fn$;
revoke all on function public.fn_awd_kalodata_daily_pilot(text, boolean) from public;
revoke all on function public.fn_awd_kalodata_daily_pilot(text, boolean) from anon;
revoke all on function public.fn_awd_kalodata_daily_pilot(text, boolean) from authenticated;
grant execute on function public.fn_awd_kalodata_daily_pilot(text, boolean) to service_role;
