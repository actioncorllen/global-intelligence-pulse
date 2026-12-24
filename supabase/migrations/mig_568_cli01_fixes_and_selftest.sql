-- mig_568 — CLI.01 defect fixes + upgraded self-test (follows mig_567)
-- (1) fn_commercial_calibration_activate: fix text[] append (array literal error) via array_append.
-- (2) fn_cli01_closed_loop_selftest: link fixture prediction snapshots so verdicts, prediction
--     immutability and the CANDIDATE->gated-activation path are genuinely exercised. Fixtures only;
--     whole suite rolls back (no contamination).

create or replace function public.fn_commercial_calibration_activate(p_version_id uuid, p_authorize boolean default false)
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v public.commercial_calibration_versions; v_prod boolean; v_fails text[] := '{}';
begin
  select * into v from public.commercial_calibration_versions where id=p_version_id;
  if not found then return jsonb_build_object('status','error','reason','VERSION_NOT_FOUND'); end if;
  select coalesce(production_enabled,false) into v_prod from public.commercial_calibration_control where tenant_id=v.tenant_id;
  v_prod := coalesce(v_prod,false);
  if v.status <> 'CANDIDATE' then v_fails := array_append(v_fails,'NOT_CANDIDATE'); end if;
  if v.evidence_count < v.min_evidence_threshold then v_fails := array_append(v_fails,'INSUFFICIENT_EVIDENCE'); end if;
  if v.is_fixture then v_fails := array_append(v_fails,'FIXTURE_CANNOT_ACTIVATE_PRODUCTION'); end if;
  if not coalesce(p_authorize,false) then v_fails := array_append(v_fails,'FOUNDER_AUTHORIZATION_ABSENT'); end if;
  if not v_prod then v_fails := array_append(v_fails,'PRODUCTION_ACTIVATION_DISABLED'); end if;
  if array_length(v_fails,1) is not null then
    update public.commercial_calibration_versions set audit = audit || jsonb_build_array(jsonb_build_object('event','ACTIVATION_BLOCKED','at',now(),'blockers',to_jsonb(v_fails))) where id=p_version_id;
    return jsonb_build_object('status','blocked','reason','ACTIVATION_GATED','blockers',to_jsonb(v_fails),'note','production commercial calibration disabled until genuine evidence AND founder authorization exist');
  end if;
  update public.commercial_calibration_versions set status='ROLLED_BACK', updated_at=now(), audit = audit || jsonb_build_array(jsonb_build_object('event','SUPERSEDED','at',now())) where tenant_id=v.tenant_id and status='ACTIVE';
  update public.commercial_calibration_versions set status='ACTIVE', authorized_by=auth.uid(), authorized_at=now(), updated_at=now(), audit = audit || jsonb_build_array(jsonb_build_object('event','ACTIVATED','at',now())) where id=p_version_id;
  return jsonb_build_object('status','ok','version_id',p_version_id,'state','ACTIVE');
end; $function$;

create or replace function public.fn_cli01_closed_loop_selftest()
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare
  v jsonb := '[]'::jsonb; ft uuid := 'cccccccc-cccc-cccc-cccc-cccccccccccc';
  pid uuid; r jsonb; oid_profit uuid; oid_loss uuid; oid_incon uuid; verid uuid;
  pred_profit uuid; pred_loss uuid; pred_incon uuid; h1 text; h2 text; fnd uuid;
  mem_fix int; mem_prod_leak int; prof_net numeric; incon_net numeric;
begin
  begin
    select auth_user_id into fnd from public.founder_principals where active limit 1; -- real auth user (FK); rolled back
    select id into pid from public.commerce_products where user_id=fnd limit 1;        -- real product (FK); rolled back
    insert into public.commerce_prediction_snapshots(user_id,product_id,target_market,evidence_version,classification,recommendation,break_even_cpa,decision,provenance)
      values (fnd,pid,'GB','fx1','FIXTURE','GO',12,'{"state":"FIXTURE"}'::jsonb,'{}'::jsonb) returning id into pred_profit;
    insert into public.commerce_prediction_snapshots(user_id,product_id,target_market,evidence_version,classification,recommendation,break_even_cpa,decision,provenance)
      values (fnd,pid,'GB','fx2','FIXTURE','GO',8,'{"state":"FIXTURE"}'::jsonb,'{}'::jsonb) returning id into pred_loss;
    insert into public.commerce_prediction_snapshots(user_id,product_id,target_market,evidence_version,classification,recommendation,break_even_cpa,decision,provenance)
      values (fnd,pid,'GB','fx3','FIXTURE','GO',10,'{"state":"FIXTURE"}'::jsonb,'{}'::jsonb) returning id into pred_incon;

    r := public.fn_record_commercial_test_outcome(ft,pid,'A','GB','GBP',pred_profit,null,null,'fx-profit',now()-interval '7 days',now(),200,50,30,10,0,0,20,true);
    oid_profit := (r->>'outcome_id')::uuid; prof_net := (r->>'net_profit')::numeric;
    v := v || jsonb_build_object('case','profitable_is_SUCCESS','pass', r->>'outcome_class'='SUCCESS' and prof_net=110);
    r := public.fn_record_commercial_test_outcome(ft,pid,'B','GB','GBP',pred_loss,null,null,'fx-loss',now()-interval '7 days',now(),100,120,30,10,5,0,8,true);
    oid_loss := (r->>'outcome_id')::uuid;
    v := v || jsonb_build_object('case','unprofitable_is_FAILURE','pass', r->>'outcome_class'='FAILURE' and (r->>'net_profit')::numeric < 0);
    r := public.fn_record_commercial_test_outcome(ft,pid,'C','GB','GBP',pred_incon,null,null,'fx-incon',now()-interval '7 days',now(),null,40,20,5,0,0,null,true);
    oid_incon := (r->>'outcome_id')::uuid;
    select net_profit into incon_net from public.commercial_test_outcomes where id=oid_incon;
    v := v || jsonb_build_object('case','incomplete_net_is_NULL_not_zero','pass', r->>'outcome_class'='INCONCLUSIVE' and incon_net is null);
    r := public.fn_record_commercial_test_outcome(ft,pid,'A','GB','GBP',pred_profit,null,null,'fx-profit',now()-interval '7 days',now(),999,1,1,1,1,1,1,true);
    v := v || jsonb_build_object('case','duplicate_outcome_idempotent','pass', (r->>'idempotent_replay')='true' and (r->>'outcome_id')::uuid=oid_profit);
    r := public.fn_record_commercial_test_outcome(ft,pid,'A','GB','GBP',null,null,null,null,now(),now(),100,10,10,10,0,0,5,false);
    v := v || jsonb_build_object('case','nonfounder_real_record_denied','pass', r->>'status'='denied' and r->>'reason'='FOUNDER_ONLY');

    -- prediction immutability across reconciliation (item 4)
    select md5(cps::text) into h1 from public.commerce_prediction_snapshots cps where id=pred_profit;
    r := public.fn_reconcile_prediction_outcome(oid_profit);
    v := v || jsonb_build_object('case','reconcile_confirmed','pass', r->>'verdict'='PREDICTION_CONFIRMED');
    select md5(cps::text) into h2 from public.commerce_prediction_snapshots cps where id=pred_profit;
    v := v || jsonb_build_object('case','prediction_row_immutable','pass', h1 = h2);
    perform public.fn_reconcile_prediction_outcome(oid_profit);
    v := v || jsonb_build_object('case','reconcile_idempotent_one_row','pass',(select count(*) from public.prediction_outcome_reconciliations where outcome_id=oid_profit)=1);
    perform public.fn_reconcile_prediction_outcome(oid_loss);
    perform public.fn_reconcile_prediction_outcome(oid_incon);
    v := v || jsonb_build_object('case','loss_recon_overoptimistic','pass',(select reconciliation_verdict from public.prediction_outcome_reconciliations where outcome_id=oid_loss)='PREDICTION_OVEROPTIMISTIC');
    v := v || jsonb_build_object('case','incomplete_recon_insufficient','pass',(select reconciliation_verdict from public.prediction_outcome_reconciliations where outcome_id=oid_incon)='INSUFFICIENT_OUTCOME_EVIDENCE');

    -- calibration: 2 usable (confirmed + overoptimistic), min=2 -> CANDIDATE
    r := public.fn_commercial_calibration_propose(ft, '{"opportunity_offset":-5}'::jsonb, 2, true);
    verid := (r->>'version_id')::uuid;
    r := public.fn_commercial_calibration_dry_run(verid);
    v := v || jsonb_build_object('case','dry_run_meets_threshold_candidate','pass', r->>'new_state'='CANDIDATE' and (r->'dry_run'->>'evidence_count')::int=2);
    -- below-threshold variant: fresh version with min=99 -> not candidate
    r := public.fn_commercial_calibration_propose(ft, '{"x":1}'::jsonb, 99, true);
    r := public.fn_commercial_calibration_dry_run((r->>'version_id')::uuid);
    v := v || jsonb_build_object('case','dry_run_below_threshold_not_candidate','pass', r->>'new_state'='DRY_RUN_EVALUATED');
    -- activation blocked despite CANDIDATE (production disabled + fixture + no auth); NOT_CANDIDATE must be absent
    r := public.fn_commercial_calibration_activate(verid, false);
    v := v || jsonb_build_object('case','activation_blocked_despite_candidate','pass', r->>'status'='blocked'
      and (r->'blockers')::text ilike '%PRODUCTION_ACTIVATION_DISABLED%'
      and (r->'blockers')::text ilike '%FIXTURE_CANNOT_ACTIVATE_PRODUCTION%'
      and (r->'blockers')::text not ilike '%NOT_CANDIDATE%');
    r := public.fn_commercial_calibration_rollback(verid);
    v := v || jsonb_build_object('case','rollback_works','pass', r->>'state'='ROLLED_BACK');

    select count(*) into mem_fix from public.performance_learning_memory where tenant_id=ft and is_fixture=true;
    v := v || jsonb_build_object('case','failures_and_successes_logged_as_fixture','pass', mem_fix >= 3);
    select count(*) into mem_prod_leak from public.performance_learning_memory where tenant_id=ft and is_fixture=false;
    v := v || jsonb_build_object('case','no_production_memory_contamination','pass', mem_prod_leak = 0);
    raise exception 'CLI01_SELFTEST_ROLLBACK';
  exception when others then
    if sqlerrm <> 'CLI01_SELFTEST_ROLLBACK' then v := v || jsonb_build_object('case','UNEXPECTED_ERROR','pass',false,'err',sqlerrm); end if;
  end;
  return jsonb_build_object('suite','cli01_closed_loop','total',jsonb_array_length(v),
    'passed',(select count(*) from jsonb_array_elements(v) x where (x->>'pass')::boolean),
    'failed',(select count(*) from jsonb_array_elements(v) x where not (x->>'pass')::boolean),
    'all_pass', not exists (select 1 from jsonb_array_elements(v) x where not (x->>'pass')::boolean),'results',v);
end; $function$;
