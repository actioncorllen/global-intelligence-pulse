#!/usr/bin/env node
/**
 * Strateloq Creative Ad Studio — self-hosted conventional video compositor (reusable render-worker runtime).
 *
 * Consumes a render_spec (scenes + brand + formats) and produces a real .mp4 per platform format using ONLY
 * conventional composition tools already present in the environment (ImageMagick for synthetic frame assets,
 * ffmpeg for motion/transitions/overlays/audio/encoding). NO paid generative-AI calls, no network, no external
 * model. This is the execution runtime for media_video_jobs.render_spec -> render_asset_ref.
 *
 * Scene assembly, timeline, authorized/synthetic asset ingestion, text overlays + captions, transitions,
 * branding, synthetic soundtrack, and platform formatting (vertical/square/landscape) are all demonstrated.
 *
 * Usage: node compositor.mjs <spec.json|--demo> <outDir>
 */
import { execFileSync } from 'node:child_process';
import { writeFileSync, mkdirSync, existsSync, statSync } from 'node:fs';
import { join } from 'node:path';

const FONT_BOLD = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf';
const FONT_REG  = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';
const FPS = 30, T = 0.5; // transition seconds

const DEMO_SPEC = {
  brand: { name: 'STRATELOQ', tagline: 'Considered gear, honestly described',
           ink: '#FBFAF8', bg0: '#14120F', bg1: '#2E2A26', accent: '#C8A96A' },
  watermark: 'SYNTHETIC TEST FIXTURE \u00B7 NOT A COMMERCIAL AD',
  scenes: [
    { dur: 3.2, kind: 'intro',   headline: 'STRATELOQ',           sub: 'Store & Creative Studio' },
    { dur: 3.0, kind: 'feature', headline: 'Built in-house',       sub: 'Scene assembly \u00B7 motion \u00B7 transitions' },
    { dur: 3.0, kind: 'benefit', headline: 'No paid AI needed',    sub: 'Authorized & synthetic assets only' },
    { dur: 3.4, kind: 'cta',     headline: 'Compose. Render. Ship.', sub: 'strateloq.com' },
  ],
  formats: [
    { key: 'vertical',  w: 1080, h: 1920 },
    { key: 'square',    w: 1080, h: 1080 },
    { key: 'landscape', w: 1920, h: 1080 },
  ],
};

function run(bin, args) { return execFileSync(bin, args, { stdio: ['ignore','pipe','pipe'] }); }

// Compose one fully-rendered synthetic scene still (background + synthetic product glyph + baked text + brand + watermark).
function composeScene(spec, scene, fmt, outPng) {
  const { w, h } = fmt, b = spec.brand;
  const cx = Math.round(w/2), cy = Math.round(h/2);
  const unit = Math.min(w, h);
  const hp = Math.round(unit * (w>h?0.062:0.072)); // headline pt
  const sp = Math.round(unit * 0.030);             // sub pt
  const bp = Math.round(unit * 0.024);             // brand pt
  const wp = Math.round(unit * 0.017);             // watermark pt
  // synthetic "device" glyph geometry (a dash-cam-like body + lens) — purely drawn, owned
  const bw = Math.round(unit*0.30), bh = Math.round(unit*0.17);
  const bx0 = cx-Math.round(bw/2), by0 = cy-Math.round(bh/2)-Math.round(unit*0.02);
  const bx1 = cx+Math.round(bw/2), by1 = by0+bh;
  const lr = Math.round(unit*0.052);
  const args = [
    '-size', `${w}x${h}`,
    `gradient:${b.bg0}-${b.bg1}`,
    // vignette-ish accent bar
    '-fill', b.accent, '-draw', `rectangle 0,${h-Math.round(unit*0.012)} ${w},${h}`,
  ];
  if (scene.kind !== 'intro' && scene.kind !== 'cta') {
    // draw synthetic product body + lens
    args.push('-fill', '#0C0B0A', '-stroke', b.accent, '-strokewidth', String(Math.max(2,Math.round(unit*0.004))),
      '-draw', `roundrectangle ${bx0},${by0} ${bx1},${by1} ${Math.round(unit*0.02)},${Math.round(unit*0.02)}`,
      '-fill', '#1C1A17', '-stroke', b.ink, '-strokewidth', String(Math.max(2,Math.round(unit*0.0035))),
      '-draw', `circle ${cx},${cy-Math.round(unit*0.02)} ${cx+lr},${cy-Math.round(unit*0.02)}`,
      '-fill', b.accent, '-stroke', 'none',
      '-draw', `circle ${cx},${cy-Math.round(unit*0.02)} ${cx+Math.round(lr*0.35)},${cy-Math.round(unit*0.02)}`);
  }
  // headline
  args.push('-stroke','none','-font', FONT_BOLD, '-pointsize', String(hp), '-fill', b.ink,
    '-gravity', 'north', '-annotate', `+0+${Math.round(h*0.14)}`, scene.headline);
  // sub
  args.push('-font', FONT_REG, '-pointsize', String(sp), '-fill', b.ink,
    '-gravity', 'south', '-annotate', `+0+${Math.round(h*0.20)}`, scene.sub);
  // brand wordmark
  args.push('-font', FONT_BOLD, '-pointsize', String(bp), '-fill', b.accent,
    '-gravity', 'south', '-annotate', `+0+${Math.round(h*0.085)}`, b.name + '  \u00B7  ' + b.tagline);
  // watermark
  args.push('-font', FONT_REG, '-pointsize', String(wp), '-fill', '#9A9488',
    '-gravity', 'north', '-annotate', `+0+${Math.round(h*0.03)}`, spec.watermark);
  args.push(outPng);
  run('convert', args);
}

function renderFormat(spec, fmt, outDir) {
  const scenes = spec.scenes;
  const pngs = scenes.map((s,i)=>{ const p = join(outDir, `scene_${fmt.key}_${i}.png`); composeScene(spec, s, fmt, p); return p; });
  const total = scenes.reduce((a,s)=>a+s.dur,0) - T*(scenes.length-1);
  const inputs = [];
  // one still frame per input (NO -loop/-t): zoompan d= then produces exactly that many frames from the single frame,
  // so clip duration = d/fps (avoids the zoompan "d frames per input frame" multiplication trap).
  pngs.forEach((p)=>{ inputs.push('-i',p); });
  inputs.push('-f','lavfi','-t',String(total.toFixed(2)),'-i',`sine=frequency=174:sample_rate=44100`);
  // per-scene zoompan (Ken Burns motion) then xfade chain
  const parts = [];
  scenes.forEach((s,i)=>{
    const frames = Math.round(s.dur*FPS);
    parts.push(`[${i}:v]zoompan=z='min(zoom+0.0010,1.10)':d=${frames}:x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':s=${fmt.w}x${fmt.h}:fps=${FPS},setsar=1,format=yuv420p[v${i}]`);
  });
  const trans = ['fade','wipeleft','fade','slideup','fade'];
  let prev = 'v0', combined = scenes[0].dur;
  for (let i=1;i<scenes.length;i++){
    const off = (combined - T).toFixed(3);
    const lbl = (i===scenes.length-1) ? 'vout' : `x${i}`;
    parts.push(`[${prev}][v${i}]xfade=transition=${trans[(i-1)%trans.length]}:duration=${T}:offset=${off}[${lbl}]`);
    prev = lbl; combined = combined + scenes[i].dur - T;
  }
  const aIdx = scenes.length;
  parts.push(`[${aIdx}:a]volume=0.05,afade=t=in:d=0.8,afade=t=out:st=${(total-0.8).toFixed(2)}:d=0.8[aout]`);
  const out = join(outDir, `strateloq_ad_${fmt.key}.mp4`);
  const args = ['-y', ...inputs, '-filter_complex', parts.join(';'),
    '-map','[vout]','-map','[aout]','-c:v','libx264','-profile:v','high',
    '-pix_fmt','yuv420p','-c:a','aac','-b:a','128k','-movflags','+faststart','-r',String(FPS),'-preset','veryfast','-crf','23', out];
  run('ffmpeg', ['-hide_banner','-loglevel','error', ...args]);
  const probe = JSON.parse(run('ffprobe', ['-v','error','-print_format','json','-show_format','-show_streams', out]).toString());
  const v = probe.streams.find(s=>s.codec_type==='video'), a = probe.streams.find(s=>s.codec_type==='audio');
  return { format: fmt.key, file: out, bytes: statSync(out).size,
    width: v.width, height: v.height, codec: v.codec_name, duration: Number(probe.format.duration).toFixed(2),
    fps: FPS, audio: a?a.codec_name:null, scenes: scenes.length };
}

const specArg = process.argv[2] || '--demo';
const outDir = process.argv[3] || '/tmp/adrender';
if (!existsSync(outDir)) mkdirSync(outDir, { recursive: true });
const spec = specArg==='--demo' ? DEMO_SPEC : JSON.parse(run('cat',[specArg]).toString());
const results = spec.formats.map(f=>renderFormat(spec, f, outDir));
console.log(JSON.stringify({ status:'RENDERED', runtime:'self-hosted-ffmpeg-imagemagick', paid_generative_ai:false, outputs: results }, null, 2));
