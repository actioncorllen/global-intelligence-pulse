-- mig_614 — PIA v1.0 benchmark registry + reference-acquisition pathways + benchmark-comparison criteria + per-product
-- identity spec. Extends mig_613. Function logic only (no asset writes). Benchmarks are QUALITY references (not commercial
-- clearance, not proof of capability). Compliant reference pathways incl. independently-created spec/geometry
-- representations. No PAL weakening, no invented permissions.

create or replace function public.fn_pia_benchmark_registry()
returns jsonb language sql immutable set search_path to '' as $$
  select jsonb_build_object(
    'version','v1.0','adopted','2026-12-30',
    'disclaimer','Quality references only. NOT evidence of commercial clearance and NOT proof that the required capability has been achieved.',
    'benchmarks', jsonb_build_array(
      jsonb_build_object('id','pia-benchmark-v1.0-A-studio','role','STUDIO_PRODUCT_PHOTOGRAPHY','product','Smart Music Boxing Machine',
        'location','docs/benchmarks/pia-benchmark-v1.0-A-studio.webp','sha256_16','b6db393b000ec4ee','dims','1254x1254'),
      jsonb_build_object('id','pia-benchmark-v1.0-B-in-action','role','PRODUCT_IN_ACTION_PHOTOGRAPHY','product','Smart Music Boxing Machine',
        'location','docs/benchmarks/pia-benchmark-v1.0-B-in-action.webp','sha256_16','d63e50d686ba30b2','dims','1536x1024')
    ),
    'evaluation_criteria_ref','fn_pia_benchmark_comparison_criteria()'
  );
$$;

create or replace function public.fn_pia_benchmark_comparison_criteria()
returns jsonb language sql immutable set search_path to '' as $$
  select jsonb_build_array(
    jsonb_build_object('key','product_identity_accuracy','weight',0.18,'assessed_by','vision+founder','note','matches registered benchmark identity + fn_pia_identity_spec'),
    jsonb_build_object('key','photorealism','weight',0.12,'assessed_by','vision+founder'),
    jsonb_build_object('key','lighting_shadows','weight',0.08,'assessed_by','vision'),
    jsonb_build_object('key','material_realism','weight',0.10,'assessed_by','vision'),
    jsonb_build_object('key','composition','weight',0.08,'assessed_by','vision'),
    jsonb_build_object('key','detail_sharpness','weight',0.08,'assessed_by','vision'),
    jsonb_build_object('key','physical_plausibility','weight',0.10,'assessed_by','vision+founder'),
    jsonb_build_object('key','product_in_action_credibility','weight',0.10,'assessed_by','vision+founder','note','video/PIA stills only'),
    jsonb_build_object('key','category_suitability','weight',0.06,'assessed_by','vision'),
    jsonb_build_object('key','commercial_usefulness','weight',0.05,'assessed_by','founder'),
    jsonb_build_object('key','visual_consistency_across_assets','weight',0.05,'assessed_by','vision')
  );
$$;

create or replace function public.fn_pia_identity_spec(p_category text, p_product_id uuid default null)
returns jsonb language sql stable set search_path to '' as $$
  select case
    when coalesce(p_category,'') in ('fitness_smart_exercise') or coalesce(p_category,'') ilike '%boxing%' then
      jsonb_build_object('category','fitness_smart_exercise','must_preserve', jsonb_build_array(
        'six striking targets','circular product shape','hexagonal target arrangement','central LED display (e.g. P03)',
        'control-panel layout (+/- and play/pause)','matte-black body with blue RGB halos','realistic physical proportions',
        'wall-mounted music-boxing functionality'),
        'reject', jsonb_build_array('wrong target count','non-circular body','missing or mispositioned LED','hallucinated components','invented variants','implausible interaction'))
    else
      jsonb_build_object('category', coalesce(p_category,'generic'),
        'must_preserve', jsonb_build_array('exact product form from verified specs/variant attributes','correct materials & colour','accurate controls/features','realistic proportions','correct functionality'),
        'reject', jsonb_build_array('hallucinated components','incorrect functionality','invented variants','name-only inferred appearance'),
        'note','derive concrete per-product checks from commerce_products attributes + verified references')
  end;
$$;

create or replace function public.fn_pia_reference_pathways(p_product_id uuid)
returns jsonb language plpgsql stable security definer set search_path to '' as $$
declare v_uid uuid := auth.uid(); v_owned int; v_lic int; v_orig int; v_supplier int; v_supplier_cleared int;
begin
  select count(*) filter (where public.fn_asset_rights_class(rights_state, coalesce(provider,source_type), coalesce(provenance,'{}'::jsonb))='CUSTOMER_OWNED' and coalesce(source_type,'') not ilike 'STRATELOQ_ORIGINAL%'),
         count(*) filter (where public.fn_asset_rights_class(rights_state, coalesce(provider,source_type), coalesce(provenance,'{}'::jsonb))='EXPLICITLY_LICENSED'),
         count(*) filter (where coalesce(source_type,'') ilike 'STRATELOQ_ORIGINAL%'),
         count(*) filter (where rights_state='SUPPLIER_PROVIDED'),
         count(*) filter (where rights_state='SUPPLIER_PROVIDED' and coalesce(provenance->>'ai_input_cleared','false')='true')
    into v_owned, v_lic, v_orig, v_supplier, v_supplier_cleared
  from public.media_assets where product_id=p_product_id and tenant_id=v_uid;
  return jsonb_build_object('product_id',p_product_id,'pathways', jsonb_build_array(
    jsonb_build_object('pathway','founder_owned_photo','fidelity','EXACT_APPEARANCE','available', v_owned>0, 'count', v_owned,'how','founder uploads owned product photography -> PAL CUSTOMER_OWNED'),
    jsonb_build_object('pathway','explicitly_licensed','fidelity','EXACT_APPEARANCE','available', v_lic>0, 'count', v_lic,'how','recorded written licence for specific images'),
    jsonb_build_object('pathway','manufacturer_authorized','fidelity','EXACT_APPEARANCE','available', false,'how','manufacturer/brand written authorization (none on file)'),
    jsonb_build_object('pathway','supplier_with_verified_ai_input','fidelity','EXACT_APPEARANCE','available', v_supplier_cleared>0,'blocked_count', v_supplier,'how','per-image ai_input+derivative clearance from the supplier (none on file; supplier images are ai_input-blocked without it)'),
    jsonb_build_object('pathway','original_spec_representation','fidelity','GEOMETRY_GUIDE','available', true,'registered', v_orig>0,'how','Strateloq independently creates an original representation from verified specs/geometry (lawful, original IP); output validated vs Benchmark v1.0 + founder identity acceptance')
  ),
  'has_eligible_reference', (v_owned+v_lic+v_orig+v_supplier_cleared)>0,
  'smallest_compliant_resolution', case when (v_owned+v_lic+v_orig+v_supplier_cleared)>0 then 'already available'
    else 'register an original spec/geometry representation (no external dependency), OR founder supplies an owned photo for EXACT_APPEARANCE fidelity' end);
end; $$;

create or replace function public.fn_pia_generation_plan(p_product_id uuid, p_deliverables text[] default null, p_market text default null)
returns jsonb language plpgsql stable security definer set search_path to '' as $$
declare v_uid uuid := auth.uid(); v_prod record; v_refs jsonb; v_elig int; v_reg jsonb; v_items jsonb := '[]'::jsonb;
        v_total numeric := 0; v_ready int := 0; v_blocked int := 0; d jsonb; v_req boolean; v_status text; v_cost numeric;
        v_fidelity text;
begin
  if v_uid is null or not public.fn_is_founder_uid(v_uid) then return jsonb_build_object('status','founder_only'); end if;
  select id, user_id, title, category, product_identity into v_prod from public.commerce_products where id = p_product_id;
  if not found then return jsonb_build_object('status','product_not_found'); end if;
  if v_prod.user_id <> v_uid then return jsonb_build_object('status','cross_tenant_rejected'); end if;

  v_refs := public.fn_pia_eligible_references(p_product_id);
  v_elig := coalesce((v_refs->>'eligible_count')::int,0);
  select max(e->>'fidelity') into v_fidelity from jsonb_array_elements(coalesce(v_refs->'eligible','[]'::jsonb)) e;
  v_reg := public.fn_pia_deliverable_registry();

  for d in select * from jsonb_array_elements(v_reg) loop
    if p_deliverables is not null and not (d->>'key' = any(p_deliverables)) then continue; end if;
    v_req := (d->>'requires_photoreal_reference')::boolean; v_cost := (d->>'est_unit_cost_usd')::numeric;
    if v_req and v_elig = 0 then v_status := 'BLOCKED_NO_ELIGIBLE_REFERENCE'; v_blocked := v_blocked + 1;
    elsif v_cost > 0 then v_status := 'READY_PENDING_BUDGET'; v_ready := v_ready + 1; v_total := v_total + v_cost;
    else v_status := 'READY_FREE'; v_ready := v_ready + 1; end if;
    v_items := v_items || jsonb_build_array(jsonb_build_object('key',d->>'key','label',d->>'label','media',d->>'media','adapter',d->>'adapter',
      'status',v_status,'est_unit_cost_usd',v_cost,
      'dependency', case when v_status='BLOCKED_NO_ELIGIBLE_REFERENCE' then 'eligible reference (owned/licensed/original representation)'
                        when v_status='READY_PENDING_BUDGET' then 'founder budget authorization' else null end,
      'seed_fidelity_caveat', case when v_status<>'BLOCKED_NO_ELIGIBLE_REFERENCE' and v_fidelity='GEOMETRY_GUIDE' then 'seed=GEOMETRY_GUIDE: geometry accurate; final output must pass Benchmark v1.0 comparison + founder identity acceptance (may not match the exact supplier unit finish)' else null end,
      'output_spec',d->>'output_spec','note',d->>'note'));
  end loop;

  return jsonb_build_object('status','ok','programme','PIA.01-PIA.11',
    'product', jsonb_build_object('id',v_prod.id,'title',v_prod.title,'category',v_prod.category),
    'eligible_references', v_refs, 'reference_pathways', public.fn_pia_reference_pathways(p_product_id),
    'eligible_fidelity', v_fidelity, 'deliverables', v_items,
    'overall_readiness', case when v_ready>0 and v_blocked=0 then 'READY_PENDING_BUDGET' when v_ready>0 then 'PARTIAL_READY' else 'BLOCKED' end,
    'ready_count', v_ready, 'blocked_count', v_blocked, 'total_est_cost_usd', v_total,
    'benchmark', jsonb_build_object('registry','fn_pia_benchmark_registry()','comparison_required',true,'criteria','fn_pia_benchmark_comparison_criteria()'),
    'identity_spec', public.fn_pia_identity_spec(v_prod.category, p_product_id),
    'pia11_standard','Photoreal 2K-4K; accurate identity & functionality; realistic product-in-action; consistent appearance; original (no restricted-supplier copying); automated inspection + regeneration; commercial rights + provenance; founder visual acceptance.',
    'controls','Fail-closed. No paid generation here. PAL enforced. Generated output inspected (evaluate.mjs + fn_creative_commercial_acceptance) and compared to Benchmark v1.0; launch-safe only on founder acceptance.');
end; $$;

create or replace function public.fn_pia_benchmark_selftest()
returns jsonb language sql stable set search_path to '' as $$
  select jsonb_build_object('suite','fn_pia_benchmark_selftest',
    'benchmarks', jsonb_array_length(public.fn_pia_benchmark_registry()->'benchmarks'),
    'benchmarks_ok', jsonb_array_length(public.fn_pia_benchmark_registry()->'benchmarks')=2,
    'criteria', jsonb_array_length(public.fn_pia_benchmark_comparison_criteria()),
    'criteria_ok', jsonb_array_length(public.fn_pia_benchmark_comparison_criteria())=11,
    'original_pathway_present', exists(select 1 from jsonb_array_elements(public.fn_pia_reference_pathways('00000000-0000-0000-0000-000000000000')->'pathways') p where p->>'pathway'='original_spec_representation'));
$$;
