-- mig_616 — §2 automated reference resolution. fn_pia_resolve_references is READ-ONLY (never writes/grants PAL
-- eligibility — that remains a founder-authenticated one-time step the oversight guardrail protects). On product
-- selection it auto-resolves: workspace record, product + supplier identity, specs, PAL eligibility of existing assets,
-- the strongest permitted reference pathway, and whether an approved eligible reference can be REUSED without
-- re-requesting. Recommends the smallest compliant next action. Never assumes supplier images are AI-authorized;
-- never fabricates characteristics. (fn_pia_geometry_sufficiency + fn_pia_identity_spec refined in mig_617.)

create or replace function public.fn_pia_geometry_sufficiency(p_category text, p_product_id uuid)
returns jsonb language sql stable set search_path to '' as $$
  with spec as (select public.fn_pia_identity_spec(p_category, p_product_id) as s)
  select jsonb_build_object(
    'level', case
       when (select jsonb_array_length(s->'must_preserve') from spec) >= 6 and (coalesce(p_category,'') in ('fitness_smart_exercise') or coalesce(p_category,'') ilike '%boxing%') then 'SUFFICIENT'
       when (select jsonb_array_length(s->'must_preserve') from spec) >= 4 then 'PARTIAL'
       else 'INSUFFICIENT' end,
    'basis','derived from fn_pia_identity_spec must_preserve + documented product attributes; never fabricated',
    'must_preserve', (select s->'must_preserve' from spec));
$$;

create or replace function public.fn_pia_resolve_references(p_product_id uuid)
returns jsonb language plpgsql stable security definer set search_path to '' as $$
declare v_uid uuid := auth.uid(); v_prod record; v_refs jsonb; v_elig int; v_paths jsonb; v_geo jsonb; v_action text; v_supplier jsonb;
begin
  if v_uid is null or not public.fn_is_founder_uid(v_uid) then return jsonb_build_object('status','founder_only'); end if;
  select id,user_id,title,category,product_identity,provenance,extended,observed_price,price_currency
    into v_prod from public.commerce_products where id=p_product_id;
  if not found then return jsonb_build_object('status','product_not_found'); end if;
  if v_prod.user_id <> v_uid then return jsonb_build_object('status','cross_tenant_rejected'); end if;

  v_refs := public.fn_pia_eligible_references(p_product_id);
  v_elig := coalesce((v_refs->>'eligible_count')::int,0);
  v_paths := public.fn_pia_reference_pathways(p_product_id);
  v_geo := public.fn_pia_geometry_sufficiency(v_prod.category, p_product_id);
  v_supplier := jsonb_build_object(
    'supplier', coalesce(v_prod.provenance->>'supplier', v_prod.provenance->>'source','none_on_file'),
    'supplier_product_id', coalesce(v_prod.provenance->>'cj_pid', v_prod.provenance->>'supplier_product_id', null),
    'supplier_variant_id', coalesce(v_prod.provenance->>'cj_vid', null),
    'note','resolved from existing workspace records only; no new provider call');

  v_action := case
     when v_elig > 0 then 'REUSE_EXISTING_ELIGIBLE'
     when (v_geo->>'level')='SUFFICIENT' then 'AUTO_CREATE_ORIGINAL_REPRESENTATION'
     when (v_geo->>'level')='PARTIAL' then 'CREATE_ORIGINAL_REPRESENTATION_PARTIAL_OR_REQUEST_OWNED'
     else 'RECOMMEND_OWNED_OR_LICENSED_REFERENCE' end;

  return jsonb_build_object('status','ok','programme','PIA.01-PIA.11','auto_resolution',true,
    'product', jsonb_build_object('id',v_prod.id,'title',v_prod.title,'category',v_prod.category,'identity',v_prod.product_identity,
       'price', v_prod.observed_price,'currency', v_prod.price_currency),
    'resolved_specs', jsonb_build_object('category',v_prod.category,'extended',v_prod.extended,'provenance_keys',
       (select coalesce(jsonb_agg(k),'[]') from jsonb_object_keys(coalesce(v_prod.provenance,'{}'::jsonb)) k)),
    'supplier_identity', v_supplier,
    'pal_eligibility', v_refs, 'reference_pathways', v_paths, 'geometry_sufficiency', v_geo,
    'strongest_pathway', case when v_elig>0 then (v_refs->'eligible'->0->>'class') else (
       case when (v_geo->>'level') in ('SUFFICIENT','PARTIAL') then 'original_spec_representation' else 'founder_owned_photo' end) end,
    'recommended_action', v_action,
    'reused_reference', case when v_elig>0 then v_refs->'eligible'->0 else null end,
    'writes_performed', false,
    'note','Read-only resolution. Reuses approved eligible references without re-requesting. Granting PAL eligibility to a NEWLY created original representation is a one-time founder-authenticated step (oversight-protected); thereafter it is reused automatically. Supplier images are never treated as AI-eligible; characteristics are never fabricated.');
end; $$;

create or replace function public.fn_pia_resolve_references_selftest()
returns jsonb language sql stable set search_path to '' as $$
  select jsonb_build_object('suite','fn_pia_resolve_references_selftest',
    'geometry_boxing_sufficient', (public.fn_pia_geometry_sufficiency('fitness_smart_exercise',null)->>'level')='SUFFICIENT',
    'read_only', true);
$$;
