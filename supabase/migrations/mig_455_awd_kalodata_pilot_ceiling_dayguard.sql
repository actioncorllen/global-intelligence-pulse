-- mig_455 — AWD.01 Final Production Activation §B: add the authorized 4.2-credit expenditure ceiling and a
-- once-per-calendar-day dispatch guard to the prepared Kalodata pilot wrapper. Extends mig_454 in place
-- (ALTER + CREATE OR REPLACE) — no rebuild. Ensures the pilot "automatically stops at its authorized expiry
-- OR expenditure ceiling" and that a manual first cycle + the daily cron can never double-dispatch on the
-- same day (counts the first cycle toward the ceiling exactly once).

alter table public.kalodata_pilot_state
  add column if not exists pilot_credit_ceiling numeric not null default 4.2,
  add column if not exists last_dispatch_date date;

create or replace function public.fn_awd_kalodata_daily_pilot(p_anon_key text default null, p_dry_run boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $fn$
declare
  s public.kalodata_pilot_state%rowtype;
  v_founder uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61';
  v_floor numeric; v_run_cost numeric; v_page int; m text; v_budget jsonb; v_run jsonb; v_results jsonb := '[]'::jsonb;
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
  -- once-per-calendar-day guard: the manual first cycle + the daily cron can never double-dispatch
  if s.last_dispatch_date is not null and s.last_dispatch_date = current_date then
    return jsonb_build_object('status','ALREADY_DISPATCHED_TODAY','last_dispatch_date',s.last_dispatch_date,
      'note','a discovery cycle already ran today; no duplicate dispatch, no extra spend');
  end if;
  -- 50%-of-authorized-balance escalation (actual synced balance; fallback est)
  v_floor := s.escalate_fraction * coalesce(s.pilot_start_balance, 0);
  if coalesce(s.pilot_start_balance,0) > 0 and (
       (s.last_balance is not null and s.last_balance <= v_floor) or (s.est_credits_spent >= v_floor)) then
    return jsonb_build_object('status','BALANCE_FLOOR_ESCALATE','pilot_start_balance',s.pilot_start_balance,
      'floor',v_floor,'last_balance',s.last_balance,'est_credits_spent',s.est_credits_spent,
      'note','half of the authorized budget consumed; founder escalation required before further spend — no dispatch');
  end if;
  -- AUTHORIZED EXPENDITURE CEILING: never let cumulative estimated spend exceed pilot_credit_ceiling (4.2)
  v_run_cost := s.credit_per_page * s.pages_per_market * array_length(s.pilot_markets,1);
  if s.est_credits_spent + v_run_cost > s.pilot_credit_ceiling + 1e-9 then
    if not p_dry_run then update public.kalodata_pilot_state set active=false, updated_at=now() where singleton; end if;
    return jsonb_build_object('status','CEILING_REACHED','est_credits_spent',s.est_credits_spent,
      'run_cost',v_run_cost,'pilot_credit_ceiling',s.pilot_credit_ceiling,
      'note','authorized expenditure ceiling reached; pilot auto-deactivated, no further dispatch or spend');
  end if;

  v_page := 1 + greatest(0, (current_date - coalesce(s.pilot_start_date, current_date)));

  if p_dry_run then
    return jsonb_build_object('status','WOULD_DISPATCH','dry_run',true,'markets',s.pilot_markets,
      'pages_per_market',s.pages_per_market,'page',v_page,'candidate_limit',s.candidate_limit,
      'run_cost',v_run_cost,'est_after',s.est_credits_spent+v_run_cost,'ceiling',s.pilot_credit_ceiling,
      'note','gates passed; dry-run performed NO budget open and NO provider call');
  end if;

  foreach m in array s.pilot_markets loop
    v_budget := public.fn_provider_budget_open('KALODATA', v_founder, m, s.pages_per_market, 'awd-daily-pilot', 90);
    v_run := public.fn_kalodata_run_discovery(v_founder, m, s.candidate_limit, p_anon_key, v_page);
    v_results := v_results || jsonb_build_array(jsonb_build_object('market',m,'page',v_page,
      'budget_id', v_budget->>'budget_id', 'run_status', coalesce(v_run->>'status', v_run->>'ok')));
  end loop;
  update public.kalodata_pilot_state
     set est_credits_spent = est_credits_spent + v_run_cost, last_dispatch_date = current_date, updated_at = now()
   where singleton;

  return jsonb_build_object('status','DISPATCHED','markets',s.pilot_markets,'page',v_page,'results',v_results,
    'run_cost',v_run_cost,'est_credits_spent',(select est_credits_spent from public.kalodata_pilot_state where singleton),
    'pilot_credit_ceiling',s.pilot_credit_ceiling,
    'note','discovery-only; dedup + idempotency + failure-recovery enforced inside fn_kalodata_run_discovery; once-per-day guarded');
end $fn$;
revoke all on function public.fn_awd_kalodata_daily_pilot(text, boolean) from public;
revoke all on function public.fn_awd_kalodata_daily_pilot(text, boolean) from anon;
revoke all on function public.fn_awd_kalodata_daily_pilot(text, boolean) from authenticated;
grant execute on function public.fn_awd_kalodata_daily_pilot(text, boolean) to service_role;
