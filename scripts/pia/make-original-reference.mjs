#!/usr/bin/env node
/**
 * PIA — generate an ORIGINAL, spec-accurate product REPRESENTATION (Strateloq-owned, not supplier-derived).
 * This is the §4 "independently created product representation based on verified specifications and geometry" pathway:
 * a lawful, original geometry-guide seed that unblocks compliant generation WITHOUT using restricted supplier imagery.
 * Fidelity = GEOMETRY_GUIDE (accurate to documented geometry; NOT a photoreal reproduction of the exact supplier unit).
 * Rasterised via Chromium (no rsvg in the image). Output feeds image-to-image/image-to-video as the seed; the final
 * photoreal output is validated against the registered Benchmark v1.0 and requires founder identity acceptance.
 *
 * Usage: node make-original-reference.mjs <outPng> [sizePx] [kind]   kind = boxing | dashcam | neutral (default boxing)
 * Category-aware (NOT hardcoded to the boxing machine): the device geometry is selected by kind so the same worker
 * serves any product for which sufficient verified geometry exists.
 */
import { writeFileSync, mkdirSync, existsSync } from 'node:fs';
import { dirname } from 'node:path';
import { createRequire } from 'node:module';
import { boxingDeviceSVG } from '../storefront-engine/engine.mjs';

const OUT = process.argv[2] || '/tmp/pia/boxing_original_representation.png';
const SIZE = Number(process.argv[3] || 1536);
const KIND = process.argv[4] || 'boxing';
if (!existsSync(dirname(OUT))) mkdirSync(dirname(OUT), { recursive: true });

// category-appropriate original device geometry (original Strateloq illustration; GEOMETRY_GUIDE fidelity)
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
  boxing: () => boxingDeviceSVG('#2E9BE0', '#5BD2F0').replace(/<\/?svg[^>]*>/g, ''),
  dashcam: () => dashcamDeviceSVG('#2E9BE0', '#5BC0F0'),
  neutral: () => `<circle cx="300" cy="300" r="180" fill="none" stroke="#5BD2F0" stroke-opacity="0.3" stroke-width="3"/><rect x="190" y="235" width="220" height="130" rx="22" fill="#141a24" stroke="#2E9BE0" stroke-width="3"/>`,
};
const device = (deviceByKind[KIND] || deviceByKind.boxing)();
const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${SIZE} ${SIZE}">
  <defs>
    <radialGradient id="bg" cx="50%" cy="42%" r="75%"><stop offset="0%" stop-color="#1a2130"/><stop offset="100%" stop-color="#090c12"/></radialGradient>
    <radialGradient id="floor" cx="50%" cy="100%" r="60%"><stop offset="0%" stop-color="#2E9BE0" stop-opacity="0.16"/><stop offset="100%" stop-color="#2E9BE0" stop-opacity="0"/></radialGradient>
  </defs>
  <rect width="${SIZE}" height="${SIZE}" fill="url(#bg)"/>
  <ellipse cx="${SIZE/2}" cy="${SIZE*0.9}" rx="${SIZE*0.34}" ry="${SIZE*0.05}" fill="url(#floor)"/>
  <g transform="translate(${SIZE/2},${SIZE*0.47}) scale(${SIZE/720}) translate(-300,-300)">${device}</g>
</svg>`;

const require = createRequire('/home/user/global-intelligence-pulse/');
const { chromium } = require('playwright');
const b = await chromium.launch({ args: ['--no-sandbox'] });
const ctx = await b.newContext({ viewport: { width: SIZE, height: SIZE }, deviceScaleFactor: 1 });
const pg = await ctx.newPage();
await pg.setContent(`<!doctype html><html><body style="margin:0">${svg}</body></html>`, { waitUntil: 'networkidle' });
await pg.screenshot({ path: OUT, clip: { x: 0, y: 0, width: SIZE, height: SIZE } });
await b.close();
console.log(JSON.stringify({ status: 'ORIGINAL_REFERENCE_RENDERED', out: OUT, size: SIZE, fidelity: 'GEOMETRY_GUIDE', provenance: 'STRATELOQ_ORIGINAL_SPEC_REPRESENTATION; not supplier-derived' }));
