// Premium storefront renderer v2 — THREE MATERIALLY DIFFERENT designs: distinct typography, colour systems AND
// section compositions (not recolouring one layout). Original designs inspired by the recovered benchmark
// DIRECTIONS; no benchmark brand/asset/claim copied. Consumes the real product page_model + merchant_theme.
// Responsive. Claim-safe: no fabricated reviews/ratings/testimonials; honest "no verified reviews" state;
// checkout is a styled-but-disabled test state. Images are themed placeholders (supplier CDN blocked in sandbox;
// real photos load in a browser). No spend; local render only.
import { createRequire } from 'module';
const require = createRequire('/home/user/global-intelligence-pulse/');
const { chromium } = require('playwright');
import { writeFileSync, readFileSync } from 'fs';
const M = JSON.parse(readFileSync('/tmp/claude-0/s/077315867260/scratchpad/dashcam_model.json','utf8'));
const e = s => String(s==null?'':s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');
const PH=(g,l)=>`<div class="ph" style="background:${g}"><span>${e(l)}</span></div>`;
function stats(m){const t=(m.product_title+' '+(m.benefits||[]).join(' ')).toLowerCase();const o=[];
  if(/1080p/.test(t))o.push(['1080P','Front resolution']); if(/480p/.test(t))o.push(['480P','Cabin & rear']);
  if(/32 ?g/.test(t))o.push(['32G','Card included']); if(/parking/.test(t))o.push(['24/7','Parking monitor']); return o;}

// ---- section builders ----
const S={};
S.heroTech=(m,T)=>`<section class="wrap hero">
 <div><span class="eyebrow">${e(m.market||'US')} • New arrival</span><h1>${e(m.hero?.headline||m.product_title)}</h1>
 <p class="sub">${e(m.hero?.subheadline||'')}</p>
 <div class="pricewrap">${m.price?.selling_price?`<span class="price">${e(m.price.currency)} ${e(m.price.selling_price)}</span><span class="save">Intro price</span>`:''}</div>
 <div class="ctarow"><button class="btn primary">Add to cart</button><button class="btn ghost">▶ Watch overview</button></div>
 <div class="specstrip">${stats(m).map(([a,b])=>`<div class="s"><b>${e(a)}</b><span>${e(b)}</span></div>`).join('')}</div></div>
 <div>${PH(T.heroGrad,'Product hero image')}</div></section>`;
S.heroSplit=(m,T)=>`<section class="wrap hero editorial-hero">
 <div><span class="eyebrow">Considered • Honest • Practical</span><h1>${e(m.hero?.headline||m.product_title)}</h1>
 <p class="sub">${e(m.hero?.subheadline||'')}</p>
 <div class="ctarow"><button class="btn primary">Shop the product</button><button class="btn ghost">Learn more</button></div>
 <div class="trusticons">${['Honest estimates','Returns window','Supplier-fulfilled'].map(x=>`<span>◦ ${e(x)}</span>`).join('')}</div></div>
 <div>${PH(T.heroGrad,'Product hero image')}</div></section>`;
S.heroLifestyle=(m,T)=>`<section class="wrap hero">
 <div class="thumbcol">${Array.from({length:4}).map((_,i)=>PH(T.cardGrad,'img '+(i+1))).join('')}</div>
 <div class="heromain">${PH(T.heroGrad,'Product hero image')}</div>
 <div class="herobuy"><span class="eyebrow">Featured</span><h1>${e(m.hero?.headline||m.product_title)}</h1>
 <p class="sub">${e(m.hero?.subheadline||'')}</p>
 ${m.price?.selling_price?`<div class="pricewrap"><span class="price">${e(m.price.currency)} ${e(m.price.selling_price)}</span></div>`:''}
 <div class="varrow"><span class="chip on">Standard kit</span><span class="chip">+ Hardwire</span><span class="chip">+ 64G card</span></div>
 <div class="ctarow"><button class="btn primary">Add to cart</button><button class="btn ghost">Buy now</button></div></div></section>`;
S.benefits=(m,T,t)=>`<section class="wrap"><h2 class="sectitle">${e(t||'Highlights')}</h2><div class="grid4">
 ${(m.benefits||[]).slice(0,4).map((b,i)=>`<div class="card"><div class="ic">${i+1}</div><h3>${e(b.split(/[,(]/)[0])}</h3><p>${e(b)}</p></div>`).join('')}</div></section>`;
S.ingredients=(m,T)=>`<section class="feat"><div class="wrap"><h2 class="sectitle">Built with purpose</h2><p class="secsub">What goes into it — and why it matters.</p>
 <div class="grid4">${(m.benefits||[]).slice(0,4).map(b=>`<div class="featitem"><div class="fic">✦</div><h3>${e(b.split(/[,(]/)[0])}</h3><p>${e(b)}</p></div>`).join('')}</div></div></section>`;
S.stats=(m,T)=> stats(m).length?`<section class="wrap"><div class="stats">${stats(m).map(([a,b])=>`<div class="st"><div class="b">${e(a)}</div><span>${e(b)}</span></div>`).join('')}</div></section>`:'';
S.usecases=(m,T)=>`<section class="wrap"><h2 class="sectitle">Made for real use</h2><div class="grid4">
 ${['Daily commute','Road trips','Rideshare & fleet','Parked security'].map((u,i)=>`<div class="card"><div class="ic">▣</div><h3>${e(u)}</h3><p>${e((m.benefits||[])[i]||'Three-channel coverage you can rely on.')}</p></div>`).join('')}</div></section>`;
S.gallery=(m,T)=>`<section class="wrap"><h2 class="sectitle">Gallery</h2><div class="gal">${Array.from({length:4}).map((_,i)=>PH(T.cardGrad,'Product image '+(i+1))).join('')}</div></section>`;
S.specTwo=(m,T)=>`<section class="wrap two">
 <div><h2 class="h2l">What to look for</h2><ul class="check">${['Clear front + cabin + rear coverage','Loop recording + storage included','Motion & parking detection','Honest, estimate-based delivery'].map(x=>`<li>${e(x)}</li>`).join('')}</ul></div>
 <div><h2 class="h2l">Technical highlights</h2><table class="spec">${(m.benefits||[]).map(b=>`<tr><td>${e(b)}</td></tr>`).join('')}<tr><td>Category: ${e(m.details?.category||'—')}</td></tr></table></div></section>`;
S.steps=(m,T)=> (m.how_it_works||[]).length?`<section class="wrap"><h2 class="sectitle">How it works</h2><div class="steps">${(m.how_it_works||[]).map(h=>`<div class="step"><h3>${e(h)}</h3></div>`).join('')}</div></section>`:'';
S.collections=(m,T)=>`<section class="wrap"><h2 class="sectitle">Shop by feature</h2><div class="grid4">${['Full coverage','Easy install','Smart detection','Storage ready'].map((c,i)=>`<div class="collcard">${PH(T.cardGrad,c)}<div class="collcap"><b>${e(c)}</b><span>${e((m.benefits||[])[i]||'')}</span></div></div>`).join('')}</div></section>`;
S.variantsBlock=(m,T)=>`<section class="wrap two">
 <div><h2 class="h2l">Choose your option</h2><div class="varrow"><span class="chip on">Standard kit</span><span class="chip">+ Hardwire cable</span><span class="chip">+ 64G card</span></div><p class="note2">Variant options are illustrative on this draft; bind to real supplier variants before publish.</p></div>
 <div><h2 class="h2l">Shipping & trust</h2><p class="muted2">${e(m.shipping?.copy||'')}</p><p class="muted2">${e(m.trust?.copy||'')}</p></div></section>`;
S.social=(m,T)=>`<section class="wrap"><h2 class="sectitle">From the community</h2><p class="secsub">Real customer content appears here once collected — nothing is fabricated.</p>
 <div class="gal">${Array.from({length:4}).map((_,i)=>PH(T.cardGrad,'community slot '+(i+1))).join('')}</div></section>`;
S.reviews=(m,T)=>`<section class="wrap"><div class="noticebox"><b>Customer reviews:</b> no verified reviews yet — none are shown. ${(m.trust?.disclaimers||[]).map(e).join(' ')} <i>(Strateloq never fabricates reviews, ratings or testimonials.)</i></div></section>`;
S.faq=(m,T)=> (m.faq||[]).length?`<section class="wrap faq"><h2 class="sectitle">FAQ</h2>${(m.faq||[]).map(f=>`<div><div class="q">${e(f.q)}</div><div class="a">${e(f.a)}</div></div>`).join('')}</section>`:'';
S.ctaTech=(m,T)=>`<section class="wrap"><div class="ctaband"><h2>${e(m.product_title)}</h2><p>${e(m.hero?.subheadline||'')}</p><button class="btn primary">Add to cart${m.price?.selling_price?` — ${e(m.price.currency)} ${e(m.price.selling_price)}`:''}</button><div class="testnote">Checkout is a disabled test state (no payment provider connected). No purchase can be made.</div></div></section>`;
S.newsletter=(m,T)=>`<section class="wrap"><div class="ctaband"><h2>Join the list</h2><p>Be first to hear about new products and restocks.</p><div class="nlrow"><input placeholder="Enter your email address" disabled/><button class="btn primary">Subscribe</button></div><div class="testnote">Demonstration only — no data collected; checkout disabled.</div></div></section>`;
S.banner=(m,T)=>`<section class="wrap"><div class="ctaband banner"><h2>Upgrade your everyday drive</h2><button class="btn primary">Shop now${m.price?.selling_price?` — ${e(m.price.currency)} ${e(m.price.selling_price)}`:''} →</button><div class="testnote">Checkout is a disabled test state. No purchase can be made.</div></div></section>`;

const COMPOSE={
  editorial:['heroSplit','benefits','ingredients','steps','gallery','reviews','faq','newsletter'],
  darktech:['heroTech','benefits','stats','usecases','gallery','specTwo','steps','reviews','faq','ctaTech'],
  lifestyle:['heroLifestyle','collections','gallery','variantsBlock','benefits','social','reviews','faq','banner'],
};

function doc(m,d){
  const T=d.tokens;
  const body=COMPOSE[d.key].map(s=>S[s](m,T, s==='benefits'?(d.key==='lifestyle'?'Why you will like it':'Highlights'):null)).join('\n');
  const trustbar=['Free shipping (est.)','30-day returns','Secure checkout (test)'].map(x=>`<span>${e(x)}</span>`).join('<i>•</i>');
  const nav=['Overview','Features','Specs','Shipping','FAQ'].map(x=>`<a>${x}</a>`).join('');
  return `<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"/><meta name="viewport" content="width=device-width,initial-scale=1"/><title>${e(m.product_title)} — ${e(d.name)}</title><style>
*{box-sizing:border-box;margin:0;padding:0}
:root{--bg:${T.bg};--surface:${T.surface};--text:${T.text};--muted:${T.muted};--accent:${T.accent};--accent2:${T.accent2};--line:${T.line};--radius:${T.radius}}
body{background:var(--bg);color:var(--text);font-family:${T.body};line-height:1.55}
h1,h2,h3{font-family:${T.head};letter-spacing:${T.headls};font-weight:${T.headwt}}
.wrap{max-width:1120px;margin:0 auto;padding:0 22px}
section{padding:44px 0}
.an{background:${T.anBg};color:${T.anText};font-size:12.5px;text-align:center;padding:9px;display:flex;gap:10px;justify-content:center;flex-wrap:wrap}.an i{opacity:.45}
header{position:sticky;top:0;z-index:5;background:${T.headerBg};border-bottom:1px solid var(--line)}
.navwrap{max-width:1120px;margin:0 auto;display:flex;align-items:center;gap:22px;padding:14px 22px}
.brand{font-family:${T.head};font-weight:800;font-size:20px;letter-spacing:${T.brandls};color:${T.brand}}.brand b{color:var(--accent)}
nav{display:flex;gap:20px}nav a{color:var(--muted);font-size:14px;cursor:pointer}
.cartbtn{margin-left:auto;background:var(--accent);color:${T.onAccent};border:0;border-radius:999px;padding:9px 16px;font-weight:700;font-size:13px}
.hero{display:grid;grid-template-columns:1.05fr 1fr;gap:34px;align-items:center;padding-top:40px}
.eyebrow{display:inline-block;font-size:12px;letter-spacing:.18em;text-transform:uppercase;color:var(--accent);font-weight:700;margin-bottom:14px}
.hero h1{font-size:46px;line-height:1.05;margin-bottom:16px}.hero p.sub{color:var(--muted);font-size:17px;max-width:46ch;margin-bottom:10px}
.ctarow{display:flex;gap:12px;flex-wrap:wrap;margin:20px 0}
.btn{border:0;border-radius:${T.btnR};padding:14px 22px;font-weight:700;font-size:15px;cursor:pointer}
.btn.primary{background:var(--accent);color:${T.onAccent};${T.btnGlow}}.btn.ghost{background:transparent;color:var(--text);border:1.5px solid var(--line)}
.specstrip{display:flex;gap:26px;flex-wrap:wrap;margin-top:16px}.specstrip .s b{font-size:18px;color:var(--accent)}.specstrip .s span{display:block;font-size:12px;color:var(--muted)}
.trusticons{display:flex;gap:18px;flex-wrap:wrap;color:var(--muted);font-size:13px;margin-top:10px}
.ph{border-radius:var(--radius);aspect-ratio:1/1;display:flex;align-items:center;justify-content:center;border:1px solid var(--line)}
.ph span{font-size:12px;color:#fff;background:#00000040;padding:4px 10px;border-radius:999px}
.price{font-size:32px;font-weight:800;font-family:${T.head}}.pricewrap{display:flex;align-items:baseline;gap:12px;margin:10px 0}
.save{background:var(--accent2);color:${T.onAccent2};font-size:12px;font-weight:700;border-radius:6px;padding:3px 8px}
.sectitle{text-align:center;font-size:30px;margin-bottom:6px}.secsub{text-align:center;color:var(--muted);margin-bottom:26px}
.h2l{font-size:24px;margin-bottom:12px}
.grid4{display:grid;grid-template-columns:repeat(4,1fr);gap:16px}
.card{background:var(--surface);border:1px solid var(--line);border-radius:var(--radius);padding:18px}
.card .ic{width:40px;height:40px;border-radius:10px;background:${T.chip};display:flex;align-items:center;justify-content:center;color:var(--accent);font-weight:800;margin-bottom:12px}
.card h3{font-size:16px;margin-bottom:6px}.card p{font-size:13.5px;color:var(--muted)}
.feat{background:${T.featBg}}.featitem{text-align:center;padding:10px}.fic{width:46px;height:46px;border-radius:999px;background:${T.chip};color:var(--accent);display:flex;align-items:center;justify-content:center;margin:0 auto 12px;font-size:20px}
.featitem h3{font-size:16px;margin-bottom:6px}.featitem p{color:var(--muted);font-size:13.5px}
.stats{display:flex;gap:40px;justify-content:center;flex-wrap:wrap;background:${T.statBg};border-radius:var(--radius);padding:30px;border:1px solid var(--line)}
.stats .b{font-size:40px;font-weight:800;color:var(--accent);font-family:${T.head}}.stats .st{text-align:center}.stats .st span{display:block;color:var(--muted);font-size:13px}
.gal{display:grid;grid-template-columns:repeat(4,1fr);gap:12px}
.two{display:grid;grid-template-columns:1fr 1fr;gap:26px}
table.spec{width:100%;border-collapse:collapse;background:var(--surface);border:1px solid var(--line);border-radius:var(--radius);overflow:hidden}table.spec td{padding:12px 16px;border-bottom:1px solid var(--line);font-size:14px}
.check{list-style:none}.check li{padding:9px 0 9px 28px;position:relative;border-bottom:1px solid var(--line)}.check li:before{content:"✓";position:absolute;left:0;color:var(--accent);font-weight:800}
.steps{display:grid;grid-template-columns:repeat(3,1fr);gap:16px;counter-reset:s}.step{background:var(--surface);border:1px solid var(--line);border-radius:var(--radius);padding:22px 20px;position:relative}.step h3{font-size:16px}.step:before{counter-increment:s;content:counter(s);position:absolute;top:-14px;left:20px;width:30px;height:30px;border-radius:999px;background:var(--accent);color:${T.onAccent};display:flex;align-items:center;justify-content:center;font-weight:800}
.collcard{background:var(--surface);border:1px solid var(--line);border-radius:var(--radius);overflow:hidden}.collcap{padding:12px 14px}.collcap b{display:block}.collcap span{color:var(--muted);font-size:12.5px}
.thumbcol{display:flex;flex-direction:column;gap:10px}.thumbcol .ph{aspect-ratio:1/1}
.varrow{display:flex;gap:10px;flex-wrap:wrap;margin:14px 0}.chip{border:1.5px solid var(--line);border-radius:10px;padding:9px 14px;font-size:13px;font-weight:600;color:var(--muted)}.chip.on{border-color:var(--accent);color:var(--text)}
.note2,.muted2{color:var(--muted);font-size:13px;margin-top:8px}
.noticebox{background:${T.chip};border:1px dashed var(--line);border-radius:var(--radius);padding:16px;color:var(--muted);font-size:13.5px}
.faq .q{font-weight:700;margin-top:16px}.faq .a{color:var(--muted);font-size:14.5px}
.ctaband{background:${T.bandBg};color:${T.bandText};border-radius:var(--radius);padding:38px;text-align:center}.ctaband.banner{background:${T.brand};color:${T.anText}}.ctaband h2{font-size:28px;margin-bottom:10px}.ctaband .btn.primary{margin-top:14px}
.nlrow{display:flex;gap:10px;justify-content:center;flex-wrap:wrap;margin-top:14px}.nlrow input{padding:13px 16px;border-radius:${T.btnR};border:1px solid var(--line);min-width:260px}
.testnote{margin-top:12px;font-size:12.5px;opacity:.85}
footer{border-top:1px solid var(--line);color:var(--muted);font-size:12.5px;padding:26px 0;text-align:center}
.lifestyle-ul{}
@media(max-width:900px){.hero{grid-template-columns:1fr}.grid4{grid-template-columns:1fr 1fr}.steps{grid-template-columns:1fr}.two{grid-template-columns:1fr}.gal{grid-template-columns:1fr 1fr}.hero h1{font-size:34px}nav{display:none}.thumbcol{flex-direction:row}}
</style></head><body>
<div class="an">${trustbar}</div>
<header><div class="navwrap"><div class="brand">${e(m.merchant_theme?.brand_name||'Aperture')}<b>.</b></div><nav>${nav}</nav><button class="cartbtn">${d.key==='darktech'?'Buy Now':'Shop'} • 0</button></div></header>
${body}
<footer>Design: ${e(d.name)} • Market: ${e(m.market||'US')} • Currency: ${e(m.price?.currency||'USD')} • DRAFT PREVIEW — not published • Strateloq premium renderer (materially-distinct composition)</footer>
</body></html>`;
}

const DESIGNS=[
 {name:'Editorial Botanical-style', key:'editorial', tokens:{bg:'#faf7f1',surface:'#fffdf8',text:'#2c2a24',muted:'#726d60',accent:'#3f5a3a',accent2:'#c39b57',line:'#e9e2d4',radius:'16px',head:"Georgia,'Times New Roman',serif",body:"'Helvetica Neue',system-ui,sans-serif",headls:'-.01em',headwt:'600',brandls:'.02em',brand:'#2c2a24',onAccent:'#fffdf8',onAccent2:'#2c2a24',anBg:'#3f5a3a',anText:'#f3efe4',headerBg:'#fffdf8f2',btnR:'10px',btnGlow:'',chip:'#f0ebdd',statBg:'#f1ece0',featBg:'#f3efe3',bandBg:'#3f5a3a',bandText:'#f3efe4',heroGrad:'linear-gradient(135deg,#e7efe2,#d9ccb0)',cardGrad:'linear-gradient(135deg,#eef3ea,#e3d7bd)'}},
 {name:'Dark Tech', key:'darktech', tokens:{bg:'#070b16',surface:'#101827',text:'#eaf0fb',muted:'#93a2c4',accent:'#1fc3e8',accent2:'#7a6cff',line:'#1e2a44',radius:'16px',head:"'Segoe UI',system-ui,sans-serif",body:"'Segoe UI',system-ui,sans-serif",headls:'-.02em',headwt:'800',brandls:'.14em',brand:'#eaf0fb',onAccent:'#06121a',onAccent2:'#0b0718',anBg:'#0c1322',anText:'#9fb0d6',headerBg:'#070b16f2',btnR:'12px',btnGlow:'box-shadow:0 10px 30px -8px #1fc3e8aa',chip:'#14203a',statBg:'#0d1626',featBg:'#0a1120',bandBg:'linear-gradient(120deg,#13224a,#3a1d6e)',bandText:'#eaf0fb',heroGrad:'radial-gradient(120% 120% at 70% 20%,#23e0ff33,#101827 60%),linear-gradient(135deg,#14203a,#0a0f1d)',cardGrad:'linear-gradient(135deg,#13142a,#0d1626)'}},
 {name:'Bold Lifestyle', key:'lifestyle', tokens:{bg:'#ffffff',surface:'#f6f7f4',text:'#0f1115',muted:'#595f68',accent:'#aedb17',accent2:'#0f1115',line:'#e7e8e3',radius:'14px',head:"'Arial Black','Helvetica Neue',system-ui,sans-serif",body:"'Helvetica Neue',system-ui,sans-serif",headls:'-.02em',headwt:'800',brandls:'0',brand:'#0f1115',onAccent:'#0f1115',onAccent2:'#ffffff',anBg:'#0f1115',anText:'#f0f1ec',headerBg:'#fffffff2',btnR:'10px',btnGlow:'',chip:'#eef1e6',statBg:'#0f1115',featBg:'#f6f7f4',bandBg:'#0f1115',bandText:'#f0f1ec',heroGrad:'linear-gradient(135deg,#eef1e6,#cfd6c2)',cardGrad:'linear-gradient(135deg,#f0f2ea,#d7dece)'}},
];
const browser=await chromium.launch();
for(const d of DESIGNS){
  const html=doc(M,d); const base='premium_'+d.key;
  writeFileSync('/tmp/claude-0/s/077315867260/scratchpad/'+base+'.html',html);
  for(const [dev,w,h] of [['desktop',1440,1000],['mobile',390,844]]){
    const pg=await browser.newPage({viewport:{width:w,height:h},deviceScaleFactor:2});
    await pg.goto('file:///tmp/claude-0/s/077315867260/scratchpad/'+base+'.html');
    await pg.screenshot({path:'/tmp/claude-0/s/077315867260/scratchpad/'+base+'_'+dev+'.png',fullPage:true});
    await pg.close();
  }
  console.log('rendered',d.name);
}
await browser.close(); console.log('DONE');
