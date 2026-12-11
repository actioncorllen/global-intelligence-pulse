-- mig_440 — PricesAPI Strateloq-controlled bounded monitoring trial (PA-R.03 alternative to the provider's
-- blocked native schedules). Reuse-first: drives the EXISTING pricesapi-execute adapter (single authorized
-- executor) via the EXISTING http + pg_cron infra, ingests through the EXISTING fn_pricesapi_ingest_observations,
-- and records change-state in the EXISTING saved_product_monitor_state. NO duplicate monitoring engine, NO new
-- provider accounting. Authorization is the server-persisted automated-research principal (secret in Vault;
-- hash in the AUTOMATION provider_call_budget). Hard caps: <=4 assignments, <=1 search/assignment/day,
-- <=28 searches, <=168 credits (budget ceiling), 7-day auto-expiry, emergency-stop honored.

create table if not exists public.pricesapi_monitor_trial (
  id boolean primary key default true check (id),           -- singleton
  active boolean not null default true,
  started_at timestamptz not null default now(),
  ends_at timestamptz not null,
  per_day_cap int not null default 1,
  products_per_search int not null default 3,
  max_searches int not null default 28,
  budget_market text not null default 'AUTOMATION',
  last_tick_at timestamptz,
  stopped_at timestamptz,
  stopped_reason text,
  note text
);

create table if not exists public.pricesapi_monitor_trial_assignment (
  id int generated always as identity primary key,
  tenant_id uuid not null,
  product_id uuid not null,
  term text not null,
  market text not null check (market ~ '^[a-z]{2}$'),
  scope_label text not null default 'COMPARABLE' check (scope_label in ('COMPARABLE','EXACT')),
  verified_model text,
  active boolean not null default true,
  searches_done int not null default 0,
  last_search_date date,
  last_event jsonb,
  created_at timestamptz not null default now(),
  unique (tenant_id, product_id, market)
);

create table if not exists public.pricesapi_monitor_trial_event (
  id bigint generated always as identity primary key,
  assignment_id int references public.pricesapi_monitor_trial_assignment(id),
  run_date date not null,
  outcome text not null,   -- observed | failed | skipped_cap | skipped_expired | budget_exhausted
  detail jsonb,
  created_at timestamptz not null default now()
);

alter table public.pricesapi_monitor_trial enable row level security;
alter table public.pricesapi_monitor_trial_assignment enable row level security;
alter table public.pricesapi_monitor_trial_event enable row level security;
-- no policies: service_role / definer only (not customer-facing)

-- ─── The tick: invoked daily by pg_cron. Fully server-side, synchronous, fail-closed. ───────────────────
create or replace function public.fn_pricesapi_monitor_trial_tick()
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v_cfg public.pricesapi_monitor_trial%rowtype; v_bud public.provider_call_budget%rowtype;
  v_secret text; v_a public.pricesapi_monitor_trial_assignment%rowtype; v_today date := (now() at time zone 'utc')::date;
  v_url text := 'https://nxaunmyihhjixxxljcqt.supabase.co/functions/v1/pricesapi-execute';
  v_anon text := 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im54YXVubXlpaGhqaXh4eGxqY3F0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODI2Nzk1ODcsImV4cCI6MjA5ODI1NTU4N30.K17MFaFZSTrJwzHetNijeA188GaxvEXxwgZWIrSLBoQ';
  v_resp extensions.http_response; v_body jsonb; v_result jsonb; v_ing jsonb; v_nonce text;
  v_fired int := 0; v_events jsonb := '[]'::jsonb;
begin
  select * into v_cfg from public.pricesapi_monitor_trial where id = true;
  if not found or v_cfg.active is not true then return jsonb_build_object('ok',true,'skipped','trial_inactive'); end if;

  if now() > v_cfg.ends_at then
    update public.pricesapi_monitor_trial set active=false, stopped_at=now(), stopped_reason='expired' where id=true;
    update public.provider_call_budget set active=false where provider='PRICESAPI' and market=v_cfg.budget_market;
    return jsonb_build_object('ok',true,'stopped','expired');
  end if;

  if exists (select 1 from public.discovery_orchestration_control where singleton=true and emergency_stop=true) then
    return jsonb_build_object('ok',true,'skipped','emergency_stop'); end if;

  select * into v_bud from public.provider_call_budget where provider='PRICESAPI' and market=v_cfg.budget_market;
  if not found or v_bud.active is not true or (v_bud.expires_at is not null and v_bud.expires_at <= now()) then
    update public.pricesapi_monitor_trial set active=false, stopped_at=now(), stopped_reason='authorization_inactive' where id=true;
    return jsonb_build_object('ok',true,'stopped','authorization_inactive'); end if;
  if v_bud.consumed_calls >= v_bud.max_calls then
    update public.pricesapi_monitor_trial set active=false, stopped_at=now(), stopped_reason='budget_exhausted' where id=true;
    update public.provider_call_budget set active=false where provider='PRICESAPI' and market=v_cfg.budget_market;
    return jsonb_build_object('ok',true,'stopped','budget_exhausted'); end if;

  select decrypted_secret into v_secret from vault.decrypted_secrets where name='pricesapi_automation_secret';
  if v_secret is null then return jsonb_build_object('ok',false,'reason','vault_secret_missing'); end if;

  -- Raise the per-request libcurl timeout above the adapter's full round-trip (search + before/after limits +
  -- reconcile ~5-7s). pg_http defaults to 5s, which caused charged-but-not-ingested timeouts on day-0; a longer
  -- wait keeps the tick fail-closed (a genuine timeout still records 'failed' and never fabricates data).
  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT_MS', '25000');

  for v_a in select * from public.pricesapi_monitor_trial_assignment
             where active=true and (last_search_date is distinct from v_today) order by id loop
    if (select coalesce(sum(searches_done),0) from public.pricesapi_monitor_trial_assignment) >= v_cfg.max_searches then
      insert into public.pricesapi_monitor_trial_event(assignment_id,run_date,outcome,detail)
        values(v_a.id,v_today,'skipped_cap',jsonb_build_object('max_searches',v_cfg.max_searches)); exit; end if;
    v_nonce := 'patrial-'||v_a.id||'-'||to_char(v_today,'YYYYMMDD')||'-'||substr(md5(random()::text),1,8);
    begin
      select * into v_resp from extensions.http(ROW(
        'POST', v_url,
        ARRAY[ extensions.http_header('Authorization','Bearer '||v_anon),
               extensions.http_header('x-pulse-automation', v_secret),
               extensions.http_header('x-pulse-nonce', v_nonce) ]::extensions.http_header[],
        'application/json',
        jsonb_build_object('action','search','q',v_a.term,'market',v_a.market,'limit',v_cfg.products_per_search)::text
      )::extensions.http_request);
      v_body := v_resp.content::jsonb;
    exception when others then
      insert into public.pricesapi_monitor_trial_event(assignment_id,run_date,outcome,detail)
        values(v_a.id,v_today,'failed',jsonb_build_object('error',SQLERRM));
      update public.pricesapi_monitor_trial_assignment set last_search_date=v_today where id=v_a.id;
      v_events := v_events || jsonb_build_object('assignment',v_a.id,'outcome','failed'); continue;
    end;
    v_result := v_body->'result';
    if coalesce((v_body->>'ok')::boolean,false) and v_result is not null then
      v_ing := public.fn_pricesapi_ingest_observations(v_a.tenant_id, v_a.product_id, v_a.market, v_result,
        case when v_a.scope_label='EXACT' then 'EXACT_PRODUCT_MATCH' else 'COMPARABLE_PRODUCT' end, v_a.term, now());
      insert into public.saved_product_monitor_state(user_id,product_id,market,last_checked_at,last_snapshot)
        values(v_a.tenant_id, v_a.product_id, v_a.market, now(), v_ing)
        on conflict (user_id,product_id,market) do update set last_checked_at=now(), last_snapshot=excluded.last_snapshot;
      update public.pricesapi_monitor_trial_assignment
        set last_search_date=v_today, searches_done=searches_done+1,
            last_event=jsonb_build_object('at',now(),'price_min',v_ing->'price_min','price_max',v_ing->'price_max',
              'distinct_sellers',v_ing->'distinct_seller_count','match_class',v_ing->>'match_class')
        where id=v_a.id;
      insert into public.pricesapi_monitor_trial_event(assignment_id,run_date,outcome,detail)
        values(v_a.id,v_today,'observed',v_ing);
      v_fired := v_fired+1;
      v_events := v_events || jsonb_build_object('assignment',v_a.id,'outcome','observed',
        'price_min',v_ing->'price_min','price_max',v_ing->'price_max','sellers',v_ing->'distinct_seller_count');
    else
      insert into public.pricesapi_monitor_trial_event(assignment_id,run_date,outcome,detail)
        values(v_a.id,v_today,'failed',jsonb_build_object('http_status',v_body->>'http_status','reason',v_body->>'reason'));
      update public.pricesapi_monitor_trial_assignment set last_search_date=v_today where id=v_a.id;
      v_events := v_events || jsonb_build_object('assignment',v_a.id,'outcome','failed');
    end if;
  end loop;

  update public.pricesapi_monitor_trial set last_tick_at=now() where id=true;
  return jsonb_build_object('ok',true,'fired',v_fired,'run_date',v_today,'events',v_events,
    'budget_consumed',(select consumed_calls from public.provider_call_budget where provider='PRICESAPI' and market=v_cfg.budget_market),
    'budget_ceiling',v_bud.max_calls);
end; $function$;

revoke all on function public.fn_pricesapi_monitor_trial_tick() from public, anon, authenticated;

-- ─── Extend the operational selftest with identity-matcher hardening (PA-R.02) ──────────────────────────
create or replace function public.fn_pricesapi_operational_selftest()
returns jsonb language plpgsql stable set search_path to '' as $function$
declare checks jsonb := '[]'::jsonb; passed int := 0; failed int := 0;
  bind_exact jsonb; bind_none jsonb; bind_fuzzy jsonb; auto_rows int; h_sub jsonb; h_conf jsonb; h_short jsonb;
begin
  bind_exact := public.fn_pricesapi_identity_bind_model('Ninja CREAMi NC300UK Ice Cream Maker', null, 'Ninja CREAMi Ice Cream Maker', null, 'NC300UK');
  if (bind_exact->>'model_corroborated')::boolean = true and bind_exact->>'match_class' = 'EXACT_PRODUCT' and (bind_exact->>'bind_allowed')::boolean = true then passed:=passed+1;
     checks := checks || jsonb_build_object('check','M1_verified_model_corroborates_exact','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','M1_verified_model_corroborates_exact','ok',false,'got',bind_exact); end if;

  bind_none := public.fn_pricesapi_identity_bind_model('Ninja CREAMi Ice Cream Maker', null, 'Ninja CREAMi Ice Cream Maker', null, null);
  if (bind_none->>'bind_allowed')::boolean = false and (bind_none->>'model_corroborated')::boolean = false then passed:=passed+1;
     checks := checks || jsonb_build_object('check','M2_no_model_not_exact','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','M2_no_model_not_exact','ok',false,'got',bind_none); end if;

  bind_fuzzy := public.fn_pricesapi_identity_bind_model('Ninja CREAMi Deluxe NC501UK', null, 'Ninja CREAMi NC300UK', null, 'NC300UK');
  if (bind_fuzzy->>'model_corroborated')::boolean = false and (bind_fuzzy->>'bind_allowed')::boolean = false then passed:=passed+1;
     checks := checks || jsonb_build_object('check','M3_wrong_model_not_corroborated','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','M3_wrong_model_not_corroborated','ok',false,'got',bind_fuzzy); end if;

  select count(*) into auto_rows from public.provider_call_budget where provider='PRICESAPI' and market='AUTOMATION' and active=true;
  if auto_rows = 1 then passed:=passed+1; checks := checks || jsonb_build_object('check','M4_automation_authorization_present','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','M4_automation_authorization_present','ok',false,'rows',auto_rows); end if;

  if exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='fn_pricesapi_research_read' and p.prosecdef)
     and exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='fn_pricesapi_ingest_observations' and p.prosecdef) then passed:=passed+1;
     checks := checks || jsonb_build_object('check','M5_reader_and_ingest_security_definer','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','M5_reader_and_ingest_security_definer','ok',false); end if;

  -- M6 substring collision: verified NC300 must NOT corroborate candidate NC3000 (whole-token match only)
  h_sub := public.fn_pricesapi_identity_bind_model('Bosch NC3000 Pro', null, 'Bosch NC300', null, 'NC300');
  if (h_sub->>'model_corroborated')::boolean = false then passed:=passed+1;
     checks := checks || jsonb_build_object('check','M6_substring_collision_rejected','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','M6_substring_collision_rejected','ok',false,'got',h_sub); end if;

  -- M7 conflicting/short model: <4 chars rejected
  h_short := public.fn_pricesapi_identity_bind_model('Sony X90 TV', null, 'Sony X90', null, 'X90');
  if (h_short->>'model_corroborated')::boolean = false then passed:=passed+1;
     checks := checks || jsonb_build_object('check','M7_short_model_rejected','ok',true);
  else failed:=failed+1; checks := checks || jsonb_build_object('check','M7_short_model_rejected','ok',false,'got',h_short); end if;

  return jsonb_build_object('ok', failed=0, 'passed', passed, 'failed', failed,
    'contract','pulse_pricesapi_operational_selftest_v2','checks', checks, 'generated_at', now());
end; $function$;
revoke all on function public.fn_pricesapi_operational_selftest() from public, anon, authenticated;

-- ─── Seed: 7-day trial config + 4 comparable-scope product-market assignments (identity-resolved products) ─
insert into public.pricesapi_monitor_trial(id, active, ends_at, note)
values(true, true, now() + interval '7 days',
  'PA-R.03 bounded Strateloq-controlled monitoring trial; 4 assignments; <=1 search/assignment/day; <=28 searches; <=168 credits (AUTOMATION budget ceiling); 7-day auto-expiry; comparable-market scope (category-level, NOT exact-product); reuses adapter + ingest + saved_product_monitor_state')
on conflict (id) do update set active=true, ends_at=excluded.ends_at, stopped_at=null, stopped_reason=null, note=excluded.note;

insert into public.pricesapi_monitor_trial_assignment(tenant_id, product_id, term, market, scope_label)
values
 ('7c8ddf9d-172c-4a89-a402-bb7066228b61','cda3f71a-9947-4344-8664-13735740575f','cool mist humidifier','us','COMPARABLE'),
 ('7c8ddf9d-172c-4a89-a402-bb7066228b61','cda3f71a-9947-4344-8664-13735740575f','cool mist humidifier','gb','COMPARABLE'),
 ('7c8ddf9d-172c-4a89-a402-bb7066228b61','275266ba-0569-4a47-a5fc-2c5bef27eb0e','red light therapy led mask','us','COMPARABLE'),
 ('7c8ddf9d-172c-4a89-a402-bb7066228b61','256eb5cb-cbc3-4a19-a9e1-a0954b5244cc','digital picture frame','us','COMPARABLE')
on conflict (tenant_id, product_id, market) do nothing;

-- ─── Auto-run mechanism: daily pg_cron tick at 03:07 UTC. The tick is self-capping (<=28 searches, <=1/assignment/
-- day, <=168 credits) and self-expiring (deactivates itself + the AUTOMATION budget at ends_at), so no external
-- supervision is needed. Idempotent re-schedule. ──────────────────────────────────────────────────────────────
select cron.schedule('pricesapi-monitor-trial-tick','7 3 * * *', $cron$select public.fn_pricesapi_monitor_trial_tick();$cron$);
