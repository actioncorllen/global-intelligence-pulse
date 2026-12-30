-- mig_609 (APPLIED + verified 2026-12-30, Store Creation demo): make the three approved design directions a first-class
-- engine output so storefront previews are system-generated, not hand-designed. fn_storefront_design_system(direction)
-- returns a materially-different design system (palette / fonts / type scale / layout rhythm / section emphasis / CTA +
-- gallery + hero style) for MINIMALIST (Still & Form), CONVERSION (Restwell Studio), TECH (Arcwave). Pairs with
-- fn_resolve_merchant_theme (brand) and the page_model content. No fabrication; neutral merchant brand. Selftest 6/6.
CREATE OR REPLACE FUNCTION public.fn_storefront_design_system(p_direction text)
RETURNS jsonb LANGUAGE sql IMMUTABLE AS $fn$
  SELECT CASE upper(coalesce(p_direction,''))
    WHEN 'MINIMALIST' THEN jsonb_build_object(
      'direction','MINIMALIST','label','Premium Minimalist','benchmark','Still & Form',
      'ethos','luxury editorial, generous whitespace, refined serif display, sophisticated neutral palette, understated conversion',
      'palette', jsonb_build_object('bg','#FBFAF8','surface','#FFFFFF','ink','#1A1A1A','muted','#6B6B6B','accent','#2E2A26','line','#E8E4DE','onAccent','#FBFAF8'),
      'fonts', jsonb_build_object('display','"Fraunces","Playfair Display",Georgia,serif','body','"Inter",system-ui,sans-serif','mono','"IBM Plex Mono",monospace'),
      'type_scale', jsonb_build_object('display','clamp(2.8rem,6vw,5rem)','h1','clamp(2rem,3.4vw,3rem)','h2','1.6rem','h3','1.2rem','body','1.0625rem','small','0.85rem'),
      'spacing_unit',8,'radius', jsonb_build_object('card','4px','control','2px'),'density','spacious',
      'layout', jsonb_build_object('nav','minimal-centered','hero','full-bleed-single-editorial','gallery','stacked-large','cta_style','understated-underline','section_emphasis', jsonb_build_array('HERO','BENEFITS','SPECIFICATIONS','PRICE','FAQ'),'sticky_cta',false,'trust_badges',false),
      'motion','slow fade-up, restrained')
    WHEN 'CONVERSION' THEN jsonb_build_object(
      'direction','CONVERSION','label','Conversion-Focused','benchmark','Restwell Studio',
      'ethos','warm lifestyle, benefit-led, strong customer positioning, clear purchasing journey, strategically placed CTAs',
      'palette', jsonb_build_object('bg','#FFF8F2','surface','#FFFFFF','ink','#241A14','muted','#7A6A5D','accent','#C2572F','line','#EFE2D6','success','#2E7D5B','onAccent','#FFFFFF'),
      'fonts', jsonb_build_object('display','"Inter",system-ui,sans-serif','body','"Inter",system-ui,sans-serif','mono','"IBM Plex Mono",monospace'),
      'type_scale', jsonb_build_object('display','clamp(2.2rem,4.4vw,3.4rem)','h1','clamp(1.8rem,3vw,2.5rem)','h2','1.5rem','h3','1.15rem','body','1.0625rem','small','0.85rem'),
      'spacing_unit',8,'radius', jsonb_build_object('card','16px','control','999px'),'density','comfortable',
      'layout', jsonb_build_object('nav','logo-left-cta-right','hero','split-with-cta','gallery','thumbs-left','cta_style','solid-prominent','section_emphasis', jsonb_build_array('HERO','BENEFITS','PRICE','HOW_IT_WORKS','FAQ','FINAL_CTA'),'sticky_cta',true,'trust_badges',true),
      'motion','gentle rise + CTA emphasis')
    WHEN 'TECH' THEN jsonb_build_object(
      'direction','TECH','label','Technology-Focused','benchmark','Arcwave',
      'ethos','immersive dark, precise sans, technical spec callouts, evidence-backed features, sophisticated colour system',
      'palette', jsonb_build_object('bg','#0A0F14','surface','#0F1A22','ink','#EAF6FF','muted','#8FB4C4','accent','#39D0D8','line','#1C2A33','onAccent','#04222A'),
      'fonts', jsonb_build_object('display','"Inter",system-ui,sans-serif','body','"Inter",system-ui,sans-serif','mono','"IBM Plex Mono","DejaVu Sans Mono",monospace'),
      'type_scale', jsonb_build_object('display','clamp(2.4rem,5vw,4rem)','h1','clamp(1.9rem,3.2vw,2.8rem)','h2','1.55rem','h3','1.15rem','body','1.0625rem','small','0.8125rem'),
      'spacing_unit',8,'radius', jsonb_build_object('card','10px','control','6px'),'density','technical',
      'layout', jsonb_build_object('nav','logo-left-spec-right','hero','immersive-dark','gallery','grid-technical','cta_style','sharp-outline-glow','section_emphasis', jsonb_build_array('HERO','SPECIFICATIONS','FEATURE_GRID','HOW_IT_WORKS','PRICE','FINAL_CTA'),'sticky_cta',false,'trust_badges',true,'spec_callouts',true),
      'motion','precise, subtle glow')
    ELSE jsonb_build_object('status','UNKNOWN_DIRECTION','allowed', jsonb_build_array('MINIMALIST','CONVERSION','TECH'))
  END;
$fn$;

CREATE OR REPLACE FUNCTION public.fn_storefront_design_system_selftest()
RETURNS jsonb LANGUAGE plpgsql STABLE AS $fn$
DECLARE v jsonb := '[]'::jsonb; m jsonb; c jsonb; t jsonb;
BEGIN
  m := public.fn_storefront_design_system('MINIMALIST'); c := public.fn_storefront_design_system('CONVERSION'); t := public.fn_storefront_design_system('TECH');
  v := v || jsonb_build_object('case','three_directions_resolve','pass', m->>'direction'='MINIMALIST' AND c->>'direction'='CONVERSION' AND t->>'direction'='TECH','got','checked');
  v := v || jsonb_build_object('case','palettes_materially_different','pass', (m->'palette'->>'bg')<>(c->'palette'->>'bg') AND (c->'palette'->>'bg')<>(t->'palette'->>'bg') AND (m->'palette'->>'accent')<>(t->'palette'->>'accent'),'got','checked');
  v := v || jsonb_build_object('case','fonts_differ_serif_vs_sans','pass', (m->'fonts'->>'display') LIKE '%serif%' AND (t->'fonts'->>'display') NOT LIKE '%Fraunces%','got','checked');
  v := v || jsonb_build_object('case','layouts_differ','pass', (m->'layout'->>'hero')<>(c->'layout'->>'hero') AND (c->'layout'->>'hero')<>(t->'layout'->>'hero'),'got','checked');
  v := v || jsonb_build_object('case','section_emphasis_present','pass', jsonb_array_length(m->'layout'->'section_emphasis')>=4 AND jsonb_array_length(t->'layout'->'section_emphasis')>=4,'got','checked');
  v := v || jsonb_build_object('case','unknown_direction_guarded','pass', public.fn_storefront_design_system('XYZ')->>'status'='UNKNOWN_DIRECTION','got','checked');
  RETURN jsonb_build_object('suite','storefront_design_system','total', jsonb_array_length(v),
    'passed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE (x->>'pass')::boolean),
    'failed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'all_pass', NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean), 'results', v);
END; $fn$;

REVOKE ALL ON FUNCTION public.fn_storefront_design_system(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_storefront_design_system(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_storefront_design_system_selftest() TO authenticated;
