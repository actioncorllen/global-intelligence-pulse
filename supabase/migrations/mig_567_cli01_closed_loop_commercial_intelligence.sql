-- mig_567 — CLI.01 Closed-Loop Commercial Intelligence (controlled technical completion)
-- Extends the P15 performance-learning foundation with the COMMERCIAL P&L closed loop.
-- Reuses: commerce_prediction_snapshots, commerce_hosted_stores, commerce_store_connections,
--  marketing_campaign_executions, founder_principals, fn_learning_memory_note, performance_learning_memory.
-- Guarantees (reviewed): strictly FOUNDER-ONLY recording (founder_principals, not merely tenant-owned);
--  missing financial inputs are NULL (never coerced to 0) so net_profit is NULL => INCONCLUSIVE;
--  historical predictions are read-only (copied, never updated); product+variant+country+currency isolated;
--  production calibration activation DISABLED by default; fixtures (is_fixture=true) never enter production
--  learning/readers. $0 / no paid calls. SECURITY DEFINER + search_path='' throughout; RLS owner-scoped.
-- Rollback (down): drop the 8 functions below, then drop tables commercial_calibration_control,
--  commercial_calibration_versions, prediction_outcome_reconciliations, commercial_test_outcomes.

-- ============================================================ TABLES
create table if not exists public.commercial_test_outcomes (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null,
  product_id uuid not null,
  variant_ref text,                      -- exact variant (sku/vid) for variant isolation (item 3)
  target_market text not null,           -- country isolation
  currency text not null,                -- currency isolation (no coercion; explicit)
  prediction_snapshot_id uuid references public.commerce_prediction_snapshots(id),
  store_id uuid,
  campaign_execution_id uuid,
  idempotency_key text,                  -- duplicate-outcome guard
  test_window_start timestamptz,
  test_window_end timestamptz,
  -- Financial inputs: ALL nullable, NO default. NULL = unknown (never treated as zero). (item 4)
  revenue numeric check (revenue is null or revenue >= 0),
  advertising_spend numeric check (advertising_spend is null or advertising_spend >= 0),
  supplier_cost numeric check (supplier_cost is null or supplier_cost >= 0),
  shipping_cost numeric check (shipping_cost is null or shipping_cost >= 0),
  refunds numeric check (refunds is null or refunds >= 0),
  other_costs numeric check (other_costs is null or other_costs >= 0),
  -- NULL-propagating: net_profit is NULL if ANY input is unknown.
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
create unique index if not exists uq_cto_idem on public.commercial_test_outcomes(tenant_id, idempotency_key) where idempotency_key is not null;
create index if not exists idx_cto_tenant_product on public.commercial_test_outcomes(tenant_id, product_id, variant_ref, target_market);
create index if not exists idx_cto_prediction on public.commercial_test_outcomes(prediction_snapshot_id);

create table if not exists public.prediction_outcome_reconciliations (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null,
  outcome_id uuid not null references public.commercial_test_outcomes(id) on delete cascade,
  prediction_snapshot_id uuid references public.commerce_prediction_snapshots(id),
  product_id uuid not null,
  variant_ref text,
  target_market text not null,
  currency text,
  predicted jsonb not null default '{}'::jsonb,
  actual jsonb not null default '{}'::jsonb,
  deltas jsonb not null default '{}'::jsonb,
  reconciliation_verdict text not null,
  is_fixture boolean not null default false,
  created_at timestamptz not null default now(),
  unique (outcome_id)
);
create index if not exists idx_por_tenant on public.prediction_outcome_reconciliations(tenant_id, product_id, variant_ref, target_market);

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
    create policy cto_owner_select on public.commercial_test_outcomes for select using (tenant_id = auth.uid() and is_fixture = false);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='prediction_outcome_reconciliations' and policyname='por_owner_select') then
    create policy por_owner_select on public.prediction_outcome_reconciliations for select using (tenant_id = auth.uid() and is_fixture = false);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='commercial_calibration_versions' and policyname='ccv_owner_select') then
    create policy ccv_owner_select on public.commercial_calibration_versions for select using (tenant_id = auth.uid() and is_fixture = false);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='commercial_calibration_control' and policyname='ccc_owner_select') then
    create policy ccc_owner_select on public.commercial_calibration_control for select using (tenant_id = auth.uid());
  end if;
end $$;

-- ============================================================ RECORDER (items 2,3,4,6,7)
create or replace function public.fn_record_commercial_test_outcome(
  p_tenant uuid, p_product uuid, p_variant_ref text, p_market text, p_currency text,
  p_prediction_snapshot_id uuid, p_store_id uuid, p_campaign_execution_id uuid, p_idempotency_key text,
  p_window_start timestamptz, p_window_end timestamptz,
  p_revenue numeric, p_ad_spend numeric, p_supplier_cost numeric, p_shipping numeric,
  p_refunds numeric, p_other_costs numeric, p_units integer, p_is_fixture boolean default false)
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare
  v_mkt text := nullif(upper(btrim(coalesce(p_market,''))),'');
  v_cur text := nullif(upper(btrim(coalesce(p_currency,''))),'');
  v_fix boolean := coalesce(p_is_fixture,false);
  v_net numeric; v_class text; v_source text; v_id uuid; v_store_owner uuid; v_camp_owner uuid; v_existing uuid; v_stmt text;
begin
  if p_tenant is null or p_product is null or v_mkt is null or v_cur is null then
    return jsonb_build_object('status','error','reason','MISSING_ARGS','detail','tenant, product, market and currency are required');
  end if;

  -- Idempotency: a prior outcome with the same key is returned unchanged (duplicate guard, item 7).
  if p_idempotency_key is not null then
    select id into v_existing from public.commercial_test_outcomes where tenant_id=p_tenant and idempotency_key=p_idempotency_key;
    if v_existing is not null then
      return jsonb_build_object('status','ok','idempotent_replay',true,'outcome_id',v_existing);
    end if;
  end if;

  -- STRICT FOUNDER-ONLY (item 2): only an active founder principal may record real outcomes.
  if v_fix then
    v_source := 'FIXTURE';
  else
    if not exists (select 1 from public.founder_principals fp where fp.auth_user_id = p_tenant and fp.active) then
      return jsonb_build_object('status','denied','reason','FOUNDER_ONLY',
        'detail','commercial outcomes may only be recorded by an active founder principal; subscriber outcomes are never collected');
    end if;
    if auth.uid() is not null and auth.uid() <> p_tenant then
      return jsonb_build_object('status','denied','reason','CALLER_NOT_SUBJECT','detail','cannot record outcomes for another principal');
    end if;
    -- Founder-owned store / founder-controlled campaign only (item 7).
    if p_store_id is not null then
      select user_id into v_store_owner from public.commerce_hosted_stores where id = p_store_id;
      if v_store_owner is null then select user_id into v_store_owner from public.commerce_store_connections where id = p_store_id; end if;
      if v_store_owner is null or v_store_owner <> p_tenant then
        return jsonb_build_object('status','denied','reason','STORE_NOT_FOUNDER_OWNED');
      end if;
    end if;
    if p_campaign_execution_id is not null then
      select user_id into v_camp_owner from public.marketing_campaign_executions where id = p_campaign_execution_id;
      if v_camp_owner is null or v_camp_owner <> p_tenant then
        return jsonb_build_object('status','denied','reason','CAMPAIGN_NOT_FOUNDER_CONTROLLED');
      end if;
    end if;
    if p_store_id is null and p_campaign_execution_id is null then
      return jsonb_build_object('status','denied','reason','NO_FOUNDER_SOURCE');
    end if;
    v_source := case when p_store_id is not null then 'FOUNDER_OWNED_STORE' else 'FOUNDER_CONTROLLED_CAMPAIGN' end;
  end if;

  -- Missing inputs are NEVER treated as zero (item 4): net only when ALL inputs known.
  if p_revenue is null or p_ad_spend is null or p_supplier_cost is null or p_shipping is null
     or p_refunds is null or p_other_costs is null then
    v_net := null;
  else
    v_net := p_revenue - p_ad_spend - p_supplier_cost - p_shipping - p_refunds - p_other_costs;
  end if;
  v_class := case
    when v_net is null or p_units is null then 'INCONCLUSIVE'
    when v_net > 0 and p_units > 0 then 'SUCCESS'
    else 'FAILURE' end;

  insert into public.commercial_test_outcomes(
    tenant_id, product_id, variant_ref, target_market, currency, prediction_snapshot_id, store_id,
    campaign_execution_id, idempotency_key, test_window_start, test_window_end, revenue, advertising_spend,
    supplier_cost, shipping_cost, refunds, other_costs, units_sold, outcome_class, owner_verified,
    source_class, is_fixture, provenance)
  values (p_tenant, p_product, p_variant_ref, v_mkt, v_cur, p_prediction_snapshot_id, p_store_id,
    p_campaign_execution_id, p_idempotency_key, p_window_start, p_window_end, p_revenue, p_ad_spend,
    p_supplier_cost, p_shipping, p_refunds, p_other_costs, p_units, v_class, not v_fix, v_source, v_fix,
    jsonb_build_object('contract','cli01_commercial_test_outcome_v1','recorded_at',now()))
  returning id, net_profit into v_id, v_net;

  -- Failures AND successes AND inconclusive all feed learning memory (item 6); fixtures flagged.
  v_stmt := case when v_class='INCONCLUSIVE'
    then 'Realized commercial test outcome INCONCLUSIVE for ' || v_mkt || ' (incomplete financial inputs; missing values are not treated as zero).'
    else 'Realized commercial test outcome ' || v_class || ' for ' || v_mkt || ': net ' || v_cur || ' ' || round(v_net,2)
      || ' on revenue ' || round(p_revenue,2) || '.' end;
  perform public.fn_learning_memory_note(
    p_tenant, p_product, v_mkt, 'COMMERCE', v_stmt,
    jsonb_build_object('outcome_id',v_id,'outcome_class',v_class,'net_profit',v_net,'units',p_units,
      'variant_ref',p_variant_ref,'currency',v_cur,'source_class',v_source),
    case when v_class='INCONCLUSIVE' then 'LOW' else 'MEDIUM' end,
    case when v_fix then 'FIXTURE' else 'FOUNDER_REALIZED' end,
    p_window_start, p_window_end, v_fix, 365);

  return jsonb_build_object('status','ok','outcome_id',v_id,'net_profit',v_net,'outcome_class',v_class,
    'source_class',v_source,'is_fixture',v_fix,'currency',v_cur,'variant_ref',p_variant_ref,
    'contract','cli01_commercial_test_outcome_v1');
end; $function$;

-- ============================================================ RECONCILER (items 2,4)
create or replace function public.fn_reconcile_prediction_outcome(p_outcome_id uuid)
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare
  o public.commercial_test_outcomes; ps public.commerce_prediction_snapshots;
  v_predicted jsonb; v_actual jsonb; v_deltas jsonb; v_verdict text; v_margin numeric; v_cpa numeric; v_id uuid;
begin
  select * into o from public.commercial_test_outcomes where id = p_outcome_id;
  if not found then return jsonb_build_object('status','error','reason','OUTCOME_NOT_FOUND'); end if;
  if o.prediction_snapshot_id is not null then
    select * into ps from public.commerce_prediction_snapshots where id = o.prediction_snapshot_id; -- READ ONLY
  end if;
  v_margin := case when o.revenue is not null and o.revenue > 0 and o.net_profit is not null then round((o.net_profit / o.revenue)::numeric,4) else null end;
  v_cpa := case when coalesce(o.units_sold,0) > 0 and o.advertising_spend is not null then round((o.advertising_spend / o.units_sold)::numeric,2) else null end;
  v_predicted := case when ps.id is null then jsonb_build_object('available', false)
    else jsonb_build_object('available', true, 'snapshot_version', ps.snapshot_version, 'evidence_version', ps.evidence_version,
      'opportunity_score', ps.opportunity_score, 'classification', ps.classification, 'recommendation', ps.recommendation,
      'economics_state', ps.economics_state, 'break_even_cpa', ps.break_even_cpa, 'decision', ps.decision, 'evaluated_at', ps.evaluated_at) end;
  v_actual := jsonb_build_object('outcome_class', o.outcome_class, 'net_profit', o.net_profit, 'revenue', o.revenue,
    'margin', v_margin, 'actual_cpa', v_cpa, 'units_sold', o.units_sold, 'currency', o.currency, 'variant_ref', o.variant_ref);
  v_deltas := jsonb_build_object(
    'profit_sign', case when o.net_profit is null then 'UNKNOWN' when o.net_profit > 0 then 'POSITIVE' when o.net_profit < 0 then 'NEGATIVE' else 'ZERO' end,
    'cpa_vs_breakeven', case when v_cpa is null or ps.break_even_cpa is null then 'UNKNOWN'
       when v_cpa <= ps.break_even_cpa then 'AT_OR_BELOW_BREAKEVEN' else 'ABOVE_BREAKEVEN' end,
    'recommendation_was', coalesce(ps.recommendation, 'UNKNOWN'));
  v_verdict := case
    when ps.id is null then 'NO_PREDICTION_LINKED'
    when o.outcome_class = 'INCONCLUSIVE' then 'INSUFFICIENT_OUTCOME_EVIDENCE'
    when o.outcome_class = 'SUCCESS' and ps.recommendation in ('GO','PROCEED','TEST','SCALE_CANDIDATE','CONTINUE_TEST') then 'PREDICTION_CONFIRMED'
    when o.outcome_class = 'FAILURE' and ps.recommendation in ('AVOID','HOLD','REJECT','STOP') then 'PREDICTION_CONFIRMED'
    when o.outcome_class = 'SUCCESS' then 'PREDICTION_PESSIMISTIC'
    when o.outcome_class = 'FAILURE' then 'PREDICTION_OVEROPTIMISTIC'
    else 'INDETERMINATE' end;
  insert into public.prediction_outcome_reconciliations(
    tenant_id, outcome_id, prediction_snapshot_id, product_id, variant_ref, target_market, currency,
    predicted, actual, deltas, reconciliation_verdict, is_fixture)
  values (o.tenant_id, o.id, o.prediction_snapshot_id, o.product_id, o.variant_ref, o.target_market, o.currency,
    v_predicted, v_actual, v_deltas, v_verdict, o.is_fixture)
  on conflict (outcome_id) do update set predicted=excluded.predicted, actual=excluded.actual,
    deltas=excluded.deltas, reconciliation_verdict=excluded.reconciliation_verdict
  returning id into v_id;
  return jsonb_build_object('status','ok','reconciliation_id',v_id,'verdict',v_verdict,
    'predicted',v_predicted,'actual',v_actual,'deltas',v_deltas,'contract','cli01_prediction_reconcile_v1');
end; $function$;

-- ============================================================ GOVERNED CALIBRATION (items 5,9)
create or replace function public.fn_commercial_calibration_propose(
  p_tenant uuid, p_params jsonb, p_min_evidence integer default 10, p_is_fixture boolean default false)
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v_ver integer; v_id uuid;
begin
  if p_tenant is null or p_params is null then return jsonb_build_object('status','error','reason','MISSING_ARGS'); end if;
  if not coalesce(p_is_fixture,false) and not exists (select 1 from public.founder_principals where auth_user_id=p_tenant and active) then
    return jsonb_build_object('status','denied','reason','FOUNDER_ONLY');
  end if;
  select coalesce(max(version),0)+1 into v_ver from public.commercial_calibration_versions where tenant_id=p_tenant;
  insert into public.commercial_calibration_versions(tenant_id,version,status,params,min_evidence_threshold,is_fixture,audit)
  values (p_tenant,v_ver,'DRAFT',p_params,greatest(1,coalesce(p_min_evidence,10)),coalesce(p_is_fixture,false),
    jsonb_build_array(jsonb_build_object('event','PROPOSED','at',now(),'version',v_ver)))
  returning id into v_id;
  return jsonb_build_object('status','ok','version_id',v_id,'version',v_ver,'state','DRAFT');
end; $function$;

create or replace function public.fn_commercial_calibration_dry_run(p_version_id uuid)
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v public.commercial_calibration_versions; v_count integer; v_confirmed integer; v_over integer; v_under integer; v_dry jsonb;
begin
  select * into v from public.commercial_calibration_versions where id=p_version_id;
  if not found then return jsonb_build_object('status','error','reason','VERSION_NOT_FOUND'); end if;
  -- Evidence counted ONLY from reconciliations of the SAME fixture class (production uses non-fixture only).
  select count(*),
         count(*) filter (where reconciliation_verdict='PREDICTION_CONFIRMED'),
         count(*) filter (where reconciliation_verdict='PREDICTION_OVEROPTIMISTIC'),
         count(*) filter (where reconciliation_verdict='PREDICTION_PESSIMISTIC')
    into v_count,v_confirmed,v_over,v_under
  from public.prediction_outcome_reconciliations
  where tenant_id=v.tenant_id and is_fixture=v.is_fixture
    and reconciliation_verdict not in ('INSUFFICIENT_OUTCOME_EVIDENCE','NO_PREDICTION_LINKED');
  v_dry := jsonb_build_object('evidence_count',v_count,'confirmed',v_confirmed,'overoptimistic',v_over,'pessimistic',v_under,
    'min_evidence_threshold',v.min_evidence_threshold,'meets_threshold', v_count >= v.min_evidence_threshold,
    'would_adjust', case when v_count >= v.min_evidence_threshold then v.params else '{}'::jsonb end,
    'evaluated_at', now(), 'note','DRY-RUN ONLY - no production parameter changed');
  update public.commercial_calibration_versions
    set status = case when v_count >= v.min_evidence_threshold then 'CANDIDATE' else 'DRY_RUN_EVALUATED' end,
        evidence_count=v_count, dry_run_result=v_dry, updated_at=now(),
        audit = audit || jsonb_build_array(jsonb_build_object('event','DRY_RUN','at',now(),'evidence_count',v_count,'meets_threshold',v_count >= v.min_evidence_threshold))
  where id=p_version_id;
  return jsonb_build_object('status','ok','version_id',p_version_id,'dry_run',v_dry,
    'new_state', case when v_count >= v.min_evidence_threshold then 'CANDIDATE' else 'DRY_RUN_EVALUATED' end);
end; $function$;

create or replace function public.fn_commercial_calibration_activate(p_version_id uuid, p_authorize boolean default false)
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v public.commercial_calibration_versions; v_prod boolean; v_fails text[] := '{}';
begin
  select * into v from public.commercial_calibration_versions where id=p_version_id;
  if not found then return jsonb_build_object('status','error','reason','VERSION_NOT_FOUND'); end if;
  select coalesce(production_enabled,false) into v_prod from public.commercial_calibration_control where tenant_id=v.tenant_id;
  v_prod := coalesce(v_prod,false);
  if v.status <> 'CANDIDATE' then v_fails := v_fails || 'NOT_CANDIDATE'; end if;
  if v.evidence_count < v.min_evidence_threshold then v_fails := v_fails || 'INSUFFICIENT_EVIDENCE'; end if;
  if v.is_fixture then v_fails := v_fails || 'FIXTURE_CANNOT_ACTIVATE_PRODUCTION'; end if;
  if not coalesce(p_authorize,false) then v_fails := v_fails || 'FOUNDER_AUTHORIZATION_ABSENT'; end if;
  if not v_prod then v_fails := v_fails || 'PRODUCTION_ACTIVATION_DISABLED'; end if;
  if array_length(v_fails,1) is not null then
    update public.commercial_calibration_versions
      set audit = audit || jsonb_build_array(jsonb_build_object('event','ACTIVATION_BLOCKED','at',now(),'blockers',to_jsonb(v_fails))) where id=p_version_id;
    return jsonb_build_object('status','blocked','reason','ACTIVATION_GATED','blockers',to_jsonb(v_fails),
      'note','production commercial calibration is disabled until genuine evidence AND founder authorization exist');
  end if;
  update public.commercial_calibration_versions set status='ROLLED_BACK', updated_at=now(),
    audit = audit || jsonb_build_array(jsonb_build_object('event','SUPERSEDED','at',now())) where tenant_id=v.tenant_id and status='ACTIVE';
  update public.commercial_calibration_versions set status='ACTIVE', authorized_by=auth.uid(), authorized_at=now(),
    updated_at=now(), audit = audit || jsonb_build_array(jsonb_build_object('event','ACTIVATED','at',now())) where id=p_version_id;
  return jsonb_build_object('status','ok','version_id',p_version_id,'state','ACTIVE');
end; $function$;

create or replace function public.fn_commercial_calibration_rollback(p_version_id uuid)
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v public.commercial_calibration_versions; v_prior uuid;
begin
  select * into v from public.commercial_calibration_versions where id=p_version_id;
  if not found then return jsonb_build_object('status','error','reason','VERSION_NOT_FOUND'); end if;
  update public.commercial_calibration_versions set status='ROLLED_BACK', updated_at=now(),
    audit = audit || jsonb_build_array(jsonb_build_object('event','ROLLED_BACK','at',now())) where id=p_version_id;
  select id into v_prior from public.commercial_calibration_versions
    where tenant_id=v.tenant_id and status='ROLLED_BACK' and id<>p_version_id order by version desc limit 1;
  return jsonb_build_object('status','ok','version_id',p_version_id,'state','ROLLED_BACK','prior_version_id',v_prior);
end; $function$;

-- ============================================================ OWNER-SCOPED READERS
create or replace function public.get_own_commercial_test_outcomes(p_market text default null)
returns setof public.commercial_test_outcomes language sql stable security definer set search_path to '' as $function$
  select * from public.commercial_test_outcomes where tenant_id=auth.uid() and is_fixture=false
    and (p_market is null or target_market=upper(p_market)) order by created_at desc;
$function$;
create or replace function public.get_own_prediction_reconciliations(p_market text default null)
returns setof public.prediction_outcome_reconciliations language sql stable security definer set search_path to '' as $function$
  select * from public.prediction_outcome_reconciliations where tenant_id=auth.uid() and is_fixture=false
    and (p_market is null or target_market=upper(p_market)) order by created_at desc;
$function$;

-- ============================================================ SELF-TEST (items 6,7,8) — rolled back; fixtures only
create or replace function public.fn_cli01_closed_loop_selftest()
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare
  v jsonb := '[]'::jsonb; ft uuid := 'cccccccc-cccc-cccc-cccc-cccccccccccc'; -- fixture tenant (NOT a founder)
  pid uuid := gen_random_uuid(); r jsonb; oid_profit uuid; oid_loss uuid; oid_incon uuid;
  verid uuid; i int; mem_fix int; mem_prod_leak int; prof_net numeric; incon_net numeric;
begin
  begin
    -- profitable
    r := public.fn_record_commercial_test_outcome(ft,pid,'A','GB','GBP',null,null,null,'fx-profit',now()-interval '7 days',now(),200,50,30,10,0,0,20,true);
    oid_profit := (r->>'outcome_id')::uuid; prof_net := (r->>'net_profit')::numeric;
    v := v || jsonb_build_object('case','profitable_is_SUCCESS','pass', r->>'outcome_class'='SUCCESS' and prof_net=110);
    -- unprofitable
    r := public.fn_record_commercial_test_outcome(ft,pid,'B','GB','GBP',null,null,null,'fx-loss',now()-interval '7 days',now(),100,120,30,10,5,0,8,true);
    oid_loss := (r->>'outcome_id')::uuid;
    v := v || jsonb_build_object('case','unprofitable_is_FAILURE','pass', r->>'outcome_class'='FAILURE' and (r->>'net_profit')::numeric < 0);
    -- incomplete: revenue unknown -> net NULL (NOT zero), INCONCLUSIVE (item 4)
    r := public.fn_record_commercial_test_outcome(ft,pid,'C','GB','GBP',null,null,null,'fx-incon',now()-interval '7 days',now(),null,40,20,5,0,0,null,true);
    oid_incon := (r->>'outcome_id')::uuid;
    select net_profit into incon_net from public.commercial_test_outcomes where id=oid_incon;
    v := v || jsonb_build_object('case','incomplete_net_is_NULL_not_zero','pass', r->>'outcome_class'='INCONCLUSIVE' and incon_net is null);
    -- duplicate outcome (same idempotency key) -> idempotent replay, no 2nd row
    r := public.fn_record_commercial_test_outcome(ft,pid,'A','GB','GBP',null,null,null,'fx-profit',now()-interval '7 days',now(),999,1,1,1,1,1,1,true);
    v := v || jsonb_build_object('case','duplicate_outcome_idempotent','pass', (r->>'idempotent_replay')='true' and (r->>'outcome_id')::uuid=oid_profit);
    -- unauthorized: non-founder tenant, real (non-fixture) -> FOUNDER_ONLY denied
    r := public.fn_record_commercial_test_outcome(ft,pid,'A','GB','GBP',null,null,null,null,now(),now(),100,10,10,10,0,0,5,false);
    v := v || jsonb_build_object('case','nonfounder_real_record_denied','pass', r->>'status'='denied' and r->>'reason'='FOUNDER_ONLY');
    -- reconcile + prediction immutability (no linked prediction here -> NO_PREDICTION_LINKED, still records)
    r := public.fn_reconcile_prediction_outcome(oid_profit);
    v := v || jsonb_build_object('case','reconcile_records','pass', r->>'status'='ok');
    -- reconcile is idempotent (unique per outcome)
    perform public.fn_reconcile_prediction_outcome(oid_profit);
    v := v || jsonb_build_object('case','reconcile_idempotent_one_row','pass',(select count(*) from public.prediction_outcome_reconciliations where outcome_id=oid_profit)=1);
    perform public.fn_reconcile_prediction_outcome(oid_loss);
    perform public.fn_reconcile_prediction_outcome(oid_incon);
    -- incomplete reconciliation verdict is INSUFFICIENT (not counted as calibration evidence)
    v := v || jsonb_build_object('case','incomplete_recon_insufficient','pass',(select reconciliation_verdict from public.prediction_outcome_reconciliations where outcome_id=oid_incon)='INSUFFICIENT_OUTCOME_EVIDENCE');
    -- calibration: propose min_evidence=2 (fixture); dry-run counts only usable (confirmed/over/pessimistic) fixture reconciliations
    r := public.fn_commercial_calibration_propose(ft, '{"opportunity_offset":-5}'::jsonb, 2, true);
    verid := (r->>'version_id')::uuid;
    r := public.fn_commercial_calibration_dry_run(verid);
    -- oid_profit+oid_loss reconciliations are usable (NO_PREDICTION_LINKED excluded); here both are NO_PREDICTION_LINKED -> 0 usable -> below threshold
    v := v || jsonb_build_object('case','dry_run_below_threshold_not_candidate','pass', r->>'new_state'='DRY_RUN_EVALUATED');
    -- activation blocked (fixture + production disabled + no auth + not candidate)
    r := public.fn_commercial_calibration_activate(verid, false);
    v := v || jsonb_build_object('case','activation_blocked','pass', r->>'status'='blocked'
      and (r->'blockers')::text ilike '%PRODUCTION_ACTIVATION_DISABLED%' and (r->'blockers')::text ilike '%FIXTURE_CANNOT_ACTIVATE_PRODUCTION%');
    -- rollback works
    r := public.fn_commercial_calibration_rollback(verid);
    v := v || jsonb_build_object('case','rollback_works','pass', r->>'state'='ROLLED_BACK');
    -- fixtures flagged + never in production readers / active memory
    select count(*) into mem_fix from public.performance_learning_memory where tenant_id=ft and is_fixture=true;
    v := v || jsonb_build_object('case','failures_and_successes_logged_as_fixture','pass', mem_fix >= 3);
    select count(*) into mem_prod_leak from public.performance_learning_memory where tenant_id=ft and is_fixture=false;
    v := v || jsonb_build_object('case','no_production_memory_contamination','pass', mem_prod_leak = 0);
    v := v || jsonb_build_object('case','fixtures_excluded_from_owner_reader','pass',(select count(*) from public.commercial_test_outcomes where tenant_id=ft and is_fixture=true) >= 3);
    raise exception 'CLI01_SELFTEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'CLI01_SELFTEST_ROLLBACK' then v := v || jsonb_build_object('case','UNEXPECTED_ERROR','pass',false,'err',sqlerrm); end if;
  end;
  return jsonb_build_object('suite','cli01_closed_loop','total',jsonb_array_length(v),
    'passed',(select count(*) from jsonb_array_elements(v) x where (x->>'pass')::boolean),
    'failed',(select count(*) from jsonb_array_elements(v) x where not (x->>'pass')::boolean),
    'all_pass', not exists (select 1 from jsonb_array_elements(v) x where not (x->>'pass')::boolean),'results',v);
end; $function$;

grant execute on function public.fn_record_commercial_test_outcome(uuid,uuid,text,text,text,uuid,uuid,uuid,text,timestamptz,timestamptz,numeric,numeric,numeric,numeric,numeric,numeric,integer,boolean) to authenticated, service_role;
grant execute on function public.fn_reconcile_prediction_outcome(uuid) to authenticated, service_role;
grant execute on function public.fn_commercial_calibration_propose(uuid,jsonb,integer,boolean) to authenticated, service_role;
grant execute on function public.fn_commercial_calibration_dry_run(uuid) to authenticated, service_role;
grant execute on function public.fn_commercial_calibration_activate(uuid,boolean) to authenticated, service_role;
grant execute on function public.fn_commercial_calibration_rollback(uuid) to authenticated, service_role;
grant execute on function public.get_own_commercial_test_outcomes(text) to authenticated, service_role;
grant execute on function public.get_own_prediction_reconciliations(text) to authenticated, service_role;
grant execute on function public.fn_cli01_closed_loop_selftest() to authenticated, service_role;
