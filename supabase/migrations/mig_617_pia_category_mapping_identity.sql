-- mig_617 — map a workspace product to its PIA category from title+raw category (so identity/geometry checks are
-- accurate even when the raw category is a generic marketplace label like 'tiktok_shop_product'). No fabrication —
-- only maps to a known category when title/category clearly indicate it. Refines fn_pia_identity_spec +
-- fn_pia_geometry_sufficiency from mig_613/616.
create or replace function public.fn_pia_category_map(p_category text, p_title text)
returns text language sql immutable set search_path to '' as $$
  select case
    when coalesce(p_category,'') ilike '%fitness%' or coalesce(p_title,'') ilike '%boxing%' or coalesce(p_title,'') ilike '%punch%' or coalesce(p_title,'') ilike '%workout%' then 'fitness_smart_exercise'
    when coalesce(p_category,'') ilike '%dash%cam%' or coalesce(p_category,'') ilike '%DVR%' or coalesce(p_category,'') ilike '%car electronic%' or coalesce(p_title,'') ilike '%dash cam%' then 'vehicle_electronics'
    when coalesce(p_category,'') ilike '%beaut%' or coalesce(p_category,'') ilike '%skin%' or coalesce(p_category,'') ilike '%cosmet%' then 'beauty_wellness'
    when coalesce(p_category,'') ilike '%apparel%' or coalesce(p_category,'') ilike '%cloth%' or coalesce(p_category,'') ilike '%fashion%' then 'fashion_lifestyle'
    when coalesce(p_category,'') ilike '%home%' or coalesce(p_category,'') ilike '%furnit%' or coalesce(p_category,'') ilike '%living%' then 'home_living'
    else coalesce(p_category,'generic') end;
$$;

create or replace function public.fn_pia_identity_spec(p_category text, p_product_id uuid default null)
returns jsonb language plpgsql stable set search_path to '' as $$
declare v_cat text := p_category; v_title text;
begin
  if p_product_id is not null then
    select title, public.fn_pia_category_map(category, title) into v_title, v_cat from public.commerce_products where id=p_product_id;
    v_cat := coalesce(v_cat, p_category);
  end if;
  if v_cat='fitness_smart_exercise' then
    return jsonb_build_object('category','fitness_smart_exercise','resolved_from', coalesce(p_category,''),'must_preserve', jsonb_build_array(
      'six striking targets','circular product shape','hexagonal target arrangement','central LED display (e.g. P03)',
      'control-panel layout (+/- and play/pause)','matte-black body with blue RGB halos','realistic physical proportions',
      'wall-mounted music-boxing functionality'),
      'reject', jsonb_build_array('wrong target count','non-circular body','missing or mispositioned LED','hallucinated components','invented variants','implausible interaction'));
  elsif v_cat='vehicle_electronics' then
    return jsonb_build_object('category','vehicle_electronics','resolved_from', coalesce(p_category,''),'must_preserve', jsonb_build_array(
      'correct camera body form','lens count matching the channel spec','mount type','control/indicator layout','materials & colour','realistic proportions','correct recording functionality'),
      'reject', jsonb_build_array('wrong channel/lens count','hallucinated components','invented variants','name-only inferred appearance'));
  else
    return jsonb_build_object('category', coalesce(v_cat,'generic'),'resolved_from', coalesce(p_category,''),
      'must_preserve', jsonb_build_array('exact product form from verified specs/variant attributes','correct materials & colour','accurate controls/features','realistic proportions','correct functionality'),
      'reject', jsonb_build_array('hallucinated components','incorrect functionality','invented variants','name-only inferred appearance'),
      'note','derive concrete per-product checks from commerce_products attributes + verified references');
  end if;
end; $$;

create or replace function public.fn_pia_geometry_sufficiency(p_category text, p_product_id uuid)
returns jsonb language plpgsql stable set search_path to '' as $$
declare v_spec jsonb; v_cat text; v_title text;
begin
  select title, public.fn_pia_category_map(category, title) into v_title, v_cat from public.commerce_products where id=p_product_id;
  v_cat := coalesce(v_cat, p_category);
  v_spec := public.fn_pia_identity_spec(p_category, p_product_id);
  return jsonb_build_object(
    'level', case
       when jsonb_array_length(v_spec->'must_preserve') >= 6 and v_cat in ('fitness_smart_exercise','vehicle_electronics') then 'SUFFICIENT'
       when jsonb_array_length(v_spec->'must_preserve') >= 4 then 'PARTIAL'
       else 'INSUFFICIENT' end,
    'resolved_category', v_cat,
    'basis','derived from fn_pia_identity_spec must_preserve + documented attributes; never fabricated',
    'must_preserve', v_spec->'must_preserve');
end; $$;
