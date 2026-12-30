// Conceptual illustrative scene generator (ImageMagick). All scenes are clearly-labelled vector artwork — NOT product
// photos. Distinct scene types avoid repetition. Per-direction palette; rim-light glow + soft shadow for premium feel.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
const run=(bin,args)=>execFileSync(bin,args,{stdio:['ignore','pipe','pipe'],maxBuffer:1<<26});
const FONT_SANS=(()=>{try{return run('fc-match',['-f','%{file}','DejaVu Sans']).toString().trim();}catch{return'';}})();
const FONT_SANS_B=(()=>{try{return run('fc-match',['-f','%{file}','DejaVu Sans:bold']).toString().trim();}catch{return'';}})();
export const b64=png=>'data:image/png;base64,'+readFileSync(png).toString('base64');
const isDark=hex=>{const n=parseInt(hex.slice(1),16);const r=(n>>16)&255,g=(n>>8)&255,b=n&255;return (0.2126*r+0.7152*g+0.0722*b)<96;};

function glowCenter(p){ return isDark(p.bg) ? '#241E14' : p.surface; }

function deviceDraw(p,cx,cy,s,dark){
  const bw=Math.round(520*s),bh=Math.round(300*s),r=Math.round(30*s),lr=Math.round(92*s);
  const x0=cx-(bw>>1),y0=cy-(bh>>1),x1=cx+(bw>>1),y1=cy+(bh>>1),sw=Math.max(2,Math.round(7*s));
  return [
    '-fill','rgba(0,0,0,0.14)','-stroke','none','-draw',`ellipse ${cx},${y1+Math.round(40*s)} ${Math.round(bw*0.6)},${Math.round(24*s)} 0,360`,
    '-fill',p.ink,'-draw',`roundrectangle ${cx-Math.round(38*s)},${y0-Math.round(42*s)} ${cx+Math.round(38*s)},${y0+Math.round(6*s)} ${Math.round(7*s)},${Math.round(7*s)}`,
    '-fill',dark?'#201F22':'#23201C','-stroke',p.accent,'-strokewidth',String(sw),'-draw',`roundrectangle ${x0},${y0} ${x1},${y1} ${r},${r}`,
    '-fill','#05070A','-stroke',p.ink,'-strokewidth',String(Math.max(2,Math.round(5*s))),'-draw',`circle ${cx},${cy} ${cx+lr},${cy}`,
    '-fill','#10121A','-stroke','none','-draw',`circle ${cx},${cy} ${cx+Math.round(lr*0.62)},${cy}`,
    '-fill','none','-stroke',p.accent,'-strokewidth',String(Math.max(2,Math.round(6*s))),'-draw',`circle ${cx},${cy} ${cx+Math.round(lr*0.42)},${cy}`,
    '-fill','rgba(255,255,255,0.85)','-stroke','none','-draw',`circle ${cx-Math.round(lr*0.28)},${cy-Math.round(lr*0.30)} ${cx-Math.round(lr*0.28)+Math.round(12*s)},${cy-Math.round(lr*0.30)}`,
    '-fill',p.accent,'-draw',`circle ${x1-Math.round(42*s)},${y0+Math.round(38*s)} ${x1-Math.round(42*s)+Math.round(8*s)},${y0+Math.round(38*s)}`,
  ];
}
function label(p,w,h,txt){ return ['-gravity','SouthEast','-font',FONT_SANS,'-pointsize',String(Math.round(Math.min(w,h)*0.03)),'-fill',p.muted,'-annotate',`+${Math.round(w*0.035)}+${Math.round(h*0.05)}`,txt]; }

export function produce(dir, scene, w, h, out){
  const p=dir.palette, dark=isDark(p.bg), cx=Math.round(w/2), cy=Math.round(h*0.5);
  const a=['-size',`${w}x${h}`,`radial-gradient:${glowCenter(p)}-${p.bg}`];
  const s=Math.min(w,h)*0.0016;
  if(scene==='hero'){ a.push(...deviceDraw(p,cx,Math.round(h*0.52),s*1.05,dark)); }
  else if(scene==='detail'){ // large lens macro
    const lr=Math.round(Math.min(w,h)*0.33);
    a.push('-fill','#05070A','-stroke',p.ink,'-strokewidth',String(Math.max(2,Math.round(w*0.004))),'-draw',`circle ${cx},${cy} ${cx+lr},${cy}`);
    a.push('-fill','#0E131B','-stroke','none','-draw',`circle ${cx},${cy} ${cx+Math.round(lr*0.72)},${cy}`);
    a.push('-fill','none','-stroke',p.accent,'-strokewidth',String(Math.max(2,Math.round(w*0.006))),'-draw',`circle ${cx},${cy} ${cx+Math.round(lr*0.5)},${cy}`);
    a.push('-fill','#141A24','-stroke','none','-draw',`circle ${cx},${cy} ${cx+Math.round(lr*0.3)},${cy}`);
    a.push('-fill','rgba(255,255,255,0.9)','-draw',`circle ${cx-Math.round(lr*0.3)},${cy-Math.round(lr*0.32)} ${cx-Math.round(lr*0.3)+Math.round(w*0.02)},${cy-Math.round(lr*0.32)}`);
  }
  else if(scene==='coverage'){ // top-view car + 3 channel cones (front/cabin/rear)
    const bw=Math.round(w*0.22),bh=Math.round(h*0.5),bx=cx-(bw>>1),by=cy-(bh>>1);
    // view cones (semi-transparent accent)
    const ac=p.accent;
    a.push('-fill',ac+'33','-stroke','none','-draw',`polygon ${cx},${by} ${bx-Math.round(w*0.14)},${by-Math.round(h*0.18)} ${bx+bw+Math.round(w*0.14)},${by-Math.round(h*0.18)}`); // front
    a.push('-fill',ac+'22','-draw',`polygon ${cx},${by+bh} ${bx-Math.round(w*0.14)},${by+bh+Math.round(h*0.18)} ${bx+bw+Math.round(w*0.14)},${by+bh+Math.round(h*0.18)}`); // rear
    a.push('-fill',ac+'1f','-draw',`ellipse ${cx},${cy} ${Math.round(w*0.1)},${Math.round(h*0.08)} 0,360`); // cabin
    // car body
    a.push('-fill',dark?'#1A1C22':'#EDE6DA','-stroke',p.accent,'-strokewidth',String(Math.max(2,Math.round(w*0.004))),'-draw',`roundrectangle ${bx},${by} ${bx+bw},${by+bh} ${Math.round(w*0.03)},${Math.round(w*0.03)}`);
    a.push('-fill',dark?'#0E1014':'#D8CFC0','-stroke','none','-draw',`roundrectangle ${bx+Math.round(bw*0.12)},${by+Math.round(bh*0.1)} ${bx+bw-Math.round(bw*0.12)},${by+Math.round(bh*0.3)} 6,6`); // windshield
    // camera dots at 3 points
    [[cx,by+Math.round(bh*0.12)],[cx,cy],[cx,by+bh-Math.round(bh*0.08)]].forEach(([dx,dy])=>a.push('-fill',p.accent,'-stroke','none','-draw',`circle ${dx},${dy} ${dx+Math.round(w*0.01)},${dy}`));
    a.push('-font',FONT_SANS_B,'-pointsize',String(Math.round(h*0.04)),'-fill',p.muted,'-gravity','NorthWest','-annotate',`+${Math.round(w*0.06)}+${Math.round(h*0.1)}`,'FRONT','-annotate',`+${Math.round(w*0.06)}+${Math.round(h*0.48)}`,'CABIN','-annotate',`+${Math.round(w*0.06)}+${Math.round(h*0.84)}`,'REAR');
  }
  else if(scene==='trio'){ // three channel modules in a row
    const gap=Math.round(w*0.06), mw=Math.round((w-gap*4)/3);
    for(let i=0;i<3;i++){ const mx=gap+i*(mw+gap)+Math.round(mw/2); a.push(...deviceDraw(p,mx,cy,s*0.52,dark)); }
    a.push('-font',FONT_SANS,'-pointsize',String(Math.round(h*0.05)),'-fill',p.muted,'-gravity','South','-annotate',`+0+${Math.round(h*0.08)}`,'Front \u00B7 Cabin \u00B7 Rear');
  }
  else if(scene==='mount'){ // windshield mount abstract
    a.push('-fill',dark?'#121418':'#E7E0D4','-stroke','none','-draw',`polygon 0,${Math.round(h*0.22)} ${w},${Math.round(h*0.06)} ${w},${h} 0,${h}`); // dashboard
    a.push('-stroke',p.accent,'-strokewidth',String(Math.max(2,Math.round(w*0.003))),'-fill','none','-draw',`line 0,${Math.round(h*0.2)} ${w},${Math.round(h*0.04)}`); // windshield edge
    a.push(...deviceDraw(p,cx,Math.round(h*0.32),s*0.7,dark));
    // road vanishing lines
    a.push('-stroke',p.muted,'-strokewidth','2','-fill','none','-draw',`line ${Math.round(w*0.4)},${h} ${Math.round(w*0.47)},${Math.round(h*0.5)}`,'-draw',`line ${Math.round(w*0.6)},${h} ${Math.round(w*0.53)},${Math.round(h*0.5)}`);
  }
  else if(scene==='night'){ // low-light motif
    a[2]=`radial-gradient:#15110A-${dark?'#050505':'#0B0B0D'}`;
    a.push(...deviceDraw(p,cx,cy,s*0.95,true));
    a.push('-fill',p.accent+'55','-stroke','none','-draw',`polygon ${cx},${cy} ${Math.round(w*0.1)},${h} ${Math.round(w*0.9)},${h}`); // soft beam
  }
  else if(scene==='incar'){ // windshield POV with mounted dash cam + road at dusk (Vantage Road hero)
    a[2]=`gradient:#1C2A44-#0A0E16`;
    const ry=Math.round(h*0.52);
    a.push('-fill','#30405f','-stroke','none','-draw',`rectangle 0,${ry-3} ${w},${ry+3}`); // horizon glow
    for(let i=0;i<7;i++){const bx=Math.round(w*(0.06+i*0.13));const bh=Math.round(h*(0.05+0.055*((i*7)%3)));a.push('-fill','#141f30','-draw',`rectangle ${bx},${ry-bh} ${bx+Math.round(w*0.08)},${ry}`);}
    a.push('-fill','#0E1420','-stroke','none','-draw',`polygon ${Math.round(w*0.4)},${ry} ${Math.round(w*0.6)},${ry} ${w},${h} 0,${h}`); // road
    for(let i=0;i<5;i++){const t=i/5;const y=ry+(h-ry)*t;const lw=2+9*t;a.push('-fill',p.accent+'99','-draw',`rectangle ${Math.round(w/2-lw/2)},${Math.round(y)} ${Math.round(w/2+lw/2)},${Math.round(y+14+22*t)}`);}
    a.push('-fill','#C0392B','-draw',`circle ${Math.round(w*0.56)},${Math.round(ry+h*0.12)} ${Math.round(w*0.56)+5},${Math.round(ry+h*0.12)}`,'-draw',`circle ${Math.round(w*0.6)},${Math.round(ry+h*0.12)} ${Math.round(w*0.6)+5},${Math.round(ry+h*0.12)}`);
    a.push('-fill','#05080E','-stroke','none','-draw',`rectangle 0,0 ${w},${Math.round(h*0.1)}`); // windshield top frame
    a.push('-fill','#0B1018','-draw',`roundrectangle ${Math.round(w*0.43)},${Math.round(h*0.085)} ${Math.round(w*0.57)},${Math.round(h*0.15)} 10,10`); // mirror
    a.push(...deviceDraw(p,cx,Math.round(h*0.26),Math.min(w,h)*0.0012,true));
  }
  else if(scene==='roadfront'){ a[2]=`gradient:#223450-#0A0E16`; const ry=Math.round(h*0.46);
    a.push('-fill','#0E1420','-draw',`polygon ${Math.round(w*0.36)},${ry} ${Math.round(w*0.64)},${ry} ${w},${h} 0,${h}`);
    for(let i=0;i<6;i++){const t=i/6;const y=ry+(h-ry)*t;const lw=2+10*t;a.push('-fill',p.accent+'aa','-draw',`rectangle ${Math.round(w/2-lw/2)},${Math.round(y)} ${Math.round(w/2+lw/2)},${Math.round(y+14+24*t)}`);}
    for(let i=0;i<6;i++){const bx=Math.round(w*(0.05+i*0.15));const bh=Math.round(h*(0.06+0.06*((i*5)%3)));a.push('-fill','#15202f','-draw',`rectangle ${bx},${ry-bh} ${bx+Math.round(w*0.09)},${ry}`);}
  }
  else if(scene==='cabin'){ a[2]=`gradient:${p.surface}-${p.bg}`;
    [[0.34,'#1A2432'],[0.64,'#1A2432']].forEach(([fx,col])=>{const sx=Math.round(w*fx);a.push('-fill',col,'-stroke',p.line,'-strokewidth','3','-draw',`roundrectangle ${sx-Math.round(w*0.1)},${Math.round(h*0.3)} ${sx+Math.round(w*0.1)},${h} ${Math.round(w*0.08)},${Math.round(w*0.08)}`);a.push('-fill','#0E151F','-stroke','none','-draw',`roundrectangle ${sx-Math.round(w*0.06)},${Math.round(h*0.16)} ${sx+Math.round(w*0.06)},${Math.round(h*0.34)} ${Math.round(w*0.05)},${Math.round(w*0.05)}`);});
    a.push('-fill',p.accent+'55','-draw',`rectangle 0,${Math.round(h*0.12)} ${w},${Math.round(h*0.14)}`);
  }
  else if(scene==='roadrear'){ a[2]=`gradient:#141d2e-#070A10`; const ry=Math.round(h*0.44);
    a.push('-fill','#0C121C','-draw',`polygon ${Math.round(w*0.36)},${ry} ${Math.round(w*0.64)},${ry} ${w},${h} 0,${h}`);
    const cyy=Math.round(h*0.6),cw=Math.round(w*0.26);a.push('-fill','#10151F','-stroke',p.line,'-strokewidth','2','-draw',`roundrectangle ${cx-(cw>>1)},${cyy} ${cx+(cw>>1)},${cyy+Math.round(h*0.16)} 14,14`);
    a.push('-fill','#E24B3B','-draw',`circle ${cx-Math.round(cw*0.3)},${cyy+Math.round(h*0.05)} ${cx-Math.round(cw*0.3)+6},${cyy+Math.round(h*0.05)}`,'-draw',`circle ${cx+Math.round(cw*0.3)},${cyy+Math.round(h*0.05)} ${cx+Math.round(cw*0.3)+6},${cyy+Math.round(h*0.05)}`);
  }
  else if(scene==='mountain'){ a[2]=`gradient:#1A2740-#0A0E16`;
    a.push('-fill','#121c2c','-draw',`polygon 0,${Math.round(h*0.6)} ${Math.round(w*0.3)},${Math.round(h*0.3)} ${Math.round(w*0.55)},${Math.round(h*0.6)} ${w},${Math.round(h*0.35)} ${w},${h} 0,${h}`);
    a.push('-fill','#0C1420','-draw',`polygon 0,${Math.round(h*0.75)} ${Math.round(w*0.45)},${Math.round(h*0.5)} ${w},${Math.round(h*0.78)} ${w},${h} 0,${h}`);
    a.push('-stroke',p.accent+'cc','-strokewidth',String(Math.max(3,Math.round(w*0.006))),'-fill','none','-draw',`bezier ${Math.round(w*0.5)},${h} ${Math.round(w*0.46)},${Math.round(h*0.82)} ${Math.round(w*0.56)},${Math.round(h*0.78)} ${Math.round(w*0.5)},${Math.round(h*0.66)}`);
  }
  else { a.push(...deviceDraw(p,cx,cy,s,dark)); }
  a.push(...label(p,w,h,'Conceptual'));
  a.push(out); run('convert',a); return b64(out);
}
