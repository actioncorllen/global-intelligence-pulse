import { createRequire } from 'node:module';
const require = createRequire('/home/user/global-intelligence-pulse/');
const { chromium } = require('playwright');
import { readdirSync } from 'node:fs';
import { join } from 'node:path';
const dir = process.argv[2];
const files = readdirSync(dir).filter(f=>f.startsWith('store_')&&f.endsWith('.html'));
const browser = await chromium.launch({ args:['--no-sandbox'] });
for (const f of files){
  const key = f.replace('store_','').replace('.html','');
  const url = 'file://'+join(dir,f);
  // desktop
  let ctx = await browser.newContext({ viewport:{width:1440,height:900}, deviceScaleFactor:2 });
  let pg = await ctx.newPage(); await pg.goto(url,{waitUntil:'networkidle'}); await pg.addStyleTag({content:'.cartbar{display:none!important}'}); await pg.waitForTimeout(400);
  await pg.screenshot({ path: join(dir,`shot_${key}_desktop.png`), fullPage:true }); await ctx.close();
  // mobile
  ctx = await browser.newContext({ viewport:{width:390,height:844}, deviceScaleFactor:2 });
  pg = await ctx.newPage(); await pg.goto(url,{waitUntil:'networkidle'}); await pg.addStyleTag({content:'.cartbar{display:none!important}'}); await pg.waitForTimeout(400);
  await pg.screenshot({ path: join(dir,`shot_${key}_mobile.png`), fullPage:true }); await ctx.close();
  console.log('shot',key);
}
await browser.close();
