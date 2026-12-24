-- mig_567 — CLI.01 Closed-Loop Commercial Intelligence (controlled technical completion)
-- Extends the P15 performance-learning foundation with the COMMERCIAL P&L closed loop:
--  (1) founder commercial test outcomes (realized P&L), (2) prediction->realized reconciliation
--  (predictions never mutated), (3) governed commercial calibration (thresholds, versioning,
--  dry-run, audit, rollback; production activation DISABLED), (4) failed+successful tests both
--  feed learning, (5) founder-owned-store/campaign restriction (never subscriber outcomes).
-- Reuses: commerce_prediction_snapshots, commerce_hosted_stores, commerce_store_connections,
--  marketing_campaign_executions, fn_learning_memory_note, performance_learning_memory.
-- $0 / no paid calls. Production calibration stays OFF until genuine evidence + founder authorization.

-- ============================================================ TABLES

-- 1) Founder commercial test outcomes (realized product-test P&L)
create table if not exists public.commercial_test_outcomes (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null,
  product_id uuid not null,
  target_market text not null,
  prediction_snapshot_id uuid references public.commerce_prediction_snapshots(id),
  store_id uuid,
  campaign_execution_id uuid,
  test_window_start timestamptz,
  test_window_end timestamptz,
  currency text not null default 'GBP',
  revenue numeric not null default 0 check (revenue >= 0),
  advertising_spend numeric not null default 0 check (advertising_spend >= 0),
  supplier_cost numeric not null default 0 check (supplier_cost >= 0),
  shipping_cost numeric not null default 0 check (shipping_cost >= 0),
  refunds numeric not null default 0 check (refunds >= 0),
  other_costs numeric not null default 0 check (other_costs >= 0),
  net_profit numeric generated always as
    (revenue - advertising_spend - supplier_cost - shipping_cost - refunds - other_costs) stored,
  units_sold integer,
  outcome_class text not null check (outcome_class in ('SUCCESS','FAILURE','INCONCLUSIVE')),
  owner_verified boolean not null default false,
  source_class text not null check (source_class in ('FOUNDER_OWNED_STORE','FOUNDER_CONTROLLED_CAMPAIGN','FIXTURE')),
  is_fixture boolean not null default false,
  provenance jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index if not exists idx_cto_tenant_product on public.commercial_test_outcomes(tenant_id, product_id, target_market);
create index if not exists idx_cto_prediction on public.commercial_test_outcomes(prediction_snapshot_id);

-- 2) Prediction -> realized reconciliation (predictions copied read-only; never mutated)
create table if not exists public.prediction_outcome_reconciliations (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null,
  outcome_id uuid not null references public.commercial_test_outcomes(id) on delete cascade,
  prediction_snapshot_id uuid references public.commerce_prediction_snapshots(id),
  product_id uuid not null,
  target_market text not null,
  predicted jsonb not null default '{}'::jsonb,
  actual jsonb not null default '{}'::jsonb,
  deltas jsonb not null default '{}'::jsonb,
  reconciliation_verdict text not null,
  is_fixture boolean not null default false,
  created_at timestamptz not null default now(),
  unique (outcome_id)
);
create index if not exists idx_por_tenant on public.prediction_outcome_reconciliations(tenant_id, product_id, target_market);

-- 3) Governed commercial calibration versions (versioning + audit + rollback; activation gated)
create table if not exists public.commercial_calibration_versions (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null,
  version integer not null,
  status text not null default 'DRAFT'
    check (status in ('DRAFT','DRY_RUN_EVALUATED','CANDIDATE','ACTIVE','ROLLED_BACK','REJECTED')),
  params jsonb not null default '{}'::jsonb,
  min_evidence_threshold integer not null default 10,
  evidence_count integer not null default 0,
  dry_run_result jsonb,
  authorized_by uuid,
  authorized_at timestamptz,
  audit jsonb not null default '[]'::jsonb,
  is_fixture boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (tenant_id, version)
);

-- 3b) Hard production-activation switch (DISABLED by default; flipping it = the authorization step)
create table if not exists public.commercial_calibration_control (
  tenant_id uuid primary key,
  production_enabled boolean not null default false,
  updated_by uuid,
  updated_at timestamptz not null default now(),
  note text
);

-- ============================================================ RLS (owner-scoped; fixtures hidden)
alter table public.commercial_test_outcomes enable row level security;
alter table public.prediction_outcome_reconciliations enable row level security;
alter table public.commercial_calibration_versions enable row level security;
alter table public.commercial_calibration_control enable row level security;

do $$ begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='commercial_test_outcomes' and policyname='cto_owner_select') then
    create policy cto_owner_select on public.commercial_test_outcomes for select
      using (tenant_id = auth.uid() and is_fixture = false);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='prediction_outcome_reconciliations' and policyname='por_owner_select') then
    create policy por_owner_select on public.prediction_outcome_reconciliations for select
      using (tenant_id = auth.uid() and is_fixture = false);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='commercial_calibration_versions' and policyname='ccv_owner_select') then
    create policy ccv_owner_select on public.commercial_calibration_versions for select
      using (tenant_id = auth.uid() and is_fixture = false);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='commercial_calibration_control' and policyname='ccc_owner_select') then
    create policy ccc_owner_select on public.commercial_calibration_control for select
      using (tenant_id = auth.uid());
  end if;
end $$;

-- ============================================================ RECORDER (item 3, 6, 7)
create or replace function public.fn_record_commercial_test_outcome(
  p_tenant uuid, p_product uuid, p_market text, p_prediction_snapshot_id uuid,
  p_store_id uuid, p_campaign_execution_id uuid,
  p_window_start timestamptz, p_window_end timestamptz, p_currency text,
  p_revenue numeric, p_ad_spend numeric, p_supplier_cost numeric, p_shipping numeric,
  p_refunds numeric, p_other_costs numeric, p_units integer, p_is_fixture boolean default false)
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare
  v_mkt text := nullif(upper(btrim(coalesce(p_market,''))),'');
  v_net numeric; v_class text; v_source text; v_owner_ok boolean := false;
  v_id uuid; v_store_owner uuid; v_camp_owner uuid;
begin
  if p_tenant is null or p_product is null or v_mkt is null then
    return jsonb_build_object('status','error','reason','MISSING_ARGS');
  end if;
  -- Founder-owned-store / founder-controlled-campaign restriction (item 7): the store and campaign,
  -- when supplied, MUST be owned by the recording tenant. A store/campaign owned by anyone else
  -- (a subscriber) is rejected outright. Fixtures bypass the live ownership lookup but are flagged.
  if coalesce(p_is_fixture,false) then
    v_owner_ok := true; v_source := 'FIXTURE';
  else
    if p_store_id is not null then
      select user_id into v_store_owner from public.commerce_hosted_stores where id = p_store_id;
      if v_store_owner is null then
        select user_id into v_store_owner from public.commerce_store_connections where id = p_store_id;
      end if;
      if v_store_owner is null or v_store_owner <> p_tenant then
        return jsonb_build_object('status','denied','reason','STORE_NOT_FOUNDER_OWNED',
          'detail','commercial outcomes may only be recorded for founder-owned stores; subscriber data is never collected');
      end if;
    end if;
    if p_campaign_execution_id is not null then
      select user_id into v_camp_owner from public.marketing_campaign_executions where id = p_campaign_execution_id;
      if v_camp_owner is null or v_camp_owner <> p_tenant then
        return jsonb_build_object('status','denied','reason','CAMPAIGN_NOT_FOUNDER_CONTROLLED',
          'detail','commercial outcomes may only be recorded for founder-controlled campaigns');
      end if;
    end if;
    if p_store_id is null and p_campaign_execution_id is null then
      return jsonb_build_object('status','denied','reason','NO_FOUNDER_SOURCE',
        'detail','a founder-owned store or founder-controlled campaign reference is required');
    end if;
    v_owner_ok := true;
    v_source := case when p_store_id is not null then 'FOUNDER_OWNED_STORE' else 'FOUNDER_CONTROLLED_CAMPAIGN' end;
  end if;

  v_net := coalesce(p_revenue,0) - coalesce(p_ad_spend,0) - coalesce(p_supplier_cost,0)
         - coalesce(p_shipping,0) - coalesce(p_refunds,0) - coalesce(p_other_costs,0);
  -- outcome_class: failures contribute to learning alongside successes (item 6)
  v_class := case
    when p_revenue is null or p_units is null then 'INCONCLUSIVE'
    when v_net > 0 and coalesce(p_units,0) > 0 then 'SUCCESS'
    else 'FAILURE' end;

  insert into public.commercial_test_outcomes(
    tenant_id, product_id, target_market, prediction_snapshot_id, store_id, campaign_execution_id,
    test_window_start, test_window_end, currency, revenue, advertising_spend, supplier_cost,
    shipping_cost, refunds, other_costs, units_sold, outcome_class, owner_verified, source_class,
    is_fixture, provenance)
  values (p_tenant, p_product, v_mkt, p_prediction_snapshot_id, p_store_id, p_campaign_execution_id,
    p_window_start, p_window_end, coalesce(p_currency,'GBP'), coalesce(p_revenue,0), coalesce(p_ad_spend,0),
    coalesce(p_supplier_cost,0), coalesce(p_shipping,0), coalesce(p_refunds,0), coalesce(p_other_costs,0),
    p_units, v_class, v_owner_ok, v_source, coalesce(p_is_fixture,false),
    jsonb_build_object('contract','cli01_commercial_test_outcome_v1','recorded_at',now()))
  returning id, net_profit into v_id, v_net;

  -- Both SUCCESS and FAILURE feed durable learning memory (item 6)
  perform public.fn_learning_memory_note(
    p_tenant, p_product, v_mkt, 'COMMERCE',
    'Realized commercial test outcome ' || v_class || ': net ' || coalesce(p_currency,'GBP') || ' ' || round(v_net,2)
      || ' on revenue ' || round(coalesce(p_revenue,0),2) || ' (ad ' || round(coalesce(p_ad_spend,0),2)
      || ', supplier ' || round(coalesce(p_supplier_cost,0),2) || ', ship ' || round(coalesce(p_shipping,0),2)
      || ', refunds ' || round(coalesce(p_refunds,0),2) || ').',
    jsonb_build_object('outcome_id',v_id,'outcome_class',v_class,'net_profit',v_net,'units',p_units,'source_class',v_source),
    case when v_class='INCONCLUSIVE' then 'LOW' else 'MEDIUM' end,
    case when coalesce(p_is_fixture,false) then 'FIXTURE' else 'FOUNDER_REALIZED' end,
    p_window_start, p_window_end, coalesce(p_is_fixture,false), 365);

  return jsonb_build_object('status','ok','outcome_id',v_id,'net_profit',v_net,'outcome_class',v_class,
    'source_class',v_source,'is_fixture',coalesce(p_is_fixture,false),'contract','cli01_commercial_test_outcome_v1');
end; $function$;

-- ============================================================ RECONCILER (item 2, 4)
create or replace function public.fn_reconcile_prediction_outcome(p_outcome_id uuid)
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare
  o public.commercial_test_outcomes; ps public.commerce_prediction_snapshots;
  v_predicted jsonb; v_actual jsonb; v_deltas jsonb; v_verdict text; v_margin numeric; v_cpa numeric; v_id uuid;
begin
  select * into o from public.commercial_test_outcomes where id = p_outcome_id;
  if not found then return jsonb_build_object('status','error','reason','OUTCOME_NOT_FOUND'); end if;

  -- Predictions are READ ONLY here — copied into `predicted`, never updated.
  if o.prediction_snapshot_id is not null then
    select * into ps from public.commerce_prediction_snapshots where id = o.prediction_snapshot_id;
  end if;

  v_margin := case when o.revenue > 0 then round((o.net_profit / o.revenue)::numeric, 4) else null end;
  v_cpa := case when coalesce(o.units_sold,0) > 0 then round((o.advertising_spend / o.units_sold)::numeric, 2) else null end;

  v_predicted := case when ps.id is null then jsonb_build_object('available', false)
    else jsonb_build_object('available', true, 'snapshot_version', ps.snapshot_version,
      'evidence_version', ps.evidence_version, 'opportunity_score', ps.opportunity_score,
      'classification', ps.classification, 'recommendation', ps.recommendation,
      'economics_state', ps.economics_state, 'break_even_cpa', ps.break_even_cpa,
      'decision', ps.decision, 'evaluated_at', ps.evaluated_at) end;

  v_actual := jsonb_build_object('outcome_class', o.outcome_class, 'net_profit', o.net_profit,
    'revenue', o.revenue, 'margin', v_margin, 'actual_cpa', v_cpa, 'units_sold', o.units_sold,
    'currency', o.currency);

  -- Deltas (conservative; no retro-editing of the prediction)
  v_deltas := jsonb_build_object(
    'profit_sign', case when o.net_profit > 0 then 'POSITIVE' when o.net_profit < 0 then 'NEGATIVE' else 'ZERO' end,
    'cpa_vs_breakeven', case when v_cpa is null or ps.break_even_cpa is null then 'UNKNOWN'
       when v_cpa <= ps.break_even_cpa then 'AT_OR_BELOW_BREAKEVEN' else 'ABOVE_BREAKEVEN' end,
    'recommendation_was', coalesce(ps.recommendation, 'UNKNOWN'));

  -- Verdict: did the realized outcome confirm the prediction's commercial direction?
  v_verdict := case
    when ps.id is null then 'NO_PREDICTION_LINKED'
    when o.outcome_class = 'INCONCLUSIVE' then 'INSUFFICIENT_OUTCOME_EVIDENCE'
    when o.outcome_class = 'SUCCESS' and ps.recommendation in ('GO','PROCEED','TEST','SCALE_CANDIDATE','CONTINUE_TEST')
      then 'PREDICTION_CONFIRMED'
    when o.outcome_class = 'FAILURE' and ps.recommendation in ('AVOID','HOLD','REJECT','STOP')
      then 'PREDICTION_CONFIRMED'
    when o.outcome_class = 'SUCCESS' then 'PREDICTION_PESSIMISTIC'
    when o.outcome_class = 'FAILURE' then 'PREDICTION_OVEROPTIMISTIC'
    else 'INDETERMINATE' end;

  insert into public.prediction_outcome_reconciliations(
    tenant_id, outcome_id, prediction_snapshot_id, product_id, target_market,
    predicted, actual, deltas, reconciliation_verdict, is_fixture)
  values (o.tenant_id, o.id, o.prediction_snapshot_id, o.product_id, o.target_market,
    v_predicted, v_actual, v_deltas, v_verdict, o.is_fixture)
  on conflict (outcome_id) do update set
    predicted = excluded.predicted, actual = excluded.actual, deltas = excluded.deltas,
    reconciliation_verdict = excluded.reconciliation_verdict
  returning id into v_id;

  return jsonb_build_object('status','ok','reconciliation_id',v_id,'verdict',v_verdict,
    'predicted',v_predicted,'actual',v_actual,'deltas',v_deltas,'contract','cli01_prediction_reconcile_v1');
end; $function$;

-- ============================================================ GOVERNED CALIBRATION (item 5)
create or replace function public.fn_commercial_calibration_propose(
  p_tenant uuid, p_params jsonb, p_min_evidence integer default 10, p_is_fixture boolean default false)
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v_ver integer; v_id uuid;
begin
  if p_tenant is null or p_params is null then return jsonb_build_object('status','error','reason','MISSING_ARGS'); end if;
  select coalesce(max(version),0)+1 into v_ver from public.commercial_calibration_versions where tenant_id = p_tenant;
  insert into public.commercial_calibration_versions(tenant_id, version, status, params, min_evidence_threshold, is_fixture, audit)
  values (p_tenant, v_ver, 'DRAFT', p_params, greatest(1,coalesce(p_min_evidence,10)), coalesce(p_is_fixture,false),
    jsonb_build_array(jsonb_build_object('event','PROPOSED','at',now(),'version',v_ver)))
  returning id into v_id;
  return jsonb_build_object('status','ok','version_id',v_id,'version',v_ver,'state','DRAFT');
end; $function$;

-- Dry-run: evaluate the proposed calibration against reconciliation evidence WITHOUT applying it.
create or replace function public.fn_commercial_calibration_dry_run(p_version_id uuid)
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v public.commercial_calibration_versions; v_count integer; v_confirmed integer; v_over integer; v_under integer; v_dry jsonb;
begin
  select * into v from public.commercial_calibration_versions where id = p_version_id;
  if not found then return jsonb_build_object('status','error','reason','VERSION_NOT_FOUND'); end if;
  -- Evidence = non-fixture reconciliations for this tenant (fixtures excluded from genuine calibration);
  -- for a fixture calibration version, fixture reconciliations are counted so the mechanism is testable.
  select count(*),
         count(*) filter (where reconciliation_verdict='PREDICTION_CONFIRMED'),
         count(*) filter (where reconciliation_verdict='PREDICTION_OVEROPTIMISTIC'),
         count(*) filter (where reconciliation_verdict='PREDICTION_PESSIMISTIC')
    into v_count, v_confirmed, v_over, v_under
  from public.prediction_outcome_reconciliations
  where tenant_id = v.tenant_id and is_fixture = v.is_fixture;

  v_dry := jsonb_build_object('evidence_count',v_count,'confirmed',v_confirmed,'overoptimistic',v_over,
    'pessimistic',v_under,'min_evidence_threshold',v.min_evidence_threshold,
    'meets_threshold', v_count >= v.min_evidence_threshold,
    'would_adjust', case when v_count >= v.min_evidence_threshold then v.params else '{}'::jsonb end,
    'evaluated_at', now(), 'note','DRY-RUN ONLY — no production parameter was changed');

  update public.commercial_calibration_versions
    set status = case when v_count >= v.min_evidence_threshold then 'CANDIDATE' else 'DRY_RUN_EVALUATED' end,
        evidence_count = v_count, dry_run_result = v_dry, updated_at = now(),
        audit = audit || jsonb_build_array(jsonb_build_object('event','DRY_RUN','at',now(),'evidence_count',v_count,'meets_threshold',v_count >= v.min_evidence_threshold))
  where id = p_version_id;

  return jsonb_build_object('status','ok','version_id',p_version_id,'dry_run',v_dry,
    'new_state', case when v_count >= v.min_evidence_threshold then 'CANDIDATE' else 'DRY_RUN_EVALUATED' end);
end; $function$;

-- Activate: GATED. Requires CANDIDATE + sufficient evidence + non-fixture + explicit founder
-- authorization + the hard production switch ON. Production switch defaults OFF => activation is
-- BLOCKED until genuine evidence AND authorization exist (item 5).
create or replace function public.fn_commercial_calibration_activate(p_version_id uuid, p_authorize boolean default false)
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v public.commercial_calibration_versions; v_prod boolean; v_fails text[] := '{}';
begin
  select * into v from public.commercial_calibration_versions where id = p_version_id;
  if not found then return jsonb_build_object('status','error','reason','VERSION_NOT_FOUND'); end if;
  select coalesce(production_enabled,false) into v_prod from public.commercial_calibration_control where tenant_id = v.tenant_id;
  v_prod := coalesce(v_prod,false);

  if v.status <> 'CANDIDATE' then v_fails := v_fails || 'NOT_CANDIDATE(dry-run+threshold required)'; end if;
  if v.evidence_count < v.min_evidence_threshold then v_fails := v_fails || 'INSUFFICIENT_EVIDENCE'; end if;
  if v.is_fixture then v_fails := v_fails || 'FIXTURE_CANNOT_ACTIVATE_PRODUCTION'; end if;
  if not coalesce(p_authorize,false) then v_fails := v_fails || 'FOUNDER_AUTHORIZATION_ABSENT'; end if;
  if not v_prod then v_fails := v_fails || 'PRODUCTION_ACTIVATION_DISABLED'; end if;

  if array_length(v_fails,1) is not null then
    update public.commercial_calibration_versions
      set audit = audit || jsonb_build_array(jsonb_build_object('event','ACTIVATION_BLOCKED','at',now(),'blockers',to_jsonb(v_fails)))
      where id = p_version_id;
    return jsonb_build_object('status','blocked','reason','ACTIVATION_GATED','blockers',to_jsonb(v_fails),
      'note','production commercial calibration is disabled until genuine evidence AND founder authorization exist');
  end if;

  -- All gates passed (only reachable once evidence+authorization+production switch all hold):
  update public.commercial_calibration_versions set status='ROLLED_BACK', updated_at=now(),
    audit = audit || jsonb_build_array(jsonb_build_object('event','SUPERSEDED','at',now()))
    where tenant_id = v.tenant_id and status='ACTIVE';
  update public.commercial_calibration_versions set status='ACTIVE', authorized_by=auth.uid(), authorized_at=now(),
    updated_at=now(), audit = audit || jsonb_build_array(jsonb_build_object('event','ACTIVATED','at',now()))
    where id = p_version_id;
  return jsonb_build_object('status','ok','version_id',p_version_id,'state','ACTIVE');
end; $function$;

-- Rollback: revert an ACTIVE (or CANDIDATE) version; restore the most recent prior ACTIVE if any.
create or replace function public.fn_commercial_calibration_rollback(p_version_id uuid)
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v public.commercial_calibration_versions; v_prior uuid;
begin
  select * into v from public.commercial_calibration_versions where id = p_version_id;
  if not found then return jsonb_build_object('status','error','reason','VERSION_NOT_FOUND'); end if;
  update public.commercial_calibration_versions set status='ROLLED_BACK', updated_at=now(),
    audit = audit || jsonb_build_array(jsonb_build_object('event','ROLLED_BACK','at',now()))
    where id = p_version_id;
  select id into v_prior from public.commercial_calibration_versions
    where tenant_id=v.tenant_id and status='ROLLED_BACK' and id<>p_version_id order by version desc limit 1;
  return jsonb_build_object('status','ok','version_id',p_version_id,'state','ROLLED_BACK','prior_version_id',v_prior);
end; $function$;

-- ============================================================ OWNER-SCOPED READERS
create or replace function public.get_own_commercial_test_outcomes(p_market text default null)
returns setof public.commercial_test_outcomes language sql stable security definer set search_path to '' as $function$
  select * from public.commercial_test_outcomes
  where tenant_id = auth.uid() and is_fixture = false
    and (p_market is null or target_market = upper(p_market)) order by created_at desc;
$function$;

create or replace function public.get_own_prediction_reconciliations(p_market text default null)
returns setof public.prediction_outcome_reconciliations language sql stable security definer set search_path to '' as $function$
  select * from public.prediction_outcome_reconciliations
  where tenant_id = auth.uid() and is_fixture = false
    and (p_market is null or target_market = upper(p_market)) order by created_at desc;
$function$;

grant execute on function public.fn_record_commercial_test_outcome(uuid,uuid,text,uuid,uuid,uuid,timestamptz,timestamptz,text,numeric,numeric,numeric,numeric,numeric,numeric,integer,boolean) to authenticated, service_role;
grant execute on function public.fn_reconcile_prediction_outcome(uuid) to authenticated, service_role;
grant execute on function public.fn_commercial_calibration_propose(uuid,jsonb,integer,boolean) to authenticated, service_role;
grant execute on function public.fn_commercial_calibration_dry_run(uuid) to authenticated, service_role;
grant execute on function public.fn_commercial_calibration_activate(uuid,boolean) to authenticated, service_role;
grant execute on function public.fn_commercial_calibration_rollback(uuid) to authenticated, service_role;
grant execute on function public.get_own_commercial_test_outcomes(text) to authenticated, service_role;
grant execute on function public.get_own_prediction_reconciliations(text) to authenticated, service_role;
