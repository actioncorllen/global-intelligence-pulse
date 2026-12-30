-- mig_609b (APPLIED + verified 2026-12-30): align fn_storefront_design_system to the attached Strateloq premium
-- storefront benchmarks — Still & Form (warm beige editorial), Restwell Studio (warm terracotta), Arcwave (black +
-- champagne/gold, NOT cyan). Palette + benchmark-pattern hints; layout contract unchanged. Selftest 6/6. This is the
-- canonical deployed form of fn_storefront_design_system (supersedes the palette in mig_609).
CREATE OR REPLACE FUNCTION public.fn_storefront_design_system(p_direction text)
RETURNS jsonb LANGUAGE sql IMMUTABLE AS $fn$
  SELECT CASE upper(coalesce(p_direction,''))
    WHEN 'MINIMALIST' THEN jsonb_build_object(
      'direction','MINIMALIST','label','Premium Minimalist','benchmark','Still & Form',
      'ethos','luxury editorial, generous whitespace, refined serif display, sophisticated warm-neutral palette, understated conversion',
      'palette', jsonb_build_object('bg','#F0EBE3','surface','#FFFFFF','ink','#1E1B17','muted','#6E675C','accent','#2A2620','line','#E4DCD0','onAccent','#F6F2EA'),
      'fonts', jsonb_build_object('display','"Fraunces","Playfair Display",Georgia,serif','body','"Inter",system-ui,sans-serif','mono','"IBM Plex Mono",monospace'),
      'type_scale', jsonb_build_object('display','clamp(2.8rem,6vw,5rem)','h1','clamp(2rem,3.4vw,3rem)','h2','1.7rem','h3','1.2rem','body','1.0625rem','small','0.8rem'),
      'spacing_unit',8,'radius', jsonb_build_object('card','2px','control','2px'),'density','spacious',
      'layout', jsonb_build_object('nav','minimal-centered','hero','full-bleed-single-editorial','gallery','stacked-large','cta_style','dark-block','section_emphasis', jsonb_build_array('HERO','COLLECTION','FEATURE_BAND','FEATURED_PRODUCT','MATERIALS','DELIVERY','FAQ'),'sticky_cta',false,'trust_badges',false,'patterns', jsonb_build_array('collection_row','editorial_feature_band','featured_product_swatches','materials_split','delivery_returns_icons')),
      'motion','slow fade-up, restrained')
    WHEN 'CONVERSION' THEN jsonb_build_object(
      'direction','CONVERSION','label','Conversion-Focused','benchmark','Restwell Studio',
      'ethos','warm lifestyle, benefit-led, clear purchasing journey, strategically placed CTAs, reassurance chips',
      'palette', jsonb_build_object('bg','#F6ECE0','surface','#FFFFFF','ink','#2A1D14','muted','#7A6A5D','accent','#C2572F','line','#ECDDCC','success','#2E7D5B','onAccent','#FFFFFF'),
      'fonts', jsonb_build_object('display','"Fraunces","Playfair Display",Georgia,serif','body','"Inter",system-ui,sans-serif','mono','"IBM Plex Mono",monospace'),
      'type_scale', jsonb_build_object('display','clamp(2.2rem,4.4vw,3.4rem)','h1','clamp(1.8rem,3vw,2.5rem)','h2','1.55rem','h3','1.15rem','body','1.0625rem','small','0.85rem'),
      'spacing_unit',8,'radius', jsonb_build_object('card','18px','control','999px'),'density','comfortable',
      'layout', jsonb_build_object('nav','logo-left-cta-right','hero','split-with-cta','gallery','thumbs-left','cta_style','solid-prominent','section_emphasis', jsonb_build_array('HERO','FEATURE_CARDS','RITUAL','FEATURED_PRODUCT','PRICE','FAQ','FINAL_CTA'),'sticky_cta',true,'trust_badges',true,'patterns', jsonb_build_array('hero_feature_chips','feature_cards_row','ritual_steps_arrows','gallery_thumb_strip','delivery_returns_inline')),
      'motion','gentle rise + CTA emphasis')
    WHEN 'TECH' THEN jsonb_build_object(
      'direction','TECH','label','Technology-Focused','benchmark','Arcwave',
      'ethos','immersive black, warm champagne/gold metallic accents, precise sans, technical spec callouts with connector lines',
      'palette', jsonb_build_object('bg','#0B0B0D','surface','#151517','ink','#F4F1EA','muted','#9A958C','accent','#D8B37A','line','#272521','onAccent','#141110'),
      'fonts', jsonb_build_object('display','"Inter",system-ui,sans-serif','body','"Inter",system-ui,sans-serif','mono','"IBM Plex Mono","DejaVu Sans Mono",monospace'),
      'type_scale', jsonb_build_object('display','clamp(2.4rem,5vw,4rem)','h1','clamp(1.9rem,3.2vw,2.8rem)','h2','1.6rem','h3','1.15rem','body','1.0625rem','small','0.8125rem'),
      'spacing_unit',8,'radius', jsonb_build_object('card','10px','control','999px'),'density','technical',
      'layout', jsonb_build_object('nav','logo-left-buy-right','hero','immersive-dark','gallery','grid-technical','cta_style','gold-pill','section_emphasis', jsonb_build_array('HERO','FEATURE_CALLOUTS','GALLERY','SPECIFICATIONS','SETUP','FAQ'),'sticky_cta',false,'trust_badges',true,'spec_callouts',true,'patterns', jsonb_build_array('feature_callouts_connectors','icon_spec_rows','view_specifications_link','setup_use_band')),
      'motion','precise, subtle glow')
    ELSE jsonb_build_object('status','UNKNOWN_DIRECTION','allowed', jsonb_build_array('MINIMALIST','CONVERSION','TECH'))
  END;
$fn$;
