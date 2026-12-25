-- mig_573: PricesAPI zero-credit catalogue integration + zero-credit-read governance correction.
-- (1) ZEROCREDIT_READS authorization row (founder-owned, active, max_calls=0) — authorizes ONLY the free
--     limits+catalog reads even when no chargeable budget is active. Reuses the AUTOMATION secret hash.
-- (2) fn_pricesapi_catalog_resolve — founder-gated resolver -> edge catalog action (0 cr), identity-class each
--     candidate (EXACT impossible without a shared identifier), persist stable ids + coverage + classification.
--     (superseded by mig_574, which parses the raw result.products[] for seller + coverage metadata)
-- (3) fn_pricesapi_catalog_governance_selftest — non-live invariant checks.

do $mig$
begin
  if not exists (select 1 from public.provider_call_budget
                 where provider='PRICESAPI' and market='ZEROCREDIT_READS') then
    insert into public.provider_call_budget
      (provider, user_id, market, max_calls, consumed_calls, active, expires_at, approval_key, note)
    select 'PRICESAPI', '7c8ddf9d-172c-4a89-a402-bb7066228b61', 'ZEROCREDIT_READS', 0, 0, true, null,
           b.approval_key,
           'mig_573 zero-credit-read authorization: authorizes ONLY free /account/limits + /products/catalog '
           ||'(0 credits); max_calls=0 so no spend possible; works when chargeable budgets are inactive.'
    from public.provider_call_budget b
    where b.provider='PRICESAPI' and b.market='AUTOMATION' and b.approval_key is not null
    order by b.created_at desc limit 1;
  end if;
end $mig$;

create or replace function public.fn_pricesapi_catalog_governance_selftest() returns jsonb
language plpgsql security definer set search_path to ''
as $fn$
declare v jsonb := '[]'::jsonb; v_pass int := 0; v_fail int := 0; v_ok boolean; v_bind jsonb; v_cnt int;
begin
  select count(*) into v_cnt from public.provider_call_budget
   where provider='PRICESAPI' and market='ZEROCREDIT_READS' and active=true
     and user_id='7c8ddf9d-172c-4a89-a402-bb7066228b61' and max_calls=0;
  v_ok := (v_cnt = 1);
  v := v || jsonb_build_array(jsonb_build_object('check','zerocredit_read_row_present_maxcalls0','pass',v_ok,'count',v_cnt));
  if v_ok then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

  select exists(
    select 1 from public.provider_call_budget z
    join public.provider_call_budget a
      on a.provider='PRICESAPI' and a.market='AUTOMATION' and a.approval_key=z.approval_key
    where z.provider='PRICESAPI' and z.market='ZEROCREDIT_READS') into v_ok;
  v := v || jsonb_build_array(jsonb_build_object('check','zerocredit_read_key_matches_automation_secret','pass',v_ok));
  if v_ok then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

  v_bind := public.fn_pricesapi_identity_bind('Acme Widget 3000 Blue','', 'Acme Widget 3000 Blue','cat-123', false);
  v_ok := coalesce((v_bind->>'bind_allowed')::boolean,false) = false
          and upper(coalesce(v_bind->>'pricesapi_evidence_class','')) <> 'EXACT_PRODUCT_MATCH';
  v := v || jsonb_build_array(jsonb_build_object('check','catalogue_id_never_proves_exact','pass',v_ok,'class',v_bind->>'pricesapi_evidence_class'));
  if v_ok then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

  v_bind := public.fn_pricesapi_identity_bind('Acme Widget 3000 Blue','GTIN123', 'Acme Widget 3000 Blue','GTIN123', true);
  v_ok := upper(coalesce(v_bind->>'match_class','')) in ('EXACT_PRODUCT','CLOSE_COMPARABLE','AMBIGUOUS','NO_MATCH');
  v := v || jsonb_build_array(jsonb_build_object('check','identity_engine_responsive','pass',v_ok,'class',v_bind->>'match_class'));
  if v_ok then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

  return jsonb_build_object('suite','fn_pricesapi_catalog_governance_selftest','pass',v_pass,'fail',v_fail,'checks',v);
end; $fn$;

-- Resolver defined in mig_574 (raw-envelope parsing with seller + coverage extraction).
