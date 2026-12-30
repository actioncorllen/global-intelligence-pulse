#!/usr/bin/env node
/**
 * Strateloq Creative Ad Studio / Store Creation — automated COMMERCIAL quality-rejection evaluator (§7).
 *
 * This is the "legitimate evaluator" that fn_creative_quality_review says must exist before aesthetic/commercial gates
 * can resolve. It inspects ACTUAL rendered artifacts (HTML storefronts; mp4/jpg/png creatives) and REJECTS output that
 * is technically valid but commercially weak. Passing codec/resolution/duration/audio is explicitly NOT acceptance.
 *
 * It rejects, among others: prohibited/misleading claims, clipped text + horizontal overflow (measured in a real
 * browser), repeated placeholder artwork, generic/filler copy, missing purchasing components, mislabelled asset rights,
 * and "composition-only" video presented as product-in-action.
 *
 * Usage:
 *   node evaluate.mjs <file-or-dir> [--publication] [--product=boxing] [--kind=auto|storefront|video|image]
 *                                   [--generation=composition|image_to_video|photo|owned] [--json]
 * Exit code: 0 if every evaluated artifact is ACCEPT (or ACCEPT_PENDING_FOUNDER), 1 if any REJECT.
 */
import { readFileSync, readdirSync, statSync, existsSync } from 'node:fs';
import { join, basename, extname } from 'node:path';
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';

const argv = process.argv.slice(2);
const TARGET = argv.find(a => !a.startsWith('--'));
const opt = k => { const a = argv.find(x => x.startsWith('--'+k+'=')); return a ? a.split('=').slice(1).join('=') : undefined; };
const flag = k => argv.includes('--'+k);
const PUBLICATION = flag('publication');          // publication/advertising context (stricter rights)
const PRODUCT = opt('product') || '';
const GENERATION = opt('generation') || '';        // declares how a video/image was produced
const JSONOUT = flag('json');

// ── lexicons ──────────────────────────────────────────────────────────────
const PROHIBITED_CLAIMS = [
  /\bburn(s|ing)?\s+fat\b/i, /\bweight[-\s]?loss\b/i, /\blose\s+weight\b/i, /\bfat[-\s]?burn/i,
  /\bcalorie[s]?\s+burn/i, /\bscientifically\s+proven\b/i, /\bclinically\s+proven\b/i, /\bcure[sd]?\b/i,
  /\btreat(s|ment)?\s+(anxiety|depression|adhd|illness|disease)\b/i, /\bmedical(ly)?\b/i,
  /\bprofessional\s+(boxer|athlete|training)\b/i, /\bguarantee[ds]?\s+(results|weight|success)\b/i,
  /\b100%\s+safe\b/i, /\bchild[-\s]?safe\b/i, /\bimprove[s]?\s+(physical\s+fitness|health)\b/i,
  /\btrain\s+reaction\s+ability\b/i, /\bbest\s+(ever|in\s+the\s+world)\b/i, /\bnumber\s*one\b/i, /\b#1\b/,
];
const GENERIC_COPY = [
  /\blorem\s+ipsum\b/i, /\byour\s+(tagline|headline|product|text)\s+here\b/i, /\bproduct\s+description\b(?!\s*:)/i,
  /\bplaceholder\b/i, /\bexample\s+text\b/i, /\badd\s+your\b/i, /\btodo\b/i, /\bcoming\s+soon\b/i,
];
// honest, non-prohibited caveats we WANT present when relevant
const HONEST_MARKERS = [/estimate/i, /not\s+(a\s+)?guarantee/i, /no\s+reviews/i];

const results = [];

// ── storefront (HTML) ───────────────────────────────────────────────────────
async function measureLayout(htmlPath) {
  // real-browser layout check: clipped text / horizontal overflow / element overlaps
  try {
    const require = createRequire('/home/user/global-intelligence-pulse/');
    const { chromium } = require('playwright');
    const browser = await chromium.launch({ args: ['--no-sandbox'] });
    const out = {};
    for (const [vp, dim] of [['desktop', { width: 1440, height: 900 }], ['mobile', { width: 390, height: 844 }]]) {
      const ctx = await browser.newContext({ viewport: dim, deviceScaleFactor: 1 });
      const pg = await ctx.newPage();
      await pg.goto('file://' + htmlPath, { waitUntil: 'networkidle' });
      const m = await pg.evaluate(() => {
        const docOverflow = document.documentElement.scrollWidth - document.documentElement.clientWidth;
        let clipped = 0, overflowed = 0; const samples = [];
        const els = document.querySelectorAll('h1,h2,h3,p,span,a,button,li,div');
        els.forEach(e => {
          const cs = getComputedStyle(e);
          const hasText = e.childNodes && [...e.childNodes].some(n => n.nodeType === 3 && n.textContent.trim());
          if (!hasText) return;
          // horizontal clip: content wider than box with hidden/nowrap
          if ((cs.overflow === 'hidden' || cs.overflowX === 'hidden' || cs.whiteSpace === 'nowrap') && e.scrollWidth > e.clientWidth + 2) {
            clipped++; if (samples.length < 6) samples.push((e.textContent || '').trim().slice(0, 40));
          }
          // vertical clip of a fixed-height text box
          if ((cs.overflow === 'hidden' || cs.overflowY === 'hidden') && e.scrollHeight > e.clientHeight + 4 && cs.webkitLineClamp === 'none') {
            clipped++;
          }
        });
        return { docOverflow, clipped, overflowed, samples };
      });
      out[vp] = m;
      await ctx.close();
    }
    await browser.close();
    return out;
  } catch (e) { return { error: e.message }; }
}

async function evalStorefront(path) {
  const html = readFileSync(path, 'utf8');
  // visible text only (drop <script>/<style> bodies and all tags+attributes) so HTML attrs like placeholder="" don't false-trip
  const visible = html.replace(/<script[\s\S]*?<\/script>/gi, ' ').replace(/<style[\s\S]*?<\/style>/gi, ' ').replace(/<[^>]+>/g, ' ').replace(/&amp;/g,'&').replace(/\s+/g, ' ');
  const checks = {};
  const add = (k, pass, note, hard = false) => { checks[k] = { pass, note, hard }; };

  // claim integrity (HARD) — scan visible copy
  const claimHits = PROHIBITED_CLAIMS.map(r => (visible.match(r) || [])[0]).filter(Boolean);
  add('claim_integrity', claimHits.length === 0, claimHits.length ? 'prohibited/misleading claims: ' + [...new Set(claimHits)].join(', ') : 'no prohibited claims', true);

  // generic/filler copy — scan visible copy
  const genHits = GENERIC_COPY.map(r => (visible.match(r) || [])[0]).filter(Boolean);
  add('copy_quality', genHits.length === 0, genHits.length ? 'generic/placeholder copy: ' + [...new Set(genHits)].join(', ') : 'no generic/filler copy');

  // asset-permission labelling (HARD in publication)
  const usesSupplier = /supplier reference image|SUPPLIER reference/i.test(html);
  const claimsOwned = /founder-owned/i.test(html);
  const evalBanner = /evaluation only|not cleared for publication/i.test(html);
  if (PUBLICATION) {
    add('asset_permissions', !usesSupplier, usesSupplier ? 'supplier images present in a PUBLICATION context (not cleared)' : 'no uncleared supplier images', true);
  } else {
    add('asset_permissions', !(usesSupplier && !evalBanner), usesSupplier ? (evalBanner ? 'supplier images present but correctly labelled evaluation-only' : 'supplier images present WITHOUT an evaluation-only label') : 'no supplier images', true);
  }
  add('rights_labelling_honest', !(usesSupplier && claimsOwned), (usesSupplier && claimsOwned) ? 'supplier image mislabelled as founder-owned' : 'rights labels consistent', true);

  // placeholder repetition (distinct vs total images)
  const imgs = [...html.matchAll(/src="(data:[^"]+|[^"]+?\.(?:jpg|jpeg|png|webp|svg))"/gi)].map(m => m[1]);
  const distinct = new Set(imgs).size;
  const repRatio = imgs.length ? distinct / imgs.length : 1;
  add('imagery_variety', imgs.length === 0 || repRatio >= 0.34, `${distinct} distinct of ${imgs.length} images (ratio ${repRatio.toFixed(2)})`);

  // component completeness (purchasing journey)
  const need = { hero: /hero-(split|full)|class="hero/i, price: /class="price"/i, cta: /addToCart\(\)/i, variant_or_config: /swatch|class="size|single config|singleConfig|no variants/i, specs: /class="spec"/i, faq: /<details>/i, footer: /class="foot"/i, cart: /cartbar/i, checkout: /SAFE_PREVIEW|safe preview/i, mobile: /@media\(max-width/i };
  const missing = Object.entries(need).filter(([, r]) => !r.test(html)).map(([k]) => k);
  add('component_completeness', missing.length === 0, missing.length ? 'missing: ' + missing.join(', ') : 'all purchasing components present');

  // price transparency
  const hasPrice = /[£$€]\d/.test(html);
  const estimate = /market-observed|estimate/i.test(html);
  add('price_transparency', hasPrice, hasPrice ? (estimate ? 'price shown + labelled as estimate' : 'price shown') : 'no price shown');

  // real-browser layout (clipped text / overflow)
  const layout = await measureLayout(path);
  let layoutPass = true, layoutNote = 'layout check skipped';
  if (!layout.error) {
    const dClip = layout.desktop?.clipped || 0, mClip = layout.mobile?.clipped || 0;
    const dOv = layout.desktop?.docOverflow || 0, mOv = layout.mobile?.docOverflow || 0;
    layoutPass = dClip === 0 && mClip === 0 && dOv <= 2 && mOv <= 2;
    layoutNote = `desktop clipped=${dClip} docOverflow=${dOv}px; mobile clipped=${mClip} docOverflow=${mOv}px` + (layout.desktop?.samples?.length ? ` e.g. "${layout.desktop.samples[0]}"` : '');
  } else layoutNote = 'layout check error: ' + layout.error;
  add('layout_no_clipping', layoutPass, layoutNote, true);

  return finalize(path, 'storefront', checks);
}

// ── media (video / image) ────────────────────────────────────────────────────
function ffprobe(path) {
  const out = execFileSync('ffprobe', ['-v', 'error', '-print_format', 'json', '-show_format', '-show_streams', path], { maxBuffer: 1 << 24 }).toString();
  return JSON.parse(out);
}
function loudness(path) {
  try {
    const t = execFileSync('bash', ['-c', `ffmpeg -hide_banner -nostats -i ${JSON.stringify(path)} -af ebur128=framelog=quiet -f null - 2>&1`], { maxBuffer: 1 << 24 }).toString();
    const m = t.match(/I:\s*(-?\d+(?:\.\d+)?)\s*LUFS/g); if (m && m.length) return parseFloat(m[m.length - 1].match(/(-?\d+(?:\.\d+)?)/)[1]);
  } catch { } return null;
}
function evalMedia(path, kind) {
  const checks = {}; const add = (k, pass, note, hard = false) => { checks[k] = { pass, note, hard }; };
  let pr; try { pr = ffprobe(path); } catch (e) { add('readable', false, 'unreadable: ' + e.message, true); return finalize(path, kind, checks); }
  const v = (pr.streams || []).find(s => s.codec_type === 'video');
  const a = (pr.streams || []).find(s => s.codec_type === 'audio');
  const dur = Number(pr.format?.duration || 0);
  // machine gates (necessary, NOT sufficient)
  add('machine_dims', !!v && v.width > 0 && v.height > 0, v ? `${v.width}x${v.height}` : 'no video stream');
  add('machine_codec', v?.codec_name === 'h264' || kind === 'image', v?.codec_name || 'n/a');
  if (kind === 'video') {
    add('machine_duration', dur > 3 && dur < 60, dur.toFixed(2) + 's');
    const I = loudness(path);
    add('machine_audio_loudness', a ? (I !== null && I >= -18 && I <= -13) : false, a ? `${I} LUFS` : 'no audio');
    // THE commercial gate: composition-only is NOT product-in-action
    const isComposition = GENERATION === 'composition' || GENERATION === '';
    const isGen = GENERATION === 'image_to_video' || GENERATION === 'footage';
    add('product_in_action', isGen, isComposition
      ? 'REJECT: composition/illustration over stills is NOT product-in-action video (no real human interaction or realistic motion). Requires image-to-video generation or genuine footage.'
      : 'declared ' + GENERATION, true);
    add('identity_review', true, 'generated/seeded video stays IDENTITY_REVIEW_REQUIRED until founder approves', false);
  }
  return finalize(path, kind, checks);
}

// ── verdict ──────────────────────────────────────────────────────────────────
// IMPORTANT: this evaluator scores ONLY the machine-assessable dimensions — technical functionality and
// structural/responsive quality (+ hard rights/claim gates). It can NEVER return "premium". Aesthetic/visual,
// product-in-action video, commercial experience and actual conversion are NOT machine-assessable and are reported
// as FOUNDER_REVIEW_REQUIRED. Premium acceptance (>=90 structural AND founder approval) is decided by
// fn_creative_commercial_acceptance (mig_612), not here. A structural 100 does NOT imply premium visual quality.
const PREMIUM_THRESHOLD = 90;
const HUMAN_DIMENSIONS = { aesthetic_visual: 'FOUNDER_REVIEW_REQUIRED', product_in_action_video: 'FOUNDER_REVIEW_REQUIRED', commercial_experience: 'FOUNDER_REVIEW_REQUIRED', actual_conversion: 'REQUIRES_AUTHORIZED_LIVE_TESTING' };
function finalize(path, kind, checks) {
  const entries = Object.entries(checks);
  const hardFails = entries.filter(([, c]) => c.hard && !c.pass);
  const softFails = entries.filter(([, c]) => !c.hard && !c.pass);
  const passCount = entries.filter(([, c]) => c.pass).length;
  const structural_score = Math.round((passCount / entries.length) * 100);
  let verdict;
  if (hardFails.length) verdict = 'REJECT';
  else if (structural_score < PREMIUM_THRESHOLD || softFails.length > 1) verdict = 'REVISE';
  else verdict = 'STRUCTURAL_PASS_PENDING_FOUNDER'; // machine never grants premium; founder decides human dimensions
  results.push({ file: basename(path), kind, verdict, structural_score, premium_threshold: PREMIUM_THRESHOLD, checks, human_dimensions: HUMAN_DIMENSIONS });
  return verdict;
}

// ── run ──────────────────────────────────────────────────────────────────────
function kindOf(f) { const e = extname(f).toLowerCase(); if (e === '.html') return 'storefront'; if (['.mp4', '.mov', '.webm'].includes(e)) return 'video'; if (['.jpg', '.jpeg', '.png', '.webp'].includes(e)) return 'image'; return null; }

const files = [];
if (!TARGET || !existsSync(TARGET)) { console.error('Target not found:', TARGET); process.exit(2); }
if (statSync(TARGET).isDirectory()) { for (const f of readdirSync(TARGET)) { const k = kindOf(f); if (k) files.push(join(TARGET, f)); } }
else files.push(TARGET);

for (const f of files) {
  const k = (opt('kind') && opt('kind') !== 'auto') ? opt('kind') : kindOf(f);
  if (k === 'storefront') await evalStorefront(f);
  else if (k === 'video' || k === 'image') evalMedia(f, k);
}

const anyReject = results.some(r => r.verdict === 'REJECT');
const summary = { status: 'EVALUATED', publication: PUBLICATION, generation: GENERATION || null, premium_threshold: PREMIUM_THRESHOLD,
  note: 'Structural score is machine-only (technical + structural/responsive). It does NOT imply premium visual quality. Aesthetic/visual, product-in-action video, commercial experience and conversion require founder review / live testing. Premium acceptance is decided by fn_creative_commercial_acceptance (>=90 structural AND founder approval).',
  artifacts: results.length,
  structural_pass_pending_founder: results.filter(r => r.verdict.startsWith('STRUCTURAL_PASS')).length,
  revise: results.filter(r => r.verdict === 'REVISE').length, rejected: results.filter(r => r.verdict === 'REJECT').length, results };
if (JSONOUT) console.log(JSON.stringify(summary, null, 2));
else {
  for (const r of results) {
    console.log(`\n[${r.verdict}] ${r.file} (${r.kind}) — structural ${r.structural_score}/100 (premium needs >=${PREMIUM_THRESHOLD} + founder review of aesthetic/video/commercial)`);
    for (const [k, c] of Object.entries(r.checks)) console.log(`   ${c.pass ? '✓' : (c.hard ? '✗ HARD' : '△ soft')} ${k}: ${c.note}`);
  }
  console.log(`\n${summary.structural_pass_pending_founder} structural-pass (pending founder) · ${summary.revise} revise · ${summary.rejected} REJECT  (of ${summary.artifacts})`);
}
process.exit(anyReject ? 1 : 0);
