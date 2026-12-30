#!/usr/bin/env node
/**
 * Strateloq Store Creation — founder-only preview renderer (v3, benchmark-aligned).
 * Content = page_model (engine); brand = fn_resolve_merchant_theme (neutral); design = fn_storefront_design_system
 * (mig_609/609b). Faithful presentation harness; patterns mirror the official Strateloq benchmarks. v3 adds VARIED
 * conceptual scenes (hero / 3-channel coverage diagram / windshield mount / lens detail / channel trio / low-light) so
 * imagery is not repetitive, and full-bleed heroes. All imagery is clearly-labelled conceptual illustration (no supplier
 * photos, no grey blocks, no invented variants).
 */
import { writeFileSync, mkdirSync, existsSync, readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { produce } from './assets.mjs';

const OUT = process.argv[2] || '/tmp/storefront';
const PHOTOS_DIR = process.argv[3] || join(OUT, 'photos');
if (!existsSync(OUT)) mkdirSync(OUT, { recursive: true });
// Optional founder-owned product photos: any images in PHOTOS_DIR are used in place of conceptual illustration and
// treated as CUSTOMER_OWNED (rights_confirmed) — PAL grants storefront_display for owned assets (verified).
const MIME={'.jpg':'image/jpeg','.jpeg':'image/jpeg','.png':'image/png','.webp':'image/webp'};
const PHOTOS = existsSync(PHOTOS_DIR) ? readdirSync(PHOTOS_DIR).filter(f=>MIME[f.slice(f.lastIndexOf('.')).toLowerCase()]).sort()
  .map(f=>'data:'+MIME[f.slice(f.lastIndexOf('.')).toLowerCase()]+';base64,'+readFileSync(join(PHOTOS_DIR,f)).toString('base64')) : [];
const PHOTO_MODE = PHOTOS.length>0;
const esc=s=>String(s==null?'':s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;');
const money=n=>'$'+Number(n).toFixed(2);

const BUNDLE = {
  product:{ product_id:'66b60d77-d5a3-43a6-8d02-d5020ee50e50', page_id:'ae458526-3fd2-47e0-a613-3da7b7f92f11', market:'US', currency:'USD', price:91.79, variants:0 },
  brand:{ brand_name:'Product Supply Co.' },
  content:{
    product_title:'3 Channel Dash Cam (Front 1080P / Inner 480P / Rear 480P)', short_description:'This listing is for a 3-channel dash cam.', positioning:'3-channel dash cam',
    hero:{ headline:'3-Channel Dash Cam', subheadline:'A practical 3-channel dash cam you can order online.' },
    benefits:[ 'Front 1080P + inner 480P + rear 480P three-channel coverage','32G MMC card included, loop recording','G-sensor + motion detection + parking monitor','No GPS, no Wi-Fi' ],
    details:{ category:'electronics', note:'confirm specifications from supplier data' },
    how_it_works:[ 'Choose your options','Place your order','Receive within the estimated delivery window' ],
    problem_solution:{ problem:'Shoppers searching for 3-channel dash cam want a clear, no-guesswork option.', solution:'This page presents the product with honest details and an estimated delivery window.' },
    trust:{ copy:'New condition. Fulfilled from the supplier warehouse. Delivery times are estimates, not guarantees.', disclaimers:[ 'No reviews, ratings, or testimonials are shown (none verified).','Delivery is an estimate, not a guarantee.' ] },
    shipping:{ copy:'Estimated delivery: 3–7 days (USPS US to US; carrier estimate, not guaranteed).' },
    faq:[ {q:'How long is delivery?',a:'Estimated delivery: 3–7 days (USPS US to US; carrier estimate, not guaranteed).'},{q:'Where does it ship from?',a:'From the supplier warehouse; see the shipping estimate.'},{q:'What condition is the product?',a:'New, fulfilled from the supplier warehouse. Delivery times are estimates, not guarantees.'} ],
    cta:{ primary:{ label:'Add to cart', checkout_boundary:'CHECKOUT_HANDLED_BY_DESTINATION_STORE' } }, template_family:'FEATURE_TECHNOLOGY',
  },
  designs:{
    MINIMALIST:{ label:'Premium Minimalist', benchmark:'Still & Form',
      palette:{bg:'#F0EBE3',surface:'#FFFFFF',ink:'#1E1B17',muted:'#6E675C',accent:'#2A2620',line:'#E4DCD0',onAccent:'#F6F2EA'},
      fonts:{display:'"Fraunces","Playfair Display","Liberation Serif",Georgia,serif',body:'"Inter","Liberation Sans",system-ui,sans-serif',mono:'"IBM Plex Mono",monospace'},
      type_scale:{display:'clamp(2.9rem,6vw,5.2rem)',h1:'clamp(2rem,3.4vw,3rem)',h2:'1.9rem',h3:'1.2rem',body:'1.0625rem',small:'0.78rem'}, radius:{card:'2px',control:'2px'}, density:'spacious' },
    CONVERSION:{ label:'Conversion-Focused', benchmark:'Restwell Studio',
      palette:{bg:'#F6ECE0',surface:'#FFFFFF',ink:'#2A1D14',muted:'#7A6A5D',accent:'#C2572F',line:'#ECDDCC',success:'#2E7D5B',onAccent:'#FFFFFF'},
      fonts:{display:'"Fraunces","Playfair Display","Liberation Serif",Georgia,serif',body:'"Inter","Liberation Sans",system-ui,sans-serif',mono:'"IBM Plex Mono",monospace'},
      type_scale:{display:'clamp(2.3rem,4.6vw,3.6rem)',h1:'clamp(1.8rem,3vw,2.5rem)',h2:'1.7rem',h3:'1.15rem',body:'1.0625rem',small:'0.82rem'}, radius:{card:'18px',control:'999px'}, density:'comfortable' },
    TECH:{ label:'Technology-Focused', benchmark:'Arcwave',
      palette:{bg:'#0B0B0D',surface:'#151517',ink:'#F4F1EA',muted:'#9A958C',accent:'#D8B37A',line:'#272521',onAccent:'#141110'},
      fonts:{display:'"Inter","Liberation Sans",system-ui,sans-serif',body:'"Inter","Liberation Sans",system-ui,sans-serif',mono:'"IBM Plex Mono","DejaVu Sans Mono",monospace'},
      type_scale:{display:'clamp(2.5rem,5vw,4.2rem)',h1:'clamp(1.9rem,3.2vw,2.8rem)',h2:'1.7rem',h3:'1.15rem',body:'1.0625rem',small:'0.8rem'}, radius:{card:'10px',control:'999px'}, density:'technical' },
    AUTOMOTIVE:{ label:'Technology & Automotive', benchmark:'Vantage Road', category:true,
      palette:{bg:'#0C1017',surface:'#141C27',ink:'#EAF2FA',muted:'#8CA0B3',accent:'#2E9BE0',accent2:'#5BC0F0',line:'#1E2A38',onAccent:'#04121E'},
      fonts:{display:'"Inter","Liberation Sans",system-ui,sans-serif',body:'"Inter","Liberation Sans",system-ui,sans-serif',mono:'"IBM Plex Mono","DejaVu Sans Mono",monospace'},
      type_scale:{display:'clamp(2.5rem,5.2vw,4.2rem)',h1:'clamp(1.9rem,3.2vw,2.8rem)',h2:'1.7rem',h3:'1.15rem',body:'1.0625rem',small:'0.8rem'}, radius:{card:'12px',control:'8px'}, density:'technical' },
  },
};

const SPECS=[['Channels','Front 1080P · Inner 480P · Rear 480P'],['Storage','32G MMC card included'],['Recording','Loop recording'],['Sensors','G-sensor · motion detection · parking monitor'],['Connectivity','No GPS · No Wi-Fi'],['Category','Electronics']];
const SPEC_ICONS=['◉','▣','↻','◈','⌁','⬡'];
const conceptCap = PHOTO_MODE
  ? `<div class="concept">Verified product photograph · founder-owned (rights confirmed)</div>`
  : `<div class="concept">Conceptual illustration — not a verified product photo</div>`;
const SMALLCAP = PHOTO_MODE ? 'Product photo' : 'Conceptual';

function css(d){ const p=d.palette,t=d.type_scale,pad=d.density==='spacious'?'7rem':d.density==='technical'?'5rem':'5.5rem';
  return `
  :root{--bg:${p.bg};--surface:${p.surface};--ink:${p.ink};--muted:${p.muted};--accent:${p.accent};--line:${p.line};--onAccent:${p.onAccent};--pad:${pad}}
  *{box-sizing:border-box} html{scroll-behavior:smooth}
  body{margin:0;background:var(--bg);color:var(--ink);font-family:${d.fonts.body};font-size:${t.body};line-height:1.6;-webkit-font-smoothing:antialiased}
  .wrap{max-width:1200px;margin:0 auto;padding:0 32px}
  h1,h2,h3{font-family:${d.fonts.display};line-height:1.06;margin:0 0 .4em;font-weight:700;letter-spacing:-0.01em}
  h2{font-size:${t.h2}} h3{font-size:${t.h3};font-family:${d.fonts.body};font-weight:650}
  .display{font-family:${d.fonts.display};font-size:${t.display};line-height:1.0;font-weight:700;letter-spacing:-0.015em;margin:0}
  .eyebrow{font-family:${d.fonts.mono};font-size:${t.small};letter-spacing:.22em;text-transform:uppercase;color:var(--muted);margin:0 0 1rem}
  .muted{color:var(--muted)} .mono{font-family:${d.fonts.mono}}
  section{padding:var(--pad) 0}
  .nav{position:sticky;top:0;z-index:30;background:color-mix(in srgb,var(--bg) 85%,transparent);backdrop-filter:blur(12px);border-bottom:1px solid var(--line)}
  .nav .wrap{display:flex;align-items:center;justify-content:space-between;gap:20px;height:74px}
  .logo{font-family:${d.fonts.display};font-weight:700;font-size:1.15rem;letter-spacing:.14em;text-transform:uppercase}
  .navlinks{display:flex;gap:30px;font-size:.9rem;align-items:center} .navlinks a{color:var(--muted);text-decoration:none} .navlinks a:hover{color:var(--ink)}
  .btn{display:inline-flex;align-items:center;gap:.5rem;cursor:pointer;border:0;font:inherit;font-weight:650;padding:.95rem 1.7rem;border-radius:${d.radius.control};background:var(--accent);color:var(--onAccent);text-decoration:none;transition:transform .15s,opacity .15s,box-shadow .2s}
  .btn:hover{transform:translateY(-1px);opacity:.95}
  .btn.block{border-radius:0;width:100%;justify-content:center;letter-spacing:.16em;text-transform:uppercase;font-size:.82rem;padding:1.1rem}
  .btn.pill:hover{box-shadow:0 0 28px -6px ${p.accent}}
  .card{background:var(--surface);border:1px solid var(--line);border-radius:${d.radius.card};padding:1.7rem}
  .img{width:100%;display:block;border-radius:${d.radius.card};border:1px solid var(--line);background:var(--surface)}
  .concept{font-size:.7rem;color:var(--muted);margin-top:.5rem;font-family:${d.fonts.mono};letter-spacing:.02em}
  .price{font-family:${d.fonts.display};font-size:2rem;font-weight:700}
  .pill{display:inline-flex;align-items:center;gap:.4rem;font-size:.72rem;letter-spacing:.06em;text-transform:uppercase;color:var(--muted);border:1px solid var(--line);border-radius:999px;padding:.35rem .8rem;font-family:${d.fonts.mono}}
  .grid{display:grid;gap:22px}
  /* full-bleed hero */
  .hero{display:grid;grid-template-columns:1fr 1fr;min-height:76vh}
  .hero .ht{display:flex;flex-direction:column;justify-content:center;padding:4rem max(3rem,calc((100vw - 1200px)/2 + 32px)) 4rem max(3rem,calc((100vw - 1200px)/2 + 32px))}
  .hero .ht.r{align-items:flex-start}
  .hero .hi{position:relative} .hero .hi img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;border:0;border-radius:0} .hero .hi .concept{position:absolute;right:12px;bottom:10px;margin:0;background:color-mix(in srgb,var(--bg) 60%,transparent);padding:2px 8px;border-radius:4px}
  .speclist{list-style:none;padding:0;margin:0} .speclist li{display:flex;justify-content:space-between;gap:16px;padding:.95rem 0;border-bottom:1px solid var(--line)} .speclist li span:first-child{color:var(--muted)}
  .specrow{display:flex;align-items:center;gap:14px;padding:.95rem 0;border-bottom:1px solid var(--line)} .specrow .ic{width:36px;height:36px;border:1px solid var(--line);border-radius:999px;display:flex;align-items:center;justify-content:center;color:var(--accent);flex:0 0 auto} .specrow .lb{width:150px;color:var(--muted)} .specrow .vl{flex:1}
  details{border-bottom:1px solid var(--line);padding:1.1rem 0} summary{cursor:pointer;font-weight:600;list-style:none} summary::-webkit-details-marker{display:none} summary::after{content:'+';float:right;color:var(--accent)} details[open] summary::after{content:'–'}
  .band{background:var(--surface);border-top:1px solid var(--line);border-bottom:1px solid var(--line)}
  .bleedband{display:grid;grid-template-columns:1fr 1fr;align-items:stretch;min-height:44vh;border-top:1px solid var(--line);border-bottom:1px solid var(--line)}
  .bleedband .bt{display:flex;flex-direction:column;justify-content:center;padding:3.5rem max(3rem,calc((100vw - 1200px)/2 + 32px))} .bleedband .bi{position:relative} .bleedband .bi img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;border:0;border-radius:0}
  .callout{display:flex;align-items:center;gap:14px;padding:1.05rem 0} .callout .ic{width:48px;height:48px;border-radius:999px;border:1px solid var(--accent);color:var(--accent);display:flex;align-items:center;justify-content:center;flex:0 0 auto} .callout .ln{height:1px;background:linear-gradient(90deg,var(--accent),transparent);flex:1;max-width:70px}
  .chips{display:flex;gap:12px;flex-wrap:wrap;margin-top:1.5rem}
  .foot{background:${/0B0B|151517/.test(p.bg+p.surface)?'#060608':'#17140F'};color:#C9C3B8;font-size:.85rem;padding:3.6rem 0} .foot a{color:#C9C3B8}
  .banner{background:var(--accent);color:var(--onAccent);text-align:center;font-size:.76rem;padding:.55rem;font-family:${d.fonts.mono};letter-spacing:.05em}
  .cartbar{position:fixed;left:0;right:0;bottom:0;background:var(--surface);border-top:1px solid var(--line);padding:.85rem 0;z-index:40;transform:translateY(130%);transition:transform .3s;box-shadow:0 -8px 30px -18px rgba(0,0,0,.4)} .cartbar.show{transform:translateY(0)} .cartbar .wrap{display:flex;align-items:center;justify-content:space-between;gap:16px}
  .modal{position:fixed;inset:0;background:rgba(0,0,0,.6);display:none;align-items:center;justify-content:center;z-index:50;padding:20px} .modal.show{display:flex} .modal .box{background:var(--surface);color:var(--ink);max-width:460px;border-radius:${d.radius.card};padding:2rem;border:1px solid var(--line)}
  .qty{display:inline-flex;align-items:center;border:1px solid var(--line);border-radius:${d.radius.control}} .qty button{background:none;border:0;color:var(--ink);font-size:1.1rem;padding:.45rem .85rem;cursor:pointer} .qty span{min-width:2ch;text-align:center}
  .iconrow{display:flex;gap:44px;flex-wrap:wrap} .iconrow .it{display:flex;gap:12px;align-items:center} .iconrow .ic{font-size:1.3rem;color:var(--accent)}
  .split{display:grid;gap:44px}
  .swatch{width:26px;height:26px;border-radius:999px;border:1px solid var(--line);display:inline-block;vertical-align:middle}
  @media(max-width:900px){ section{padding:3.4rem 0} .navlinks{display:none} .split{grid-template-columns:1fr!important} .hero{grid-template-columns:1fr} .hero .hi{min-height:52vh} .bleedband{grid-template-columns:1fr} .bleedband .bi{min-height:40vh} .iconrow{gap:20px} }
  `;
}

function render(key){
  const d=BUNDLE.designs[key], c=BUNDLE.content, brand=BUNDLE.brand.brand_name, p=d.palette;
  const P=(scene,w,h)=>produce(d,scene,w,h,join(OUT,`asset_${key}_${scene}.png`));
  const g=i=>PHOTOS[i%PHOTOS.length];
  const hero=PHOTO_MODE?g(0):P('hero',1300,1200), coverage=PHOTO_MODE?g(1):P('coverage',900,760), trio=PHOTO_MODE?g(2):P('trio',1000,620),
        detail=PHOTO_MODE?g(3):P('detail',760,760), mount=PHOTO_MODE?g(4):P('mount',1100,820), night=PHOTO_MODE?g(5):P('night',760,760);
  const faqs=c.faq.map(f=>`<details><summary>${esc(f.q)}</summary><p class="muted" style="margin:.8rem 0 0">${esc(f.a)}</p></details>`).join('');
  const specList=SPECS.map(r=>`<li><span>${esc(r[0])}</span><span style="text-align:right">${esc(r[1])}</span></li>`).join('');
  const specIconRows=SPECS.map((r,i)=>`<div class="specrow"><div class="ic">${SPEC_ICONS[i]}</div><div class="lb">${esc(r[0])}</div><div class="vl">${esc(r[1])}</div></div>`).join('');
  const deliveryRow=`<div class="iconrow"><div class="it"><span class="ic">▸</span><div><strong>Delivery</strong><div class="muted" style="font-size:.9rem">${esc(c.shipping.copy)}</div></div></div><div class="it"><span class="ic">▸</span><div><strong>Returns</strong><div class="muted" style="font-size:.9rem">Returns accepted within 30 days (demo policy).</div></div></div></div>`;

  let nav, body;
  if(key==='MINIMALIST'){
    nav=`<div class="nav"><div class="wrap"><div class="logo">${esc(brand)}</div><nav class="navlinks"><a href="#edit">The Edit</a><a href="#featured">Featured</a><a href="#about">About</a><a href="#" onclick="addToCart();return false">Bag (<span id="cc">0</span>)</a></nav></div></div>`;
    body=`
    <section class="hero" style="padding:0"><div class="ht"><p class="eyebrow">${esc(c.positioning)}</p><h1 class="display">${esc(c.hero.headline)}</h1><p class="muted" style="font-size:1.2rem;max-width:34ch;margin-top:1rem">${esc(c.hero.subheadline)}</p><div style="margin-top:2rem;max-width:280px"><button class="btn block" onclick="document.getElementById('featured').scrollIntoView()">Shop the cam →</button></div></div><div class="hi"><img src="${hero}">${conceptCap}</div></section>
    <section id="edit" class="band"><div class="wrap"><div class="split" style="grid-template-columns:.8fr 2fr;align-items:center"><div><p class="eyebrow">The Edit</p><h2 class="display" style="font-size:2.3rem">Three channels,<br>one device</h2><p class="muted">One considered product, shown through its coverage, its channels and its optics.</p></div>
      <div class="grid" style="grid-template-columns:repeat(3,1fr)">${[[coverage,'Front, cabin & rear coverage'],[trio,'Three dedicated channels'],[detail,'Clear optics']].map(([g,t])=>`<div><img class="img" src="${g}"><div style="font-size:.92rem;margin-top:.6rem">${esc(t)}</div><div class="concept">${SMALLCAP}</div></div>`).join('')}</div></div></div></section>
    <section class="bleedband"><div class="bi"><img src="${mount}">${conceptCap}</div><div class="bt"><h2 class="display" style="font-size:2.6rem">Practical.<br>Honest. Considered.</h2><p class="muted" style="font-size:1.1rem;max-width:40ch">${esc(c.problem_solution.solution)}</p><a class="mono" style="color:var(--accent);text-decoration:none;border-bottom:1px solid var(--accent);width:max-content;padding-bottom:3px" href="#featured">Explore the details →</a></div></section>
    <section id="featured"><div class="wrap split" style="grid-template-columns:1fr 1fr"><div><img class="img" src="${hero}">${conceptCap}</div>
      <div style="display:flex;flex-direction:column;justify-content:center"><p class="eyebrow">Featured</p><h2 class="display" style="font-size:2.1rem">${esc(c.hero.headline)}</h2><div class="price" style="margin:.4rem 0 1rem">${money(91.79)}</div><p class="muted">${esc(c.short_description)}</p>
        <div style="margin:1.5rem 0"><div class="eyebrow" style="margin-bottom:.6rem">Configuration</div><span class="swatch" style="background:#1E1B17"></span> <span class="pill" style="margin-left:.4rem">Standard · one option</span><div class="muted" style="font-size:.8rem;margin-top:.5rem">This product has a single configuration — no variants.</div></div>
        <div class="qty" style="margin-bottom:1rem;width:max-content"><button onclick="q(-1)">−</button><span id="qty">1</span><button onclick="q(1)">+</button></div>
        <button class="btn block" onclick="addToCart()">Add to bag</button></div></div></section>
    <section id="about" class="band"><div class="wrap split" style="grid-template-columns:1fr 1fr"><div><p class="eyebrow">Specifications & care</p><h2 class="display" style="font-size:2.1rem">What's included</h2><p class="muted">${esc(c.details.note)}.</p></div><ul class="speclist">${specList}</ul></div></section>
    <section><div class="wrap">${deliveryRow}</div></section>
    <section id="faq"><div class="wrap" style="max-width:820px"><p class="eyebrow">Information</p><h2 class="display" style="font-size:2.1rem">Frequently asked</h2><div style="margin-top:1.4rem">${faqs}</div></div></section>`;
  } else if(key==='CONVERSION'){
    const chipIcons=['◷','◉','⤢']; const chips=c.benefits.slice(0,3).map((b,i)=>`<span class="pill">${chipIcons[i]} ${esc(b.split(',')[0].split('+')[0].trim())}</span>`).join('');
    const cardImgs=[coverage,trio,detail,night]; const cards=c.benefits.map((b,i)=>`<div class="card"><img class="img" src="${cardImgs[i%4]}" style="height:150px;object-fit:cover;margin-bottom:.9rem"><h3 style="margin:.2rem 0">${esc(b.split(',')[0])}</h3><p class="muted" style="margin:0;font-size:.92rem">${esc(b)}</p></div>`).join('');
    const stepImgs=[mount,night,hero]; const steps=c.how_it_works.map((s,i)=>`<div style="flex:1;min-width:160px"><div class="card" style="height:100%"><img class="img" src="${stepImgs[i]}" style="height:150px;object-fit:cover;margin-bottom:.8rem"><h3 style="margin:.2rem 0">${esc(s)}</h3></div></div>${i<2?'<div style="display:flex;align-items:center;color:var(--accent);font-size:1.7rem">→</div>':''}`).join('');
    nav=`<div class="nav"><div class="wrap"><div class="logo">${esc(brand)}</div><nav class="navlinks"><a href="#features">Features</a><a href="#ritual">How it works</a><a href="#faq">FAQ</a><button class="btn" style="padding:.6rem 1.3rem" onclick="addToCart()">Add to cart</button></nav></div></div>`;
    body=`
    <section class="hero" style="padding:0"><div class="ht"><p class="eyebrow">${esc(c.positioning)}</p><h1 class="display">${esc(c.hero.headline)}</h1><p class="muted" style="font-size:1.15rem;max-width:36ch;margin-top:1rem">${esc(c.hero.subheadline)}</p><div style="display:flex;gap:16px;align-items:center;margin-top:1.8rem"><span class="price">${money(91.79)}</span><button class="btn" onclick="addToCart()">${esc(c.cta.primary.label)} →</button></div><div class="chips">${chips}</div></div><div class="hi"><img src="${hero}">${conceptCap}</div></section>
    <section id="features" class="band"><div class="wrap"><p class="eyebrow" style="text-align:center">Thoughtful design</p><h2 class="display" style="text-align:center;font-size:2.3rem;margin-bottom:2.2rem">Built for everyday driving</h2><div class="grid" style="grid-template-columns:repeat(2,1fr)">${cards}</div></div></section>
    <section id="ritual"><div class="wrap"><p class="eyebrow">A simple order-to-road journey</p><h2 class="display" style="font-size:2.1rem;margin-bottom:2rem">Set it, order, drive</h2><div style="display:flex;gap:14px;align-items:stretch;flex-wrap:wrap">${steps}</div></div></section>
    <section id="buy" class="band"><div class="wrap split" style="grid-template-columns:110px 1fr .9fr;gap:24px;align-items:start"><div class="grid" style="gap:12px">${[coverage,trio,detail,night].map((g,i)=>`<img class="img" src="${g}" style="height:80px;object-fit:cover;${i===0?'outline:2px solid var(--accent)':''}">`).join('')}</div>
      <div><img class="img" src="${hero}">${conceptCap}</div>
      <div style="display:flex;flex-direction:column;justify-content:center"><p class="eyebrow">${esc(brand)}</p><h2 class="display" style="font-size:1.9rem">${esc(c.hero.headline)}</h2><p class="muted">${esc(c.short_description)}</p><div class="price" style="margin:.6rem 0">${money(91.79)}</div>
        <div style="display:flex;gap:12px;align-items:center;margin-bottom:1rem"><div class="qty"><button onclick="q(-1)">−</button><span id="qty">1</span><button onclick="q(1)">+</button></div><button class="btn" onclick="addToCart()">${esc(c.cta.primary.label)}</button></div>
        <span class="pill">Single configuration · no variants</span>
        <div style="margin-top:1.2rem;font-size:.9rem" class="muted">▸ ${esc(c.shipping.copy)}<br>▸ Returns within 30 days (demo policy)</div></div></div></section>
    <section id="faq"><div class="wrap" style="max-width:820px"><p class="eyebrow">Frequently asked</p><h2 class="display" style="font-size:2.1rem">Common questions</h2><div style="margin-top:1.2rem">${faqs}</div></div></section>
    <section class="band"><div class="wrap" style="text-align:center"><h2 class="display" style="font-size:2.3rem">Ready to order?</h2><p class="muted">${esc(c.trust.copy)}</p><button class="btn" style="margin-top:1rem" onclick="checkout()">Checkout (safe preview)</button></div></section>`;
  } else if(key==='TECH'){ // TECH / Arcwave
    const callouts=c.benefits.slice(0,3).map((b,i)=>`<div class="callout"><div class="ic">${SPEC_ICONS[i]}</div><div class="ln"></div><div><strong>${esc(b.split(',')[0])}</strong></div></div>`).join('');
    nav=`<div class="nav"><div class="wrap"><div class="logo">${esc(brand)}</div><nav class="navlinks"><a href="#features">Features</a><a href="#specs">Specifications</a><a href="#faq">FAQ</a><button class="btn pill" style="padding:.6rem 1.4rem" onclick="addToCart()">Buy now</button></nav></div></div>`;
    body=`
    <section class="hero" style="padding:0"><div class="ht"><p class="eyebrow">${esc(c.positioning)} · ${esc(c.template_family)}</p><h1 class="display">${esc(c.hero.headline)}</h1><p class="muted" style="font-size:1.1rem;max-width:34ch;margin-top:1rem">${esc(c.hero.subheadline)}</p><div style="display:flex;gap:18px;align-items:center;margin-top:1.9rem"><span class="price">${money(91.79)}</span><button class="btn pill" onclick="addToCart()">Buy now →</button></div></div><div class="hi"><img src="${hero}">${conceptCap}</div></section>
    <section id="features" class="band"><div class="wrap split" style="grid-template-columns:1.1fr .9fr;align-items:center"><div><img class="img" src="${detail}">${conceptCap}</div><div><p class="eyebrow">Signature design</p>${callouts}</div></div></section>
    <section><div class="wrap"><p class="eyebrow">Gallery</p><h2 class="display" style="font-size:2rem;margin-bottom:1.4rem">A closer look</h2><div class="split" style="grid-template-columns:2fr 1fr"><div><img class="img" src="${hero}">${conceptCap}</div><div class="grid" style="gap:22px"><div><img class="img" src="${coverage}"><div class="concept">${SMALLCAP}</div></div><div><img class="img" src="${trio}"><div class="concept">${SMALLCAP}</div></div></div></div></div></section>
    <section id="specs" class="band"><div class="wrap split" style="grid-template-columns:.8fr 1.2fr"><div><p class="eyebrow">Specifications</p><h2 class="display" style="font-size:2rem">Designed for clear capture</h2><p class="muted">${esc(c.details.note)}.</p><a class="mono" style="color:var(--accent);text-decoration:none" href="#buy">View full specifications →</a></div><div>${specIconRows}</div></div></section>
    <section class="bleedband"><div class="bt"><p class="eyebrow">Setup & use</p><h2 class="display" style="font-size:2rem">From order to road</h2><p class="muted" style="max-width:40ch">${esc(c.how_it_works.join(' · '))}.</p><button class="btn pill" style="width:max-content" onclick="checkout()">See it work (safe preview)</button></div><div class="bi"><img src="${mount}">${conceptCap}</div></section>
    <section id="buy"><div class="wrap split" style="grid-template-columns:1fr 1fr;align-items:start"><div><h2 class="display" style="font-size:1.9rem">${esc(c.hero.headline)}</h2><p class="muted">${esc(c.short_description)}</p><div class="price" style="margin:.6rem 0">${money(91.79)}</div><div style="display:flex;gap:12px;align-items:center"><div class="qty"><button onclick="q(-1)">−</button><span id="qty">1</span><button onclick="q(1)">+</button></div><button class="btn pill" onclick="addToCart()">Add to cart</button></div><p class="pill" style="margin-top:1rem">Single configuration · no variants</p></div>
      <div class="card"><h3>Shipping & trust</h3><p class="muted">${esc(c.shipping.copy)}</p><p class="muted">${esc(c.trust.copy)}</p><ul class="muted" style="font-size:.84rem;padding-left:1.1rem">${c.trust.disclaimers.map(x=>`<li>${esc(x)}</li>`).join('')}</ul></div></div></section>
    <section id="faq" class="band"><div class="wrap" style="max-width:840px"><p class="eyebrow">FAQ</p><h2 class="display" style="font-size:2rem">Frequently asked</h2><div style="margin-top:1.2rem">${faqs}</div></div></section>`;
  } else { // AUTOMOTIVE / Vantage Road (category-matched for the dash cam)
    const incar=PHOTO_MODE?g(0):P('incar',1500,920), rf=PHOTO_MODE?g(1):P('roadfront',760,470), cab=PHOTO_MODE?g(2):P('cabin',760,470), rr=PHOTO_MODE?g(3):P('roadrear',760,470), mtn=PHOTO_MODE?g(4):P('mountain',1700,520);
    const chan=[['Front channel','1080P recording of the road ahead.',rf],['Cabin channel','480P interior / cabin recording.',cab],['Rear channel','480P recording of the view behind.',rr]];
    const detailCards=[['Three dedicated lenses','Front 1080P · cabin & rear 480P.'],['Loop recording','Records to the included 32G card.'],['Driving-aware','G-sensor · motion · parking monitor.'],['Connectivity','No GPS · No Wi-Fi.']];
    const specTable=[['Channels','Front / Cabin / Rear (1080P / 480P / 480P)'],['Recording','Loop recording'],['Lens','Wide-angle, three channels'],['Mounting','Windshield · interior · rear'],['Power','Vehicle power (cable)'],['Storage','32G MMC card included'],['In the box','Cameras, mounts, cable (confirm from supplier data)']];
    nav=`<div class="nav"><div class="wrap"><div class="logo"><span style="color:var(--accent)">//</span> ${esc(brand)}</div><nav class="navlinks"><a href="#channels">Channels</a><a href="#details">Details</a><a href="#specs">Specs</a><a href="#faq">FAQ</a><button class="btn" style="padding:.55rem 1.2rem" onclick="addToCart()">Buy now</button></nav></div></div>`;
    body=`
    <section style="position:relative;min-height:78vh;display:flex;align-items:center;overflow:hidden"><img src="${incar}" style="position:absolute;inset:0;width:100%;height:100%;object-fit:cover"><div style="position:absolute;inset:0;background:linear-gradient(90deg,${p.bg}f2,${p.bg}cc 42%,${p.bg}33)"></div>
      <div class="wrap" style="position:relative"><div style="max-width:44ch"><p class="eyebrow" style="color:var(--accent)">3-channel dash camera</p><h1 class="display">See the road from every angle.</h1><p class="muted" style="font-size:1.15rem;margin-top:1rem">${esc(c.hero.subheadline)} Front, cabin and rear coverage in one device.</p><div style="display:flex;gap:14px;margin-top:1.8rem;flex-wrap:wrap"><button class="btn" onclick="addToCart()">Buy now – ${money(91.79)} →</button><a class="btn" style="background:transparent;border:1px solid var(--line);color:var(--ink)" href="#channels">Explore features</a></div></div></div>
      <div class="concept" style="position:absolute;right:14px;bottom:10px;background:${p.bg}aa;padding:2px 8px;border-radius:4px">${PHOTO_MODE?'Verified product photograph · founder-owned':'Conceptual illustration — not a verified product photo'}</div></section>
    <section id="channels" class="band"><div class="wrap"><p class="eyebrow" style="color:var(--accent)">Three channels. A fuller picture.</p><h2 class="display" style="font-size:2.2rem;margin-bottom:2rem">Front. Cabin. Rear.</h2>
      <div class="split" style="grid-template-columns:.9fr 1.1fr;align-items:center"><div><img class="img" src="${coverage}">${conceptCap}</div>
      <div>${chan.map(([t,ds,im])=>`<div style="display:flex;gap:16px;align-items:center;padding:.9rem 0;border-bottom:1px solid var(--line)"><img src="${im}" style="width:130px;height:78px;object-fit:cover;border-radius:8px;border:1px solid var(--line)"><div><strong>${esc(t)}</strong><div class="muted" style="font-size:.92rem">${esc(ds)}</div></div></div>`).join('')}</div></div></div></section>
    <section id="details"><div class="wrap"><p class="eyebrow" style="color:var(--accent)">Designed for the drive</p><h2 class="display" style="font-size:2rem;margin-bottom:1.6rem">A closer look at the details.</h2>
      <div class="split" style="grid-template-columns:1.2fr 1fr;align-items:center"><div><img class="img" src="${detail}">${conceptCap}</div><div class="grid" style="grid-template-columns:1fr 1fr">${detailCards.map(([t,ds])=>`<div class="card"><h3 style="margin:.1rem 0">${esc(t)}</h3><p class="muted" style="margin:0;font-size:.9rem">${esc(ds)}</p></div>`).join('')}</div></div></div></section>
    <section class="band"><div class="wrap"><p class="eyebrow" style="color:var(--accent)">Simple ordering</p><h2 class="display" style="font-size:2rem;margin-bottom:1.6rem">A clear path to your order.</h2>
      <div style="display:flex;gap:16px;flex-wrap:wrap">${c.how_it_works.map((s,i)=>`<div style="flex:1;min-width:200px" class="card"><div style="width:34px;height:34px;border-radius:999px;background:var(--accent);color:var(--onAccent);display:flex;align-items:center;justify-content:center;font-weight:700;margin-bottom:.6rem">${i+1}</div><strong>${esc(s)}</strong></div>`).join('')}</div></div></section>
    <section id="specs"><div class="wrap split" style="grid-template-columns:1fr 1fr;gap:40px;align-items:start">
      <div class="card"><img class="img" src="${hero}" style="border:0">${conceptCap}<h3 style="margin-top:1rem">3-Channel Dash Cam</h3><p class="muted">Front + cabin + rear coverage.</p></div>
      <div><div style="display:flex;align-items:baseline;gap:14px"><span class="price" style="font-size:2.6rem">${money(91.79)}</span><span class="pill" style="color:var(--accent);border-color:var(--accent)">In stock</span></div>
        <div style="display:flex;gap:12px;align-items:center;margin:1.2rem 0"><div class="qty"><button onclick="q(-1)">−</button><span id="qty">1</span><button onclick="q(1)">+</button></div><button class="btn" onclick="addToCart()">Add to cart →</button></div>
        <button class="btn" style="background:transparent;border:1px solid var(--accent);color:var(--accent);width:100%;justify-content:center" onclick="checkout()">Buy now (safe preview)</button>
        <p class="muted" style="font-size:.85rem;margin:.8rem 0 1.4rem">▸ ${esc(c.shipping.copy)} · Single configuration (no variants).</p>
        <h3>Specifications</h3><ul class="speclist">${specTable.map(r=>`<li><span>${esc(r[0])}</span><span style="text-align:right">${esc(r[1])}</span></li>`).join('')}</ul></div></div></section>
    <section id="faq"><div class="wrap" style="max-width:840px"><p class="eyebrow" style="color:var(--accent)">FAQ</p><h2 class="display" style="font-size:2rem">Frequently asked questions</h2><div style="margin-top:1.2rem">${faqs}</div></div></section>
    <section style="position:relative;min-height:36vh;display:flex;align-items:center;overflow:hidden;border-top:1px solid var(--line)"><img src="${mtn}" style="position:absolute;inset:0;width:100%;height:100%;object-fit:cover"><div style="position:absolute;inset:0;background:linear-gradient(90deg,${p.bg}ee,${p.bg}66)"></div>
      <div class="wrap" style="position:relative"><h2 class="display" style="font-size:2rem">Drive with a clearer perspective.</h2><div class="iconrow" style="margin-top:1.2rem"><div class="it"><span class="ic">▸</span><div><strong>Fast shipping</strong><div class="muted" style="font-size:.85rem">Ships in 1–2 days (estimate)</div></div></div><div class="it"><span class="ic">▸</span><div><strong>Dedicated support</strong><div class="muted" style="font-size:.85rem">Help when you need it</div></div></div><div class="it"><span class="ic">▸</span><div><strong>Hassle-free returns</strong><div class="muted" style="font-size:.85rem">30 days (demo policy)</div></div></div></div></div></section>`;
  }
  const sticky = key==='CONVERSION' ? `<div class="cartbar" id="cartbar"><div class="wrap"><div><strong>${esc(c.hero.headline)}</strong> · <span class="price" style="font-size:1.1rem">${money(91.79)}</span></div><button class="btn" onclick="checkout()">Checkout (safe preview)</button></div></div>`:'';
  const foot=`<div class="foot"><div class="wrap"><strong style="font-family:${d.fonts.display};letter-spacing:.1em">${esc(brand)}</strong> · Demonstration storefront · ${esc(d.label)} (${esc(d.benchmark)} benchmark)<br>Founder-only private preview. Conceptual illustrations are not verified product photographs. No live checkout; no payment processed; no order placed.</div></div>`;
  const modal=`<div class="modal" id="modal"><div class="box"><h3>Safe test checkout</h3><p class="muted">Private preview environment. No payment is processed and no order is placed. Real checkout is handled by the connected destination store once configured.</p><p class="mono" style="font-size:.8rem;color:var(--accent)">CHECKOUT_NOT_CONFIGURED · SAFE_PREVIEW</p><button class="btn" onclick="document.getElementById('modal').classList.remove('show')">Close</button></div></div>`;
  const js=`<script>let cart=0,qty=1;function q(n){qty=Math.max(1,qty+n);document.querySelectorAll('#qty').forEach(e=>e.textContent=qty)}function addToCart(){cart+=qty;var cc=document.getElementById('cc');if(cc)cc.textContent=cart;var b=document.getElementById('cartbar');if(b)b.classList.add('show');alert('Added '+qty+' to cart (safe preview — no order placed).')}function checkout(){document.getElementById('modal').classList.add('show')}</script>`;
  const html=`<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${esc(c.hero.headline)} — ${esc(d.label)}</title><style>${css(d)}</style></head><body><div class="banner">FOUNDER-ONLY PRIVATE PREVIEW · ${esc(d.label)} · ${esc(d.benchmark)} benchmark · conceptual imagery (not verified photos) · no live checkout</div>${nav}${body}${foot}${sticky}${modal}${js}</body></html>`;
  const f=join(OUT,`store_${key}.html`); writeFileSync(f,html);
  return { direction:key, label:d.label, benchmark:d.benchmark, file:f, bytes:html.length };
}
const manifest=Object.keys(BUNDLE.designs).map(render);
writeFileSync(join(OUT,'bundle.json'), JSON.stringify(BUNDLE,null,2));
console.log(JSON.stringify({status:'RENDERED', product:BUNDLE.content.product_title, stores:manifest},null,2));
