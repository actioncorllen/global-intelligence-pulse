#!/usr/bin/env node
/**
 * Strateloq Store Creation — REUSABLE category-aware storefront composition engine.
 *
 * ONE data-driven engine for ANY product (replaces the per-product renderers render-store.mjs / render-boxing.mjs).
 * Input:  a PRODUCT descriptor (catalog.mjs) + a design system key + a media resolver.
 * Output: a premium storefront HTML string.
 *
 * It mirrors the existing backend Store-Creation tokens (fn_storefront_design_system MINIMALIST/CONVERSION/TECH,
 * fn_storefront_category_profile) as structured data so the same categories/designs are honoured; the backend engine,
 * page_model generation and PAL are NOT rebuilt — this is the premium presentation/composition layer that was missing.
 *
 * Benchmark target: the adopted Premium Storefront Redesign + Category-Specific packs (MIRELLE / VANTAGE ROAD / AEREN /
 * HAVEN FIELD). Component library: nav, hero, benefit icon row, featured product w/ variant selector + sticky price,
 * feature/ingredient/material cards, step sequence, campaign band, spec table, dimensions/package block, trust row,
 * FAQ, newsletter footer, mobile sticky cart, safe-preview checkout.
 *
 * Rights: media is resolved through a rights-aware resolver. Owned photography (CUSTOMER_OWNED) fills every photographic
 * slot and is labelled as owned. Supplier images are only ever shown as founder-only evaluation refs (labelled, never
 * publication). Conceptual SVG is clearly labelled original illustration. No prohibited claims are emitted by the engine.
 */

export const esc = s => String(s==null?'':s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;');
export const money = (n, cur) => (cur==='GBP'?'£':cur==='EUR'?'€':'$') + Number(n).toFixed(2);

// ───────────────────────────────────────────────────────────── category profiles (mirror fn_storefront_category_profile)
export const CATEGORY_PROFILES = {
  fitness_smart_exercise: {
    label:'Fitness & smart exercise', tone:'energetic, precise, playful-premium',
    palette:{ accent:'#2E9BE0', accent2:'#5BD2F0', warm:'#E4253B' },
    story:['rhythm & play','all ages at home','setup in minutes'],
    emphasize:['feature_cards','steps_install','spec_table','package'],
    sceneKind:'boxing',
  },
  vehicle_electronics: {
    label:'Technology & automotive', tone:'precision, functionality, evidence',
    palette:{ accent:'#2E9BE0', accent2:'#5BC0F0', warm:'#D8B37A' },
    story:['coverage & clarity','designed for the drive','simple install'],
    emphasize:['feature_cards','steps_install','spec_table'],
    sceneKind:'device',
  },
  beauty_wellness: {
    label:'Beauty & wellness', tone:'sensory, refined, educational',
    palette:{ accent:'#3E5B3A', accent2:'#8BA888', warm:'#C9B79C' },
    story:['ingredients & textures','a simple ritual','claim-safe care'],
    emphasize:['ingredient_cards','steps_routine','trust'],
    sceneKind:'jar',
  },
  fashion_lifestyle: {
    label:'Fashion & lifestyle', tone:'editorial, aspirational, shoppable',
    palette:{ accent:'#6E2436', accent2:'#B88A6A', warm:'#2A2622' },
    story:['the capsule','styling & fit','campaign story'],
    emphasize:['lookbook','variant_selector','size_guide'],
    sceneKind:'garment',
  },
  home_living: {
    label:'Home & living', tone:'warm, contextual, practical',
    palette:{ accent:'#4A5D3A', accent2:'#A98D6A', warm:'#6E5B43' },
    story:['room context','materials','delivery & assembly'],
    emphasize:['collections','materials','dimensions'],
    sceneKind:'object',
  },
};

// ───────────────────────────────────────────────────────────── design systems (mirror fn_storefront_design_system)
// Structural overlays; the category palette.accent is merged in at compose time.
export const DESIGN_SYSTEMS = {
  MINIMALIST: { label:'Premium Minimalist', benchmark:'Still & Form / MIRELLE',
    mode:'light', density:'spacious', heroStyle:'split', ctaStyle:'squared',
    palette:{ bg:'#F3F1EC', surface:'#FFFFFF', ink:'#17181B', muted:'#6B6A66', line:'#E5E1D8', onAccent:'#FBFAF7' },
    fonts:{ display:'"Fraunces","Playfair Display","Liberation Serif",Georgia,serif', body:'"Inter","Liberation Sans",system-ui,sans-serif', mono:'"IBM Plex Mono","DejaVu Sans Mono",monospace' },
    scale:{ display:'clamp(2.9rem,6vw,5.4rem)', h2:'2.1rem', body:'1.0625rem', small:'.78rem' }, radius:{ card:'3px', ctl:'2px' } },
  CONVERSION: { label:'Conversion-Focused', benchmark:'Restwell Studio', warmHero:true,
    mode:'light', density:'comfortable', heroStyle:'split', ctaStyle:'pill',
    palette:{ bg:'#FFF7EF', surface:'#FFFFFF', ink:'#231A14', muted:'#7C6C5E', line:'#F1E2D3', onAccent:'#FFFFFF' },
    fonts:{ display:'"Fraunces","Playfair Display","Liberation Serif",Georgia,serif', body:'"Inter","Liberation Sans",system-ui,sans-serif', mono:'"IBM Plex Mono","DejaVu Sans Mono",monospace' },
    scale:{ display:'clamp(2.3rem,4.8vw,3.9rem)', h2:'1.9rem', body:'1.0625rem', small:'.82rem' }, radius:{ card:'20px', ctl:'999px' } },
  TECH: { label:'Technology-Focused', benchmark:'Arcwave / VANTAGE ROAD',
    mode:'dark', density:'technical', heroStyle:'full', ctaStyle:'pill',
    palette:{ bg:'#07090D', surface:'#10141B', ink:'#EAF2FB', muted:'#8EA0B4', line:'#1C2531', onAccent:'#04121E' },
    fonts:{ display:'"Inter","Liberation Sans",system-ui,sans-serif', body:'"Inter","Liberation Sans",system-ui,sans-serif', mono:'"IBM Plex Mono","DejaVu Sans Mono",monospace' },
    scale:{ display:'clamp(2.6rem,5.6vw,4.8rem)', h2:'2rem', body:'1.0625rem', small:'.8rem' }, radius:{ card:'12px', ctl:'999px' } },
};

// ───────────────────────────────────────────────────────────── conceptual SVG fallbacks (original illustration)
const b64svg = s => 'data:image/svg+xml;base64,'+Buffer.from(s).toString('base64');
export function boxingDeviceSVG(accent,accent2){
  const cx=300,cy=300,R=190;
  const pads=[90,150,210,270,330,30].map(a=>{const r=a*Math.PI/180;return [cx+R*Math.cos(r), cy-R*Math.sin(r)];});
  const pad=([x,y])=>`<g><circle cx="${x}" cy="${y}" r="70" fill="none" stroke="url(#r)" stroke-width="7" filter="url(#g)"/><circle cx="${x}" cy="${y}" r="58" fill="url(#p)" stroke="#0b0f16" stroke-width="2"/>${[0,72,144,216,288].map(d=>`<rect x="${x-3}" y="${y-54}" width="6" height="20" rx="3" fill="#1b2430" transform="rotate(${d} ${x} ${y})"/>`).join('')}<circle cx="${x}" cy="${y}" r="13" fill="#10151d" stroke="#232e3c"/></g>`;
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 600 600"><defs><radialGradient id="d" cx="42%" cy="34%" r="80%"><stop offset="0%" stop-color="#1a2230"/><stop offset="100%" stop-color="#0a0e15"/></radialGradient><radialGradient id="p" cx="40%" cy="35%" r="75%"><stop offset="0%" stop-color="#2a3545"/><stop offset="100%" stop-color="#121923"/></radialGradient><linearGradient id="r" x1="0" y1="0" x2="1" y2="1"><stop offset="0%" stop-color="${accent2}"/><stop offset="100%" stop-color="${accent}"/></linearGradient><filter id="g" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="5"/></filter></defs><circle cx="300" cy="300" r="288" fill="url(#d)" stroke="#05080d" stroke-width="3"/>${pads.map(pad).join('')}<rect x="250" y="276" width="100" height="48" rx="10" fill="#0a0e14" stroke="#1d2735"/><text x="300" y="309" font-family="monospace" font-size="26" fill="#ff4133" text-anchor="middle" letter-spacing="3" style="font-weight:700">P03</text></svg>`;
}
function targetsDiagramSVG(accent,accent2,bg){
  const cx=450,cy=380,R=150;
  const pads=[90,150,210,270,330,30].map((a,i)=>{const r=a*Math.PI/180;return [cx+R*Math.cos(r), cy-R*Math.sin(r), i+1];});
  return b64svg(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 900 760"><rect width="900" height="760" fill="${bg}"/><g transform="translate(150,80) scale(0.5)">${boxingDeviceSVG(accent,accent2).replace(/<\/?svg[^>]*>/g,'')}</g>${pads.map(([x,y,n])=>`<circle cx="${x}" cy="${y}" r="17" fill="none" stroke="${accent2}" stroke-width="2"/><text x="${x}" y="${y+6}" text-anchor="middle" font-family="Inter,sans-serif" font-size="16" fill="${accent2}">${n}</text>`).join('')}</svg>`);
}
// neutral premium abstract (no product-specific features) for non-boxing conceptual fallbacks
function neutralDeviceSVG(accent,accent2){
  return `<g><circle cx="300" cy="300" r="250" fill="none" stroke="${accent2}" stroke-opacity="0.18" stroke-width="2"/><circle cx="300" cy="300" r="180" fill="none" stroke="${accent2}" stroke-opacity="0.26" stroke-width="2"/><rect x="190" y="235" width="220" height="130" rx="22" fill="#141a24" stroke="${accent}" stroke-opacity="0.55" stroke-width="3"/><rect x="214" y="262" width="172" height="76" rx="10" fill="#0b1118"/><circle cx="300" cy="300" r="26" fill="none" stroke="${accent2}" stroke-width="3"/></g>`;
}
function conceptScene(kind, accent, accent2, bg, w=1200, h=900){
  // premium conceptual backdrop; boxing uses the 6-target disc, everything else a neutral abstract (never misrepresents)
  const dev = (kind==='boxing' ? boxingDeviceSVG(accent,accent2).replace(/<\/?svg[^>]*>/g,'') : neutralDeviceSVG(accent,accent2));
  return b64svg(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}"><defs><linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0%" stop-color="${bg}"/><stop offset="100%" stop-color="#05080d"/></linearGradient><radialGradient id="s" cx="50%" cy="42%" r="60%"><stop offset="0%" stop-color="${accent}" stop-opacity="0.22"/><stop offset="100%" stop-color="${accent}" stop-opacity="0"/></radialGradient></defs><rect width="${w}" height="${h}" fill="url(#bg)"/><rect width="${w}" height="${h}" fill="url(#s)"/><g transform="translate(${w/2},${h/2}) scale(${Math.min(w,h)/640}) translate(-300,-300)">${dev}</g></svg>`);
}

// ───────────────────────────────────────────────────────────── media resolver (rights-aware)
// photos: array of data-URIs (owned OR supplier-eval); mode: 'owned' | 'supplier_eval' | 'concept'
export function makeMediaResolver({ photos=[], mode='concept', category }){
  const prof = CATEGORY_PROFILES[category] || CATEGORY_PROFILES.fitness_smart_exercise;
  const cap = mode==='owned' ? 'Founder-owned product photograph (rights confirmed)'
            : mode==='supplier_eval' ? 'Supplier reference image · private evaluation only — not cleared for publication/advertising'
            : 'Original conceptual illustration — not a product photograph';
  let i = 0;
  return {
    mode, cap,
    photoMode: photos.length>0,
    // a photographic slot: use next owned/eval photo if available, else conceptual scene
    photo(aw=1200, ah=900){ if (photos.length){ const p = photos[i % photos.length]; i++; return { src:p, cap, concept:false }; } return { src: conceptScene(prof.sceneKind, prof.palette.accent, prof.palette.accent2, '#0A0E15', aw, ah), cap:'Original conceptual illustration — not a product photograph', concept:true }; },
    // an explanatory diagram slot: ALWAYS original illustration (publication-safe); category-aware (no cross-product art)
    diagram(kind){ if (kind==='targets' && prof.sceneKind==='boxing') return { src: targetsDiagramSVG(prof.palette.accent, prof.palette.accent2, '#0C1118'), cap:'Original conceptual illustration — not a product photograph', concept:true }; return { src: conceptScene(prof.sceneKind, prof.palette.accent, prof.palette.accent2, '#0C1118', 900, 760), cap:'Original conceptual illustration — not a product photograph', concept:true }; },
  };
}

// ───────────────────────────────────────────────────────────── CSS
function css(ds, cat){
  const p = ds.palette, a = cat.palette.accent, a2 = cat.palette.accent2, t = ds.scale;
  const pad = ds.density==='spacious'?'7rem':ds.density==='technical'?'5rem':'5.5rem';
  const darkFoot = ds.mode==='dark';
  return `
  :root{--bg:${p.bg};--surface:${p.surface};--ink:${p.ink};--muted:${p.muted};--line:${p.line};--accent:${a};--accent2:${a2};--onAccent:${p.onAccent};--pad:${pad}}
  *{box-sizing:border-box} html{scroll-behavior:smooth}
  body{margin:0;background:var(--bg);color:var(--ink);font-family:${ds.fonts.body};font-size:${t.body};line-height:1.62;-webkit-font-smoothing:antialiased}
  .wrap{max-width:1240px;margin:0 auto;padding:0 clamp(20px,4vw,40px)}
  h1,h2,h3{font-family:${ds.fonts.display};line-height:1.04;margin:0 0 .4em;font-weight:${ds.fonts.display.includes('Inter')?'800':'700'};letter-spacing:-0.018em}
  h2{font-size:${t.h2}} h3{font-size:1.18rem;font-family:${ds.fonts.body};font-weight:650;letter-spacing:-0.005em}
  .display{font-family:${ds.fonts.display};font-size:${t.display};line-height:1.0;font-weight:${ds.fonts.display.includes('Inter')?'800':'700'};letter-spacing:-0.02em;margin:0}
  .eyebrow{font-family:${ds.fonts.mono};font-size:${t.small};letter-spacing:.24em;text-transform:uppercase;color:var(--muted);margin:0 0 1rem;display:flex;align-items:center;gap:.8rem}
  .eyebrow::after{content:'';height:1px;width:38px;background:var(--line)}
  .muted{color:var(--muted)} .mono{font-family:${ds.fonts.mono}}
  section{padding:var(--pad) 0}
  .nav{position:sticky;top:0;z-index:30;background:color-mix(in srgb,var(--bg) 88%,transparent);backdrop-filter:blur(14px);border-bottom:1px solid var(--line)}
  .nav .wrap{display:flex;align-items:center;justify-content:space-between;gap:20px;height:74px}
  .logo{font-family:${ds.fonts.display};font-weight:${ds.fonts.display.includes('Inter')?'800':'700'};font-size:1.2rem;letter-spacing:.12em;text-transform:uppercase}
  .navlinks{display:flex;gap:30px;font-size:.92rem;align-items:center}.navlinks a{color:var(--muted);text-decoration:none}.navlinks a:hover{color:var(--ink)}
  .btn{display:inline-flex;align-items:center;gap:.5rem;cursor:pointer;border:0;font:inherit;font-weight:700;padding:1rem 1.8rem;border-radius:${ds.radius.ctl};background:var(--accent);color:var(--onAccent);text-decoration:none;transition:transform .15s,opacity .15s,box-shadow .2s}
  .btn:hover{transform:translateY(-1px);opacity:.96;box-shadow:0 10px 30px -12px var(--accent)}
  .btn.block{width:100%;justify-content:center}
  .btn.ghost{background:transparent;border:1px solid ${ds.mode==='dark'?'var(--line)':'var(--ink)'};color:var(--ink)}
  .btn.lg{font-size:1.02rem;padding:1.1rem 2rem}
  .card{background:var(--surface);border:1px solid var(--line);border-radius:${ds.radius.card};padding:1.6rem}
  .img{width:100%;display:block;border-radius:${ds.radius.card};border:1px solid var(--line);background:var(--surface);object-fit:cover}
  .cap{font-size:.66rem;color:var(--muted);margin-top:.5rem;font-family:${ds.fonts.mono};letter-spacing:.01em}
  .price{font-family:${ds.fonts.display};font-size:2.1rem;font-weight:${ds.fonts.display.includes('Inter')?'800':'700'}}
  .pill{display:inline-flex;align-items:center;gap:.4rem;font-size:.72rem;letter-spacing:.05em;text-transform:uppercase;color:var(--muted);border:1px solid var(--line);border-radius:999px;padding:.4rem .85rem;font-family:${ds.fonts.mono}}
  .grid{display:grid;gap:22px}
  /* hero */
  .hero-split{display:grid;grid-template-columns:1fr 1fr;min-height:80vh}
  .hero-split .t{display:flex;flex-direction:column;justify-content:center;padding:4rem max(3rem,calc((100vw - 1240px)/2 + 40px))}
  .hero-split .i{position:relative;overflow:hidden}.hero-split .i img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;border:0;border-radius:0}.hero-split .i .cap{position:absolute;right:12px;bottom:10px;margin:0;background:color-mix(in srgb,var(--bg) 62%,transparent);padding:3px 9px;border-radius:5px}
  .hero-full{position:relative;min-height:84vh;display:flex;align-items:center;overflow:hidden}
  .hero-full img.bg{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
  .hero-full .scrim{position:absolute;inset:0}
  .hero-full .cap{position:absolute;right:14px;bottom:10px;background:color-mix(in srgb,var(--bg) 55%,transparent);padding:3px 9px;border-radius:5px;margin:0}
  .benefits{display:grid;grid-template-columns:repeat(4,1fr);gap:18px;text-align:center}
  .benefits .b .ic{font-size:1.5rem;color:var(--accent)} .benefits .b .lb{font-size:.9rem;margin-top:.4rem;font-weight:600}
  /* featured product */
  .feat{display:grid;grid-template-columns:96px 1.1fr 1fr;gap:26px;align-items:start}
  .feat .thumbs{display:grid;gap:12px} .feat .thumbs img{height:84px;width:100%;object-fit:cover;border-radius:${ds.radius.card};border:1px solid var(--line);cursor:pointer;opacity:.75} .feat .thumbs img.on{opacity:1;outline:2px solid var(--accent)}
  .feat .main img{width:100%;border-radius:${ds.radius.card};border:1px solid var(--line)}
  .feat .info{display:flex;flex-direction:column}
  .swatches{display:flex;gap:10px;margin:.4rem 0 1rem} .swatch{width:30px;height:30px;border-radius:999px;border:1px solid var(--line);cursor:pointer} .swatch.on{outline:2px solid var(--accent);outline-offset:2px}
  .sizes{display:flex;gap:8px;flex-wrap:wrap;margin:.3rem 0 1rem}.size{min-width:46px;text-align:center;padding:.55rem .6rem;border:1px solid var(--line);border-radius:${ds.radius.ctl};cursor:pointer;font-size:.9rem}.size.on{border-color:var(--accent);color:var(--accent);font-weight:700}
  .qty{display:inline-flex;align-items:center;border:1px solid var(--line);border-radius:${ds.radius.ctl}}.qty button{background:none;border:0;color:var(--ink);font-size:1.1rem;padding:.5rem .85rem;cursor:pointer}.qty span{min-width:2ch;text-align:center}
  .trustic{display:flex;gap:22px;flex-wrap:wrap;margin-top:1.3rem}.trustic .it{display:flex;gap:10px;align-items:flex-start;font-size:.84rem}.trustic .ic{color:var(--accent);font-size:1.1rem}
  .cards{display:grid;grid-template-columns:repeat(3,1fr);gap:20px}
  .cards.four{grid-template-columns:repeat(4,1fr)}
  .fcard img{height:150px;width:100%;object-fit:cover;border-radius:${ds.radius.card};margin-bottom:.9rem;border:1px solid var(--line)}
  .fcard .ic{font-size:1.4rem;color:var(--accent)}
  .steps{display:flex;gap:16px;flex-wrap:wrap}.steps .s{flex:1;min-width:190px}.steps .n{width:34px;height:34px;border-radius:999px;background:var(--accent);color:var(--onAccent);display:flex;align-items:center;justify-content:center;font-weight:800;margin-bottom:.6rem}
  .steps .arrow{display:flex;align-items:center;color:var(--accent);font-size:1.6rem}
  .campaign{position:relative;min-height:46vh;display:flex;align-items:center;overflow:hidden;border-top:1px solid var(--line);border-bottom:1px solid var(--line)}
  .campaign img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}.campaign .scrim{position:absolute;inset:0}
  .spec{list-style:none;padding:0;margin:0}.spec li{display:flex;justify-content:space-between;gap:16px;padding:.9rem 0;border-bottom:1px solid var(--line)}.spec li span:first-child{color:var(--muted)}
  details{border-bottom:1px solid var(--line);padding:1.1rem 0}summary{cursor:pointer;font-weight:650;list-style:none}summary::-webkit-details-marker{display:none}summary::after{content:'+';float:right;color:var(--accent)}details[open] summary::after{content:'–'}
  .band{background:var(--surface);border-top:1px solid var(--line);border-bottom:1px solid var(--line)}
  .trustrow{display:grid;grid-template-columns:repeat(4,1fr);gap:24px}.trustrow .it{display:flex;gap:12px;align-items:flex-start}.trustrow .ic{font-size:1.3rem;color:var(--accent)}
  .foot{background:${darkFoot?'#05070b':'#201a12'};color:#C9C3B8;font-size:.86rem;padding:3.6rem 0}.foot a{color:#C9C3B8;text-decoration:none;display:block;margin:.3rem 0}.foot .cols{display:grid;grid-template-columns:1.6fr 1fr 1fr 1.4fr;gap:30px}
  .nl{display:flex;border:1px solid #555;border-radius:${ds.radius.ctl};overflow:hidden;max-width:min(320px,100%);margin-top:.6rem}.nl input{flex:1;min-width:0;border:0;background:transparent;color:#C9C3B8;padding:.7rem .9rem;font:inherit}.nl button{background:none;border:0;color:var(--accent2);padding:0 1rem;cursor:pointer;font-size:1.1rem}
  .banner{background:${darkFoot?'#11151c':'#efe7d8'};color:${darkFoot?'#f4d35e':'#7a5a12'};text-align:center;font-size:.72rem;padding:.6rem;font-family:${ds.fonts.mono};letter-spacing:.03em;border-bottom:1px solid var(--line)}
  .cartbar{position:fixed;left:0;right:0;bottom:0;background:var(--surface);border-top:1px solid var(--line);padding:.85rem 0;z-index:40;transform:translateY(130%);transition:transform .3s;box-shadow:0 -8px 30px -18px rgba(0,0,0,.4)}.cartbar.show{transform:translateY(0)}.cartbar .wrap{display:flex;align-items:center;justify-content:space-between;gap:16px}
  .modal{position:fixed;inset:0;background:rgba(0,0,0,.6);display:none;align-items:center;justify-content:center;z-index:50;padding:20px}.modal.show{display:flex}.modal .box{background:var(--surface);color:var(--ink);max-width:460px;border-radius:${ds.radius.card};padding:2rem;border:1px solid var(--line)}
  @media(max-width:900px){section{padding:3.6rem 0}.navlinks{display:none}.hero-split{grid-template-columns:1fr}.hero-split .i{min-height:56vh}.benefits{grid-template-columns:repeat(2,1fr)}.feat{grid-template-columns:1fr}.feat .thumbs{grid-template-columns:repeat(4,1fr)}.cards,.cards.four{grid-template-columns:1fr 1fr}.trustrow{grid-template-columns:1fr 1fr}.foot .cols{grid-template-columns:1fr 1fr}}
  @media(max-width:560px){.benefits,.cards,.cards.four,.trustrow,.foot .cols{grid-template-columns:1fr}}
  `;
}

// ───────────────────────────────────────────────────────────── components
const ICONS = { targets:'◉', audio:'♪', light:'✦', display:'▦', height:'↕', install:'⊞', ship:'❯', returns:'↺', support:'✻', box:'▣', check:'✓' };

function heroComp(pr, ds, cat, media, brand){
  const h = pr.hero, m = media.photo(1400,1200);
  const ctas = `<a class="btn lg" onclick="scrollTo2('buy')">${esc(pr.cta.primary)} ${pr.price?('– '+money(pr.price,pr.currency)):''} →</a>${h.secondaryCta?`<a class="btn ghost lg" onclick="scrollTo2('features')">${esc(h.secondaryCta)}</a>`:''}`;
  if (ds.heroStyle==='full'){
    return `<section class="hero-full"><img class="bg" src="${m.src}"><div class="scrim" style="background:linear-gradient(90deg,${ds.palette.bg}f2,${ds.palette.bg}cc 44%,${ds.palette.bg}22)"></div>
      <div class="wrap" style="position:relative"><div style="max-width:46ch"><p class="eyebrow" style="color:var(--accent)">${esc(pr.positioning)}</p><h1 class="display">${esc(h.headline)}</h1><p class="muted" style="font-size:1.18rem;margin-top:1.1rem">${esc(h.sub)}</p><div style="display:flex;gap:14px;margin-top:1.9rem;flex-wrap:wrap">${ctas}</div>${pr.priceNote?`<div class="cap" style="margin-top:.6rem">${esc(pr.priceNote)}</div>`:''}</div></div>
      <div class="cap">${esc(m.cap)}</div></section>`;
  }
  return `<section class="hero-split" style="padding:0"><div class="t"><p class="eyebrow">${esc(pr.positioning)}</p><h1 class="display">${esc(h.headline)}</h1><p class="muted" style="font-size:1.2rem;max-width:38ch;margin-top:1.1rem">${esc(h.sub)}</p><div style="display:flex;gap:14px;align-items:center;margin-top:2rem;flex-wrap:wrap">${ctas}</div>${pr.priceNote?`<div class="cap" style="margin-top:.6rem">${esc(pr.priceNote)}</div>`:''}</div><div class="i"><img src="${m.src}"><div class="cap">${esc(m.cap)}</div></div></section>`;
}

function benefitsComp(pr){
  if (!pr.benefitIcons?.length) return '';
  return `<section style="padding-top:2.6rem;padding-bottom:2.6rem" class="band"><div class="wrap"><div class="benefits">${pr.benefitIcons.map(b=>`<div class="b"><div class="ic">${ICONS[b.icon]||'◆'}</div><div class="lb">${esc(b.label)}</div></div>`).join('')}</div></div></section>`;
}

function featuredComp(pr, ds, media){
  const main = media.photo(1000,1000); const thumbs = [media.photo(400,400),media.diagram('targets'),media.photo(400,400),media.photo(400,400)];
  const variantUI = pr.variants?.colors?.length ? `<div class="eyebrow" style="margin-bottom:.3rem">${esc(pr.variants.label||'Finish')}: <span style="color:var(--ink)">${esc(pr.variants.colors[0].name)}</span></div><div class="swatches">${pr.variants.colors.map((c,i)=>`<span class="swatch${i===0?' on':''}" style="background:${c.hex}" title="${esc(c.name)}" onclick="pick(this)"></span>`).join('')}</div>` : '';
  const sizeUI = pr.variants?.sizes?.length ? `<div class="eyebrow" style="margin-bottom:.3rem">Size</div><div class="sizes">${pr.variants.sizes.map((s,i)=>`<span class="size${i===Math.min(2,pr.variants.sizes.length-1)?' on':''}" onclick="pick(this)">${esc(s)}</span>`).join('')}</div>` : (pr.singleConfig?`<span class="pill" style="margin:.2rem 0 1rem">${esc(pr.singleConfig)}</span>`:'');
  const trust = (pr.purchaseTrust||[]).map(t=>`<div class="it"><span class="ic">${ICONS[t.icon]||'▸'}</span><div><strong>${esc(t.t)}</strong><div class="muted">${esc(t.d)}</div></div></div>`).join('');
  return `<section id="buy"><div class="wrap"><div class="feat">
    <div class="thumbs">${thumbs.map((t,i)=>`<img src="${t.src}" class="${i===0?'on':''}" onclick="setMain('${t.src}')">`).join('')}</div>
    <div class="main"><img id="mainimg" src="${main.src}"><div class="cap">${esc(main.cap)}</div></div>
    <div class="info"><p class="eyebrow">${esc(pr.title)}</p><h2 class="display" style="font-size:2rem">${esc(pr.shortTitle||pr.title)}</h2>
      <div style="display:flex;align-items:baseline;gap:12px;margin:.3rem 0 .1rem"><span class="price">${money(pr.price,pr.currency)}</span>${pr.compareAt?`<span class="muted" style="text-decoration:line-through">${money(pr.compareAt,pr.currency)}</span>`:''}</div>
      ${pr.priceNote?`<div class="cap" style="margin:0 0 .8rem">${esc(pr.priceNote)}</div>`:'<div style="height:.6rem"></div>'}
      <p class="muted">${esc(pr.shortDescription)}</p>
      <div style="margin-top:1rem">${variantUI}${sizeUI}</div>
      <div style="display:flex;gap:12px;align-items:center;margin:.4rem 0 1rem"><div class="qty"><button onclick="q(-1)">−</button><span id="qty">1</span><button onclick="q(1)">+</button></div><button class="btn block" onclick="addToCart()">${esc(pr.cta.primary)}</button></div>
      <div class="trustic">${trust}</div></div>
  </div></div></section>`;
}

function cardsComp(pr, ds, media, opts={}){
  const items = pr.features||[]; if (!items.length) return '';
  const useImg = opts.images!==false;
  const cards = items.map((f,i)=>{ const im = useImg?media.diagram(i===0?'targets':'scene'):null;
    return `<div class="card fcard">${im?`<img src="${im.src}">`:`<div class="ic">${ICONS[f.icon]||'◆'}</div>`}<h3 style="margin:.2rem 0">${esc(f.t)}</h3><p class="muted" style="margin:0;font-size:.93rem">${esc(f.d)}</p></div>`;}).join('');
  return `<section id="features" class="band"><div class="wrap"><p class="eyebrow">${esc(opts.eyebrow||'Features')}</p><h2 class="display" style="font-size:2.2rem;margin-bottom:1.8rem;max-width:20ch">${esc(opts.title||'Designed with intent')}</h2><div class="cards ${items.length>3?'four':''}">${cards}</div></div></section>`;
}

function stepsComp(pr, ds, media){
  if (!pr.steps?.length) return '';
  const steps = pr.steps.map((s,i)=>`<div class="s"><div class="card" style="height:100%"><img class="img" src="${media.diagram('scene').src}" style="height:150px;margin-bottom:.8rem"><div class="n">${i+1}</div><strong>${esc(s)}</strong></div></div>${i<pr.steps.length-1?'<div class="arrow">→</div>':''}`).join('');
  return `<section id="how"><div class="wrap"><p class="eyebrow">${esc(pr.stepsEyebrow||'How it works')}</p><h2 class="display" style="font-size:2.1rem;margin-bottom:2rem">${esc(pr.stepsTitle||'Simple to set up')}</h2><div class="steps">${steps}</div></div></section>`;
}

function diagramBandComp(pr, ds, media){
  const d = media.diagram('targets');
  return `<section><div class="wrap"><div style="display:grid;grid-template-columns:1fr 1fr;gap:40px;align-items:center" class="splitcols"><div><img class="img" src="${d.src}"><div class="cap">${esc(d.cap)}</div></div><div><p class="eyebrow">${esc(pr.diagramEyebrow||'The layout')}</p><h2 class="display" style="font-size:2rem">${esc(pr.diagramTitle||'')}</h2><p class="muted">${esc(pr.diagramBody||'')}</p>${pr.modes?.length?`<div style="display:flex;gap:10px;flex-wrap:wrap;margin-top:1rem">${pr.modes.map(m=>`<span class="pill">${esc(m)}</span>`).join('')}</div>`:''}</div></div></div></section>`;
}

function campaignComp(pr, ds, media){
  if (!pr.campaign) return ''; const m = media.photo(1600,700);
  return `<section class="campaign"><img src="${m.src}"><div class="scrim" style="background:linear-gradient(90deg,${ds.palette.bg}ee,${ds.palette.bg}55)"></div><div class="wrap" style="position:relative"><div style="max-width:40ch"><p class="eyebrow" style="color:var(--accent)">${esc(pr.campaign.eyebrow)}</p><h2 class="display" style="font-size:2.2rem">${esc(pr.campaign.title)}</h2><p class="muted" style="font-size:1.05rem">${esc(pr.campaign.body)}</p></div></div><div class="cap">${esc(m.cap)}</div></section>`;
}

function specComp(pr){
  if (!pr.specs?.length) return '';
  const rows = pr.specs.map(r=>`<li><span>${esc(r[0])}</span><span style="text-align:right">${esc(r[1])}</span></li>`).join('');
  const pkg = (pr.package||[]).map(x=>`<li><span>${ICONS.box}</span><span style="text-align:right;flex:1">${esc(x)}</span></li>`).join('');
  return `<section id="specs" class="band"><div class="wrap"><div style="display:grid;grid-template-columns:1fr 1fr;gap:40px;align-items:start" class="splitcols">
    <div><p class="eyebrow">Specifications</p><h2 class="display" style="font-size:2rem;margin-bottom:1rem">${esc(pr.specsTitle||'The details')}</h2><ul class="spec">${rows}</ul></div>
    <div>${pkg?`<p class="eyebrow">In the box</p><ul class="spec">${pkg}</ul>${pr.packageNote?`<p class="cap">${esc(pr.packageNote)}</p>`:''}`:''}</div></div></div></section>`;
}

function trustRowComp(pr){
  const items = pr.trustRow||[]; if (!items.length) return '';
  return `<section style="padding:3rem 0"><div class="wrap"><div class="trustrow">${items.map(t=>`<div class="it"><span class="ic">${ICONS[t.icon]||'▸'}</span><div><strong>${esc(t.t)}</strong><div class="muted" style="font-size:.86rem">${esc(t.d)}</div></div></div>`).join('')}</div></div></section>`;
}

function faqComp(pr){
  if (!pr.faq?.length) return '';
  return `<section id="faq"><div class="wrap" style="max-width:860px"><p class="eyebrow">Information</p><h2 class="display" style="font-size:2.1rem">Frequently asked</h2><div style="margin-top:1.3rem">${pr.faq.map(f=>`<details><summary>${esc(f.q)}</summary><p class="muted" style="margin:.8rem 0 0">${esc(f.a)}</p></details>`).join('')}</div></div></section>`;
}

function footerComp(pr, ds, brand, imgNote){
  return `<div class="foot"><div class="wrap"><div class="cols"><div><strong style="font-family:${ds.fonts.display};letter-spacing:.1em;font-size:1.1rem">${esc(brand.name)}</strong><p class="muted" style="margin-top:.6rem;max-width:30ch">${esc(brand.tagline)}</p></div>
    <div><strong>Shop</strong>${['All products','New in','Bundles'].map(x=>`<a href="#">${x}</a>`).join('')}</div>
    <div><strong>Support</strong>${['Shipping','Returns','Contact','FAQ'].map(x=>`<a href="#">${x}</a>`).join('')}</div>
    <div><strong>Stay in the loop</strong><p class="muted" style="margin:.4rem 0">Product updates and offers.</p><div class="nl"><input placeholder="Enter your email"><button onclick="return false">→</button></div></div></div>
    <p class="cap" style="margin-top:2rem;color:#9a938a">Demonstration storefront · ${esc(ds.label)} (${esc(ds.benchmark)}) · founder-only private preview. ${esc(imgNote)} No live checkout; no payment processed; no order placed.</p></div></div>`;
}

// ───────────────────────────────────────────────────────────── compose
export function composeStorefront(pr, { design='TECH', media, brand }){
  const ds = DESIGN_SYSTEMS[design]; const cat = CATEGORY_PROFILES[pr.category] || CATEGORY_PROFILES.fitness_smart_exercise;
  brand = brand || pr.brand || { name:'Product Co.', tagline:'' };
  const nav = `<div class="nav"><div class="wrap"><div class="logo">${esc(brand.name)}</div><nav class="navlinks"><a href="#features">Features</a><a href="#how">How it works</a><a href="#specs">Specs</a><a href="#faq">FAQ</a><button class="btn" style="padding:.6rem 1.3rem" onclick="addToCart()">${esc(pr.cta.primary)} (<span id="cc">0</span>)</button></nav></div></div>`;
  const imgNote = media.mode==='owned' ? 'Product photography is founder-owned (rights confirmed).'
    : media.photoMode ? 'Product shots are SUPPLIER reference images (evaluation only — not cleared for publication/advertising); diagrams are original illustration.'
    : 'All imagery is original conceptual illustration — not verified product photographs.';
  const bannerImg = media.mode==='owned' ? 'founder-owned photography' : media.photoMode ? 'product shots: supplier reference (eval only)' : 'imagery: original illustration';
  // component order can be category-driven; default premium flow
  const body = [
    heroComp(pr, ds, cat, media, brand),
    benefitsComp(pr),
    featuredComp(pr, ds, media),
    cardsComp(pr, ds, media, { eyebrow:pr.featuresEyebrow, title:pr.featuresTitle, images:true }),
    diagramBandComp(pr, ds, media),
    campaignComp(pr, ds, media),
    stepsComp(pr, ds, media),
    specComp(pr),
    trustRowComp(pr),
    faqComp(pr),
  ].join('\n');
  const sticky = `<div class="cartbar" id="cartbar"><div class="wrap"><div><strong>${esc(pr.shortTitle||pr.title)}</strong> · <span class="price" style="font-size:1.1rem">${money(pr.price,pr.currency)}</span></div><button class="btn" onclick="checkout()">Checkout (safe preview)</button></div></div>`;
  const modal = `<div class="modal" id="modal"><div class="box"><h3>Safe test checkout</h3><p class="muted">Private preview. No payment is processed and no order is placed. Real checkout is handled by the connected destination store once configured.</p><p class="mono" style="font-size:.8rem;color:var(--accent)">CHECKOUT_NOT_CONFIGURED · SAFE_PREVIEW</p><button class="btn" onclick="document.getElementById('modal').classList.remove('show')">Close</button></div></div>`;
  const js = `<script>let cart=0,qty=1;function q(n){qty=Math.max(1,qty+n);document.querySelectorAll('#qty').forEach(e=>e.textContent=qty)}function addToCart(){cart+=qty;var c=document.getElementById('cc');if(c)c.textContent=cart;var b=document.getElementById('cartbar');if(b)b.classList.add('show');alert('Added '+qty+' to cart (safe preview — no order placed).')}function checkout(){document.getElementById('modal').classList.add('show')}function pick(el){[...el.parentNode.children].forEach(x=>x.classList.remove('on'));el.classList.add('on')}function setMain(s){var m=document.getElementById('mainimg');if(m)m.src=s;event.target.parentNode.querySelectorAll('img').forEach(i=>i.classList.remove('on'));event.target.classList.add('on')}function scrollTo2(id){var e=document.getElementById(id);if(e)e.scrollIntoView({behavior:'smooth'})}</script>`;
  return `<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${esc(pr.shortTitle||pr.title)} — ${esc(ds.label)}</title><style>${css(ds,cat)}</style></head><body><div class="banner">FOUNDER-ONLY PRIVATE PREVIEW · ${esc(ds.label)} · ${esc(cat.label)} · ${bannerImg} · no live checkout</div>${nav}${body}${footerComp(pr,ds,brand,imgNote)}${sticky}${modal}${js}</body></html>`;
}
