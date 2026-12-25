-- mig_575 (APPLIED 2026-12-25):
-- (1) FIX fn_stamp_commerce_visibility: attached to BOTH commerce_products and commerce_signals but read
--     NEW.signal_type directly -> errored ("record new has no field signal_type") for commerce_products rows
--     owned by the global-intelligence uid (exact-variant selftest fixtures + any global-catalogue product).
--     Read signal_type via to_jsonb(NEW) so it is null-safe on tables without the column. Behaviour identical.
-- (2) fn_cross_supplier_exact_variant_upgrade_sweep: completes the BE388 supplier-first -> qualification wiring.
--     The exact-variant engine already returns exact:true for supplier-first (CJ-native) generics WITHOUT a GTIN,
--     but that was never materialised onto commerce_cross_supplier_identity.variant_verified/identity_tier, so
--     cq01 never saw it. This sweep re-runs fn_cross_supplier_exact_variant_check at PRODUCTION freshness and,
--     ONLY when it genuinely returns exact:true, upgrades the bound CJ-native row to EXACT_VARIANT_VERIFIED (the
--     existing auto-materialize trigger then projects the concrete resolution). Non-chargeable; stored data only;
--     no GTIN required (CJ_NATIVE_NAMESPACE / AUTHORITATIVE_SUPPLIER_REF honoured).

create or replace function public.fn_stamp_commerce_visibility()
 returns trigger language plpgsql security definer set search_path to ''
as $function$
declare
  v_token text;
  v_vis   text := 'TENANT_PRIVATE';
  v_signal_type text := to_jsonb(NEW)->>'signal_type';   -- null-safe across both trigger tables
begin
  if NEW.user_id = public.fn_global_intelligence_uid() then
    if v_signal_type is not null and v_signal_type ilike '%CLICKSTREAM%' then
      v_vis := 'TENANT_PRIVATE';
    else
      v_token := upper(btrim(coalesce(
                   NEW.provenance->>'source',
                   NEW.provenance->>'provider',
                   NEW.provenance->>'derivation', '')));
      if v_token <> '' and exists (
           select 1 from public.catalogue_source_rights r
           where upper(r.source_provider) = v_token
             and r.shared_pool_display_cleared is true
         ) then
        v_vis := 'GLOBAL_SAFE';
      else
        v_vis := 'TENANT_PRIVATE';
      end if;
    end if;
  else
    v_vis := 'TENANT_PRIVATE';
  end if;
  NEW.visibility := v_vis;
  return NEW;
end; $function$;

create or replace function public.fn_cross_supplier_exact_variant_upgrade_sweep(
  p_max_age_days integer default 30, p_limit integer default 200)
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
declare r record; v_exact jsonb; v_checked int := 0; v_upgraded int := 0; v_results jsonb := '[]'::jsonb;
begin
  for r in
    select csi.id, csi.tenant_id, csi.opportunity_product_id pid, csi.market,
           coalesce(csi.source,'cjdropshipping') source, csi.supplier_product_id
    from public.commerce_cross_supplier_identity csi
    join public.commerce_products cp
      on cp.id = csi.opportunity_product_id and cp.user_id = csi.tenant_id
    where coalesce(csi.bound,false) = true
      and upper(coalesce(csi.identity_tier,'')) <> 'EXACT_VARIANT_VERIFIED'
      and cp.product_identity like 'candidate:pid:cjdropshipping:%'
      and coalesce(csi.supplier_product_id,'') <> ''
    order by csi.updated_at desc nulls last
    limit greatest(1, least(500, p_limit))
  loop
    v_checked := v_checked + 1;
    v_exact := public.fn_cross_supplier_exact_variant_check(
                 r.tenant_id, r.pid, r.market, r.source, r.supplier_product_id, false, p_max_age_days);
    if coalesce((v_exact->>'exact')::boolean, false) then
      update public.commerce_cross_supplier_identity
        set identity_tier   = 'EXACT_VARIANT_VERIFIED',
            variant_verified = true,
            evidence = coalesce(evidence,'{}'::jsonb)
                       || jsonb_build_object('exact_variant_upgrade', v_exact, 'upgraded_at', now(),
                            'basis','fn_cross_supplier_exact_variant_check passed at production freshness'),
            updated_at = now()
        where id = r.id;
      v_upgraded := v_upgraded + 1;
      v_results := v_results || jsonb_build_array(jsonb_build_object(
        'product', left(r.pid::text,8), 'market', r.market, 'outcome','UPGRADED_EXACT_VARIANT_VERIFIED',
        'variant_sku', v_exact->>'variant_sku', 'identity_method', v_exact->>'product_identity_method'));
    else
      v_results := v_results || jsonb_build_array(jsonb_build_object(
        'product', left(r.pid::text,8), 'market', r.market, 'outcome','not_exact',
        'reasons', v_exact->'reasons'));
    end if;
  end loop;
  return jsonb_build_object('ok', true, 'checked', v_checked, 'upgraded', v_upgraded,
    'max_age_days', p_max_age_days, 'results', v_results,
    'note','Upgrades bound supplier-first (CJ-native) cross-identities to EXACT_VARIANT_VERIFIED ONLY when the exact-variant engine passes at production freshness. Non-chargeable; no provider call; no GTIN required.');
end; $function$;

revoke all on function public.fn_cross_supplier_exact_variant_upgrade_sweep(integer,integer) from public;
grant execute on function public.fn_cross_supplier_exact_variant_upgrade_sweep(integer,integer) to service_role;
