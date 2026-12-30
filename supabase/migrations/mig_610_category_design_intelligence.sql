-- mig_610 (APPLIED + verified 2026-12-30): category-specific design intelligence (supplement benchmark).
-- fn_storefront_category_profile(category) maps a product category to a design profile + guidance + recommended design
-- direction: BEAUTY_WELLNESS (Mirelle), TECH_AUTOMOTIVE (Vantage Road), FASHION_LIFESTYLE (Aeren), HOME_LIVING
-- (Haven Field), else GENERAL. Adds an AUTOMOTIVE design system (Vantage Road: dark navy + electric blue,
-- precision/functionality/evidence) to fn_storefront_design_system WITHOUT removing the preserved MINIMALIST/CONVERSION/
-- TECH. Engine-driven, category-appropriate theme SELECTION (not fixed templates). Selftests: fn_storefront_category_selftest 7/7.
-- (Canonical deployed forms; this file supersedes the fn_storefront_design_system palette in mig_609/609b by adding AUTOMOTIVE.)
CREATE OR REPLACE FUNCTION public.fn_storefront_category_profile(p_category text)
RETURNS jsonb LANGUAGE sql IMMUTABLE AS $fn$
  WITH k AS (SELECT lower(coalesce(p_category,'')) c)
  SELECT CASE
    WHEN (SELECT c FROM k) ~ '(beauty|wellness|skin|cosmet|serum|fragrance|personal care)' THEN jsonb_build_object(
      'category_class','BEAUTY_WELLNESS','benchmark','Mirelle','ethos','sensory, refined, educational',
      'guidance','ingredient transparency, textures, routines, claim-safe benefit explanations; calm colours; editorial product photography; avoid medical promises',
      'recommended_design','MINIMALIST','section_priorities', jsonb_build_array('HERO','INGREDIENTS','ROUTINE','FEATURED_PRODUCT','FAQ'))
    WHEN (SELECT c FROM k) ~ '(electronic|automotive|dash ?cam|camera|tech|gadget|device|car|vehicle|drone|audio)' THEN jsonb_build_object(
      'category_class','TECH_AUTOMOTIVE','benchmark','Vantage Road','ethos','precision, functionality, evidence',
      'guidance','exact device identity, product detail, verified specifications and installation; context-rich imagery; readable feature callouts; strong purchase controls',
      'recommended_design','AUTOMOTIVE','section_priorities', jsonb_build_array('HERO_IN_CONTEXT','CHANNEL_COVERAGE','DETAIL_CARDS','INSTALL_STEPS','PURCHASE_SPECS','FAQ'))
    WHEN (SELECT c FROM k) ~ '(fashion|apparel|clothing|wear|garment|shoe|accessor|lifestyle|jewel)' THEN jsonb_build_object(
      'category_class','FASHION_LIFESTYLE','benchmark','Aeren','ethos','editorial, aspirational, shoppable',
      'guidance','styling, authentic size and colour choices, fit information, garment details; original brand story; category-appropriate shopping journeys',
      'recommended_design','CONVERSION','section_priorities', jsonb_build_array('HERO','LOOKS','CAMPAIGN','FEATURED_PRODUCT','SIZE_GUIDE','FAQ'))
    WHEN (SELECT c FROM k) ~ '(home|living|furniture|decor|kitchen|bedroom|lighting|textile|appliance)' THEN jsonb_build_object(
      'category_class','HOME_LIVING','benchmark','Haven Field','ethos','warm, contextual, practical',
      'guidance','product scale, materials, dimensions, room context, delivery information; palettes and layouts that complement the product and its environment',
      'recommended_design','MINIMALIST','section_priorities', jsonb_build_array('HERO_ROOM','COLLECTIONS','MATERIALS','FEATURED_PRODUCT','DIMENSIONS','FAQ'))
    ELSE jsonb_build_object('category_class','GENERAL','benchmark','Conversion-Focused','ethos','clear, practical, honest',
      'guidance','adapt to the product; honest details; strong purchasing journey','recommended_design','CONVERSION','section_priorities', jsonb_build_array('HERO','BENEFITS','FEATURED_PRODUCT','FAQ'))
  END;
$fn$;

CREATE OR REPLACE FUNCTION public.fn_storefront_design_system(p_direction text)
RETURNS jsonb LANGUAGE sql IMMUTABLE AS $fn$
  SELECT CASE upper(coalesce(p_direction,''))
    WHEN 'MINIMALIST' THEN jsonb_build_object('direction','MINIMALIST','label','Premium Minimalist','benchmark','Still & Form','ethos','luxury editorial, generous whitespace, refined serif display, sophisticated warm-neutral palette',
      'palette', jsonb_build_object('bg','#F0EBE3','surface','#FFFFFF','ink','#1E1B17','muted','#6E675C','accent','#2A2620','line','#E4DCD0','onAccent','#F6F2EA'),
      'fonts', jsonb_build_object('display','"Fraunces","Playfair Display","Liberation Serif",Georgia,serif','body','"Inter","Liberation Sans",system-ui,sans-serif','mono','"IBM Plex Mono",monospace'),
      'type_scale', jsonb_build_object('display','clamp(2.8rem,6vw,5rem)','h1','clamp(2rem,3.4vw,3rem)','h2','1.7rem','h3','1.2rem','body','1.0625rem','small','0.8rem'),
      'spacing_unit',8,'radius', jsonb_build_object('card','2px','control','2px'),'density','spacious',
      'layout', jsonb_build_object('nav','minimal-centered','hero','full-bleed-single-editorial','gallery','stacked-large','cta_style','dark-block','section_emphasis', jsonb_build_array('HERO','COLLECTION','FEATURE_BAND','FEATURED_PRODUCT','MATERIALS','DELIVERY','FAQ'),'sticky_cta',false,'trust_badges',false),'motion','slow fade-up, restrained')
    WHEN 'CONVERSION' THEN jsonb_build_object('direction','CONVERSION','label','Conversion-Focused','benchmark','Restwell Studio','ethos','warm lifestyle, benefit-led, clear purchasing journey, strategically placed CTAs',
      'palette', jsonb_build_object('bg','#F6ECE0','surface','#FFFFFF','ink','#2A1D14','muted','#7A6A5D','accent','#C2572F','line','#ECDDCC','success','#2E7D5B','onAccent','#FFFFFF'),
      'fonts', jsonb_build_object('display','"Fraunces","Playfair Display","Liberation Serif",Georgia,serif','body','"Inter","Liberation Sans",system-ui,sans-serif','mono','"IBM Plex Mono",monospace'),
      'type_scale', jsonb_build_object('display','clamp(2.2rem,4.4vw,3.4rem)','h1','clamp(1.8rem,3vw,2.5rem)','h2','1.55rem','h3','1.15rem','body','1.0625rem','small','0.85rem'),
      'spacing_unit',8,'radius', jsonb_build_object('card','18px','control','999px'),'density','comfortable',
      'layout', jsonb_build_object('nav','logo-left-cta-right','hero','split-with-cta','gallery','thumbs-left','cta_style','solid-prominent','section_emphasis', jsonb_build_array('HERO','FEATURE_CARDS','RITUAL','FEATURED_PRODUCT','PRICE','FAQ','FINAL_CTA'),'sticky_cta',true,'trust_badges',true),'motion','gentle rise + CTA emphasis')
    WHEN 'TECH' THEN jsonb_build_object('direction','TECH','label','Technology-Focused','benchmark','Arcwave','ethos','immersive black, warm champagne/gold metallic accents, precise sans, technical spec callouts with connector lines',
      'palette', jsonb_build_object('bg','#0B0B0D','surface','#151517','ink','#F4F1EA','muted','#9A958C','accent','#D8B37A','line','#272521','onAccent','#141110'),
      'fonts', jsonb_build_object('display','"Inter","Liberation Sans",system-ui,sans-serif','body','"Inter","Liberation Sans",system-ui,sans-serif','mono','"IBM Plex Mono","DejaVu Sans Mono",monospace'),
      'type_scale', jsonb_build_object('display','clamp(2.4rem,5vw,4rem)','h1','clamp(1.9rem,3.2vw,2.8rem)','h2','1.6rem','h3','1.15rem','body','1.0625rem','small','0.8125rem'),
      'spacing_unit',8,'radius', jsonb_build_object('card','10px','control','999px'),'density','technical',
      'layout', jsonb_build_object('nav','logo-left-buy-right','hero','immersive-dark','gallery','grid-technical','cta_style','gold-pill','section_emphasis', jsonb_build_array('HERO','FEATURE_CALLOUTS','GALLERY','SPECIFICATIONS','SETUP','FAQ'),'sticky_cta',false,'trust_badges',true,'spec_callouts',true),'motion','precise, subtle glow')
    WHEN 'AUTOMOTIVE' THEN jsonb_build_object('direction','AUTOMOTIVE','label','Technology & Automotive','benchmark','Vantage Road','ethos','precision, functionality, evidence; in-context automotive storytelling; dark navy with electric-blue accents',
      'palette', jsonb_build_object('bg','#0C1017','surface','#141C27','ink','#EAF2FA','muted','#8CA0B3','accent','#2E9BE0','accent2','#5BC0F0','line','#1E2A38','onAccent','#04121E'),
      'fonts', jsonb_build_object('display','"Inter","Liberation Sans",system-ui,sans-serif','body','"Inter","Liberation Sans",system-ui,sans-serif','mono','"IBM Plex Mono","DejaVu Sans Mono",monospace'),
      'type_scale', jsonb_build_object('display','clamp(2.5rem,5.2vw,4.2rem)','h1','clamp(1.9rem,3.2vw,2.8rem)','h2','1.7rem','h3','1.15rem','body','1.0625rem','small','0.8rem'),
      'spacing_unit',8,'radius', jsonb_build_object('card','12px','control','8px'),'density','technical',
      'layout', jsonb_build_object('nav','logo-left-buy-right','hero','in-context-automotive','gallery','detail-cards','cta_style','blue-controls','section_emphasis', jsonb_build_array('HERO_IN_CONTEXT','CHANNEL_COVERAGE','DETAIL_CARDS','INSTALL_STEPS','PURCHASE_SPECS','FAQ'),'sticky_cta',false,'trust_badges',true,'spec_table',true),'motion','precise, confident')
    ELSE jsonb_build_object('status','UNKNOWN_DIRECTION','allowed', jsonb_build_array('MINIMALIST','CONVERSION','TECH','AUTOMOTIVE'))
  END;
$fn$;

CREATE OR REPLACE FUNCTION public.fn_storefront_category_selftest()
RETURNS jsonb LANGUAGE plpgsql STABLE AS $fn$
DECLARE v jsonb := '[]'::jsonb;
BEGIN
  v := v || jsonb_build_object('case','electronics_maps_automotive','pass', public.fn_storefront_category_profile('electronics')->>'category_class'='TECH_AUTOMOTIVE' AND public.fn_storefront_category_profile('electronics')->>'recommended_design'='AUTOMOTIVE','got',public.fn_storefront_category_profile('electronics')->>'benchmark');
  v := v || jsonb_build_object('case','beauty_maps','pass', public.fn_storefront_category_profile('skincare')->>'category_class'='BEAUTY_WELLNESS','got','checked');
  v := v || jsonb_build_object('case','fashion_maps','pass', public.fn_storefront_category_profile('apparel')->>'category_class'='FASHION_LIFESTYLE','got','checked');
  v := v || jsonb_build_object('case','home_maps','pass', public.fn_storefront_category_profile('furniture')->>'category_class'='HOME_LIVING','got','checked');
  v := v || jsonb_build_object('case','automotive_design_exists','pass', public.fn_storefront_design_system('AUTOMOTIVE')->'palette'->>'accent'='#2E9BE0','got',public.fn_storefront_design_system('AUTOMOTIVE')->'palette'->>'accent');
  v := v || jsonb_build_object('case','three_preserved','pass', public.fn_storefront_design_system('MINIMALIST')->>'direction'='MINIMALIST' AND public.fn_storefront_design_system('CONVERSION')->>'direction'='CONVERSION' AND public.fn_storefront_design_system('TECH')->>'direction'='TECH','got','checked');
  v := v || jsonb_build_object('case','unknown_category_general','pass', public.fn_storefront_category_profile('zzz')->>'category_class'='GENERAL','got','checked');
  RETURN jsonb_build_object('suite','storefront_category', 'total', jsonb_array_length(v),
    'passed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE (x->>'pass')::boolean),
    'failed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'all_pass', NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean), 'results', v);
END; $fn$;

REVOKE ALL ON FUNCTION public.fn_storefront_category_profile(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_storefront_category_profile(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_storefront_category_selftest() TO authenticated;
