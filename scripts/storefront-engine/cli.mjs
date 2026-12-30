#!/usr/bin/env node
/**
 * Reusable storefront engine CLI.
 *   node cli.mjs <productKey> <outDir> [photosDir] [mode] [designsCSV]
 *     productKey : key in catalog.mjs (boxing | dashcam | ...)
 *     photosDir  : optional dir of images used in photographic slots
 *     mode       : owned | supplier_eval | concept   (default concept; owned when photosDir looks owned)
 *     designsCSV : MINIMALIST,CONVERSION,TECH (default all three)
 *
 * Renders the SAME product through every design system with ONE engine (no per-product code).
 */
import { writeFileSync, mkdirSync, existsSync, readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { composeStorefront, makeMediaResolver } from './engine.mjs';
import { CATALOG } from './catalog.mjs';

const productKey = process.argv[2] || 'boxing';
const OUT = process.argv[3] || '/tmp/storefront-engine';
const photosDir = process.argv[4] || '';
const mode = process.argv[5] || (photosDir ? 'supplier_eval' : 'concept');
const designs = (process.argv[6] || 'MINIMALIST,CONVERSION,TECH').split(',').map(s=>s.trim()).filter(Boolean);

const pr = CATALOG[productKey];
if (!pr) { console.error('Unknown product key:', productKey, '— available:', Object.keys(CATALOG).join(', ')); process.exit(1); }
if (!existsSync(OUT)) mkdirSync(OUT, { recursive: true });

const MIME = { '.jpg':'image/jpeg', '.jpeg':'image/jpeg', '.png':'image/png', '.webp':'image/webp' };
const photos = (photosDir && existsSync(photosDir))
  ? readdirSync(photosDir).filter(f => MIME[f.slice(f.lastIndexOf('.')).toLowerCase()]).sort()
      .map(f => 'data:'+MIME[f.slice(f.lastIndexOf('.')).toLowerCase()]+';base64,'+readFileSync(join(photosDir,f)).toString('base64'))
  : [];

const manifest = designs.map(design => {
  const media = makeMediaResolver({ photos, mode, category: pr.category });
  const html = composeStorefront(pr, { design, media });
  const file = join(OUT, `store_${productKey}_${design}.html`);
  writeFileSync(file, html);
  return { product: productKey, design, file, bytes: html.length, photoMode: media.photoMode, mode };
});

console.log(JSON.stringify({ status:'RENDERED', engine:'reusable-category-aware', product: pr.title, category: pr.category, photos: photos.length, mode, stores: manifest }, null, 2));
