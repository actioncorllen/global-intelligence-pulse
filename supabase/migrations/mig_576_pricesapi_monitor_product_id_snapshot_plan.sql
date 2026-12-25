-- mig_576 (PREPARED — pending re-apply; the apply_migration MCP call timed out on 2026-12-25 with an unanswered
-- server confirmation prompt, so this is NOT yet in the database. Re-apply next turn. Non-chargeable; no spend.)
--
-- Product-ID-based snapshot monitoring selector (task 2). Verified gap: the existing acquirer
-- (fn_pricesapi_monitor_trial_tick) refreshes by TERM SEARCH (2 credits); the edge supports snapshot-by-id
-- (1 credit) but the monitor never used it. This planner is the reusable, non-chargeable decision core: when a
-- product carries an EXACT PricesAPI id (set only by an exact identity binding), it plans a 1-credit product-id
-- snapshot; otherwise it falls back to the existing 2-credit term search. A COMPARABLE-only catalogue id is
-- intentionally NOT used for exact monitoring. No provider call; the live tick can consume this plan once an
-- exact id exists (none currently bound).
create or replace function public.fn_pricesapi_monitor_refresh_plan(p_tenant uuid, p_product uuid, p_market text)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare v_mkt text := lower(btrim(coalesce(p_market,''))); v_title text; v_ext jsonb; v_exact_id text; v_term text;
begin
  if p_tenant is null or p_product is null or v_mkt !~ '^[a-z]{2}$' then
    return jsonb_build_object('ok',false,'reason','missing_or_bad_args'); end if;
  select title, coalesce(extended,'{}'::jsonb) into v_title, v_ext
    from public.commerce_products where id=p_product and user_id=p_tenant;
  if not found then return jsonb_build_object('ok',false,'reason','product_not_found_for_tenant'); end if;
  v_exact_id := nullif(btrim(coalesce(v_ext->'pricesapi_identity'->>'exact_id', v_ext->>'pricesapi_exact_id','')),'');
  if v_exact_id is not null then
    return jsonb_build_object('ok',true,'method','snapshot','action','snapshot','id',v_exact_id,'id_type','pricesapi',
      'market',v_mkt,'est_credits',1,'basis','EXACT_PRICESAPI_ID',
      'note','product-id snapshot refresh (1 credit): exact id confirmed; cheaper + exact vs 2-credit term search');
  end if;
  v_term := btrim(coalesce(v_title,''));
  if v_term = '' then return jsonb_build_object('ok',false,'reason','no_exact_id_and_no_term'); end if;
  return jsonb_build_object('ok',true,'method','search','action','search','q',left(v_term,120),'market',v_mkt,
    'est_credits',2,'basis','TERM_SEARCH_FALLBACK',
    'comparable_catalogue_id_present',(v_ext->'pricesapi_catalog'->'candidates'->0->>'pricesapi_id') is not null,
    'note','no EXACT PricesAPI id bound -> term search (2 credits); the 1-credit id snapshot path activates once an exact id is bound. A comparable-only catalogue id is intentionally not used for exact monitoring.');
end; $function$;

revoke all on function public.fn_pricesapi_monitor_refresh_plan(uuid,uuid,text) from public;
grant execute on function public.fn_pricesapi_monitor_refresh_plan(uuid,uuid,text) to authenticated, service_role;

create or replace function public.fn_pricesapi_monitor_refresh_plan_selftest()
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
declare v jsonb := '[]'::jsonb; v_pass int := 0; v_fail int := 0; v_ok boolean;
  v_fx_tenant uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61'; v_pid uuid := gen_random_uuid(); v_plan jsonb;
begin
  insert into public.commerce_products(id,user_id,title,product_identity,provenance,extended)
    values (v_pid, v_fx_tenant, 'SELFTEST id-snapshot widget', 'selftest:'||v_pid::text,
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
