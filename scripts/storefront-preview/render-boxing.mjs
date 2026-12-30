#!/usr/bin/env node
/**
 * Strateloq Store Creation — Smart Music Boxing Machine (founder-only preview renderer).
 *
 * RIGHTS POSTURE (verified via fn_asset_use_eligibility, 2026-12-30):
 *   The supplied product shots are SUPPLIER marketing images (founder-uploaded; origin claimed CJdropshipping,
 *   supplier linkage UNVERIFIED — no CJ record on file). PAL class = SUPPLIER_PROVIDED → storefront_display,
 *   commercial_advertising, derivative_creation, ai_input, video_production are ALL blocked. They are shown here
 *   ONLY in a FOUNDER-ONLY PRIVATE EVALUATION preview, never published, clearly labelled, with baked-in marketing
 *   headline text cropped out (no supplier claims reproduced). They are NOT founder-owned photography.
 *   The diagram scenes are ORIGINAL conceptual illustration (Strateloq-authored) and are publication-safe.
 *   Publication/advertising require founder-owned product photography (CUSTOMER_OWNED → all PAL uses unlock),
 *   or a verified per-image supplier own-store licence recorded through PAL.
 *
 * Content is feature-accurate to the supplied images; NO prohibited supplier claims are reproduced
 * (no weight-loss / medical / child-safety / professional-performance claims).
 * Category adaptation: fitness & smart-exercise. Design systems mirror the existing premium benchmarks.
 */
import { writeFileSync, mkdirSync, existsSync, readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

const OUT = process.argv[2] || '/tmp/boxing-store';
const PHOTOS_DIR = process.argv[3] || join(OUT, 'photos');
const OWNED = process.argv[4] === 'owned'; // if founder later supplies OWNED photography, flip labelling + publication posture
if (!existsSync(OUT)) mkdirSync(OUT, { recursive: true });

const MIME={'.jpg':'image/jpeg','.jpeg':'image/jpeg','.png':'image/png','.webp':'image/webp'};
const PH = existsSync(PHOTOS_DIR) ? readdirSync(PHOTOS_DIR).filter(f=>MIME[f.slice(f.lastIndexOf('.')).toLowerCase()]).sort()
  .map(f=>'data:'+MIME[f.slice(f.lastIndexOf('.')).toLowerCase()]+';base64,'+readFileSync(join(PHOTOS_DIR,f)).toString('base64')) : [];
const HAS_PHOTOS = PH.length>0;
// photo index helpers (by staged filename order: 0_hero,1_led,2_bt,3_spec,4_install,5_square)
const PHOTO={hero:PH[0],led:PH[1],bt:PH[2],spec:PH[3],install:PH[4],square:PH[5]};
const esc=s=>String(s==null?'':s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;');

// ---- rights-accurate captions ----
const PHOTO_CAP = OWNED
  ? 'Founder-owned product photograph (rights confirmed)'
  : 'Supplier reference image · private evaluation only — not cleared for publication/advertising';
const SVG_CAP = 'Original conceptual illustration — not a product photograph';

// =====================================================================================
//  ORIGINAL SVG CONCEPTUAL SCENES (Strateloq-authored — publication-safe)
// =====================================================================================
const b64svg = s => 'data:image/svg+xml;base64,'+Buffer.from(s).toString('base64');

// the device: round disc, 6 target pads in a hex ring, central LED display
function deviceSVG(accent,accent2,discA,discB,glow=0.9){
  const cx=300,cy=300,R=190; // pad ring radius
  const pads=[90,150,210,270,330,30].map(a=>{const r=a*Math.PI/180;return [cx+R*Math.cos(r), cy-R*Math.sin(r)];});
  const pad=([x,y],i)=>`
    <g>
      <circle cx="${x}" cy="${y}" r="70" fill="none" stroke="url(#ring)" stroke-width="7" filter="url(#g)" opacity="${glow}"/>
      <circle cx="${x}" cy="${y}" r="58" fill="url(#pad)" stroke="#0b0f16" stroke-width="2"/>
      ${[0,72,144,216,288].map(d=>{const r=d*Math.PI/180;return `<rect x="${x-3}" y="${y-54}" width="6" height="20" rx="3" fill="#1b2430" transform="rotate(${d} ${x} ${y})"/>`;}).join('')}
      <circle cx="${x}" cy="${y}" r="13" fill="#10151d" stroke="#232e3c"/>
    </g>`;
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 600 600">
    <defs>
      <radialGradient id="disc" cx="42%" cy="34%" r="80%"><stop offset="0%" stop-color="${discA}"/><stop offset="100%" stop-color="${discB}"/></radialGradient>
      <radialGradient id="pad" cx="40%" cy="35%" r="75%"><stop offset="0%" stop-color="#2a3545"/><stop offset="100%" stop-color="#121923"/></radialGradient>
      <linearGradient id="ring" x1="0" y1="0" x2="1" y2="1"><stop offset="0%" stop-color="${accent2}"/><stop offset="100%" stop-color="${accent}"/></linearGradient>
      <filter id="g" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="5"/></filter>
    </defs>
    <circle cx="300" cy="300" r="288" fill="url(#disc)" stroke="#05080d" stroke-width="3"/>
    <circle cx="300" cy="300" r="270" fill="none" stroke="#ffffff" stroke-opacity="0.04" stroke-width="2"/>
    ${pads.map(pad).join('')}
    <g>
      <rect x="250" y="276" width="100" height="48" rx="10" fill="#0a0e14" stroke="#1d2735"/>
      <text x="300" y="309" font-family="monospace" font-size="26" fill="#ff4133" text-anchor="middle" letter-spacing="3" style="font-weight:700">P03</text>
      <circle cx="268" cy="340" r="9" fill="#141b24" stroke="#2a3645"/><circle cx="332" cy="340" r="9" fill="#141b24" stroke="#2a3645"/>
      <circle cx="300" cy="345" r="9" fill="#141b24" stroke="#2a3645"/>
    </g>
  </svg>`;
}

function scene(kind,accent,accent2,bgA,bgB){
  const dev=`<g transform="translate(300,300) scale(0.82) translate(-300,-300)">${deviceSVG(accent,accent2,'#1a2230','#0a0e15').replace(/<\/?svg[^>]*>/g,'')}</g>`;
  const note=(x,y,s)=>`<g fill="${accent2}" opacity="0.8" transform="translate(${x},${y}) scale(${s})"><path d="M4 2 L4 20 a6 6 0 1 1 -4 -5.5 L0 6 Z" stroke="${accent2}" stroke-width="1.5" fill="${accent2}"/></g>`;
  const W=kind.w||900,H=kind.h||760,name=kind.name;
  const wrap=inner=>`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${W} ${H}"><defs>
      <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0%" stop-color="${bgA}"/><stop offset="100%" stop-color="${bgB}"/></linearGradient>
      <radialGradient id="spot" cx="50%" cy="42%" r="60%"><stop offset="0%" stop-color="${accent}" stop-opacity="0.22"/><stop offset="100%" stop-color="${accent}" stop-opacity="0"/></radialGradient>
    </defs><rect width="${W}" height="${H}" fill="url(#bg)"/><rect width="${W}" height="${H}" fill="url(#spot)"/>${inner}</svg>`;
  const centeredDevice=(scale=1,ty=0)=>`<g transform="translate(${W/2},${H/2+ty}) scale(${scale}) translate(-300,-300)">${deviceSVG(accent,accent2,'#1a2230','#0a0e15').replace(/<\/?svg[^>]*>/g,'')}</g>`;

  if(name==='hero') return b64svg(wrap(`${centeredDevice(Math.min(W,H)/640,0)}${note(W-150,90,1.6)}${note(W-90,180,1.1)}${note(110,120,1.2)}`));
  if(name==='targets'){ // 6-target callout
    return b64svg(wrap(`${centeredDevice(Math.min(W,H)/680,0)}
      <g font-family="Inter,sans-serif" font-size="15" fill="#cfe6f7">
      ${[[150,120],[W-150,120],[W-150,H-120],[150,H-120],[W/2,70],[W/2,H-60]].slice(0,6).map((p,i)=>`<circle cx="${p[0]}" cy="${p[1]}" r="15" fill="none" stroke="${accent2}" stroke-width="2"/><text x="${p[0]}" y="${p[1]+5}" text-anchor="middle" fill="${accent2}">${i+1}</text>`).join('')}</g>`));
  }
  if(name==='rgb') return b64svg(wrap(`${centeredDevice(Math.min(W,H)/640,0)}
    ${[0,1,2].map(i=>`<circle cx="${W/2}" cy="${H/2}" r="${150+i*60}" fill="none" stroke="${accent2}" stroke-opacity="${0.18-i*0.05}" stroke-width="2"/>`).join('')}
    ${note(120,110,1.4)}${note(W-140,H-150,1.3)}`));
  if(name==='install'){
    return b64svg(wrap(`<rect x="0" y="0" width="${W}" height="${H}" fill="url(#bg)"/>
      ${centeredDevice(Math.min(W,H)/760,-10)}
      <g font-family="Inter,sans-serif" fill="#bcd6ea" font-size="16">
        <g transform="translate(${W*0.08},${H-150})"><rect width="150" height="58" rx="10" fill="#0e1620" stroke="${accent}"/><text x="18" y="25">No drilling</text><text x="18" y="46" fill="${accent2}">Velcro pads</text></g>
        <g transform="translate(${W*0.08},${H-80})"><rect width="150" height="58" rx="10" fill="#0e1620" stroke="${accent}"/><text x="18" y="25">Wall-safe</text><text x="18" y="46" fill="${accent2}">Adhesive mount</text></g>
      </g>`));
  }
  if(name==='app'){
    return b64svg(wrap(`${centeredDevice(Math.min(W,H)/780,-20)}
      <g transform="translate(${W-230},${H-300})"><rect width="150" height="280" rx="22" fill="#0b1118" stroke="#243244" stroke-width="2"/><rect x="14" y="40" width="122" height="200" rx="8" fill="#0f1925"/><circle cx="75" cy="130" r="42" fill="none" stroke="${accent2}" stroke-width="3"/><circle cx="75" cy="130" r="8" fill="${accent}"/><rect x="40" y="200" width="70" height="8" rx="4" fill="${accent}"/></g>
      ${[0,1,2].map(i=>`<path d="M ${W-250} ${H-170} q -${30+i*22} -${30+i*22} 0 -${60+i*44}" fill="none" stroke="${accent2}" stroke-opacity="${0.5-i*0.12}" stroke-width="3"/>`).join('')}`));
  }
  if(name==='height'){
    return b64svg(wrap(`${centeredDevice(Math.min(W,H)/720,0)}
      <g transform="translate(${W-90},60)" stroke="${accent2}" stroke-width="2" fill="${accent2}" font-family="Inter" font-size="13">
        <line x1="0" y1="0" x2="0" y2="${H-120}"/>${Array.from({length:9}).map((_,i)=>`<line x1="-8" y1="${i*((H-120)/8)}" x2="0" y2="${i*((H-120)/8)}"/>`).join('')}
        <path d="M-20 ${H*0.3} l-18 0 M-29 ${H*0.3-9} l9 9 l-9 9" fill="none"/><path d="M-20 ${H*0.6} l-18 0 M-29 ${H*0.6-9} l9 9 l-9 9" fill="none"/></g>`));
  }
  if(name==='modes'){ // LED close detail
    return b64svg(wrap(`<g transform="translate(${W/2},${H/2}) scale(${Math.min(W,H)/360})">
      <rect x="-120" y="-70" width="240" height="140" rx="20" fill="#0a0e14" stroke="#1d2735" stroke-width="2"/>
      <text x="0" y="12" font-family="monospace" font-size="56" fill="#ff4133" text-anchor="middle" letter-spacing="7" style="font-weight:700">P01</text>
      <g font-family="Inter" font-size="12" fill="#8fb4cf"><text x="-70" y="52" text-anchor="middle">Speed</text><text x="0" y="60" text-anchor="middle">In/Out</text><text x="70" y="52" text-anchor="middle">Mode</text></g>
      </g>${[0,1].map(i=>`<circle cx="${W/2}" cy="${H/2}" r="${200+i*70}" fill="none" stroke="${accent2}" stroke-opacity="${0.12-i*0.05}" stroke-width="2"/>`).join('')}`));
  }
  return b64svg(wrap(centeredDevice(1,0)));
}

// =====================================================================================
//  PRODUCT BUNDLE (feature-accurate; no prohibited claims)
// =====================================================================================
const PRICE_GBP = 14.22; // GB market-observed reference (Kalodata estimate) — NOT a founder-set retail price
const money = n => '£'+Number(n).toFixed(2);

const BUNDLE = {
  product:{ product_id:'3a3e39c8-9cbf-417a-b00e-3bb3827937a9', sibling_id:'bfdb199d-3d28-4eff-95e1-7e7d5356dcdc',
    market:'GB', currency:'GBP', price:PRICE_GBP, variants:0, identity_source:'KALODATA_TIKTOK_MARKET_OBSERVATION', supplier_linkage:'NONE_ON_FILE' },
  brand:{ brand_name:'Rhythm & Range' }, // neutral demo brand (not Strateloq)
  content:{
    product_title:'Smart Music Boxing Machine',
    short_description:'A wall-mounted, music-synced boxing trainer with six light-guided targets, Bluetooth audio and a no-drill mount.',
    positioning:'Six-target music boxing machine',
    hero:{ headline:'Box to the beat.', subheadline:'A wall-mounted smart boxing machine with six light-guided targets, Bluetooth music and a no-drill mount — a rhythm game the whole family can play.' },
    benefits:[
      'Six light-guided targets in a hexagonal ring',
      'Bluetooth audio with a built-in speaker — play your own music',
      'RGB light feedback that reacts as you hit',
      'LED display counts your hits · multiple modes · adjustable hit speed',
    ],
    features:[
      ['Six light-guided targets','Six target pads light up in sequence so you punch to the rhythm.'],
      ['Bluetooth + built-in speaker','Pair your phone and play any track; the machine lights react to your session.'],
      ['RGB light feedback','Dynamic lighting responds to each hit for a lively, game-like session.'],
      ['LED display & modes','An on-board display shows your hit count, mode and speed; switch modes and adjust hit speed.'],
      ['Height adjustable','Mounts at a height that suits adults and children alike.'],
      ['No-drill installation','Velcro pads and a strong adhesive mount — no holes, works on many wall types.'],
    ],
    modes:['Multiple on-board training modes','Adjustable hit speed','Hit-count tracking on the LED display'],
    install:{ methods:['Velcro pads','Strong adhesive mount'], surfaces:['Marble','Tile','Cement','Solid wood'], note:'No drilling required. Height adjustable.' },
    package:[ 'Smart Music Boxing Machine unit', 'Parent & child boxing gloves', 'No-drill mount (velcro pads + adhesive)', 'Power / charging cable' ],
    package_note:'Exact box contents to be confirmed from supplier data (no supplier package manifest is on file).',
    how_it_works:[ 'Mount it on the wall (no drilling) at your chosen height','Pair over Bluetooth and start your music','Follow the lit targets and punch to the beat' ],
    gloves:'Includes a parent pair and a child pair of boxing gloves, so two people can take turns.',
    problem_solution:{ problem:'Home fitness gear is often dull, bulky or hard to install.', solution:'This is a compact, wall-mounted, music-led boxing game that sets up without tools and suits all ages.' },
    trust:{ copy:'New condition. Fulfilled from the supplier warehouse. Delivery times are estimates, not guarantees.',
      disclaimers:[ 'No reviews, ratings or testimonials are shown (none are verified).','Delivery is an estimate, not a guarantee.','A fun activity product — no health, fitness-outcome or training-performance claims are made.' ] },
    shipping:{ copy:'Estimated delivery: 5–9 days (carrier estimate, not guaranteed).' },
    faq:[
      {q:'How does it install?',a:'No drilling required — it mounts with velcro pads and a strong adhesive mount, and the height is adjustable. Works on many wall types (marble, tile, cement, solid wood).'},
      {q:'How does the music work?',a:'It pairs over Bluetooth and has a built-in speaker, so you can play your own music while the lights react to your session.'},
      {q:'Is it for kids or adults?',a:'It is height-adjustable and includes both a parent pair and a child pair of gloves, so it suits all ages.'},
      {q:'What is in the box?',a:'The machine, parent and child boxing gloves, the no-drill mount (velcro + adhesive) and a power/charging cable. Exact contents to be confirmed from supplier data.'},
      {q:'How long is delivery?',a:'Estimated delivery is 5–9 days — a carrier estimate, not a guarantee.'},
    ],
    cta:{ primary:{ label:'Add to cart', checkout_boundary:'CHECKOUT_HANDLED_BY_DESTINATION_STORE' } },
    template_family:'FITNESS_SMART_EXERCISE',
  },
  designs:{
    MINIMALIST:{ label:'Premium Minimalist', benchmark:'Still & Form',
      palette:{bg:'#F3F1EC',surface:'#FFFFFF',ink:'#17181B',muted:'#6B6A66',accent:'#15181C',accent2:'#3C7DD9',line:'#E5E1D8',onAccent:'#F6F4EF'},
      fonts:{display:'"Fraunces","Playfair Display","Liberation Serif",Georgia,serif',body:'"Inter","Liberation Sans",system-ui,sans-serif',mono:'"IBM Plex Mono","DejaVu Sans Mono",monospace'},
      type_scale:{display:'clamp(2.9rem,6vw,5.4rem)',h2:'2rem',h3:'1.2rem',body:'1.0625rem',small:'0.78rem'}, radius:{card:'3px',control:'2px'}, density:'spacious',
      sceneBg:['#EDEAE3','#DED9CE'], sceneAccent:['#15181C','#3C7DD9'] },
    CONVERSION:{ label:'Conversion-Focused', benchmark:'Restwell Studio',
      palette:{bg:'#FFF6EE',surface:'#FFFFFF',ink:'#231A14',muted:'#7C6C5E',accent:'#E7602B',accent2:'#1E8FB0',line:'#F1E2D3',success:'#2E7D5B',onAccent:'#FFFFFF'},
      fonts:{display:'"Fraunces","Playfair Display","Liberation Serif",Georgia,serif',body:'"Inter","Liberation Sans",system-ui,sans-serif',mono:'"IBM Plex Mono","DejaVu Sans Mono",monospace'},
      type_scale:{display:'clamp(2.3rem,4.8vw,3.8rem)',h2:'1.8rem',h3:'1.15rem',body:'1.0625rem',small:'0.82rem'}, radius:{card:'20px',control:'999px'}, density:'comfortable',
      sceneBg:['#F7ECE0','#EBD9C7'], sceneAccent:['#E7602B','#1E8FB0'] },
    TECH:{ label:'Technology-Focused', benchmark:'Arcwave',
      palette:{bg:'#07090D',surface:'#10141B',ink:'#EAF2FB',muted:'#8EA0B4',accent:'#2E9BE0',accent2:'#5BD2F0',line:'#1C2531',onAccent:'#04121E'},
      fonts:{display:'"Inter","Liberation Sans",system-ui,sans-serif',body:'"Inter","Liberation Sans",system-ui,sans-serif',mono:'"IBM Plex Mono","DejaVu Sans Mono",monospace'},
      type_scale:{display:'clamp(2.6rem,5.4vw,4.6rem)',h2:'1.8rem',h3:'1.15rem',body:'1.0625rem',small:'0.8rem'}, radius:{card:'12px',control:'999px'}, density:'technical',
      sceneBg:['#0A0E15','#05080d'], sceneAccent:['#2E9BE0','#5BD2F0'] },
    FITNESS:{ label:'Fitness & Smart-Exercise (category)', benchmark:'Pulse Athletic', category:true,
      palette:{bg:'#0B0D12',surface:'#141822',ink:'#F2F5FA',muted:'#93A1B4',accent:'#E4253B',accent2:'#2FB6E6',line:'#20283440',onAccent:'#FFFFFF'},
      fonts:{display:'"Inter","Liberation Sans",system-ui,sans-serif',body:'"Inter","Liberation Sans",system-ui,sans-serif',mono:'"IBM Plex Mono","DejaVu Sans Mono",monospace'},
      type_scale:{display:'clamp(2.8rem,6vw,5rem)',h2:'2rem',h3:'1.15rem',body:'1.0625rem',small:'0.8rem'}, radius:{card:'14px',control:'6px'}, density:'technical',
      sceneBg:['#0E1119','#06080d'], sceneAccent:['#E4253B','#2FB6E6'] },
  },
};

// =====================================================================================
//  CSS (shared shell, proven from the benchmark renderer)
// =====================================================================================
function cssFor(d){ const p=d.palette,t=d.type_scale,pad=d.density==='spacious'?'7rem':d.density==='technical'?'5rem':'5.5rem';
  const darkFoot=/07090D|10141B|0B0D12|141822/.test(p.bg+p.surface);
  return `
  :root{--bg:${p.bg};--surface:${p.surface};--ink:${p.ink};--muted:${p.muted};--accent:${p.accent};--accent2:${p.accent2};--line:${p.line};--onAccent:${p.onAccent};--pad:${pad}}
  *{box-sizing:border-box} html{scroll-behavior:smooth}
  body{margin:0;background:var(--bg);color:var(--ink);font-family:${d.fonts.body};font-size:${t.body};line-height:1.6;-webkit-font-smoothing:antialiased}
  .wrap{max-width:1200px;margin:0 auto;padding:0 32px}
  h1,h2,h3{font-family:${d.fonts.display};line-height:1.05;margin:0 0 .4em;font-weight:700;letter-spacing:-0.015em}
  h2{font-size:${t.h2}} h3{font-size:${t.h3};font-family:${d.fonts.body};font-weight:650}
  .display{font-family:${d.fonts.display};font-size:${t.display};line-height:1.0;font-weight:800;letter-spacing:-0.02em;margin:0}
  .eyebrow{font-family:${d.fonts.mono};font-size:${t.small};letter-spacing:.22em;text-transform:uppercase;color:var(--muted);margin:0 0 1rem}
  .muted{color:var(--muted)} .mono{font-family:${d.fonts.mono}}
  section{padding:var(--pad) 0}
  .nav{position:sticky;top:0;z-index:30;background:color-mix(in srgb,var(--bg) 86%,transparent);backdrop-filter:blur(12px);border-bottom:1px solid var(--line)}
  .nav .wrap{display:flex;align-items:center;justify-content:space-between;gap:20px;height:72px}
  .logo{font-family:${d.fonts.display};font-weight:800;font-size:1.15rem;letter-spacing:.12em;text-transform:uppercase}
  .navlinks{display:flex;gap:28px;font-size:.9rem;align-items:center} .navlinks a{color:var(--muted);text-decoration:none} .navlinks a:hover{color:var(--ink)}
  .btn{display:inline-flex;align-items:center;gap:.5rem;cursor:pointer;border:0;font:inherit;font-weight:700;padding:.95rem 1.7rem;border-radius:${d.radius.control};background:var(--accent);color:var(--onAccent);text-decoration:none;transition:transform .15s,opacity .15s,box-shadow .2s}
  .btn:hover{transform:translateY(-1px);opacity:.96}
  .btn.block{border-radius:${d.radius.control==='999px'?'999px':'0'};width:100%;justify-content:center;letter-spacing:.12em;text-transform:uppercase;font-size:.82rem;padding:1.1rem}
  .btn.pill:hover{box-shadow:0 0 28px -6px var(--accent)}
  .btn.ghost{background:transparent;border:1px solid var(--line);color:var(--ink)}
  .card{background:var(--surface);border:1px solid var(--line);border-radius:${d.radius.card};padding:1.6rem}
  .img{width:100%;display:block;border-radius:${d.radius.card};border:1px solid var(--line);background:var(--surface)}
  .concept{font-size:.68rem;color:var(--muted);margin-top:.5rem;font-family:${d.fonts.mono};letter-spacing:.01em}
  .price{font-family:${d.fonts.display};font-size:2rem;font-weight:800}
  .pill{display:inline-flex;align-items:center;gap:.4rem;font-size:.72rem;letter-spacing:.05em;text-transform:uppercase;color:var(--muted);border:1px solid var(--line);border-radius:999px;padding:.35rem .8rem;font-family:${d.fonts.mono}}
  .grid{display:grid;gap:22px}
  .hero{display:grid;grid-template-columns:1fr 1fr;min-height:78vh}
  .hero .ht{display:flex;flex-direction:column;justify-content:center;padding:4rem max(3rem,calc((100vw - 1200px)/2 + 32px))}
  .hero .hi{position:relative;overflow:hidden} .hero .hi img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;border:0;border-radius:0} .hero .hi .concept{position:absolute;right:12px;bottom:10px;margin:0;background:color-mix(in srgb,var(--bg) 62%,transparent);padding:3px 9px;border-radius:5px}
  .speclist{list-style:none;padding:0;margin:0} .speclist li{display:flex;justify-content:space-between;gap:16px;padding:.9rem 0;border-bottom:1px solid var(--line)} .speclist li span:first-child{color:var(--muted)}
  details{border-bottom:1px solid var(--line);padding:1.1rem 0} summary{cursor:pointer;font-weight:650;list-style:none} summary::-webkit-details-marker{display:none} summary::after{content:'+';float:right;color:var(--accent2)} details[open] summary::after{content:'–'}
  .band{background:var(--surface);border-top:1px solid var(--line);border-bottom:1px solid var(--line)}
  .bleedband{display:grid;grid-template-columns:1fr 1fr;align-items:stretch;min-height:46vh;border-top:1px solid var(--line);border-bottom:1px solid var(--line)}
  .bleedband .bt{display:flex;flex-direction:column;justify-content:center;padding:3.5rem max(3rem,calc((100vw - 1200px)/2 + 32px))} .bleedband .bi{position:relative;overflow:hidden} .bleedband .bi img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;border:0;border-radius:0}
  .callout{display:flex;align-items:center;gap:14px;padding:1rem 0} .callout .ic{width:46px;height:46px;border-radius:999px;border:1px solid var(--accent2);color:var(--accent2);display:flex;align-items:center;justify-content:center;flex:0 0 auto} .callout .ln{height:1px;background:linear-gradient(90deg,var(--accent2),transparent);flex:1;max-width:70px}
  .chips{display:flex;gap:10px;flex-wrap:wrap;margin-top:1.5rem}
  .foot{background:${darkFoot?'#04060a':'#17140F'};color:#C9C3B8;font-size:.85rem;padding:3.4rem 0} .foot a{color:#C9C3B8}
  .banner{background:#1b1f27;color:#f4d35e;text-align:center;font-size:.72rem;padding:.6rem;font-family:${d.fonts.mono};letter-spacing:.03em;border-bottom:1px solid #0000}
  .cartbar{position:fixed;left:0;right:0;bottom:0;background:var(--surface);border-top:1px solid var(--line);padding:.85rem 0;z-index:40;transform:translateY(130%);transition:transform .3s;box-shadow:0 -8px 30px -18px rgba(0,0,0,.4)} .cartbar.show{transform:translateY(0)} .cartbar .wrap{display:flex;align-items:center;justify-content:space-between;gap:16px}
  .modal{position:fixed;inset:0;background:rgba(0,0,0,.6);display:none;align-items:center;justify-content:center;z-index:50;padding:20px} .modal.show{display:flex} .modal .box{background:var(--surface);color:var(--ink);max-width:460px;border-radius:${d.radius.card};padding:2rem;border:1px solid var(--line)}
  .qty{display:inline-flex;align-items:center;border:1px solid var(--line);border-radius:${d.radius.control}} .qty button{background:none;border:0;color:var(--ink);font-size:1.1rem;padding:.45rem .85rem;cursor:pointer} .qty span{min-width:2ch;text-align:center}
  .iconrow{display:flex;gap:40px;flex-wrap:wrap} .iconrow .it{display:flex;gap:12px;align-items:center} .iconrow .ic{font-size:1.3rem;color:var(--accent2)}
  .split{display:grid;gap:40px}
  .feat{display:grid;grid-template-columns:repeat(3,1fr);gap:18px}
  .feat .card{display:flex;flex-direction:column;gap:.5rem}
  .feat .fi{font-size:1.4rem;color:var(--accent2)}
  @media(max-width:900px){ section{padding:3.4rem 0} .navlinks{display:none} .split{grid-template-columns:1fr!important} .hero{grid-template-columns:1fr} .hero .hi{min-height:54vh} .bleedband{grid-template-columns:1fr} .bleedband .bi{min-height:40vh} .feat{grid-template-columns:1fr} .iconrow{gap:18px} }
  `;
}

// =====================================================================================
//  RENDER
// =====================================================================================
function render(key){
  const d=BUNDLE.designs[key], c=BUNDLE.content, brand=BUNDLE.brand.brand_name, p=d.palette;
  const [sa,sa2]=d.sceneAccent, [bgA,bgB]=d.sceneBg;
  const S=(name,w,h)=>scene({name,w,h},sa,sa2,bgA,bgB);
  // imagery: real device crops (founder-only eval) for product shots; original SVG for explanatory scenes
  const photoHero = HAS_PHOTOS?PHOTO.hero:S('hero',1300,1200);
  const photoLed  = HAS_PHOTOS?PHOTO.led:S('modes',760,900);
  const photoBt   = HAS_PHOTOS?PHOTO.bt:S('app',760,900);
  const photoSpec = HAS_PHOTOS?PHOTO.spec:S('hero',700,900);
  const photoInstall = HAS_PHOTOS?PHOTO.install:S('install',900,760);
  // original conceptual diagrams (always SVG, publication-safe)
  const dgTargets=S('targets',900,760), dgRgb=S('rgb',760,760), dgApp=S('app',900,760), dgHeight=S('height',760,900), dgInstall=S('install',900,760), dgModes=S('modes',900,620);

  const PCAP=`<div class="concept">${PHOTO_CAP}</div>`;
  const SCAP=`<div class="concept">${SVG_CAP}</div>`;
  const pcap = HAS_PHOTOS?PCAP:SCAP;

  const faqs=c.faq.map(f=>`<details><summary>${esc(f.q)}</summary><p class="muted" style="margin:.8rem 0 0">${esc(f.a)}</p></details>`).join('');
  const specTable=[['Targets','Six light-guided target pads'],['Audio','Bluetooth + built-in speaker'],['Lighting','RGB light feedback'],['Display','LED (hit count · mode · speed)'],['Modes','Multiple modes · adjustable hit speed'],['Mounting','Wall-mounted · no-drill · height adjustable'],['Includes','Parent & child boxing gloves'],['Category','Fitness & smart exercise']];
  const specList=specTable.map(r=>`<li><span>${esc(r[0])}</span><span style="text-align:right">${esc(r[1])}</span></li>`).join('');
  const FI=['◉','♪','✦','▦','↕','⊞'];
  const featCards=c.features.map((f,i)=>`<div class="card"><div class="fi">${FI[i%FI.length]}</div><h3 style="margin:.1rem 0">${esc(f[0])}</h3><p class="muted" style="margin:0;font-size:.93rem">${esc(f[1])}</p></div>`).join('');
  const pkg=c.package.map(x=>`<li><span>▸</span> ${esc(x)}</li>`).join('');
  const deliveryRow=`<div class="iconrow"><div class="it"><span class="ic">▸</span><div><strong>Delivery</strong><div class="muted" style="font-size:.9rem">${esc(c.shipping.copy)}</div></div></div><div class="it"><span class="ic">▸</span><div><strong>Returns</strong><div class="muted" style="font-size:.9rem">Returns accepted within 30 days (demo policy).</div></div></div><div class="it"><span class="ic">▸</span><div><strong>Includes gloves</strong><div class="muted" style="font-size:.9rem">Parent &amp; child pair</div></div></div></div>`;
  const priceNote=`<div class="muted" style="font-size:.72rem;margin-top:.4rem">Reference price — GB market-observed estimate, not a founder-set retail price.</div>`;

  let nav, body;
  if(key==='MINIMALIST'){
    nav=`<div class="nav"><div class="wrap"><div class="logo">${esc(brand)}</div><nav class="navlinks"><a href="#features">The Machine</a><a href="#design">Design</a><a href="#buy">Buy</a><a href="#" onclick="addToCart();return false">Bag (<span id="cc">0</span>)</a></nav></div></div>`;
    body=`
    <section class="hero" style="padding:0"><div class="ht"><p class="eyebrow">${esc(c.positioning)}</p><h1 class="display">${esc(c.hero.headline)}</h1><p class="muted" style="font-size:1.2rem;max-width:36ch;margin-top:1.1rem">${esc(c.hero.subheadline)}</p><div style="margin-top:2rem;max-width:300px"><button class="btn block" onclick="document.getElementById('buy').scrollIntoView()">Explore the machine →</button></div></div><div class="hi"><img src="${photoHero}">${pcap}</div></section>
    <section id="features" class="band"><div class="wrap"><div class="split" style="grid-template-columns:.8fr 2fr;align-items:center"><div><p class="eyebrow">Considered</p><h2 class="display" style="font-size:2.3rem">Six targets.<br>One rhythm.</h2><p class="muted">A single, well-made object for the home — music, light and movement in one wall-mounted piece.</p></div>
      <div class="feat">${featCards}</div></div></div></section>
    <section id="design"><div class="wrap split" style="grid-template-columns:1fr 1fr;align-items:center"><div><img class="img" src="${dgTargets}">${SCAP}</div><div><p class="eyebrow">The layout</p><h2 class="display" style="font-size:2.1rem">A hexagonal ring of light-guided targets</h2><p class="muted">Six pads light in sequence so you punch to the beat. An LED display keeps your count; modes and hit speed adjust to you.</p><div class="chips">${c.modes.map(m=>`<span class="pill">${esc(m)}</span>`).join('')}</div></div></div></section>
    <section class="bleedband"><div class="bi"><img src="${photoInstall}">${pcap}</div><div class="bt"><h2 class="display" style="font-size:2.4rem">No tools.<br>No holes.</h2><p class="muted" style="font-size:1.1rem;max-width:40ch">${esc(c.install.note)} Velcro pads and a strong adhesive mount hold it to marble, tile, cement or solid wood.</p></div></section>
    <section id="buy"><div class="wrap split" style="grid-template-columns:1fr 1fr"><div><img class="img" src="${photoSpec}">${pcap}</div>
      <div style="display:flex;flex-direction:column;justify-content:center"><p class="eyebrow">Featured</p><h2 class="display" style="font-size:2.1rem">${esc(c.content_title||'Smart Music Boxing Machine')}</h2><div class="price" style="margin:.4rem 0 .2rem">${money(BUNDLE.product.price)}</div>${priceNote}<p class="muted" style="margin-top:1rem">${esc(c.short_description)}</p>
        <div style="margin:1.3rem 0"><div class="eyebrow" style="margin-bottom:.5rem">Configuration</div><span class="pill">Star Black · single configuration</span><div class="muted" style="font-size:.8rem;margin-top:.5rem">This product has a single configuration — no variants on file.</div></div>
        <div class="qty" style="margin-bottom:1rem;width:max-content"><button onclick="q(-1)">−</button><span id="qty">1</span><button onclick="q(1)">+</button></div>
        <button class="btn block" onclick="addToCart()">Add to bag</button></div></div></section>
    <section class="band"><div class="wrap split" style="grid-template-columns:1fr 1fr"><div><p class="eyebrow">In the box</p><h2 class="display" style="font-size:2rem">What's included</h2><ul class="speclist" style="margin-top:.6rem">${pkg}</ul><p class="muted" style="font-size:.8rem;margin-top:.6rem">${esc(c.package_note)}</p></div><div><p class="eyebrow">Specifications</p><ul class="speclist">${specList}</ul></div></div></section>
    <section><div class="wrap">${deliveryRow}</div></section>
    <section id="faq"><div class="wrap" style="max-width:820px"><p class="eyebrow">Information</p><h2 class="display" style="font-size:2.1rem">Frequently asked</h2><div style="margin-top:1.4rem">${faqs}</div></div></section>`;
  } else if(key==='CONVERSION'){
    const chips=c.benefits.slice(0,3).map((b,i)=>`<span class="pill">${['♪','✦','◉'][i]} ${esc(b.split('—')[0].split(' in ')[0].split(' with ')[0].trim())}</span>`).join('');
    nav=`<div class="nav"><div class="wrap"><div class="logo">${esc(brand)}</div><nav class="navlinks"><a href="#features">Features</a><a href="#how">How it works</a><a href="#faq">FAQ</a><button class="btn" style="padding:.6rem 1.3rem" onclick="addToCart()">Add to cart</button></nav></div></div>`;
    body=`
    <section class="hero" style="padding:0"><div class="ht"><p class="eyebrow">${esc(c.positioning)}</p><h1 class="display">${esc(c.hero.headline)}</h1><p class="muted" style="font-size:1.15rem;max-width:38ch;margin-top:1rem">${esc(c.hero.subheadline)}</p><div style="display:flex;gap:16px;align-items:center;margin-top:1.8rem;flex-wrap:wrap"><span class="price">${money(BUNDLE.product.price)}</span><button class="btn" onclick="addToCart()">${esc(c.cta.primary.label)} →</button></div>${priceNote}<div class="chips">${chips}</div></div><div class="hi"><img src="${photoHero}">${pcap}</div></section>
    <section id="features" class="band"><div class="wrap"><p class="eyebrow" style="text-align:center">Why families love it</p><h2 class="display" style="text-align:center;font-size:2.3rem;margin-bottom:2rem">Fun on the wall in minutes</h2><div class="feat">${featCards}</div></div></section>
    <section id="how"><div class="wrap"><p class="eyebrow">Three simple steps</p><h2 class="display" style="font-size:2.1rem;margin-bottom:2rem">Mount · pair · play</h2>
      <div style="display:flex;gap:14px;align-items:stretch;flex-wrap:wrap">${c.how_it_works.map((s,i)=>`<div style="flex:1;min-width:190px"><div class="card" style="height:100%"><img class="img" src="${[dgInstall,dgApp,dgTargets][i]}" style="height:160px;object-fit:cover;margin-bottom:.8rem">${SCAP}<h3 style="margin:.4rem 0 0">${i+1}. ${esc(s)}</h3></div></div>${i<2?'<div style="display:flex;align-items:center;color:var(--accent2);font-size:1.7rem">→</div>':''}`).join('')}</div></div></section>
    <section class="bleedband"><div class="bi"><img src="${photoBt}">${pcap}</div><div class="bt"><p class="eyebrow">Your music, your session</p><h2 class="display" style="font-size:2.2rem">Bluetooth + built-in speaker</h2><p class="muted" style="font-size:1.05rem;max-width:40ch">Pair your phone, pick a track and the lights react as you hit. ${esc(c.gloves)}</p></div></section>
    <section id="buy" class="band"><div class="wrap split" style="grid-template-columns:110px 1fr .9fr;gap:24px;align-items:start"><div class="grid" style="gap:12px">${[photoSpec,dgTargets,photoLed,dgInstall].map((g,i)=>`<img class="img" src="${g}" style="height:80px;object-fit:cover;${i===0?'outline:2px solid var(--accent)':''}">`).join('')}</div>
      <div><img class="img" src="${photoHero}">${pcap}</div>
      <div style="display:flex;flex-direction:column;justify-content:center"><p class="eyebrow">${esc(brand)}</p><h2 class="display" style="font-size:1.9rem">Smart Music Boxing Machine</h2><p class="muted">${esc(c.short_description)}</p><div class="price" style="margin:.6rem 0 .1rem">${money(BUNDLE.product.price)}</div>${priceNote}
        <div style="display:flex;gap:12px;align-items:center;margin:1rem 0"><div class="qty"><button onclick="q(-1)">−</button><span id="qty">1</span><button onclick="q(1)">+</button></div><button class="btn" onclick="addToCart()">${esc(c.cta.primary.label)}</button></div>
        <span class="pill">Single configuration · no variants</span>
        <div style="margin-top:1.1rem;font-size:.9rem" class="muted">▸ ${esc(c.shipping.copy)}<br>▸ Returns within 30 days (demo policy)<br>▸ Includes parent &amp; child gloves</div></div></div></section>
    <section id="faq"><div class="wrap" style="max-width:820px"><p class="eyebrow">Frequently asked</p><h2 class="display" style="font-size:2.1rem">Common questions</h2><div style="margin-top:1.2rem">${faqs}</div></div></section>
    <section class="band"><div class="wrap" style="text-align:center"><h2 class="display" style="font-size:2.3rem">Ready to play?</h2><p class="muted" style="max-width:52ch;margin:.6rem auto">${esc(c.trust.copy)}</p><button class="btn" style="margin-top:1rem" onclick="checkout()">Checkout (safe preview)</button></div></section>`;
  } else if(key==='TECH'){
    const callouts=c.benefits.slice(0,4).map((b,i)=>`<div class="callout"><div class="ic">${FI[i]}</div><div class="ln"></div><div><strong>${esc(b.split('—')[0].trim())}</strong></div></div>`).join('');
    nav=`<div class="nav"><div class="wrap"><div class="logo">${esc(brand)}</div><nav class="navlinks"><a href="#features">Features</a><a href="#specs">Specs</a><a href="#faq">FAQ</a><button class="btn pill" style="padding:.6rem 1.4rem" onclick="addToCart()">Buy now</button></nav></div></div>`;
    body=`
    <section class="hero" style="padding:0"><div class="ht"><p class="eyebrow">${esc(c.positioning)} · ${esc(c.template_family)}</p><h1 class="display">${esc(c.hero.headline)}</h1><p class="muted" style="font-size:1.1rem;max-width:36ch;margin-top:1rem">${esc(c.hero.subheadline)}</p><div style="display:flex;gap:18px;align-items:center;margin-top:1.9rem;flex-wrap:wrap"><span class="price">${money(BUNDLE.product.price)}</span><button class="btn pill" onclick="addToCart()">Buy now →</button></div>${priceNote}</div><div class="hi"><img src="${photoHero}">${pcap}</div></section>
    <section id="features" class="band"><div class="wrap split" style="grid-template-columns:1.1fr .9fr;align-items:center"><div><img class="img" src="${photoLed}">${pcap}</div><div><p class="eyebrow">Signature features</p>${callouts}</div></div></section>
    <section><div class="wrap"><p class="eyebrow">A closer look</p><h2 class="display" style="font-size:2rem;margin-bottom:1.4rem">Light-guided. Music-synced.</h2><div class="split" style="grid-template-columns:2fr 1fr"><div><img class="img" src="${dgRgb}">${SCAP}</div><div class="grid" style="gap:22px"><div><img class="img" src="${dgTargets}">${SCAP}</div><div><img class="img" src="${photoBt}">${pcap}</div></div></div></div></section>
    <section id="specs" class="band"><div class="wrap split" style="grid-template-columns:.8fr 1.2fr"><div><p class="eyebrow">Specifications</p><h2 class="display" style="font-size:2rem">Engineered for the beat</h2><p class="muted">${esc(c.install.note)}</p><a class="mono" style="color:var(--accent2);text-decoration:none" href="#buy">View full specifications →</a></div><div><ul class="speclist">${specList}</ul></div></div></section>
    <section class="bleedband"><div class="bt"><p class="eyebrow">Setup &amp; use</p><h2 class="display" style="font-size:2rem">From wall to workout</h2><p class="muted" style="max-width:42ch">${esc(c.how_it_works.join(' · '))}.</p><button class="btn pill" style="width:max-content" onclick="checkout()">See it work (safe preview)</button></div><div class="bi"><img src="${dgInstall}">${SCAP}</div></section>
    <section id="buy"><div class="wrap split" style="grid-template-columns:1fr 1fr;align-items:start"><div><h2 class="display" style="font-size:1.9rem">Smart Music Boxing Machine</h2><p class="muted">${esc(c.short_description)}</p><div class="price" style="margin:.6rem 0 .1rem">${money(BUNDLE.product.price)}</div>${priceNote}<div style="display:flex;gap:12px;align-items:center;margin-top:1rem"><div class="qty"><button onclick="q(-1)">−</button><span id="qty">1</span><button onclick="q(1)">+</button></div><button class="btn pill" onclick="addToCart()">Add to cart</button></div><p class="pill" style="margin-top:1rem">Single configuration · no variants</p></div>
      <div class="card"><h3>Shipping &amp; trust</h3><p class="muted">${esc(c.shipping.copy)}</p><p class="muted">${esc(c.trust.copy)}</p><ul class="muted" style="font-size:.84rem;padding-left:1.1rem">${c.trust.disclaimers.map(x=>`<li>${esc(x)}</li>`).join('')}</ul></div></div></section>
    <section id="faq" class="band"><div class="wrap" style="max-width:840px"><p class="eyebrow">FAQ</p><h2 class="display" style="font-size:2rem">Frequently asked</h2><div style="margin-top:1.2rem">${faqs}</div></div></section>`;
  } else { // FITNESS (category benchmark — cinematic athletic)
    nav=`<div class="nav"><div class="wrap"><div class="logo"><span style="color:var(--accent)">▸</span> ${esc(brand)}</div><nav class="navlinks"><a href="#features">Features</a><a href="#how">How</a><a href="#specs">Specs</a><a href="#faq">FAQ</a><button class="btn" style="padding:.55rem 1.2rem" onclick="addToCart()">Buy now</button></nav></div></div>`;
    body=`
    <section style="position:relative;min-height:80vh;display:flex;align-items:center;overflow:hidden"><img src="${photoHero}" style="position:absolute;inset:0;width:100%;height:100%;object-fit:cover"><div style="position:absolute;inset:0;background:linear-gradient(90deg,${p.bg}f5,${p.bg}cc 44%,${p.bg}22)"></div>
      <div class="wrap" style="position:relative"><div style="max-width:46ch"><p class="eyebrow" style="color:var(--accent)">Six-target music boxing</p><h1 class="display">${esc(c.hero.headline)}</h1><p class="muted" style="font-size:1.15rem;margin-top:1rem">${esc(c.hero.subheadline)}</p><div style="display:flex;gap:14px;margin-top:1.8rem;flex-wrap:wrap"><button class="btn" onclick="addToCart()">Buy now – ${money(BUNDLE.product.price)} →</button><a class="btn ghost" href="#features">Explore features</a></div>${priceNote}</div></div>
      <div class="concept" style="position:absolute;right:14px;bottom:10px;background:${p.bg}aa;padding:3px 9px;border-radius:5px">${PHOTO_CAP}</div></section>
    <section id="features" class="band"><div class="wrap"><p class="eyebrow" style="color:var(--accent)">Everything in one disc</p><h2 class="display" style="font-size:2.2rem;margin-bottom:2rem">Built to move to.</h2><div class="feat">${featCards}</div></div></section>
    <section id="how"><div class="wrap"><p class="eyebrow" style="color:var(--accent)">The layout</p><h2 class="display" style="font-size:2rem;margin-bottom:1.6rem">Six light-guided targets.</h2>
      <div class="split" style="grid-template-columns:1.1fr .9fr;align-items:center"><div><img class="img" src="${dgTargets}">${SCAP}</div>
      <div>${c.features.slice(0,4).map((f,i)=>`<div style="display:flex;gap:16px;align-items:flex-start;padding:.9rem 0;border-bottom:1px solid var(--line)"><div style="width:34px;height:34px;border-radius:999px;background:var(--accent);color:#fff;display:flex;align-items:center;justify-content:center;font-weight:800;flex:0 0 auto">${i+1}</div><div><strong>${esc(f[0])}</strong><div class="muted" style="font-size:.92rem">${esc(f[1])}</div></div></div>`).join('')}</div></div></div></section>
    <section class="bleedband"><div class="bi"><img src="${photoInstall}">${pcap}</div><div class="bt"><p class="eyebrow" style="color:var(--accent)">No drilling</p><h2 class="display" style="font-size:2.1rem">Up in minutes, holds on anything.</h2><p class="muted" style="max-width:42ch">${esc(c.install.note)} Works on ${c.install.surfaces.join(', ').toLowerCase()}.</p><div class="chips">${c.install.surfaces.map(s=>`<span class="pill">${esc(s)}</span>`).join('')}</div></div></section>
    <section id="specs"><div class="wrap split" style="grid-template-columns:1fr 1fr;gap:40px;align-items:start">
      <div class="card"><img class="img" src="${photoSpec}" style="border:0">${pcap}<h3 style="margin-top:1rem">Smart Music Boxing Machine</h3><p class="muted">Six targets · Bluetooth · RGB light feedback.</p></div>
      <div><div style="display:flex;align-items:baseline;gap:14px"><span class="price" style="font-size:2.6rem">${money(BUNDLE.product.price)}</span><span class="pill" style="color:var(--accent2);border-color:var(--accent2)">Wall-mounted · all ages</span></div>${priceNote}
        <div style="display:flex;gap:12px;align-items:center;margin:1.2rem 0"><div class="qty"><button onclick="q(-1)">−</button><span id="qty">1</span><button onclick="q(1)">+</button></div><button class="btn" onclick="addToCart()">Add to cart →</button></div>
        <button class="btn ghost" style="width:100%;justify-content:center;border-color:var(--accent)" onclick="checkout()">Buy now (safe preview)</button>
        <p class="muted" style="font-size:.85rem;margin:.8rem 0 1.2rem">▸ ${esc(c.shipping.copy)} · Single configuration (no variants).</p>
        <h3>Specifications</h3><ul class="speclist">${specList}</ul>
        <h3 style="margin-top:1.2rem">In the box</h3><ul class="speclist">${pkg}</ul><p class="muted" style="font-size:.78rem">${esc(c.package_note)}</p></div></div></section>
    <section id="faq" class="band"><div class="wrap" style="max-width:840px"><p class="eyebrow" style="color:var(--accent)">FAQ</p><h2 class="display" style="font-size:2rem">Frequently asked questions</h2><div style="margin-top:1.2rem">${faqs}</div></div></section>`;
  }

  const sticky = key==='CONVERSION' ? `<div class="cartbar" id="cartbar"><div class="wrap"><div><strong>Smart Music Boxing Machine</strong> · <span class="price" style="font-size:1.1rem">${money(BUNDLE.product.price)}</span></div><button class="btn" onclick="checkout()">Checkout (safe preview)</button></div></div>`:'';
  const imgNote = HAS_PHOTOS
    ? 'Product shots are SUPPLIER reference images shown for private evaluation only — not cleared for publication or advertising. Diagrams are original conceptual illustration.'
    : 'All imagery is original conceptual illustration — not verified product photographs.';
  const foot=`<div class="foot"><div class="wrap"><strong style="font-family:${d.fonts.display};letter-spacing:.1em">${esc(brand)}</strong> · Demonstration storefront · ${esc(d.label)} (${esc(d.benchmark)} benchmark)<br>Founder-only private preview. ${imgNote} No live checkout; no payment processed; no order placed. Price is a GB market-observed estimate, not a founder-set retail price.</div></div>`;
  const modal=`<div class="modal" id="modal"><div class="box"><h3>Safe test checkout</h3><p class="muted">Private preview environment. No payment is processed and no order is placed. Real checkout is handled by the connected destination store once configured.</p><p class="mono" style="font-size:.8rem;color:var(--accent2)">CHECKOUT_NOT_CONFIGURED · SAFE_PREVIEW</p><button class="btn" onclick="document.getElementById('modal').classList.remove('show')">Close</button></div></div>`;
  const js=`<script>let cart=0,qty=1;function q(n){qty=Math.max(1,qty+n);document.querySelectorAll('#qty').forEach(e=>e.textContent=qty)}function addToCart(){cart+=qty;var cc=document.getElementById('cc');if(cc)cc.textContent=cart;var b=document.getElementById('cartbar');if(b)b.classList.add('show');alert('Added '+qty+' to cart (safe preview — no order placed).')}function checkout(){document.getElementById('modal').classList.add('show')}</script>`;
  const bannerImg = HAS_PHOTOS ? 'product shots: SUPPLIER reference (eval only, not publication-cleared)' : 'imagery: original conceptual illustration';
  const html=`<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Smart Music Boxing Machine — ${esc(d.label)}</title><style>${cssFor(d)}</style></head><body><div class="banner">FOUNDER-ONLY PRIVATE PREVIEW · ${esc(d.label)} · ${esc(d.benchmark)} benchmark · ${bannerImg} · no live checkout</div>${nav}${body}${foot}${sticky}${modal}${js}</body></html>`;
  const f=join(OUT,`store_${key}.html`); writeFileSync(f,html);
  return { direction:key, label:d.label, benchmark:d.benchmark, file:f, bytes:html.length };
}

const manifest=Object.keys(BUNDLE.designs).map(render);
writeFileSync(join(OUT,'bundle.json'), JSON.stringify(BUNDLE,null,2));
console.log(JSON.stringify({status:'RENDERED', product:BUNDLE.content.product_title, photos:HAS_PHOTOS?PH.length:0, owned_mode:OWNED, stores:manifest},null,2));
