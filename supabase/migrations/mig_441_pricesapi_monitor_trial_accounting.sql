-- mig_441 — PricesAPI monitoring-trial ACCOUNTING CORRECTION (reproducible via migration history).
--
-- Why: the day-0 tick counted only SUCCESSFULLY-INGESTED searches toward the 28-search cap, but two
-- timed-out searches were still dispatched and charged by the provider (6 billable dispatches = 36
-- credits). The authorized cap must count ALL dispatched billable searches (incl. failed / timed-out).
-- Remaining allowance after day-0: 22 searches / 132 credits. This migration:
--   1. adds a persisted searches_dispatched counter and backfills it from the authoritative event log
--      (every 'observed' or 'failed' event == one dispatched billable search);
--   2. rewrites the tick to (a) enforce the cap against searches_dispatched, incrementing it BEFORE each
--      call so a timeout still counts; (b) serve least-observed assignments first for balanced coverage;
--      (c) keep the 25s libcurl timeout fix; (d) AUTOMATICALLY TERMINATE — deactivate the trial, the
--      AUTOMATION budget, AND unschedule the cron job — when ANY limit is reached (expiry / credit
--      ceiling / search cap);
--   3. re-registers the daily cron job (idempotent) so timeout fix + cron live in migration history.
-- Does NOT extend the window or raise any ceiling. Native PricesAPI monitoring stays externally blocked.

alter table public.pricesapi_monitor_trial
  add column if not exists searches_dispatched int not null default 0;

-- Backfill: count every billable dispatch recorded in the event log (day-0 = 4 initial + 2 retries = 6).
update public.pricesapi_monitor_trial t
  set searches_dispatched = (
    select count(*) from public.pricesapi_monitor_trial_event e where e.outcome in ('observed','failed'))
  where id = true;

-- ─── Termination helper: deactivate trial + AUTOMATION budget + unschedule cron (idempotent). ───────────
create or replace function public._pricesapi_trial_terminate(p_reason text)
returns void language plpgsql security definer set search_path to '' as $function$
begin
  update public.pricesapi_monitor_trial
    set active=false, stopped_at=coalesce(stopped_at, now()), stopped_reason=p_reason where id=true;
  update public.provider_call_budget set active=false where provider='PRICESAPI' and market='AUTOMATION';
  if exists (select 1 from cron.job where jobname='pricesapi-monitor-trial-tick') then
    perform cron.unschedule('pricesapi-monitor-trial-tick');
  end if;
end; $function$;
revoke all on function public._pricesapi_trial_terminate(text) from public, anon, authenticated;

-- ─── The tick (corrected accounting + auto-termination). ────────────────────────────────────────────────
create or replace function public.fn_pricesapi_monitor_trial_tick()
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v_cfg public.pricesapi_monitor_trial%rowtype; v_bud public.provider_call_budget%rowtype;
  v_secret text; v_a public.pricesapi_monitor_trial_assignment%rowtype; v_today date := (now() at time zone 'utc')::date;
  v_url text := 'https://nxaunmyihhjixxxljcqt.supabase.co/functions/v1/pricesapi-execute';
  v_anon text := 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im54YXVubXlpaGhqaXh4eGxqY3F0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODI2Nzk1ODcsImV4cCI6MjA5ODI1NTU4N30.K17MFaFZSTrJwzHetNijeA188GaxvEXxwgZWIrSLBoQ';
  v_resp extensions.http_response; v_body jsonb; v_result jsonb; v_ing jsonb; v_nonce text;
  v_fired int := 0; v_events jsonb := '[]'::jsonb; v_disp int; v_consumed int;
begin
  select * into v_cfg from public.pricesapi_monitor_trial where id = true;
  if not found or v_cfg.active is not true then return jsonb_build_object('ok',true,'skipped','trial_inactive'); end if;

  -- TERMINATE on expiry
  if now() > v_cfg.ends_at then
    perform public._pricesapi_trial_terminate('expired');
    return jsonb_build_object('ok',true,'stopped','expired'); end if;

  if exists (select 1 from public.discovery_orchestration_control where singleton=true and emergency_stop=true) then
    return jsonb_build_object('ok',true,'skipped','emergency_stop'); end if;

  select * into v_bud from public.provider_call_budget where provider='PRICESAPI' and market=v_cfg.budget_market;
  if not found or v_bud.active is not true or (v_bud.expires_at is not null and v_bud.expires_at <= now()) then
    perform public._pricesapi_trial_terminate('authorization_inactive');
    return jsonb_build_object('ok',true,'stopped','authorization_inactive'); end if;

  -- TERMINATE on credit ceiling
  if v_bud.consumed_calls >= v_bud.max_calls then
    perform public._pricesapi_trial_terminate('budget_exhausted');
    return jsonb_build_object('ok',true,'stopped','budget_exhausted'); end if;

  -- TERMINATE on search cap (ALL dispatched billable searches counted)
  if v_cfg.searches_dispatched >= v_cfg.max_searches then
    perform public._pricesapi_trial_terminate('search_cap_reached');
    return jsonb_build_object('ok',true,'stopped','search_cap_reached'); end if;

  select decrypted_secret into v_secret from vault.decrypted_secrets where name='pricesapi_automation_secret';
  if v_secret is null then return jsonb_build_object('ok',false,'reason','vault_secret_missing'); end if;

  -- libcurl timeout above the adapter's full round-trip (pg_http defaults to 5s). A genuine timeout still
  -- records 'failed' and never fabricates data; the dispatch is counted before the call so it still counts.
  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT_MS', '25000');

  -- Balanced coverage: least-observed assignments first.
  for v_a in select * from public.pricesapi_monitor_trial_assignment
             where active=true and (last_search_date is distinct from v_today)
             order by searches_done asc, id loop

    -- Stop before exceeding EITHER limit (re-read live counters each iteration).
    select searches_dispatched into v_disp from public.pricesapi_monitor_trial where id=true;
    if v_disp >= v_cfg.max_searches then
      insert into public.pricesapi_monitor_trial_event(assignment_id,run_date,outcome,detail)
        values(v_a.id,v_today,'skipped_cap',jsonb_build_object('reason','search_cap','searches_dispatched',v_disp,'max_searches',v_cfg.max_searches));
      exit; end if;
    select consumed_calls into v_consumed from public.provider_call_budget where provider='PRICESAPI' and market=v_cfg.budget_market;
    if v_consumed >= v_bud.max_calls then
      insert into public.pricesapi_monitor_trial_event(assignment_id,run_date,outcome,detail)
        values(v_a.id,v_today,'skipped_cap',jsonb_build_object('reason','budget_ceiling','consumed',v_consumed,'max_calls',v_bud.max_calls));
      exit; end if;

    v_nonce := 'patrial-'||v_a.id||'-'||to_char(v_today,'YYYYMMDD')||'-'||substr(md5(random()::text),1,8);
    -- Count the dispatch BEFORE the call so a timed-out / failed call still counts toward the cap.
    update public.pricesapi_monitor_trial set searches_dispatched = searches_dispatched + 1 where id=true;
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

  -- Auto-terminate if a limit is now reached.
  select * into v_cfg from public.pricesapi_monitor_trial where id=true;
  select consumed_calls into v_consumed from public.provider_call_budget where provider='PRICESAPI' and market=v_cfg.budget_market;
  if v_cfg.searches_dispatched >= v_cfg.max_searches then
    perform public._pricesapi_trial_terminate('search_cap_reached');
  elsif v_consumed >= v_bud.max_calls then
    perform public._pricesapi_trial_terminate('budget_exhausted');
  end if;

  return jsonb_build_object('ok',true,'fired',v_fired,'run_date',v_today,'events',v_events,
    'searches_dispatched',(select searches_dispatched from public.pricesapi_monitor_trial where id=true),
    'searches_cap',v_cfg.max_searches,
    'budget_consumed',v_consumed,'budget_ceiling',v_bud.max_calls);
end; $function$;
revoke all on function public.fn_pricesapi_monitor_trial_tick() from public, anon, authenticated;

-- Re-register the daily cron (idempotent) so the timeout fix + schedule are in migration history.
select cron.schedule('pricesapi-monitor-trial-tick','7 3 * * *', $cron$select public.fn_pricesapi_monitor_trial_tick();$cron$);
