#!/usr/bin/env node
/**
 * PIA — generate an ORIGINAL, spec-accurate product REPRESENTATION (Strateloq-owned, not supplier-derived).
 * §4 pathway: a lawful, original geometry+materials representation that encodes VERIFIED product features (geometry,
 * component arrangement, controls, materials) in sufficient detail to drive reference-conditioned generation WITHOUT
 * using restricted supplier imagery. Verified features are established from the founder-approved Premium Product Imagery
 * Benchmark v1.0 (used here only as a product-fact reference for authoring — never fed to a generation model) + workspace
 * product intelligence. Fidelity = DETAILED_GEOMETRY_GUIDE. Rasterised via Chromium (no rsvg in the image). The final
 * photoreal output is validated against Benchmark v1.0 and requires founder identity acceptance.
 *
 * Usage: node make-original-reference.mjs <outPng> [sizePx] [kind]   kind = boxing | boxing_simple | dashcam | neutral
 */
import { writeFileSync, mkdirSync, existsSync } from 'node:fs';
import { dirname } from 'node:path';
import { createRequire } from 'node:module';
import { boxingDeviceSVG } from '../storefront-engine/engine.mjs';

const OUT = process.argv[2] || '/tmp/pia/boxing_original_representation.png';
const SIZE = Number(process.argv[3] || 1536);
const KIND = process.argv[4] || 'boxing';
if (!existsSync(dirname(OUT))) mkdirSync(dirname(OUT), { recursive: true });

// ---- High-fidelity Smart Music Boxing Machine representation (DETAILED_GEOMETRY_GUIDE) ----
// Verified features encoded: circular body with glossy-black outer rim + graphite segmented inner face with raised ribs
// between targets; six rubber striking pads in a hexagonal ring, each a 5-spoke "alloy-wheel" moulding with a central hub;
// a crisp beaded (individual-dot) blue LED ring around each pad; perforated dot-matrix speaker grilles in the interstitial
// zones around the centre; a round central control hub with a red 'P03' segment display and minus / play-pause / plus keys.
function boxingHiFiSVG(led = '#1E88E0', led2 = '#7FE0FF') {
  const cx = 300, cy = 300;
  const bodyR = 288, faceR = 250, ringR = 150, padR = 60, ledR = padR + 13, hubR = 46;
  const ang = [-90, -30, 30, 90, 150, 210];
  const rad = d => (d * Math.PI) / 180;
  const P = d => [cx + ringR * Math.cos(rad(d)), cy + ringR * Math.sin(rad(d))];
  let s = '';

  // --- body: glossy black outer rim + graphite segmented inner face ---
  s += `<circle cx="${cx}" cy="${cy}" r="${bodyR}" fill="url(#rim)" stroke="#000" stroke-width="2"/>`;
  s += `<circle cx="${cx}" cy="${cy}" r="${bodyR - 14}" fill="url(#face)"/>`;
  // raised segment ribs radiating between pads (six spokes of the body)
  for (const a of [-60, 0, 60, 120, 180, 240]) {
    const [x1, y1] = [cx + (hubR + 8) * Math.cos(rad(a)), cy + (hubR + 8) * Math.sin(rad(a))];
    const [x2, y2] = [cx + (faceR + 6) * Math.cos(rad(a)), cy + (faceR + 6) * Math.sin(rad(a))];
    s += `<line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}" stroke="#2b3340" stroke-width="16" stroke-linecap="round" opacity="0.8"/>`;
    s += `<line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}" stroke="#39414f" stroke-width="4" stroke-linecap="round" opacity="0.7"/>`;
  }

  // --- perforated dot-matrix speaker grilles in the interstitial zones (near centre, between pads) ---
  for (const a of [-60, 0, 60, 120, 180, 240]) {
    const gx = cx + 104 * Math.cos(rad(a)), gy = cy + 104 * Math.sin(rad(a));
    let dots = '';
    for (let r = 0; r < 5; r++) for (let c = 0; c < 5; c++) {
      const px = gx + (c - 2) * 7.5, py = gy + (r - 2) * 7.5;
      if (Math.hypot(px - gx, py - gy) <= 17) dots += `<circle cx="${px.toFixed(1)}" cy="${py.toFixed(1)}" r="1.5" fill="#05070b"/>`;
    }
    s += `<g transform="rotate(${a} ${gx} ${gy})">${dots}</g>`;
  }

  // --- six targets: beaded LED ring + rubber 5-spoke alloy pad ---
  for (const a of ang) {
    const [x, y] = P(a);
    // beaded LED ring (individual dots) with glow
    let leds = '';
    const N = 40;
    for (let i = 0; i < N; i++) {
      const t = (i / N) * 360;
      const lx = x + ledR * Math.cos(rad(t)), ly = y + ledR * Math.sin(rad(t));
      leds += `<circle cx="${lx.toFixed(1)}" cy="${ly.toFixed(1)}" r="2.3" fill="${led2}"/>`;
    }
    s += `<circle cx="${x}" cy="${y}" r="${ledR}" fill="none" stroke="${led}" stroke-width="7" opacity="0.55" filter="url(#glow)"/>`;
    s += `<g filter="url(#glow)">${leds}</g>`;
    // rubber pad base
    s += `<circle cx="${x}" cy="${y}" r="${padR}" fill="url(#pad)" stroke="#05070b" stroke-width="3"/>`;
    // 5-spoke alloy-wheel moulding
    let spokes = '';
    for (let k = 0; k < 5; k++) {
      const sa = -90 + k * 72;
      const [sx, sy] = [x + (padR - 8) * Math.cos(rad(sa)), y + (padR - 8) * Math.sin(rad(sa))];
      spokes += `<line x1="${x}" y1="${y}" x2="${sx.toFixed(1)}" y2="${sy.toFixed(1)}" stroke="#05070b" stroke-width="9" stroke-linecap="round"/>`;
      spokes += `<line x1="${x}" y1="${y}" x2="${sx.toFixed(1)}" y2="${sy.toFixed(1)}" stroke="#2a3038" stroke-width="3" stroke-linecap="round"/>`;
    }
    s += spokes;
    s += `<circle cx="${x}" cy="${y}" r="${padR - 6}" fill="none" stroke="#05070b" stroke-width="4"/>`;
    s += `<circle cx="${x}" cy="${y}" r="11" fill="#1c2128" stroke="#05070b" stroke-width="2"/>`;
    s += `<circle cx="${x - 4}" cy="${y - 4}" r="3" fill="rgba(255,255,255,0.25)"/>`; // subtle highlight
  }

  // --- central control hub: round, recessed, with red 'P03' display + buttons ---
  s += `<circle cx="${cx}" cy="${cy}" r="${hubR}" fill="url(#hub)" stroke="#05070b" stroke-width="3"/>`;
  s += `<rect x="${cx - 30}" y="${cy - 26}" width="60" height="22" rx="4" fill="#0a0d12" stroke="#05070b" stroke-width="1.5"/>`;
  s += `<text x="${cx}" y="${cy - 9}" text-anchor="middle" font-family="DejaVu Sans Mono, monospace" font-size="16" font-weight="700" fill="#ff3b30" letter-spacing="1">P03</text>`;
  const by = cy + 16;
  s += `<circle cx="${cx - 22}" cy="${by}" r="9" fill="#14181f" stroke="#05070b" stroke-width="1.5"/><line x1="${cx - 27}" y1="${by}" x2="${cx - 17}" y2="${by}" stroke="#9aa3ad" stroke-width="2"/>`;
  s += `<circle cx="${cx}" cy="${by}" r="10" fill="#14181f" stroke="#05070b" stroke-width="1.5"/><path d="M ${cx - 3} ${by - 4} L ${cx + 3} ${by} L ${cx - 3} ${by + 4} Z" fill="#9aa3ad"/><line x1="${cx + 3.5}" y1="${by - 4}" x2="${cx + 3.5}" y2="${by + 4}" stroke="#9aa3ad" stroke-width="1.6"/>`;
  s += `<circle cx="${cx + 22}" cy="${by}" r="9" fill="#14181f" stroke="#05070b" stroke-width="1.5"/><line x1="${cx + 17}" y1="${by}" x2="${cx + 27}" y2="${by}" stroke="#9aa3ad" stroke-width="2"/><line x1="${cx + 22}" y1="${by - 5}" x2="${cx + 22}" y2="${by + 5}" stroke="#9aa3ad" stroke-width="2"/>`;

  return s;
}

function dashcamDeviceSVG(a, a2) {
  return `<g>
    <rect x="120" y="250" width="360" height="130" rx="26" fill="#14181f" stroke="#05070b" stroke-width="3"/>
    <rect x="140" y="268" width="150" height="94" rx="10" fill="#0e1320"/>
    <circle cx="420" cy="315" r="62" fill="#0a0e14" stroke="${a}" stroke-width="5"/>
    <circle cx="420" cy="315" r="40" fill="#05070b"/><circle cx="420" cy="315" r="20" fill="none" stroke="${a2}" stroke-width="4"/>
    <circle cx="405" cy="300" r="7" fill="rgba(255,255,255,0.8)"/>
    <rect x="150" y="380" width="120" height="70" rx="12" fill="#14181f" stroke="#05070b" stroke-width="2"/>
    <circle cx="210" cy="415" r="26" fill="#0a0e14" stroke="${a}" stroke-width="3"/><circle cx="210" cy="415" r="10" fill="#05070b"/>
    <rect x="238" y="214" width="26" height="40" rx="6" fill="#0c0f15"/>
  </g>`;
}
const deviceByKind = {
  boxing: () => boxingHiFiSVG(),
  boxing_simple: () => boxingDeviceSVG('#2E9BE0', '#5BD2F0').replace(/<\/?svg[^>]*>/g, ''),
  dashcam: () => dashcamDeviceSVG('#2E9BE0', '#5BC0F0'),
  neutral: () => `<circle cx="300" cy="300" r="180" fill="none" stroke="#5BD2F0" stroke-opacity="0.3" stroke-width="3"/><rect x="190" y="235" width="220" height="130" rx="22" fill="#141a24" stroke="#2E9BE0" stroke-width="3"/>`,
};
const device = (deviceByKind[KIND] || deviceByKind.boxing)();
const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${SIZE} ${SIZE}">
  <defs>
    <radialGradient id="bg" cx="50%" cy="42%" r="78%"><stop offset="0%" stop-color="#171d28"/><stop offset="100%" stop-color="#070a0f"/></radialGradient>
    <radialGradient id="floor" cx="50%" cy="100%" r="60%"><stop offset="0%" stop-color="#1E88E0" stop-opacity="0.18"/><stop offset="100%" stop-color="#1E88E0" stop-opacity="0"/></radialGradient>
    <radialGradient id="rim" cx="42%" cy="34%" r="75%"><stop offset="0%" stop-color="#2a2f37"/><stop offset="70%" stop-color="#0c0f14"/><stop offset="100%" stop-color="#05070b"/></radialGradient>
    <radialGradient id="face" cx="44%" cy="36%" r="78%"><stop offset="0%" stop-color="#3a424e"/><stop offset="60%" stop-color="#242a33"/><stop offset="100%" stop-color="#121720"/></radialGradient>
    <radialGradient id="pad" cx="40%" cy="34%" r="75%"><stop offset="0%" stop-color="#363d46"/><stop offset="60%" stop-color="#1c2129"/><stop offset="100%" stop-color="#0a0d12"/></radialGradient>
    <radialGradient id="hub" cx="42%" cy="34%" r="78%"><stop offset="0%" stop-color="#2a303a"/><stop offset="100%" stop-color="#0a0d12"/></radialGradient>
    <filter id="glow" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="2.4" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
  </defs>
  <rect width="${SIZE}" height="${SIZE}" fill="url(#bg)"/>
  <ellipse cx="${SIZE/2}" cy="${SIZE*0.9}" rx="${SIZE*0.34}" ry="${SIZE*0.05}" fill="url(#floor)"/>
  <g transform="translate(${SIZE/2},${SIZE*0.47}) scale(${SIZE/640}) translate(-300,-300)">${device}</g>
</svg>`;

const require = createRequire('/home/user/global-intelligence-pulse/');
const { chromium } = require('playwright');
const b = await chromium.launch({ args: ['--no-sandbox'] });
const ctx = await b.newContext({ viewport: { width: SIZE, height: SIZE }, deviceScaleFactor: 1 });
const pg = await ctx.newPage();
await pg.setContent(`<!doctype html><html><body style="margin:0">${svg}</body></html>`, { waitUntil: 'networkidle' });
await pg.screenshot({ path: OUT, clip: { x: 0, y: 0, width: SIZE, height: SIZE } });
await b.close();
console.log(JSON.stringify({ status: 'ORIGINAL_REFERENCE_RENDERED', out: OUT, size: SIZE, kind: KIND, fidelity: KIND === 'boxing' ? 'DETAILED_GEOMETRY_GUIDE' : 'GEOMETRY_GUIDE', provenance: 'STRATELOQ_ORIGINAL_SPEC_REPRESENTATION; not supplier-derived' }));
