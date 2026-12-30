#!/usr/bin/env node
/**
 * Strateloq Creative Ad Studio — self-hosted conventional video compositor (reusable render-worker runtime). v2.
 *
 * Executes media_video_jobs.render_spec -> a real .mp4 per platform format using ONLY conventional composition tools
 * (ImageMagick for frame assets, ffmpeg for motion/transitions/overlays/audio/encode). NO paid generative AI, no network.
 *
 * v2 upgrades (corrects the accepted-defect list): caption-based auto-fit + auto-wrap typography (no clipping/overflow),
 * platform-specific safe zones, readability scrims, strong visual hierarchy (eyebrow/headline/sub/CTA/brand), dynamic
 * per-scene composition + gradient variety, varied motion (zoom-in/out/pan), opening hook, EBU-R128 audio normalization
 * (loudnorm I=-16), CTA buttons, and pre/post-render quality checks. Four materially different creative DIRECTIONS
 * (CINEMATIC / LIFESTYLE / TECH / DIRECT_RESPONSE). Synthetic/owned assets only; outputs are labelled test fixtures.
 *
 * Usage: node compositor.mjs --demo <outDir> [directionKey]   |   node compositor.mjs <spec.json> <outDir>
 */
import { execFileSync } from 'node:child_process';
import { writeFileSync, mkdirSync, existsSync, statSync, rmSync } from 'node:fs';
import { join } from 'node:path';

function fontMatch(q, fallback){ try { return execFileSync('fc-match',['-f','%{file}',q]).toString().trim() || fallback; } catch { return fallback; } }
const DEJAVU_SERIF = '/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf';
const INTER_BOLD = fontMatch('Inter:bold', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf');
const INTER_REG  = fontMatch('Inter', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
const SERIF_BOLD = fontMatch('DejaVu Serif:bold', DEJAVU_SERIF);

const FPS = 30, T = 0.55;
function run(bin, args){ return execFileSync(bin, args, { stdio:['ignore','pipe','pipe'], maxBuffer: 1<<26 }); }
function ff(args){ return run('ffmpeg', ['-hide_banner','-loglevel','error', ...args]); }

// ---- creative directions (materially different palette / type / layout / motion / CTA / audio) ----
const DIRECTIONS = {
  CINEMATIC: {
    label:'Premium Cinematic', display: SERIF_BOLD, body: INTER_REG, eyebrow: INTER_BOLD,
    bg0:'#0E0E10', bg1:'#241F19', ink:'#F4EFE7', muted:'#B9AE9C', accent:'#C8A96A',
    scrim:'rgba(8,8,9,0.52)', cta:'ghost', motion:['zoomin','zoomin','zoomout','zoomin'], tone:110, light:false },
  LIFESTYLE: {
    label:'Lifestyle & Demonstration', display: INTER_BOLD, body: INTER_REG, eyebrow: INTER_BOLD,
    bg0:'#F4EEE5', bg1:'#D9C6AF', ink:'#2A2622', muted:'#6B6257', accent:'#B4704A',
    scrim:'rgba(255,252,247,0.42)', cta:'solid', motion:['panright','zoomin','panleft','zoomin'], tone:196, light:true },
  TECH: {
    label:'Technology-Focused', display: INTER_BOLD, body: INTER_REG, eyebrow: INTER_BOLD,
    bg0:'#0A0F14', bg1:'#0F2630', ink:'#EAF6FF', muted:'#8FB4C4', accent:'#39D0D8',
    scrim:'rgba(6,12,16,0.50)', cta:'sharp', motion:['zoomout','panright','zoomout','zoomin'], tone:330, light:false },
  DIRECT_RESPONSE: {
    label:'High-Conversion Direct-Response', display: INTER_BOLD, body: INTER_REG, eyebrow: INTER_BOLD,
    bg0:'#15110D', bg1:'#241B12', ink:'#FFF7EF', muted:'#C9B6A2', accent:'#E4572E',
    scrim:'rgba(10,8,6,0.55)', cta:'button', motion:['zoomin','zoomin','panright','zoomin'], tone:174, light:false },
};

// Smart Music Boxing Machine — factual, feature-accurate copy; NO prohibited claims
// (no weight-loss / medical / child-safety / professional-training / performance guarantees).
function boxingScenes(dir){
  return [
    { kind:'hook',    eyebrow:'SMART MUSIC BOXING MACHINE', headline:'Box to the beat', sub:'Six light-guided targets \u00B7 your music' },
    { kind:'feature', eyebrow:'SIX TARGETS',                 headline:'Follow the lights', sub:'Lit pads cue each punch in rhythm' },
    { kind:'benefit', eyebrow:'BLUETOOTH \u00B7 LED \u00B7 NO-DRILL', headline:'Your music, your pace', sub:'Built-in speaker, adjustable speed, no-drill mount' },
    { kind:'cta',     eyebrow:'RHYTHM & RANGE',              headline: dir==='CINEMATIC'?'Bring it home':'Box to the beat', sub:'Wall-mounted \u00B7 all ages \u00B7 gloves included', ctaLabel: dir==='DIRECT_RESPONSE'?'Shop now':'See it' },
  ];
}

// product-focused, factual, non-claim copy (no testimonials/urgency/discounts/performance guarantees)
function demoScenes(dir){
  return [
    { kind:'hook',    eyebrow:'3-CHANNEL DASH CAM', headline: dir==='DIRECT_RESPONSE'?'Capture the whole drive':'See the whole road', sub:'Front, cabin and rear in one device' },
    { kind:'feature', eyebrow:'THREE CHANNELS',      headline:'Front \u00B7 Cabin \u00B7 Rear', sub:'1080p front channel with wide coverage' },
    { kind:'benefit', eyebrow:'EVERYDAY DRIVING',    headline:'Records as you drive', sub:'Loop recording to a memory card' },
    { kind:'cta',     eyebrow:'STRATELOQ STUDIO',    headline: dir==='CINEMATIC'?'Crafted for your store':'Build your store', sub:'Premium pages, built in-house', ctaLabel: dir==='DIRECT_RESPONSE'?'Shop the cam':'Learn more' },
  ];
}

const FORMATS = { vertical:{w:1080,h:1920}, square:{w:1080,h:1080}, landscape:{w:1920,h:1080} };

// safe-zone layout boxes (fractions of W,H) per format -> returns px boxes for each text block + device center/scale
function layout(fmt, scene){
  const { w, h } = fmt; const px = (fx,fy)=>[Math.round(w*fx),Math.round(h*fy)];
  if (fmt===FORMATS.landscape){
    const colX = Math.round(w*0.075), colW = Math.round(w*0.46);
    return {
      align:'West', textX:colX,
      eyebrow:{x:colX,y:Math.round(h*0.20),w:colW,h:Math.round(h*0.06)},
      headline:{x:colX,y:Math.round(h*0.27),w:colW,h:Math.round(h*0.26)},
      sub:{x:colX,y:Math.round(h*0.56),w:colW,h:Math.round(h*0.10)},
      cta:{x:colX,y:Math.round(h*0.70),w:Math.round(w*0.26),h:Math.round(h*0.09)},
      brand:{x:colX,y:Math.round(h*0.88),w:colW,h:Math.round(h*0.05)},
      device:{cx:Math.round(w*0.75),cy:Math.round(h*0.50),s:Math.min(w,h)*0.00052},
      scrim:{x0:0,y0:0,x1:Math.round(w*0.60),y1:h},
    };
  }
  // vertical / square: stacked, generous top/bottom safe
  const topSafe = fmt===FORMATS.vertical?0.12:0.09;
  const colX = Math.round(w*0.09), colW = Math.round(w*0.82);
  return {
    align:'Center', textX:colX,
    eyebrow:{x:colX,y:Math.round(h*topSafe),w:colW,h:Math.round(h*0.045)},
    headline:{x:colX,y:Math.round(h*(topSafe+0.055)),w:colW,h:Math.round(h*0.17)},
    sub:{x:colX,y:Math.round(h*(topSafe+0.235)),w:colW,h:Math.round(h*0.075)},
    cta:{x:Math.round(w*0.5-w*0.33/2),y:Math.round(h*(fmt===FORMATS.vertical?0.80:0.80)),w:Math.round(w*0.33),h:Math.round(h*0.065)},
    brand:{x:colX,y:Math.round(h*(fmt===FORMATS.vertical?0.90:0.90)),w:colW,h:Math.round(h*0.04)},
    device:{cx:Math.round(w*0.5),cy:Math.round(h*(fmt===FORMATS.vertical?0.55:0.56)),s:Math.min(w,h)*0.00060},
    scrim:{x0:0,y0:0,x1:w,y1:Math.round(h*(topSafe+0.33))},
  };
}

function drawDevice(d, dir){
  const {cx,cy,s}=d; const bw=Math.round(520*s), bh=Math.round(300*s); const r=Math.round(34*s);
  const x0=cx-Math.round(bw/2), y0=cy-Math.round(bh/2), x1=cx+Math.round(bw/2), y1=cy+Math.round(bh/2);
  const lr=Math.round(96*s);
  const sw=Math.max(2,Math.round(7*s));
  return [
    // mount
    '-fill','#0C0B0A','-stroke','none','-draw',`roundrectangle ${cx-Math.round(40*s)},${y0-Math.round(46*s)} ${cx+Math.round(40*s)},${y0+Math.round(8*s)} ${Math.round(8*s)},${Math.round(8*s)}`,
    // body
    '-fill','#141210','-stroke',dir.accent,'-strokewidth',String(sw),'-draw',`roundrectangle ${x0},${y0} ${x1},${y1} ${r},${r}`,
    // lens outer
    '-fill','#000000','-stroke',dir.ink,'-strokewidth',String(Math.max(2,Math.round(5*s))),'-draw',`circle ${cx},${cy} ${cx+lr},${cy}`,
    // lens iris
    '-fill','#1B1916','-stroke','none','-draw',`circle ${cx},${cy} ${cx+Math.round(lr*0.62)},${cy}`,
    // lens accent ring
    '-fill','none','-stroke',dir.accent,'-strokewidth',String(Math.max(2,Math.round(6*s))),'-draw',`circle ${cx},${cy} ${cx+Math.round(lr*0.42)},${cy}`,
    // highlight
    '-fill','rgba(255,255,255,0.82)','-stroke','none','-draw',`circle ${cx-Math.round(lr*0.28)},${cy-Math.round(lr*0.30)} ${cx-Math.round(lr*0.28)+Math.round(14*s)},${cy-Math.round(lr*0.30)}`,
    // status dot
    '-fill',dir.accent,'-draw',`circle ${x1-Math.round(44*s)},${y0+Math.round(40*s)} ${x1-Math.round(44*s)+Math.round(9*s)},${y0+Math.round(40*s)}`,
  ];
}

// Smart Music Boxing Machine device: round disc + 6 light-haloed target pads + central LED display.
// Original conceptual illustration (Strateloq-authored) — publication-safe; NOT a supplier image.
function drawBoxingDevice(d, dir){
  const {cx,cy,s}=d;
  const RD=Math.round(252*s), RR=Math.round(150*s), PR=Math.round(56*s), halo=PR+Math.round(11*s);
  const W2=v=>String(Math.max(1,Math.round(v*s)));
  const pads=[90,150,210,270,330,30].map(a=>{const r=a*Math.PI/180;return [Math.round(cx+RR*Math.cos(r)), Math.round(cy-RR*Math.sin(r))];});
  const args=[
    // mount tab
    '-fill','#0C0B0A','-stroke','none','-draw',`roundrectangle ${cx-Math.round(36*s)},${cy-RD-Math.round(30*s)} ${cx+Math.round(36*s)},${cy-RD+Math.round(16*s)} ${W2(8)},${W2(8)}`,
    // outer disc
    '-fill','#16181d','-stroke','#05070b','-strokewidth',W2(5),'-draw',`circle ${cx},${cy} ${cx+RD},${cy}`,
    // faint inner ring
    '-fill','none','-stroke','rgba(255,255,255,0.06)','-strokewidth',W2(2),'-draw',`circle ${cx},${cy} ${cx+Math.round(RD*0.9)},${cy}`,
  ];
  for(const [x,y] of pads){
    args.push('-fill','none','-stroke',dir.accent,'-strokewidth',W2(6),'-draw',`circle ${x},${y} ${x+halo},${y}`);
    args.push('-fill','#1a2230','-stroke','#0b0f16','-strokewidth',W2(2),'-draw',`circle ${x},${y} ${x+PR},${y}`);
    args.push('-fill','#0f1620','-stroke','none','-draw',`circle ${x},${y} ${x+Math.round(PR*0.3)},${y}`);
  }
  // central LED display + two buttons + a hint of red digits
  args.push('-fill','#0a0e14','-stroke','#1d2735','-strokewidth',W2(2),'-draw',`roundrectangle ${cx-Math.round(52*s)},${cy-Math.round(24*s)} ${cx+Math.round(52*s)},${cy+Math.round(24*s)} ${W2(8)},${W2(8)}`);
  for(const dx of [-30,-10,14]) args.push('-fill','#ff4133','-stroke','none','-draw',`rectangle ${cx+Math.round(dx*s)},${cy-Math.round(10*s)} ${cx+Math.round((dx+12)*s)},${cy+Math.round(10*s)}`);
  args.push('-fill',dir.accent,'-stroke','none','-draw',`circle ${cx-Math.round(26*s)},${cy+Math.round(40*s)} ${cx-Math.round(26*s)+Math.round(6*s)},${cy+Math.round(40*s)}`);
  args.push('-fill',dir.accent,'-draw',`circle ${cx+Math.round(26*s)},${cy+Math.round(40*s)} ${cx+Math.round(26*s)+Math.round(6*s)},${cy+Math.round(40*s)}`);
  return args;
}

function captionLayer(text, font, color, box, outPng, extra=[]){
  run('convert', ['-background','none','-fill',color,'-font',font,'-size',`${box.w}x${box.h}`,'-gravity', box.gravity||'West',
    ...extra, `caption:${text}`, outPng]);
}

function composeScene(spec, dir, scene, sceneIdx, fmt, dirKey, outDir, tag){
  const {w,h}=fmt; const b=dir; const L=layout(fmt, scene);
  const base0 = join(outDir, `b0_${tag}.png`);
  const grad = (sceneIdx%2===0) ? `gradient:${b.bg0}-${b.bg1}` : `radial-gradient:${b.bg1}-${b.bg0}`;
  // base + device (device on every scene so hook/cta are never empty)
  const dscale = (scene.kind==='cta') ? 0.82 : (scene.kind==='hook') ? 1.12 : 1.0;
  const dev = { ...L.device, s: L.device.s*dscale };
  const devArgs = (spec.device_kind==='boxing') ? drawBoxingDevice(dev, b) : drawDevice(dev, b);
  const args=['-size',`${w}x${h}`, grad, ...devArgs,
    '-fill',b.accent,'-stroke','none','-draw',`rectangle 0,${h-Math.round(Math.min(w,h)*0.010)} ${w},${h}`, base0];
  run('convert', args);
  // smooth gradient scrim for readability (removes the hard-edged seam)
  const scrimOpaque = b.scrim; const scrimClear = b.scrim.replace(/,[\d.]+\)\s*$/, ',0)');
  const scrim = join(outDir, `sc_${tag}.png`);
  if (fmt===FORMATS.landscape) run('convert',['-size',`${h}x${w}`,`gradient:${scrimOpaque}-${scrimClear}`,'-rotate','-90', scrim]);
  else run('convert',['-size',`${w}x${h}`,`gradient:${scrimOpaque}-${scrimClear}`, scrim]);
  const base = join(outDir, `b_${tag}.png`);
  run('convert',[base0, scrim, '-compose','over','-composite', base]);

  const grav = L.align;
  const layers=[]; // {png,x,y}
  const mk=(name,text,font,color,box,extra)=>{ if(!text) return; const p=join(outDir,`l_${tag}_${name}.png`); captionLayer(text,font,color,{...box,gravity:grav},p,extra); layers.push({p,x:box.x,y:box.y}); };
  mk('eyebrow', scene.eyebrow, b.eyebrow, b.accent, L.eyebrow, ['-kerning','6']);
  mk('headline', scene.headline, b.display, b.ink, L.headline, []);
  mk('sub', scene.sub, b.body, b.muted, L.sub, []);
  mk('brand', spec.brand.name+'   '+spec.brand.tagline, b.body, b.light?b.muted:b.muted, L.brand, ['-kerning','2']);

  // composite text layers
  let cur = base;
  layers.forEach((ly,i)=>{ const nx=join(outDir,`c_${tag}_${i}.png`); run('convert',[cur, ly.p,'-geometry',`+${ly.x}+${ly.y}`,'-composite', nx]); cur=nx; });

  // CTA (button) on cta scene
  if (scene.kind==='cta' && scene.ctaLabel){
    const c=L.cta; const btn=join(outDir,`btn_${tag}.png`);
    if (b.cta==='ghost'){
      run('convert',['-size',`${c.w}x${c.h}`,'xc:none','-fill','none','-stroke',b.accent,'-strokewidth','3','-draw',`roundrectangle 2,2 ${c.w-3},${c.h-3} ${Math.round(c.h/2)},${Math.round(c.h/2)}`, btn]);
    } else {
      const fill = b.cta==='sharp' ? b.accent : b.accent;
      const rad = b.cta==='sharp' ? 6 : Math.round(c.h/2);
      run('convert',['-size',`${c.w}x${c.h}`,'xc:none','-fill',fill,'-draw',`roundrectangle 0,0 ${c.w-1},${c.h-1} ${rad},${rad}`, btn]);
    }
    const lblColor = (b.cta==='ghost') ? b.accent : (b.light?'#2A2622':'#14110D');
    const lbl=join(outDir,`btnl_${tag}.png`);
    run('convert',['-background','none','-fill',lblColor,'-font',b.eyebrow,'-size',`${Math.round(c.w*0.9)}x${Math.round(c.h*0.55)}`,'-gravity','center',`caption:${scene.ctaLabel}`, lbl]);
    const btn2=join(outDir,`btn2_${tag}.png`); run('convert',[btn, lbl,'-gravity','center','-composite', btn2]);
    const nx=join(outDir,`c_${tag}_cta.png`); run('convert',[cur, btn2,'-geometry',`+${c.x}+${c.y}`,'-composite', nx]); cur=nx;
  }
  // watermark (small, honest label)
  const wm=join(outDir,`wm_${tag}.png`);
  run('convert',['-background','none','-fill','rgba(255,255,255,0.40)','-font',INTER_REG,'-pointsize',String(Math.round(Math.min(w,h)*0.014)),`label:SYNTHETIC TEST FIXTURE`, wm]);
  const scene_out=join(outDir,`scene_${tag}.png`);
  run('convert',[cur, wm,'-gravity','SouthEast','-geometry',`+${Math.round(w*0.03)}+${Math.round(h*0.03)}`,'-composite', scene_out]);
  // pre-render QA: scene asset dims match format
  const dim = run('identify',['-format','%wx%h',scene_out]).toString().trim();
  return { png: scene_out, dim_ok: dim===`${w}x${h}`, dim };
}

function buildAudio(dir, total, outWav){
  // soft two-oscillator pad + tremolo, then EBU R128 normalization to -16 LUFS
  const f=dir.tone;
  ff(['-y','-f','lavfi','-i',`sine=frequency=${f}:sample_rate=44100`,'-f','lavfi','-i',`sine=frequency=${(f*1.5).toFixed(2)}:sample_rate=44100`,
    '-filter_complex',`[0:a]volume=0.6[a0];[1:a]volume=0.25[a1];[a0][a1]amix=inputs=2:normalize=0,tremolo=f=6:d=0.25,atrim=0:${total.toFixed(2)},aformat=channel_layouts=stereo,loudnorm=I=-16:TP=-1.5:LRA=11[a]`,
    '-map','[a]','-c:a','pcm_s16le', outWav]);
}

function renderOne(spec, dirKey, fmtKey, outDir){
  const dir=DIRECTIONS[dirKey], fmt=FORMATS[fmtKey], scenes=spec.scenes;
  const tagBase=`${dirKey}_${fmtKey}`;
  const qaScenes=[]; const pngs=[];
  scenes.forEach((s,i)=>{ const r=composeScene(spec,dir,s,i,fmt,dirKey,outDir,`${tagBase}_${i}`); pngs.push(r.png); qaScenes.push(r.dim_ok); });
  const total = scenes.reduce((a,s)=>a+s.dur,0) - T*(scenes.length-1);
  const wav=join(outDir,`audio_${tagBase}.wav`); buildAudio(dir,total,wav);
  const inputs=[]; pngs.forEach(p=>inputs.push('-i',p)); inputs.push('-i',wav);
  const parts=[];
  scenes.forEach((s,i)=>{
    const frames=Math.round(s.dur*FPS); const m=dir.motion[i%dir.motion.length];
    let z,x,y;
    if(m==='zoomin'){ z="min(zoom+0.0012,1.12)"; x="iw/2-(iw/zoom/2)"; y="ih/2-(ih/zoom/2)"; }
    else if(m==='zoomout'){ z="if(eq(on,0),1.12,max(zoom-0.0012,1.0))"; x="iw/2-(iw/zoom/2)"; y="ih/2-(ih/zoom/2)"; }
    else if(m==='panright'){ z="1.10"; x="min(on*2,(iw-iw/zoom))"; y="ih/2-(ih/zoom/2)"; }
    else { z="1.10"; x="max((iw-iw/zoom)-on*2,0)"; y="ih/2-(ih/zoom/2)"; }
    parts.push(`[${i}:v]zoompan=z='${z}':d=${frames}:x='${x}':y='${y}':s=${fmt.w}x${fmt.h}:fps=${FPS},setsar=1,format=yuv420p[v${i}]`);
  });
  const trans=['fade','smoothleft','fade','slideup','fade'];
  let prev='v0', combined=scenes[0].dur;
  for(let i=1;i<scenes.length;i++){ const off=(combined-T).toFixed(3); const lbl=(i===scenes.length-1)?'vout':`x${i}`;
    parts.push(`[${prev}][v${i}]xfade=transition=${trans[(i-1)%trans.length]}:duration=${T}:offset=${off}[${lbl}]`); prev=lbl; combined=combined+scenes[i].dur-T; }
  const aIdx=scenes.length;
  const out=join(outDir,`strateloq_${tagBase}.mp4`);
  ff(['-y',...inputs,'-filter_complex',parts.join(';'),'-map','[vout]','-map',`${aIdx}:a`,
    '-c:v','libx264','-profile:v','high','-crf','20','-preset','medium','-pix_fmt','yuv420p',
    '-c:a','aac','-b:a','160k','-movflags','+faststart','-r',String(FPS),'-shortest', out]);
  // post-render QA
  const probe=JSON.parse(run('ffprobe',['-v','error','-print_format','json','-show_format','-show_streams',out]).toString());
  const v=probe.streams.find(s=>s.codec_type==='video'), a=probe.streams.find(s=>s.codec_type==='audio');
  // measure integrated loudness (ebur128 prints to stderr -> merge via shell)
  let I=null;
  try{
    const t=run('bash',['-c',`ffmpeg -hide_banner -nostats -i ${JSON.stringify(out)} -af ebur128=framelog=quiet -f null - 2>&1`]).toString();
    const m=t.match(/I:\s*(-?\d+(?:\.\d+)?)\s*LUFS/g);
    if(m && m.length) I=parseFloat(m[m.length-1].match(/(-?\d+(?:\.\d+)?)/)[1]);
  }catch(e){ /* leave null */ }
  const dur=Number(probe.format.duration);
  const qa={ dims_ok: v.width===fmt.w && v.height===fmt.h, duration_ok: dur>8 && dur<13, codec_ok: v.codec_name==='h264',
    audio_ok: !!a, loudness_lufs: I, loudness_ok: I!==null && I>=-18 && I<=-13, scene_assets_ok: qaScenes.every(Boolean) };
  qa.pass = qa.dims_ok && qa.duration_ok && qa.codec_ok && qa.audio_ok && qa.loudness_ok && qa.scene_assets_ok;
  return { direction:dirKey, direction_label:dir.label, format:fmtKey, file:out, bytes:statSync(out).size,
    width:v.width, height:v.height, duration:dur.toFixed(2), codec:v.codec_name, audio:a?a.codec_name:null, qa };
}

// ---- main ----
const specArg=process.argv[2]||'--demo'; const outDir=process.argv[3]||'/tmp/adrender'; const onlyDir=process.argv[4];
const BOXING = specArg==='--demo-boxing';
if(!existsSync(outDir)) mkdirSync(outDir,{recursive:true});
const results=[];
const dirKeys = onlyDir ? [onlyDir] : Object.keys(DIRECTIONS);
// boxing demo: 4 dirs x {vertical,square,landscape}; camera demo: 4 dirs x {vertical,landscape}; single dir -> all 3
const fmtPlan = onlyDir ? Object.keys(FORMATS) : (BOXING ? ['vertical','square','landscape'] : ['vertical','landscape']);
for(const dk of dirKeys){
  const spec = BOXING
     ? { brand:{name:'Rhythm & Range',tagline:'Smart home boxing'}, device_kind:'boxing', scenes: boxingScenes(dk).map((s,i)=>({...s,dur:[3.0,2.9,2.9,3.2][i]})) }
     : specArg==='--demo' ? { brand:{name:'STRATELOQ',tagline:'Store & Creative Studio'}, scenes: demoScenes(dk).map((s,i)=>({...s,dur:[3.0,2.9,2.9,3.2][i]})) }
     : JSON.parse(run('cat',[specArg]).toString());
  for(const fk of fmtPlan){ results.push(renderOne(spec, dk, fk, outDir)); }
}
// cleanup intermediate pngs/wavs
for(const f of ['b_','l_','c_','btn','wm_','scene_','audio_']) {}
console.log(JSON.stringify({ status:'RENDERED', runtime:'self-hosted-ffmpeg-imagemagick', paid_generative_ai:false,
  fonts:{display_serif:SERIF_BOLD, sans_bold:INTER_BOLD, sans:INTER_REG},
  all_qa_pass: results.every(r=>r.qa.pass), outputs: results }, null, 2));
