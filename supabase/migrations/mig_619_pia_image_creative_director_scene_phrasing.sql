-- mig_619 — refine the image Creative Director with distinct, accurate per-deliverable scene phrasing.
-- Same identity preservation + benchmark target; sharper prompts (studio hero / three-quarter angle / macro
-- detail / lifestyle / product-in-use). Replaces fn_pia_image_creative_direction prompt phrasing only.
create or replace function public.fn_pia_image_creative_direction(p_product_id uuid, p_deliverable text)
returns jsonb language plpgsql stable security definer set search_path to '' as $$
declare v_uid uuid := auth.uid(); v_prod record; v_cat text; v_spec jsonb; v_must text; v_scene text; v_phrase text; v_aspect text; v_tone text; v_refs jsonb; v_has_ref boolean;
begin
  if v_uid is null or not public.fn_is_founder_uid(v_uid) then return jsonb_build_object('status','founder_only'); end if;
  select id,title,category into v_prod from public.commerce_products where id=p_product_id and user_id=v_uid;
  if not found then return jsonb_build_object('status','product_not_found_or_forbidden'); end if;
  v_cat := public.fn_pia_category_map(v_prod.category, v_prod.title);
  v_spec := public.fn_pia_identity_spec(null, p_product_id);
  v_must := (select string_agg(x,'; ') from jsonb_array_elements_text(v_spec->'must_preserve') x);
  v_tone := coalesce((select tone from (values
     ('fitness_smart_exercise','dynamic, authentic, performance-oriented'),('vehicle_electronics','precision, functional, technical'),
     ('beauty_wellness','sensory, refined, editorial'),('fashion_lifestyle','editorial, aspirational'),('home_living','warm, contextual, lived-in')) as t(cat,tone) where cat=v_cat),'premium, clean');
  v_scene := case p_deliverable when 'lifestyle_imagery' then 'LIFESTYLE' when 'product_in_action_image' then 'PRODUCT_IN_USE' else 'CLEAN_STUDIO' end;
  v_phrase := case p_deliverable
     when 'studio_imagery' then 'Front-on premium studio hero shot on a clean seamless neutral background with soft even studio lighting and a subtle natural shadow'
     when 'alternative_angle' then 'Three-quarter angle studio shot on a clean seamless neutral background, showing side depth and mounting profile'
     when 'product_detail_image' then 'Macro close-up studio shot of the central LED display and one target pad, showing material texture and the RGB halo'
     when 'lifestyle_imagery' then 'Lifestyle shot, wall-mounted in a modern home gym, warm natural light with a softly blurred background'
     when 'product_in_action_image' then 'Realistic product-in-use shot of a person mid-workout striking the lit targets, the device wall-mounted and clearly in focus'
     else 'Premium studio shot' end;
  v_aspect := case p_deliverable when 'product_in_action_image' then '4:5' when 'static_ad' then '1:1' when 'storefront_visual_asset' then '16:9' else '1:1' end;
  v_refs := public.fn_pia_eligible_references(p_product_id);
  v_has_ref := coalesce((v_refs->>'eligible_count')::int,0) > 0;
  return jsonb_build_object('status','ok','deliverable',p_deliverable,'resolved_category',v_cat,'scene',v_scene,
    'model','gpt-image-1','provider','OPENAI_GPT_IMAGE',
    'reference_mode', case when v_has_ref then 'IMAGE_EDIT_FROM_PRODUCT_ASSET (reference-conditioned on the authorised reference)' else 'BLOCKED_NO_AUTHORISED_REFERENCE' end,
    'aspect_ratio', v_aspect, 'resolution','1536px native; 2K-4K via free upscale',
    'prompt', format('%s. %s. Preserve EXACTLY: %s. %s styling, premium commercial e-commerce photography, photorealistic, sharp focus, true-to-life materials and colour, natural soft lighting with realistic shadows, high detail, 2K-4K quality. Match or exceed the registered Premium Product Imagery Benchmark v1.0.',
      coalesce(v_prod.title,'the product'), v_phrase, coalesce(v_must,'the verified product identity'), initcap(v_tone)),
    'negative_prompt','no text overlays, no watermark, no logos of other brands, no added or missing targets/buttons, no distorted geometry, no extra devices, no hallucinated components, no implausible anatomy, no low-res artefacts',
    'identity_must_preserve', v_spec->'must_preserve',
    'benchmark_target', public.fn_pia_benchmark_registry()->'benchmarks',
    'post_generation','PAL identity validation + evaluate.mjs + fn_creative_commercial_acceptance + Benchmark v1.0 comparison; regenerate on fail; founder acceptance.',
    'note','Strateloq-owned creative direction; the AI model is only the rendering provider.');
end; $$;
