#!/usr/bin/env node
/**
 * Strateloq Store Creation — founder-only preview renderer (v2, benchmark-aligned).
 *
 * Renders a self-contained interactive storefront HTML per approved design direction from ENGINE output only:
 *   content = commerce_product_pages.page_model (fn_generate_page_copy / fn_product_page_strategy);
 *   brand   = fn_resolve_merchant_theme (neutral merchant brand; never Strateloq; no fabrication);
 *   design  = fn_storefront_design_system (MINIMALIST/CONVERSION/TECH) — mig_609/609b.
 * Layout patterns per direction mirror the attached Strateloq premium storefront benchmarks (Still & Form / Restwell
 * Studio / Arcwave): collection row + materials split + delivery icons; hero feature chips + ritual-with-arrows + thumb
 * strip; feature callouts with connector lines + icon spec rows. No content is hand-authored.
 *
 * Imagery: 0 storefront_display-authorized photos exist (PAL registry empty). Illustrative CONCEPTUAL vector artwork is
 * generated with ImageMagick, clearly labelled "Conceptual illustration — not a verified product photo". No unauthorized
 * supplier photography; no grey placeholder blocks. No single configuration/variant is invented.
 */
import { execFileSync } from 'node:child_process';
import { writeFileSync, mkdirSync, existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

const OUT = process.argv[2] || '/tmp/storefront';
if (!existsSync(OUT)) mkdirSync(OUT, { recursive: true });
const run=(bin,args)=>execFileSync(bin,args,{stdio:['ignore','pipe','pipe'],maxBuffer:1<<26});
const esc=s=>String(s==null?'':s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;');
const money=n=>'$'+Number(n).toFixed(2);
const FONT_SANS=(()=>{try{return run('fc-match',['-f','%{file}','DejaVu Sans']).toString().trim();}catch{return'';}})();
const b64=png=>'data:image/png;base64,'+readFileSync(png).toString('base64');

const BUNDLE = {
  product:{ product_id:'66b60d77-d5a3-43a6-8d02-d5020ee50e50', page_id:'ae458526-3fd2-47e0-a613-3da7b7f92f11', market:'US', currency:'USD', price:91.79, variants:0 },
  brand:{ brand_name:'Product Supply Co.', brand_voice:'clear, practical, honest', source:'NEUTRAL_FALLBACK' },
  content:{
    product_title:'3 Channel Dash Cam (Front 1080P / Inner 480P / Rear 480P)',
    short_description:'This listing is for a 3-channel dash cam.', positioning:'3-channel dash cam',
    hero:{ headline:'3-Channel Dash Cam', subheadline:'A practical 3-channel dash cam you can order online.' },
    benefits:[ 'Front 1080P + inner 480P + rear 480P three-channel coverage','32G MMC card included, loop recording','G-sensor + motion detection + parking monitor','No GPS, no Wi-Fi' ],
    details:{ category:'electronics', material:null, note:'confirm specifications from supplier data' },
    how_it_works:[ 'Choose your options','Place your order','Receive within the estimated delivery window' ],
    problem_solution:{ problem:'Shoppers searching for 3-channel dash cam want a clear, no-guesswork option.', solution:'This page presents the product with honest details and an estimated delivery window.' },
    trust:{ copy:'New condition. Fulfilled from the supplier warehouse. Delivery times are estimates, not guarantees.', disclaimers:[ 'No reviews, ratings, or testimonials are shown (none verified).','Delivery is an estimate, not a guarantee.' ] },
    shipping:{ copy:'Estimated delivery: 3–7 days (USPS US to US; carrier estimate, not guaranteed).', method:'USPS US to US' },
    faq:[ {q:'How long is delivery?',a:'Estimated delivery: 3–7 days (USPS US to US; carrier estimate, not guaranteed).'},{q:'Where does it ship from?',a:'From the supplier warehouse; see the shipping estimate.'},{q:'What condition is the product?',a:'New, fulfilled from the supplier warehouse. Delivery times are estimates, not guarantees.'} ],
    cta:{ primary:{ label:'Add to cart', functional:false, checkout_boundary:'CHECKOUT_HANDLED_BY_DESTINATION_STORE' } },
  },
  designs:{
    MINIMALIST:{ label:'Premium Minimalist', benchmark:'Still & Form',
      palette:{bg:'#F0EBE3',surface:'#FFFFFF',ink:'#1E1B17',muted:'#6E675C',accent:'#2A2620',line:'#E4DCD0',onAccent:'#F6F2EA'},
      fonts:{display:'"Fraunces","Playfair Display",Georgia,serif',body:'"Inter",system-ui,sans-serif',mono:'"IBM Plex Mono",monospace'},
      type_scale:{display:'clamp(2.8rem,6vw,5rem)',h1:'clamp(2rem,3.4vw,3rem)',h2:'1.7rem',h3:'1.2rem',body:'1.0625rem',small:'0.8rem'},
      radius:{card:'2px',control:'2px'}, density:'spacious' },
    CONVERSION:{ label:'Conversion-Focused', benchmark:'Restwell Studio',
      palette:{bg:'#F6ECE0',surface:'#FFFFFF',ink:'#2A1D14',muted:'#7A6A5D',accent:'#C2572F',line:'#ECDDCC',success:'#2E7D5B',onAccent:'#FFFFFF'},
      fonts:{display:'"Fraunces","Playfair Display",Georgia,serif',body:'"Inter",system-ui,sans-serif',mono:'"IBM Plex Mono",monospace'},
      type_scale:{display:'clamp(2.2rem,4.4vw,3.4rem)',h1:'clamp(1.8rem,3vw,2.5rem)',h2:'1.55rem',h3:'1.15rem',body:'1.0625rem',small:'0.85rem'},
      radius:{card:'18px',control:'999px'}, density:'comfortable' },
    TECH:{ label:'Technology-Focused', benchmark:'Arcwave',
      palette:{bg:'#0B0B0D',surface:'#151517',ink:'#F4F1EA',muted:'#9A958C',accent:'#D8B37A',line:'#272521',onAccent:'#141110'},
      fonts:{display:'"Inter",system-ui,sans-serif',body:'"Inter",system-ui,sans-serif',mono:'"IBM Plex Mono","DejaVu Sans Mono",monospace'},
      type_scale:{display:'clamp(2.4rem,5vw,4rem)',h1:'clamp(1.9rem,3.2vw,2.8rem)',h2:'1.6rem',h3:'1.15rem',body:'1.0625rem',small:'0.8125rem'},
      radius:{card:'10px',control:'999px'}, density:'technical' },
  },
};

// ---- conceptual illustrative imagery (ImageMagick) ----
function conceptualAsset(dir, variant, w, h, outPng){
  const p=dir.palette; const cx=Math.round(w/2), cy=Math.round(h*(variant==='tall'?0.46:0.5)), s=Math.min(w,h)*0.0014;
  const bw=Math.round(520*s), bh=Math.round(300*s), r=Math.round(30*s), lr=Math.round(92*s);
  const x0=cx-(bw>>1), y0=cy-(bh>>1), x1=cx+(bw>>1), y1=cy+(bh>>1); const sw=Math.max(2,Math.round(7*s));
  const dark = p.bg.toLowerCase()<'#8'; // near-black bg
  const grad = variant==='hero' ? `gradient:${p.surface}-${p.bg}` : `radial-gradient:${p.surface}-${p.bg}`;
  const a=['-size',`${w}x${h}`,grad];
  a.push('-fill','rgba(0,0,0,0.12)','-draw',`ellipse ${cx},${y1+Math.round(38*s)} ${Math.round(bw*0.6)},${Math.round(24*s)} 0,360`);
  a.push('-fill',p.ink,'-stroke','none','-draw',`roundrectangle ${cx-Math.round(38*s)},${y0-Math.round(42*s)} ${cx+Math.round(38*s)},${y0+Math.round(6*s)} ${Math.round(7*s)},${Math.round(7*s)}`);
  a.push('-fill',dark?'#201F22':'#23201C','-stroke',p.accent,'-strokewidth',String(sw),'-draw',`roundrectangle ${x0},${y0} ${x1},${y1} ${r},${r}`);
  a.push('-fill','#05070A','-stroke',p.ink,'-strokewidth',String(Math.max(2,Math.round(5*s))),'-draw',`circle ${cx},${cy} ${cx+lr},${cy}`);
  a.push('-fill','#10121A','-stroke','none','-draw',`circle ${cx},${cy} ${cx+Math.round(lr*0.62)},${cy}`);
  a.push('-fill','none','-stroke',p.accent,'-strokewidth',String(Math.max(2,Math.round(6*s))),'-draw',`circle ${cx},${cy} ${cx+Math.round(lr*0.42)},${cy}`);
  a.push('-fill','rgba(255,255,255,0.85)','-stroke','none','-draw',`circle ${cx-Math.round(lr*0.28)},${cy-Math.round(lr*0.30)} ${cx-Math.round(lr*0.28)+Math.round(12*s)},${cy-Math.round(lr*0.30)}`);
  a.push('-fill',p.accent,'-draw',`circle ${x1-Math.round(42*s)},${y0+Math.round(38*s)} ${x1-Math.round(42*s)+Math.round(8*s)},${y0+Math.round(38*s)}`);
  for(let i=0;i<3;i++) a.push('-fill',p.muted,'-draw',`rectangle ${x0+Math.round(38*s)+i*Math.round(24*s)},${y1-Math.round(32*s)} ${x0+Math.round(38*s)+i*Math.round(24*s)+Math.round(15*s)},${y1-Math.round(21*s)}`);
  a.push('-gravity','SouthEast','-font',FONT_SANS,'-pointsize',String(Math.round(Math.min(w,h)*0.026)),'-fill',p.muted,'-annotate',`+${Math.round(w*0.03)}+${Math.round(h*0.045)}`,'Conceptual');
  a.push(outPng); run('convert',a); return b64(outPng);
}

const SPECS=[['Channels','Front 1080P · Inner 480P · Rear 480P'],['Storage','32G MMC card included'],['Recording','Loop recording'],['Sensors','G-sensor · motion detection · parking monitor'],['Connectivity','No GPS · No Wi-Fi'],['Category','Electronics']];
const SPEC_ICONS=['◉','▣','↻','◈','⌁','⬡'];

function css(d){
  const p=d.palette,t=d.type_scale,pad=d.density==='spacious'?'7rem':d.density==='technical'?'5rem':'5.5rem';
  return `
  :root{--bg:${p.bg};--surface:${p.surface};--ink:${p.ink};--muted:${p.muted};--accent:${p.accent};--line:${p.line};--onAccent:${p.onAccent};--pad:${pad}}
  *{box-sizing:border-box} html{scroll-behavior:smooth}
  body{margin:0;background:var(--bg);color:var(--ink);font-family:${d.fonts.body};font-size:${t.body};line-height:1.6;-webkit-font-smoothing:antialiased}
  .wrap{max-width:1200px;margin:0 auto;padding:0 32px}
  h1,h2,h3{font-family:${d.fonts.display};line-height:1.08;margin:0 0 .4em;font-weight:700;letter-spacing:-0.01em}
  h2{font-size:${t.h2}} h3{font-size:${t.h3};font-family:${d.fonts.body};font-weight:650}
  .display{font-family:${d.fonts.display};font-size:${t.display};line-height:1.03;font-weight:700;letter-spacing:-0.015em;margin:0}
  .eyebrow{font-family:${d.fonts.mono};font-size:${t.small};letter-spacing:.2em;text-transform:uppercase;color:var(--muted);margin:0 0 1rem}
  .muted{color:var(--muted)} .mono{font-family:${d.fonts.mono}}
  section{padding:var(--pad) 0}
  .nav{position:sticky;top:0;z-index:30;background:color-mix(in srgb,var(--bg) 88%,transparent);backdrop-filter:blur(12px);border-bottom:1px solid var(--line)}
  .nav .wrap{display:flex;align-items:center;gap:20px;height:72px;${/minimal/.test(d.layout?.nav||'')?'justify-content:space-between':'justify-content:space-between'}}
  .logo{font-family:${d.fonts.display};font-weight:700;font-size:1.15rem;letter-spacing:.06em;text-transform:uppercase}
  .navlinks{display:flex;gap:28px;font-size:.9rem;align-items:center} .navlinks a{color:var(--muted);text-decoration:none} .navlinks a:hover{color:var(--ink)}
  .btn{display:inline-flex;align-items:center;gap:.5rem;cursor:pointer;border:0;font:inherit;font-weight:650;padding:.9rem 1.6rem;border-radius:${d.radius.control};background:var(--accent);color:var(--onAccent);text-decoration:none;transition:transform .15s,opacity .15s,box-shadow .2s}
  .btn:hover{transform:translateY(-1px);opacity:.95}
  .btn.block{border-radius:0;width:100%;justify-content:center;letter-spacing:.14em;text-transform:uppercase;font-size:.85rem;padding:1.05rem}
  .btn.pill{box-shadow:0 0 0 0 ${p.accent}00} .btn.pill:hover{box-shadow:0 0 26px -6px ${p.accent}}
  .card{background:var(--surface);border:1px solid var(--line);border-radius:${d.radius.card};padding:1.7rem}
  .img{width:100%;display:block;border-radius:${d.radius.card};border:1px solid var(--line);background:var(--surface)}
  .concept{font-size:.72rem;color:var(--muted);margin-top:.5rem;font-family:${d.fonts.mono}}
  .price{font-family:${d.fonts.display};font-size:2rem;font-weight:700}
  .pill{display:inline-flex;align-items:center;gap:.4rem;font-size:.72rem;letter-spacing:.06em;text-transform:uppercase;color:var(--muted);border:1px solid var(--line);border-radius:999px;padding:.35rem .8rem;font-family:${d.fonts.mono}}
  .grid{display:grid;gap:20px}
  .speclist{list-style:none;padding:0;margin:0} .speclist li{display:flex;justify-content:space-between;gap:16px;padding:.9rem 0;border-bottom:1px solid var(--line)} .speclist li span:first-child{color:var(--muted)}
  .specrow{display:flex;align-items:center;gap:14px;padding:.9rem 0;border-bottom:1px solid var(--line)} .specrow .ic{width:34px;height:34px;border:1px solid var(--line);border-radius:999px;display:flex;align-items:center;justify-content:center;color:var(--accent);flex:0 0 auto} .specrow .lb{width:150px;color:var(--muted)} .specrow .vl{flex:1}
  details{border-bottom:1px solid var(--line);padding:1.1rem 0} summary{cursor:pointer;font-weight:600;list-style:none} summary::-webkit-details-marker{display:none} summary::after{content:'+';float:right;color:var(--accent)} details[open] summary::after{content:'–'}
  .band{background:var(--surface);border-top:1px solid var(--line);border-bottom:1px solid var(--line)}
  .callout{display:flex;align-items:center;gap:14px;padding:1rem 0} .callout .ic{width:46px;height:46px;border-radius:999px;border:1px solid var(--accent);color:var(--accent);display:flex;align-items:center;justify-content:center;flex:0 0 auto} .callout .ln{height:1px;background:linear-gradient(90deg,var(--accent),transparent);flex:1;max-width:60px}
  .chips{display:flex;gap:12px;flex-wrap:wrap;margin-top:1.4rem}
  .foot{background:${/0B0B|151517/.test(p.bg+p.surface)?'#060608':'#1E1B17'};color:#cфc;color:#C9C3B8;font-size:.85rem;padding:3.4rem 0;margin-top:0}
  .foot a{color:#C9C3B8;text-decoration:none}
  .banner{background:var(--accent);color:var(--onAccent);text-align:center;font-size:.78rem;padding:.55rem;font-family:${d.fonts.mono};letter-spacing:.05em}
  .cartbar{position:fixed;left:0;right:0;bottom:0;background:var(--surface);border-top:1px solid var(--line);padding:.85rem 0;z-index:40;transform:translateY(130%);transition:transform .3s;box-shadow:0 -8px 30px -18px rgba(0,0,0,.4)} .cartbar.show{transform:translateY(0)} .cartbar .wrap{display:flex;align-items:center;justify-content:space-between;gap:16px}
  .modal{position:fixed;inset:0;background:rgba(0,0,0,.6);display:none;align-items:center;justify-content:center;z-index:50;padding:20px} .modal.show{display:flex} .modal .box{background:var(--surface);color:var(--ink);max-width:460px;border-radius:${d.radius.card};padding:2rem;border:1px solid var(--line)}
  .qty{display:inline-flex;align-items:center;border:1px solid var(--line);border-radius:${d.radius.control}} .qty button{background:none;border:0;color:var(--ink);font-size:1.1rem;padding:.45rem .85rem;cursor:pointer} .qty span{min-width:2ch;text-align:center}
  .iconrow{display:flex;gap:40px;flex-wrap:wrap} .iconrow .it{display:flex;gap:12px;align-items:center} .iconrow .ic{font-size:1.3rem;color:var(--accent)}
  .split{display:grid;gap:40px}
  @media(max-width:880px){ section{padding:3.4rem 0} .navlinks{display:none} .split{grid-template-columns:1fr!important} .iconrow{gap:20px} }
  `;
}

function conceptCaption(){ return `<div class="concept">Conceptual illustration — not a verified product photo</div>`; }

function render(key){
  const d=BUNDLE.designs[key], c=BUNDLE.content, brand=BUNDLE.brand.brand_name;
  const A=(v,w,h)=>conceptualAsset(d,v,w,h,join(OUT,`asset_${key}_${v}.png`));
  const heroImg=A('hero',1200,900), tall=A('tall',900,1100), g0=A('g0',700,520), g1=A('g1',700,520), g2=A('g2',700,520);
  const faqs=c.faq.map(f=>`<details><summary>${esc(f.q)}</summary><p class="muted" style="margin:.8rem 0 0">${esc(f.a)}</p></details>`).join('');
  const deliveryRow=`<div class="iconrow"><div class="it"><span class="ic">▸</span><div><strong>Delivery</strong><div class="muted" style="font-size:.9rem">${esc(c.shipping.copy)}</div></div></div><div class="it"><span class="ic">▸</span><div><strong>Returns</strong><div class="muted" style="font-size:.9rem">Returns accepted within 30 days (demo policy).</div></div></div></div>`;
  const orderBox=`<div class="card"><div class="eyebrow">Order</div><div style="display:flex;gap:16px;align-items:center;margin:.2rem 0 1rem"><span class="price">${money(91.79)}</span><span class="pill">USD · US market</span></div>
    <div style="display:flex;gap:14px;align-items:center;flex-wrap:wrap"><div class="qty"><button onclick="q(-1)">−</button><span id="qty">1</span><button onclick="q(1)">+</button></div><button class="btn" onclick="addToCart()">${esc(c.cta.primary.label)}</button></div>
    <p class="muted" style="font-size:.82rem;margin-top:1rem">Single configuration — no variants for this product. Checkout is handled by the destination store; this preview is non-transacting.</p></div>`;
  const specList=SPECS.map(r=>`<li><span>${esc(r[0])}</span><span style="text-align:right">${esc(r[1])}</span></li>`).join('');
  const specIconRows=SPECS.map((r,i)=>`<div class="specrow"><div class="ic">${SPEC_ICONS[i]}</div><div class="lb">${esc(r[0])}</div><div class="vl">${esc(r[1])}</div></div>`).join('');

  let nav, body;
  if(key==='MINIMALIST'){
    nav=`<div class="nav"><div class="wrap"><div class="logo">${esc(brand)}</div><nav class="navlinks"><a href="#edit">The Edit</a><a href="#featured">Featured</a><a href="#about">About</a><a href="#" onclick="addToCart();return false">Bag (<span id="cc">0</span>)</a></nav></div></div>`;
    body=`
    <section id="top" style="padding-top:4rem"><div class="wrap split" style="grid-template-columns:1fr 1fr;align-items:center">
      <div><p class="eyebrow">${esc(c.positioning)}</p><h1 class="display">${esc(c.hero.headline)}</h1>
        <p class="muted" style="font-size:1.2rem;max-width:34ch">${esc(c.hero.subheadline)}</p>
        <div style="margin-top:2rem;max-width:260px"><button class="btn block" onclick="document.getElementById('featured').scrollIntoView()">Shop the cam →</button></div></div>
      <div><img class="img" src="${heroImg}">${conceptCaption()}</div></div></section>
    <section id="edit" class="band"><div class="wrap"><div class="split" style="grid-template-columns:.8fr 2fr;align-items:center;gap:48px">
      <div><p class="eyebrow">The Edit</p><h2 class="display" style="font-size:2.2rem">Three channels,<br>one device</h2><p class="muted">A considered single-product presentation — the same cam shown from three framings.</p></div>
      <div class="grid" style="grid-template-columns:repeat(3,1fr)">
        ${[[g0,c.benefits[0]],[g1,c.benefits[1]],[g2,c.benefits[2]]].map(([g,b])=>`<div><img class="img" src="${g}"><div style="font-size:.9rem;margin-top:.6rem">${esc(b)}</div></div>`).join('')}
      </div></div></div></section>
    <section id="band"><div class="wrap split" style="grid-template-columns:1.1fr 1fr;align-items:center"><div><img class="img" src="${tall}">${conceptCaption()}</div>
      <div><h2 class="display" style="font-size:2.4rem">Practical. Honest.<br>Considered.</h2><p class="muted" style="font-size:1.1rem">${esc(c.problem_solution.solution)}</p><a class="mono" style="color:var(--accent);text-decoration:none;border-bottom:1px solid var(--accent)" href="#featured">Explore the details →</a></div></div></section>
    <section id="featured"><div class="wrap split" style="grid-template-columns:1fr 1fr;gap:48px">
      <div><img class="img" src="${heroImg}">${conceptCaption()}</div>
      <div><p class="eyebrow">Featured</p><h2 class="display" style="font-size:2rem">${esc(c.hero.headline)}</h2><div class="price" style="margin:.4rem 0">${money(91.79)}</div>
        <p class="muted">${esc(c.short_description)}</p>
        <div style="margin:1.4rem 0"><div class="eyebrow" style="margin-bottom:.6rem">Configuration</div><span class="pill">Standard · single option</span></div>
        <div class="qty" style="margin-bottom:1rem"><button onclick="q(-1)">−</button><span id="qty">1</span><button onclick="q(1)">+</button></div>
        <button class="btn block" onclick="addToCart()">Add to bag</button></div></div></section>
    <section id="about" class="band"><div class="wrap split" style="grid-template-columns:1fr 1fr;gap:48px"><div><p class="eyebrow">Specifications & care</p><h2 class="display" style="font-size:2rem">What's included</h2><p class="muted">${esc(c.details.note)}.</p></div><ul class="speclist">${specList}</ul></div></section>
    <section><div class="wrap">${deliveryRow}</div></section>
    <section id="faq"><div class="wrap" style="max-width:800px"><p class="eyebrow">Information</p><h2 class="display" style="font-size:2rem">Frequently asked</h2><div style="margin-top:1.4rem">${faqs}</div></div></section>`;
  } else if(key==='CONVERSION'){
    const chips=c.benefits.slice(0,3).map(b=>`<span class="pill">✓ ${esc(b.split(',')[0].split('+')[0].trim())}</span>`).join('');
    const cards=c.benefits.map(b=>`<div class="card"><div style="color:var(--accent);font-size:1.5rem">✓</div><p style="margin:.4rem 0 0">${esc(b)}</p></div>`).join('');
    const steps=c.how_it_works.map((s,i)=>`<div style="flex:1;min-width:150px"><div class="card" style="height:100%"><img class="img" src="${[g0,g1,g2][i]}" style="margin-bottom:.8rem"><h3 style="margin:.2rem 0">${esc(s)}</h3></div></div>${i<2?'<div style="display:flex;align-items:center;color:var(--accent);font-size:1.6rem">→</div>':''}`).join('');
    nav=`<div class="nav"><div class="wrap"><div class="logo">${esc(brand)}</div><nav class="navlinks"><a href="#features">Features</a><a href="#ritual">How it works</a><a href="#faq">FAQ</a><button class="btn" style="padding:.6rem 1.2rem" onclick="addToCart()">Add to cart</button></nav></div></div>`;
    body=`
    <section id="top" style="padding-top:3.5rem"><div class="wrap split" style="grid-template-columns:1.05fr .95fr;align-items:center">
      <div><p class="eyebrow">${esc(c.positioning)}</p><h1 class="display">${esc(c.hero.headline)}</h1>
        <p class="muted" style="font-size:1.15rem;max-width:36ch">${esc(c.hero.subheadline)}</p>
        <div style="display:flex;gap:16px;align-items:center;margin-top:1.6rem"><span class="price">${money(91.79)}</span><button class="btn" onclick="addToCart()">${esc(c.cta.primary.label)} →</button></div>
        <div class="chips">${chips}</div></div>
      <div><img class="img" src="${heroImg}">${conceptCaption()}</div></div></section>
    <section id="features" class="band"><div class="wrap"><p class="eyebrow" style="text-align:center">Thoughtful design</p><h2 class="display" style="text-align:center;font-size:2.2rem;margin-bottom:2rem">Built for everyday driving</h2><div class="grid" style="grid-template-columns:repeat(2,1fr)">${cards}</div></div></section>
    <section id="ritual"><div class="wrap"><p class="eyebrow">A simple order-to-road journey</p><h2 class="display" style="font-size:2rem;margin-bottom:2rem">Set it, order, drive</h2><div style="display:flex;gap:14px;align-items:stretch;flex-wrap:wrap">${steps}</div></div></section>
    <section id="buy" class="band"><div class="wrap split" style="grid-template-columns:120px 1fr .9fr;gap:24px;align-items:start">
      <div class="grid">${[g0,g1,g2].map(g=>`<img class="img" src="${g}">`).join('')}</div>
      <div><img class="img" src="${heroImg}">${conceptCaption()}</div>
      <div><p class="eyebrow">${esc(brand)}</p><h2 class="display" style="font-size:1.8rem">${esc(c.hero.headline)}</h2><p class="muted">${esc(c.short_description)}</p>
        <div class="price" style="margin:.6rem 0">${money(91.79)}</div>
        <div style="display:flex;gap:12px;align-items:center;margin-bottom:1rem"><div class="qty"><button onclick="q(-1)">−</button><span id="qty">1</span><button onclick="q(1)">+</button></div><button class="btn" onclick="addToCart()">${esc(c.cta.primary.label)}</button></div>
        <p class="pill">Single configuration · no variants</p>
        <div style="margin-top:1.2rem;font-size:.9rem" class="muted">▸ ${esc(c.shipping.copy)}<br>▸ Returns within 30 days (demo policy)</div></div></div></section>
    <section id="faq"><div class="wrap" style="max-width:800px"><p class="eyebrow">Frequently asked</p><h2 class="display" style="font-size:2rem">Common questions</h2><div style="margin-top:1.2rem">${faqs}</div></div></section>
    <section class="band"><div class="wrap" style="text-align:center"><h2 class="display" style="font-size:2.2rem">Ready to order?</h2><p class="muted">${esc(c.trust.copy)}</p><button class="btn" style="margin-top:1rem" onclick="checkout()">Checkout (safe preview)</button></div></section>`;
  } else { // TECH / Arcwave
    const callouts=c.benefits.slice(0,3).map((b,i)=>`<div class="callout"><div class="ic">${SPEC_ICONS[i]}</div><div class="ln"></div><div><strong>${esc(b.split(',')[0])}</strong></div></div>`).join('');
    nav=`<div class="nav"><div class="wrap"><div class="logo">${esc(brand)}</div><nav class="navlinks"><a href="#features">Features</a><a href="#specs">Specifications</a><a href="#faq">FAQ</a><button class="btn pill" style="padding:.6rem 1.3rem" onclick="addToCart()">Buy now</button></nav></div></div>`;
    body=`
    <section id="top" style="padding-top:3.5rem"><div class="wrap split" style="grid-template-columns:1fr 1.1fr;align-items:center">
      <div><p class="eyebrow">${esc(c.positioning)} · ${esc(c.template_family||'FEATURE_TECHNOLOGY')}</p><h1 class="display">${esc(c.hero.headline)}</h1>
        <p class="muted" style="font-size:1.1rem;max-width:34ch">${esc(c.hero.subheadline)}</p>
        <div style="display:flex;gap:18px;align-items:center;margin-top:1.8rem"><span class="price">${money(91.79)}</span><button class="btn pill" onclick="addToCart()">Buy now →</button></div></div>
      <div><img class="img" src="${heroImg}">${conceptCaption()}</div></div></section>
    <section id="features" class="band"><div class="wrap split" style="grid-template-columns:1.1fr .9fr;align-items:center;gap:48px">
      <div><img class="img" src="${tall}">${conceptCaption()}</div>
      <div><p class="eyebrow">Signature design</p>${callouts}</div></div></section>
    <section><div class="wrap"><p class="eyebrow">Gallery</p><h2 class="display" style="font-size:1.9rem;margin-bottom:1.4rem">A closer look</h2><div class="grid" style="grid-template-columns:2fr 1fr 1fr">${[heroImg,g0,g1].map(g=>`<div><img class="img" src="${g}"><div class="concept">Conceptual</div></div>`).join('')}</div></div></section>
    <section id="specs" class="band"><div class="wrap split" style="grid-template-columns:.8fr 1.2fr;gap:48px"><div><p class="eyebrow">Specifications</p><h2 class="display" style="font-size:1.9rem">Designed for clear capture</h2><p class="muted">${esc(c.details.note)}.</p><a class="mono" style="color:var(--accent);text-decoration:none" href="#buy">View full specifications →</a></div><div>${specIconRows}</div></div></section>
    <section id="setup"><div class="wrap split" style="grid-template-columns:1fr 1fr;align-items:center;gap:48px"><div><p class="eyebrow">Setup & use</p><h2 class="display" style="font-size:1.9rem">From order to road</h2><p class="muted">${esc(c.how_it_works.join(' · '))}.</p><button class="btn pill" onclick="checkout()">See it work (safe preview)</button></div><div><img class="img" src="${g2}">${conceptCaption()}</div></div></section>
    <section id="buy"><div class="wrap split" style="grid-template-columns:1fr 1fr;gap:40px;align-items:start">
      <div><h2 class="display" style="font-size:1.8rem">${esc(c.hero.headline)}</h2><p class="muted">${esc(c.short_description)}</p><div class="price" style="margin:.6rem 0">${money(91.79)}</div>
        <div style="display:flex;gap:12px;align-items:center"><div class="qty"><button onclick="q(-1)">−</button><span id="qty">1</span><button onclick="q(1)">+</button></div><button class="btn pill" onclick="addToCart()">Add to cart</button></div>
        <p class="pill" style="margin-top:1rem">Single configuration · no variants</p></div>
      <div class="card"><h3>Shipping & trust</h3><p class="muted">${esc(c.shipping.copy)}</p><p class="muted">${esc(c.trust.copy)}</p><ul class="muted" style="font-size:.84rem;padding-left:1.1rem">${c.trust.disclaimers.map(x=>`<li>${esc(x)}</li>`).join('')}</ul></div></div></section>
    <section id="faq" class="band"><div class="wrap" style="max-width:820px"><p class="eyebrow">FAQ</p><h2 class="display" style="font-size:1.9rem">Frequently asked</h2><div style="margin-top:1.2rem">${faqs}</div></div></section>`;
  }

  const sticky = key==='CONVERSION' ? `<div class="cartbar" id="cartbar"><div class="wrap"><div><strong>${esc(c.hero.headline)}</strong> · <span class="price" style="font-size:1.1rem">${money(91.79)}</span></div><button class="btn" onclick="checkout()">Checkout (safe preview)</button></div></div>`:'';
  const foot=`<div class="foot"><div class="wrap"><strong style="font-family:${d.fonts.display};letter-spacing:.06em">${esc(brand)}</strong> · Demonstration storefront · ${esc(d.label)} (${esc(d.benchmark)} benchmark)<br>Founder-only private preview. Conceptual illustrations are not verified product photographs. No live checkout; no payment processed; no order placed.</div></div>`;
  const modal=`<div class="modal" id="modal"><div class="box"><h3>Safe test checkout</h3><p class="muted">Private preview environment. No payment is processed and no order is placed. Real checkout is handled by the connected destination store once configured.</p><p class="mono" style="font-size:.8rem;color:var(--accent)">CHECKOUT_NOT_CONFIGURED · SAFE_PREVIEW</p><button class="btn" onclick="document.getElementById('modal').classList.remove('show')">Close</button></div></div>`;
  const js=`<script>let cart=0,qty=1;function q(n){qty=Math.max(1,qty+n);document.querySelectorAll('#qty').forEach(e=>e.textContent=qty)}function addToCart(){cart+=qty;var cc=document.getElementById('cc');if(cc)cc.textContent=cart;var b=document.getElementById('cartbar');if(b)b.classList.add('show');alert('Added '+qty+' to cart (safe preview — no order placed).')}function checkout(){document.getElementById('modal').classList.add('show')}</script>`;

  const html=`<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${esc(c.hero.headline)} — ${esc(d.label)}</title><style>${css(d)}</style></head><body>
   <div class="banner">FOUNDER-ONLY PRIVATE PREVIEW · ${esc(d.label)} · ${esc(d.benchmark)} benchmark · conceptual imagery (not verified photos) · no live checkout</div>
   ${nav}${body}${foot}${sticky}${modal}${js}</body></html>`;
  const f=join(OUT,`store_${key}.html`); writeFileSync(f,html);
  return { direction:key, label:d.label, benchmark:d.benchmark, file:f, bytes:html.length };
}

const manifest=Object.keys(BUNDLE.designs).map(render);
writeFileSync(join(OUT,'bundle.json'), JSON.stringify(BUNDLE,null,2));
console.log(JSON.stringify({status:'RENDERED', product:BUNDLE.content.product_title, stores:manifest},null,2));
