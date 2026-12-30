-- mig_615 — surface each eligible reference's fidelity (provenance->>'fidelity') so the plan always shows the
-- GEOMETRY_GUIDE vs EXACT_APPEARANCE caveat honestly. Replaces fn_pia_eligible_references from mig_613.
create or replace function public.fn_pia_eligible_references(p_product_id uuid)
returns jsonb language sql stable security definer set search_path to '' as $$
  with assets as (
    select m.id, m.rights_state, m.source_type, m.provenance,
           public.fn_asset_rights_class(m.rights_state, coalesce(m.provider, m.source_type), coalesce(m.provenance,'{}'::jsonb)) as cls,
           coalesce(m.provenance->>'fidelity', case when m.source_type ilike 'STRATELOQ_ORIGINAL%' then 'GEOMETRY_GUIDE' else 'EXACT_APPEARANCE' end) as fidelity
    from public.media_assets m
    where m.product_id = p_product_id and m.tenant_id = auth.uid()
  )
  select jsonb_build_object(
    'product_id', p_product_id,
    'eligible_count', (select count(*) from assets where cls in ('CUSTOMER_OWNED','EXPLICITLY_LICENSED')),
    'eligible', coalesce((select jsonb_agg(jsonb_build_object('asset_id',id,'class',cls,'rights_state',rights_state,'fidelity',fidelity)) from assets where cls in ('CUSTOMER_OWNED','EXPLICITLY_LICENSED')),'[]'),
    'best_fidelity', (select case when bool_or(fidelity='EXACT_APPEARANCE') then 'EXACT_APPEARANCE' when bool_or(fidelity='GEOMETRY_GUIDE') then 'GEOMETRY_GUIDE' else null end from assets where cls in ('CUSTOMER_OWNED','EXPLICITLY_LICENSED')),
    'ineligible_supplier_count', (select count(*) from assets where cls not in ('CUSTOMER_OWNED','EXPLICITLY_LICENSED')),
    'note', 'Eligible AI reference/seed = CUSTOMER_OWNED or EXPLICITLY_LICENSED only. Supplier-provided images are ai_input-blocked (no PAL bypass). Product names never infer appearance. GEOMETRY_GUIDE seeds need Benchmark v1.0 comparison + founder identity acceptance.'
  );
$$;
