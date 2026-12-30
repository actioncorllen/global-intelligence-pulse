#!/usr/bin/env node
/**
 * PIA — generate an ORIGINAL, spec-accurate product REPRESENTATION (Strateloq-owned, not supplier-derived).
 * This is the §4 "independently created product representation based on verified specifications and geometry" pathway:
 * a lawful, original geometry-guide seed that unblocks compliant generation WITHOUT using restricted supplier imagery.
 * Fidelity = GEOMETRY_GUIDE (accurate to documented geometry; NOT a photoreal reproduction of the exact supplier unit).
 * Rasterised via Chromium (no rsvg in the image). Output feeds image-to-image/image-to-video as the seed; the final
 * photoreal output is validated against the registered Benchmark v1.0 and requires founder identity acceptance.
 *
 * Usage: node make-original-reference.mjs <outPng> [sizePx]
 */
import { writeFileSync, mkdirSync, existsSync } from 'node:fs';
import { dirname } from 'node:path';
import { createRequire } from 'node:module';
import { boxingDeviceSVG } from '../storefront-engine/engine.mjs';

const OUT = process.argv[2] || '/tmp/pia/boxing_original_representation.png';
const SIZE = Number(process.argv[3] || 1536);
if (!existsSync(dirname(OUT))) mkdirSync(dirname(OUT), { recursive: true });

// studio composition: neutral graduated backdrop + centred device (original illustration geometry)
const device = boxingDeviceSVG('#2E9BE0', '#5BD2F0').replace(/<\/?svg[^>]*>/g, '');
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
