-- mig_487_l07b_terms_acceptance  (BE575 §C — L07-B legal/onboarding backend, APPLIED under founder authorization)
-- Server-enforced, versioned, timestamped Terms acceptance ledger + recorder + gate helper + selftest.
-- Reuses the exact prepared SQL from docs/L07A-COMMERCIAL-LAUNCH-PREPARATION.md §1.3 (nothing new invented).
-- Preserves registration/auth/entitlements/founder-only (no change to any of those). No duplicate page/system.
-- The checkbox was a client-side gate only; this adds the one genuine mechanism gap: a per-subscriber,
-- versioned, timestamped acceptance ledger written ONLY via a SECURITY DEFINER RPC (no direct client insert),
-- plus a gate helper for the founding-member re-acceptance banner. Wire-in is frontend-only (L07-B FE package).

create table if not exists public.user_terms_acceptance (
  user_id uuid not null references auth.users(id) on delete cascade,
  terms_version text not null,
  policy_set text not null default 'terms+privacy+copyright',
  accepted_at timestamptz not null default now(),
  source text not null default 'membership_confirm',
  primary key (user_id, terms_version)
);
alter table public.user_terms_acceptance enable row level security;
drop policy if exists user_terms_self_read on public.user_terms_acceptance;
create policy user_terms_self_read on public.user_terms_acceptance
  for select using (user_id = auth.uid());
-- writes only via SECURITY DEFINER RPC (no direct client insert policy)

-- current in-force version (single source of truth read by the FE + the gate)
create table if not exists public.terms_policy_version (
  id boolean primary key default true check (id),
  current_version text not null,
  effective_at timestamptz not null default now(),
  updated_by text
);
insert into public.terms_policy_version(id,current_version,updated_by)
  values (true,'2026-12', 'L07B_mig_487') on conflict (id) do nothing;

-- recorder: called inside confirm_membership() BEFORE activation; fail-closed
create or replace function public.fn_record_terms_acceptance(p_version text)
returns jsonb language plpgsql security definer set search_path to '' as $$
declare v_uid uuid := auth.uid(); v_cur text;
begin
  if v_uid is null then return jsonb_build_object('ok',false,'reason','unauthenticated'); end if;
  select current_version into v_cur from public.terms_policy_version where id;
  if p_version is distinct from v_cur then
    return jsonb_build_object('ok',false,'reason','stale_version','expected',v_cur); end if;
  insert into public.user_terms_acceptance(user_id,terms_version)
    values (v_uid,p_version) on conflict do nothing;
  return jsonb_build_object('ok',true,'version',p_version,'accepted_at',now());
end $$;

-- gate helper: has the caller accepted the in-force version?
create or replace function public.fn_terms_acceptance_current()
returns boolean language sql stable security definer set search_path to '' as $$
  select exists (select 1 from public.user_terms_acceptance a
    join public.terms_policy_version v on v.id and v.current_version = a.terms_version
    where a.user_id = auth.uid());
$$;

grant execute on function public.fn_record_terms_acceptance(text) to authenticated;
grant execute on function public.fn_terms_acceptance_current() to authenticated;

-- Regression selftest (L07-A §1.5 spec). VOLATILE: it writes + cleans up net-zero. It discovers a real
-- auth.users fixture at runtime (the ledger FKs auth.users), records pre-existing state so cleanup only
-- removes rows the test itself added, and simulates auth via request.jwt.claims (the established pattern).
create or replace function public.fn_terms_acceptance_selftest()
returns jsonb language plpgsql volatile security definer set search_path to '' as $$
declare
  v_checks jsonb := '[]'::jsonb; v_pass int; v_fail int;
  v_fix uuid; v_cur text; v_pre boolean; v_r jsonb; v_cnt int; v_before boolean;
begin
  select current_version into v_cur from public.terms_policy_version where id;
  select id into v_fix from auth.users order by created_at limit 1;
  if v_fix is null then
    return jsonb_build_object('ok',true,'skipped','no_fixture_user','contract','pulse_terms_acceptance_selftest_v1');
  end if;
  select exists(select 1 from public.user_terms_acceptance where user_id=v_fix and terms_version=v_cur) into v_pre;

  -- simulate authenticated fixture user
  perform set_config('request.jwt.claims', json_build_object('sub', v_fix::text)::text, true);

  -- (c-before) current() false before acceptance (only assertable when the fixture had not pre-accepted)
  v_before := public.fn_terms_acceptance_current();
  v_checks := v_checks || jsonb_build_object('check','CURRENT_FALSE_BEFORE',
    'ok', (v_pre OR v_before = false), 'detail', jsonb_build_object('pre_accepted',v_pre,'before',v_before));

  -- (a) accept current -> ok=true, row persisted
  v_r := public.fn_record_terms_acceptance(v_cur);
  select count(*) into v_cnt from public.user_terms_acceptance where user_id=v_fix and terms_version=v_cur;
  v_checks := v_checks || jsonb_build_object('check','ACCEPT_CURRENT_OK',
    'ok', ((v_r->>'ok')::boolean = true AND v_cnt = 1 AND (v_r->>'accepted_at') is not null), 'detail', v_r);

  -- (c-after) current() true after acceptance
  v_checks := v_checks || jsonb_build_object('check','CURRENT_TRUE_AFTER',
    'ok', public.fn_terms_acceptance_current() = true);

  -- (b) stale version rejected, no row created
  v_r := public.fn_record_terms_acceptance('2020-01');
  select count(*) into v_cnt from public.user_terms_acceptance where user_id=v_fix and terms_version='2020-01';
  v_checks := v_checks || jsonb_build_object('check','STALE_REJECTED',
    'ok', ((v_r->>'ok')::boolean = false AND (v_r->>'reason')='stale_version' AND v_cnt = 0), 'detail', v_r);

  -- (e) idempotent: second accept, still exactly one row
  v_r := public.fn_record_terms_acceptance(v_cur);
  select count(*) into v_cnt from public.user_terms_acceptance where user_id=v_fix and terms_version=v_cur;
  v_checks := v_checks || jsonb_build_object('check','IDEMPOTENT_NO_DUP',
    'ok', ((v_r->>'ok')::boolean = true AND v_cnt = 1));

  -- (d) unauthenticated path
  perform set_config('request.jwt.claims','{}',true);
  v_r := public.fn_record_terms_acceptance(v_cur);
  v_checks := v_checks || jsonb_build_object('check','UNAUTHENTICATED_REJECTED',
    'ok', ((v_r->>'ok')::boolean = false AND (v_r->>'reason')='unauthenticated'), 'detail', v_r);
  v_checks := v_checks || jsonb_build_object('check','CURRENT_FALSE_WHEN_UNAUTH',
    'ok', coalesce(public.fn_terms_acceptance_current(), false) = false);

  -- cleanup: remove only rows this test added (never delete a pre-existing genuine acceptance)
  delete from public.user_terms_acceptance where user_id=v_fix and terms_version='2020-01';
  if not v_pre then
    delete from public.user_terms_acceptance where user_id=v_fix and terms_version=v_cur;
  end if;
  perform set_config('request.jwt.claims','{}',true);

  select count(*) filter (where (c->>'ok')::boolean), count(*) filter (where not (c->>'ok')::boolean)
    into v_pass, v_fail from jsonb_array_elements(v_checks) c;
  return jsonb_build_object('ok',v_fail=0,'passed',v_pass,'failed',v_fail,'checks',v_checks,
    'in_force_version',v_cur,'fixture_pre_accepted',v_pre,'contract','pulse_terms_acceptance_selftest_v1');
end $$;
