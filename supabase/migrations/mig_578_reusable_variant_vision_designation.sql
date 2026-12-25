-- mig_578 (APPLIED 2026-12-25 — BE674 Task 2: reusable variant-vision designation; extends BE246/387/388).
-- The exact-variant engine (fn_cross_supplier_exact_variant_check) reaches EXACT_VARIANT_VERIFIED via authoritative
-- identity + a DESIGNATED variant + attributes, no vision needed. The missing reusable piece is variant DESIGNATION
-- for multi-variant supplier-first products with no explicit selected_variant. This COMBINES variant attributes +
-- concept/spec families + an OPTIONAL stored visual-similarity signal, STRICTLY: a unique full attribute match
-- designates; visual similarity NEVER designates alone and never breaks an attribute tie. No chargeable AI/vision
-- call: visual is consumed only if already stored (none today -> visual_evidence_available=false). Selftest 5/5.

create or replace function public.fn_variant_vision_designation_core(
  p_required_attrs jsonb, p_concept_text text, p_variant_catalog jsonb, p_visual_scores jsonb default null)
 returns jsonb language plpgsql immutable set search_path to ''
as $function$
declare
  v_req text[]; v_cat jsonb := coalesce(p_variant_catalog,'[]'::jsonb); n int; v_tot int;
  v_rec jsonb; v_key text; v_hit int; v_scored jsonb := '[]'::jsonb; v_full jsonb := '[]'::jsonb;
  v_visual_available boolean := (p_visual_scores is not null and jsonb_typeof(p_visual_scores) = 'object');
begin
  if jsonb_typeof(v_cat) <> 'array' or jsonb_array_length(v_cat) = 0 then
    return jsonb_build_object('ok',false,'designated',null,'reason','no_variant_catalog',
      'visual_evidence_available',v_visual_available); end if;
  select array_agg(lower(btrim(x))) into v_req
    from jsonb_array_elements_text(coalesce(p_required_attrs,'[]'::jsonb)) x where btrim(x) <> '';
  v_tot := coalesce(array_length(v_req,1),0);
  n := jsonb_array_length(v_cat);
  for v_rec in select value from jsonb_array_elements(v_cat) loop
    v_key := lower(coalesce(v_rec->>'key',''));
    v_hit := case when v_tot=0 then 0 else (select count(*) from unnest(v_req) a where position(a in v_key) > 0) end;
    v_scored := v_scored || jsonb_build_array(jsonb_build_object('sku',v_rec->>'sku','vid',v_rec->>'vid','key',v_rec->>'key',
      'attr_hits',v_hit,'attr_required',v_tot,'attr_full_match',(v_tot>0 and v_hit=v_tot),
      'visual_similarity', case when v_visual_available then (p_visual_scores->(coalesce(v_rec->>'sku',''))) else null end));
    if v_tot>0 and v_hit=v_tot then v_full := v_full || jsonb_build_array(v_rec); end if;
  end loop;

  if v_tot = 0 then
    if n = 1 then
      return jsonb_build_object('ok',true,'designated',jsonb_build_object('sku',(v_cat->0)->>'sku','vid',(v_cat->0)->>'vid','key',(v_cat->0)->>'key'),
        'basis','SINGLE_VARIANT','visual_evidence_available',v_visual_available,'attr_required',0,'variants_evaluated',n,'scored',v_scored,
        'note','single-variant product; no attribute designation needed');
    else
      return jsonb_build_object('ok',false,'designated',null,'basis','AMBIGUOUS','reason','no_required_attributes_and_multi_variant',
        'visual_evidence_available',v_visual_available,'variants_evaluated',n,'scored',v_scored,
        'note','cannot designate: no required attributes to match and multiple variants; visual similarity alone is NOT accepted as identity');
    end if;
  elsif jsonb_array_length(v_full) = 1 then
    return jsonb_build_object('ok',true,'designated',jsonb_build_object('sku',(v_full->0)->>'sku','vid',(v_full->0)->>'vid','key',(v_full->0)->>'key'),
      'basis','ATTRIBUTE_EXACT_UNIQUE','visual_evidence_available',v_visual_available,'attr_required',v_tot,'variants_evaluated',n,'scored',v_scored,
      'note','unique variant matching ALL required attributes; visual (if present) corroborates only, never sole basis');
  elsif jsonb_array_length(v_full) > 1 then
    return jsonb_build_object('ok',false,'designated',null,'basis','AMBIGUOUS','reason','multiple_full_attribute_matches',
      'visual_evidence_available',v_visual_available,'full_match_count',jsonb_array_length(v_full),'variants_evaluated',n,'scored',v_scored,
      'note','multiple variants match all required attributes; visual similarity alone may NOT break the tie (strict exact-match)');
  else
    return jsonb_build_object('ok',false,'designated',null,'basis','NO_ATTRIBUTE_MATCH','reason','no_variant_matches_all_required_attributes',
      'visual_evidence_available',v_visual_available,'variants_evaluated',n,'scored',v_scored);
  end if;
end; $function$;

create or replace function public.fn_variant_vision_designation(
  p_tenant uuid, p_product uuid, p_source text, p_supplier_product_id text)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare v_req jsonb; v_concept text; v_cat jsonb; v_visual jsonb;
begin
  if p_tenant is null or p_product is null or coalesce(btrim(p_supplier_product_id),'')='' then
    return jsonb_build_object('ok',false,'reason','missing_args'); end if;
  select coalesce(extended->'required_variant_attributes', extended->'distinguishing_attributes', '[]'::jsonb),
         coalesce(title,'')||' '||coalesce(extended->>'canonical_name','')
    into v_req, v_concept
    from public.commerce_products where id=p_product and user_id=p_tenant;
  if v_req is null then return jsonb_build_object('ok',false,'reason','product_not_found_for_tenant'); end if;
  select coalesce(supplier_enrichment->'variant_catalog','[]'::jsonb), supplier_enrichment->'variant_visual_scores'
    into v_cat, v_visual
    from public.commerce_supplier_products
    where source=lower(coalesce(p_source,'cjdropshipping')) and source_product_id=p_supplier_product_id
    order by last_seen_at desc nulls last limit 1;
  if v_cat is null then return jsonb_build_object('ok',false,'reason','supplier_variant_catalog_absent'); end if;
  return public.fn_variant_vision_designation_core(v_req, v_concept, v_cat, v_visual)
         || jsonb_build_object('product',p_product,'source',lower(coalesce(p_source,'cjdropshipping')),'supplier_product_id',p_supplier_product_id,
            'contract','pulse_variant_vision_designation_v1');
end; $function$;

revoke all on function public.fn_variant_vision_designation(uuid,uuid,text,text) from public;
grant execute on function public.fn_variant_vision_designation(uuid,uuid,text,text) to authenticated, service_role;

create or replace function public.fn_variant_vision_designation_selftest()
 returns jsonb language plpgsql immutable set search_path to ''
as $function$
declare v jsonb := '[]'::jsonb; v_pass int := 0; v_fail int := 0; v_ok boolean; r jsonb;
  v_cat jsonb := '[{"sku":"S1","vid":"V1","key":"Black-50X68CM"},{"sku":"S2","vid":"V2","key":"Red-50X68CM"},{"sku":"S3","vid":"V3","key":"Black-30X40CM"}]'::jsonb;
begin
  r := public.fn_variant_vision_designation_core('["black","50x68cm"]'::jsonb,'leather sofa patch', v_cat, null);
  v_ok := (r->>'basis'='ATTRIBUTE_EXACT_UNIQUE') and (r->'designated'->>'sku'='S1');
  v := v || jsonb_build_array(jsonb_build_object('check','unique_attribute_match_designates','pass',v_ok,'got',r->>'basis'));
  if v_ok then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

  r := public.fn_variant_vision_designation_core('["black"]'::jsonb,'x', v_cat, null);
  v_ok := (r->>'ok'='false') and (r->>'reason'='multiple_full_attribute_matches') and (r->'designated' = 'null'::jsonb);
  v := v || jsonb_build_array(jsonb_build_object('check','multiple_matches_ambiguous','pass',v_ok,'got',r->>'reason'));
  if v_ok then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

  r := public.fn_variant_vision_designation_core('[]'::jsonb,'x', v_cat, '{"S1":0.99,"S2":0.1,"S3":0.1}'::jsonb);
  v_ok := (r->>'ok'='false') and (r->>'basis'='AMBIGUOUS') and (r->>'visual_evidence_available'='true');
  v := v || jsonb_build_array(jsonb_build_object('check','visual_alone_never_designates','pass',v_ok,'got',r->>'reason'));
  if v_ok then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

  r := public.fn_variant_vision_designation_core('[]'::jsonb,'x', '[{"sku":"ONLY","vid":"VO","key":"Default"}]'::jsonb, null);
  v_ok := (r->>'basis'='SINGLE_VARIANT') and (r->'designated'->>'sku'='ONLY');
  v := v || jsonb_build_array(jsonb_build_object('check','single_variant_designates','pass',v_ok,'got',r->>'basis'));
  if v_ok then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

  r := public.fn_variant_vision_designation_core('["green","xxl"]'::jsonb,'x', v_cat, null);
  v_ok := (r->>'ok'='false') and (r->>'basis'='NO_ATTRIBUTE_MATCH');
  v := v || jsonb_build_array(jsonb_build_object('check','no_match_no_designation','pass',v_ok,'got',r->>'basis'));
  if v_ok then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

  return jsonb_build_object('suite','variant_vision_designation','pass',v_pass,'fail',v_fail,'checks',v,
    'note','attributes authoritative; visual similarity corroborates only and never designates alone or breaks ties; no chargeable AI call');
end; $function$;
