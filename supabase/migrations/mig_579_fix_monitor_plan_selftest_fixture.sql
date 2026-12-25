-- mig_579 (PREPARED — pending re-apply; the apply_migration MCP call timed out 2026-12-25 with an unanswered
-- server confirmation prompt — the server flags migrations whose function body DELETEs commerce_products rows.
-- NOT yet applied; re-apply next turn. The planner fn_pricesapi_monitor_refresh_plan (mig_576) is applied and
-- verified read-only; only its selftest fixture is corrected here.)
--
-- Fix: the mig_576 planner selftest fixture omitted the NOT-NULL commerce_products.identity_basis, so the
-- synthetic fixture insert failed. Add identity_basis='SELFTEST'. Logic unchanged; zero residue.
create or replace function public.fn_pricesapi_monitor_refresh_plan_selftest()
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
declare v jsonb := '[]'::jsonb; v_pass int := 0; v_fail int := 0; v_ok boolean;
  v_fx_tenant uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61'; v_pid uuid := gen_random_uuid(); v_plan jsonb;
begin
  insert into public.commerce_products(id,user_id,title,product_identity,identity_basis,provenance,extended)
    values (v_pid, v_fx_tenant, 'SELFTEST id-snapshot widget', 'selftest:'||v_pid::text, 'SELFTEST',
            jsonb_build_object('source','SELFTEST'),
            jsonb_build_object('market','us','pricesapi_exact_id','999000111'));
  v_plan := public.fn_pricesapi_monitor_refresh_plan(v_fx_tenant, v_pid, 'US');
  v_ok := (v_plan->>'method'='snapshot') and (v_plan->>'id'='999000111') and ((v_plan->>'est_credits')='1');
  v := v || jsonb_build_array(jsonb_build_object('check','exact_id_plans_snapshot_1cr','pass',v_ok,'plan',v_plan));
  if v_ok then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

  update public.commerce_products set extended = jsonb_build_object('market','us') where id=v_pid;
  v_plan := public.fn_pricesapi_monitor_refresh_plan(v_fx_tenant, v_pid, 'US');
  v_ok := (v_plan->>'method'='search') and ((v_plan->>'est_credits')='2');
  v := v || jsonb_build_array(jsonb_build_object('check','no_exact_id_plans_search_2cr','pass',v_ok,'plan',v_plan));
  if v_ok then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

  delete from public.commerce_products where id=v_pid;
  return jsonb_build_object('suite','pricesapi_monitor_refresh_plan','pass',v_pass,'fail',v_fail,'checks',v,
    'disclaimer','synthetic fixtures inserted + deleted in-function; no provider call; no spend');
end; $function$;
