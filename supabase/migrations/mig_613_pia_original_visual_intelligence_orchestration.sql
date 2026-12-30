-- mig_613 — PIA.01–PIA.11 Original Product Visual Intelligence: the missing ORCHESTRATION layer.
-- Ties existing pieces (fn_media_* adapters, PAL fn_asset_use_eligibility/fn_asset_rights_class, R2 quality gate
-- fn_creative_commercial_acceptance, media_providers, compositor) into one founder-facing capability: select a
-- workspace product -> resolve verified identity + PAL-eligible visual references -> plan the 8 PIA deliverable types
-- -> cost + budget + dependency gating. FAIL-CLOSED: photoreal product deliverables REQUIRE a legitimately eligible
-- reference (CUSTOMER_OWNED / EXPLICITLY_LICENSED). Supplier images are ai_input-BLOCKED (no PAL bypass via AI
-- transformation); product names alone never infer appearance. No paid generation here.

create or replace function public.fn_pia_deliverable_registry()
returns jsonb language sql immutable set search_path to '' as $$
  select jsonb_build_array(
    jsonb_build_object('key','studio_imagery','label','Original professional studio imagery','media','IMAGE','adapter','OPENAI_GPT_IMAGE','requires_photoreal_reference',true,'est_unit_cost_usd',0.04,'output_spec','1024-1536px native; 2K-4K via free upscale','note','PIA.11 photoreal; needs eligible product reference'),
    jsonb_build_object('key','lifestyle_imagery','label','Original lifestyle imagery','media','IMAGE','adapter','OPENAI_GPT_IMAGE','requires_photoreal_reference',true,'est_unit_cost_usd',0.04,'output_spec','1024-1536px; 2K-4K via upscale','note','product placed in scene; needs eligible reference'),
    jsonb_build_object('key','feature_visualization','label','Product feature visualizations','media','IMAGE','adapter','STRATELOQ_SVG_OR_IMAGE','requires_photoreal_reference',false,'est_unit_cost_usd',0.00,'output_spec','vector/annotated','note','original illustration permitted ($0); NOT a photoreal PIA.11 substitute'),
    jsonb_build_object('key','product_in_action_image','label','Product-in-action images','media','IMAGE','adapter','OPENAI_GPT_IMAGE','requires_photoreal_reference',true,'est_unit_cost_usd',0.04,'output_spec','1024-1536px; 2K-4K via upscale','note','human-product interaction still; needs eligible reference'),
    jsonb_build_object('key','product_in_action_video','label','Realistic product-in-action videos','media','VIDEO','adapter','GEMINI_VEO_VIDEO','requires_photoreal_reference',true,'est_unit_cost_usd',1.60,'output_spec','~6-8s 9:16/1:1/16:9','note','image-to-video SEED_ONLY -> IDENTITY_REVIEW_REQUIRED; needs eligible seed reference'),
    jsonb_build_object('key','static_ad','label','Commercial static advertisements','media','IMAGE','adapter','OPENAI_GPT_IMAGE+COMPOSITOR','requires_photoreal_reference',true,'est_unit_cost_usd',0.04,'output_spec','platform sizes; compositor overlay $0','note','needs eligible reference'),
    jsonb_build_object('key','ugc_video_ad','label','UGC-style video advertisements','media','VIDEO','adapter','GEMINI_VEO_VIDEO+COMPOSITOR','requires_photoreal_reference',true,'est_unit_cost_usd',1.60,'output_spec','vertical UGC; compositor caption $0','note','needs eligible seed reference'),
    jsonb_build_object('key','storefront_visual_asset','label','Premium storefront visual assets','media','IMAGE','adapter','OPENAI_GPT_IMAGE','requires_photoreal_reference',true,'est_unit_cost_usd',0.04,'output_spec','feeds reusable storefront engine (mode=owned)','note','needs eligible reference')
  );
$$;

create or replace function public.fn_pia_eligible_references(p_product_id uuid)
returns jsonb language sql stable security definer set search_path to '' as $$
  with assets as (
    select m.id, m.rights_state, m.source_type, m.provenance,
           public.fn_asset_rights_class(m.rights_state, coalesce(m.provider, m.source_type), coalesce(m.provenance,'{}'::jsonb)) as cls
    from public.media_assets m
    where m.product_id = p_product_id and m.tenant_id = auth.uid()
  )
  select jsonb_build_object(
    'product_id', p_product_id,
    'eligible_count', (select count(*) from assets where cls in ('CUSTOMER_OWNED','EXPLICITLY_LICENSED')),
    'eligible', coalesce((select jsonb_agg(jsonb_build_object('asset_id',id,'class',cls,'rights_state',rights_state)) from assets where cls in ('CUSTOMER_OWNED','EXPLICITLY_LICENSED')),'[]'),
    'ineligible_supplier_count', (select count(*) from assets where cls not in ('CUSTOMER_OWNED','EXPLICITLY_LICENSED')),
    'note', 'Eligible AI reference/seed = CUSTOMER_OWNED or EXPLICITLY_LICENSED only. Supplier-provided images are ai_input-blocked (no PAL bypass). Product names never infer appearance.'
  );
$$;

create or replace function public.fn_pia_generation_plan(p_product_id uuid, p_deliverables text[] default null, p_market text default null)
returns jsonb language plpgsql stable security definer set search_path to '' as $$
declare v_uid uuid := auth.uid(); v_prod record; v_refs jsonb; v_elig int; v_reg jsonb; v_items jsonb := '[]'::jsonb;
        v_total numeric := 0; v_ready int := 0; v_blocked int := 0; d jsonb; v_req boolean; v_status text; v_cost numeric;
begin
  if v_uid is null or not public.fn_is_founder_uid(v_uid) then
    return jsonb_build_object('status','founder_only','note','PIA is founder-only commercial creative.');
  end if;
  select id, user_id, title, category, product_identity, provenance into v_prod from public.commerce_products where id = p_product_id;
  if not found then return jsonb_build_object('status','product_not_found'); end if;
  if v_prod.user_id <> v_uid then return jsonb_build_object('status','cross_tenant_rejected'); end if;

  v_refs := public.fn_pia_eligible_references(p_product_id);
  v_elig := coalesce((v_refs->>'eligible_count')::int,0);
  v_reg := public.fn_pia_deliverable_registry();

  for d in select * from jsonb_array_elements(v_reg) loop
    if p_deliverables is not null and not (d->>'key' = any(p_deliverables)) then continue; end if;
    v_req := (d->>'requires_photoreal_reference')::boolean;
    v_cost := (d->>'est_unit_cost_usd')::numeric;
    if v_req and v_elig = 0 then
      v_status := 'BLOCKED_NO_ELIGIBLE_REFERENCE'; v_blocked := v_blocked + 1;
    elsif v_cost > 0 then
      v_status := 'READY_PENDING_BUDGET'; v_ready := v_ready + 1; v_total := v_total + v_cost;
    else
      v_status := 'READY_FREE'; v_ready := v_ready + 1;
    end if;
    v_items := v_items || jsonb_build_array(jsonb_build_object(
      'key', d->>'key', 'label', d->>'label', 'media', d->>'media', 'adapter', d->>'adapter',
      'status', v_status, 'est_unit_cost_usd', v_cost,
      'dependency', case when v_status='BLOCKED_NO_ELIGIBLE_REFERENCE' then 'founder-owned or explicitly-licensed product reference image (supplier images are ai_input-blocked)'
                         when v_status='READY_PENDING_BUDGET' then 'founder budget authorization'
                         else null end,
      'output_spec', d->>'output_spec', 'note', d->>'note'));
  end loop;

  return jsonb_build_object(
    'status','ok','programme','PIA.01-PIA.11','product', jsonb_build_object('id',v_prod.id,'title',v_prod.title,'category',v_prod.category,'identity',v_prod.product_identity),
    'eligible_references', v_refs, 'deliverables', v_items,
    'overall_readiness', case when v_ready>0 and v_blocked=0 then 'READY_PENDING_BUDGET' when v_ready>0 then 'PARTIAL_READY' else 'BLOCKED' end,
    'ready_count', v_ready, 'blocked_count', v_blocked, 'total_est_cost_usd', v_total,
    'blocking_dependencies', case when v_blocked>0 then jsonb_build_array('A rights-cleared reference image (founder-owned photo or explicit licence) — no name-only inference, no supplier-image AI transformation','Founder budget authorization for paid generation') else jsonb_build_array('Founder budget authorization for paid generation') end,
    'pia11_standard', 'Photoreal 2K-4K; accurate product identity & functionality; realistic product-in-action; consistent appearance across assets; original (no restricted-supplier copying); automated inspection + regeneration; commercial usage rights + provenance; founder visual acceptance.',
    'controls', 'Fail-closed. No paid generation here. PAL enforced (ai_input eligibility). Country/tenant isolation. Generated assets carry provenance + commercial rights; inspected by fn_creative_commercial_acceptance; launch-safe only on founder acceptance.'
  );
end; $$;

create or replace function public.fn_pia_generation_plan_selftest()
returns jsonb language sql stable security definer set search_path to '' as $$
  select jsonb_build_object(
    'suite','fn_pia_generation_plan_selftest',
    'registry_count', jsonb_array_length(public.fn_pia_deliverable_registry()),
    'registry_complete', jsonb_array_length(public.fn_pia_deliverable_registry()) = 8,
    'all_photoreal_require_reference', (select bool_and((d->>'requires_photoreal_reference')::boolean) from jsonb_array_elements(public.fn_pia_deliverable_registry()) d where d->>'key' <> 'feature_visualization')
  );
$$;
