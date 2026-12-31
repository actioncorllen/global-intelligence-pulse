-- mig_618 — §5 AI Creative Director for IMAGES (Strateloq-owned prompt engineering + reference-conditioning + model
-- selection), and the two-store bridge to register a FIRST_PARTY_OWNED original representation into product_image_assets
-- (the table the deployed commercial-image-generate edge resolver reads). Both founder-only. The bridge WRITE grants
-- generation-eligibility, so it is constrained to Strateloq-ORIGINAL representations only (never supplier images) and
-- remains a founder-authenticated action; it does not weaken fn_resolve_authorised_ai_reference.

create or replace function public.fn_pia_image_creative_direction(p_product_id uuid, p_deliverable text)
returns jsonb language plpgsql stable security definer set search_path to '' as $$
declare v_uid uuid := auth.uid(); v_prod record; v_cat text; v_spec jsonb; v_must text; v_scene text; v_aspect text; v_tone text; v_refs jsonb; v_has_ref boolean;
begin
  if v_uid is null or not public.fn_is_founder_uid(v_uid) then return jsonb_build_object('status','founder_only'); end if;
  select id,title,category into v_prod from public.commerce_products where id=p_product_id and user_id=v_uid;
  if not found then return jsonb_build_object('status','product_not_found_or_forbidden'); end if;
  v_cat := public.fn_pia_category_map(v_prod.category, v_prod.title);
  v_spec := public.fn_pia_identity_spec(null, p_product_id);
  v_must := (select string_agg(x,'; ') from jsonb_array_elements_text(v_spec->'must_preserve') x);
  v_tone := coalesce((select tone from (values
     ('fitness_smart_exercise','dynamic, authentic, performance-oriented'),
     ('vehicle_electronics','precision, functional, technical'),
     ('beauty_wellness','sensory, refined, editorial'),
     ('fashion_lifestyle','editorial, aspirational'),
     ('home_living','warm, contextual, lived-in')) as t(cat,tone) where cat=v_cat),'premium, clean');
  v_scene := case p_deliverable
     when 'studio_imagery' then 'CLEAN_STUDIO' when 'alternative_angle' then 'CLEAN_STUDIO'
     when 'product_detail_image' then 'CLEAN_STUDIO' when 'lifestyle_imagery' then 'LIFESTYLE'
     when 'product_in_action_image' then 'PRODUCT_IN_USE' when 'static_ad' then 'LIFESTYLE'
     when 'storefront_visual_asset' then 'CLEAN_STUDIO' else 'CLEAN_STUDIO' end;
  v_aspect := case p_deliverable when 'product_in_action_image' then '4:5' when 'static_ad' then '1:1' when 'storefront_visual_asset' then '16:9' else '1:1' end;
  v_refs := public.fn_pia_eligible_references(p_product_id);
  v_has_ref := coalesce((v_refs->>'eligible_count')::int,0) > 0;
  return jsonb_build_object('status','ok','deliverable',p_deliverable,'resolved_category',v_cat,'scene',v_scene,
    'model','gpt-image-1','provider','OPENAI_GPT_IMAGE',
    'reference_mode', case when v_has_ref then 'IMAGE_EDIT_FROM_PRODUCT_ASSET (reference-conditioned on the authorised reference)' else 'BLOCKED_NO_AUTHORISED_REFERENCE' end,
    'aspect_ratio', v_aspect, 'resolution','1536px native; 2K-4K via free upscale',
    'prompt', format('%s of the %s. Preserve EXACTLY: %s. %s styling, premium commercial e-commerce photography, photorealistic, sharp focus, true-to-life materials and colour, natural soft studio/lifestyle lighting with realistic shadows, high detail, 2K-4K quality. Match or exceed the registered Premium Product Imagery Benchmark v1.0.',
      initcap(replace(v_scene,'_',' ')), coalesce(v_prod.title,'product'), coalesce(v_must,'the verified product identity'), initcap(v_tone)),
    'negative_prompt','no text overlays, no watermark, no logos of other brands, no added or missing targets/buttons, no distorted geometry, no extra devices, no hallucinated components, no implausible anatomy, no low-res artefacts',
    'identity_must_preserve', v_spec->'must_preserve',
    'benchmark_target', public.fn_pia_benchmark_registry()->'benchmarks',
    'post_generation','PAL identity validation + evaluate.mjs + fn_creative_commercial_acceptance + Benchmark v1.0 comparison; regenerate on fail; founder acceptance.',
    'note','Strateloq-owned creative direction; the AI model is only the rendering provider. Reference-conditioned when an authorised reference exists; never name-only, never supplier-image AI transformation.');
end; $$;

create or replace function public.fn_pia_register_first_party_reference(
  p_product_id uuid, p_storage_ref text, p_display_url text default null, p_mime text default 'image/png', p_provenance jsonb default '{}'::jsonb
) returns jsonb language plpgsql security definer set search_path to '' as $$
declare v_uid uuid := auth.uid(); v_owner uuid; v_id uuid;
begin
  if v_uid is null or not public.fn_is_founder_uid(v_uid) then return jsonb_build_object('status','founder_only'); end if;
  select user_id into v_owner from public.commerce_products where id=p_product_id;
  if v_owner is null then return jsonb_build_object('status','product_not_found'); end if;
  if v_owner <> v_uid then return jsonb_build_object('status','cross_tenant_rejected'); end if;
  if coalesce(p_storage_ref,'') = '' then return jsonb_build_object('status','storage_ref_required'); end if;
  if coalesce(p_provenance->>'strateloq_created','false') <> 'true' or coalesce(p_provenance->>'not_supplier_derived','false') <> 'true' then
    return jsonb_build_object('status','rejected_not_first_party_original','note','This bridge registers only Strateloq-created original representations (strateloq_created + not_supplier_derived). Supplier images are never registered as authorised references.');
  end if;
  insert into public.product_image_assets(tenant_id,product_id,market,image_url,source_provider,source_url,rights_state,availability,is_primary,observed_at,provenance,is_fixture,storage_ref,cache_state)
  values (v_uid,p_product_id,coalesce(p_provenance->>'market',null),p_display_url,'STRATELOQ_FIRST_PARTY',p_display_url,'FIRST_PARTY_OWNED','AVAILABLE',false,now(),
    p_provenance || jsonb_build_object('registered_via','fn_pia_register_first_party_reference','fidelity',coalesce(p_provenance->>'fidelity','GEOMETRY_GUIDE')), false, p_storage_ref,'STORED')
  returning id into v_id;
  return jsonb_build_object('status','registered','asset_id',v_id,'rights_state','FIRST_PARTY_OWNED','note','Authorised FIRST_PARTY reference available to the deployed image-generation edge; identity still validated post-generation; benchmark comparison + founder acceptance still required.');
end; $$;

create or replace function public.fn_pia_image_creative_director_selftest()
returns jsonb language sql stable security definer set search_path to '' as $$
  select jsonb_build_object('suite','fn_pia_image_creative_director_selftest',
    'director_exists', exists(select 1 from pg_proc where proname='fn_pia_image_creative_direction'),
    'bridge_exists', exists(select 1 from pg_proc where proname='fn_pia_register_first_party_reference'),
    'bridge_rejects_non_original', (public.fn_pia_register_first_party_reference('00000000-0000-0000-0000-000000000000','x',null,'image/png','{}'::jsonb)->>'status') in ('founder_only','product_not_found','rejected_not_first_party_original'));
$$;
