// Vorschau-Video: feste Zeitschritte, Bot spielt, jedes 4. Bild wird gespeichert
const {chromium}=require('playwright');const fs=require('fs'),path=require('path');
const ROOT=process.cwd()+'/release/crazygames';
const [tbl,W,H,DSF,SEC,OUT,MB]=process.argv.slice(2); const FPS=30, SUB=4;
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
 const ctx=await b.newContext({viewport:{width:+W,height:+H},deviceScaleFactor:+DSF,locale:'en-US'});
 await ctx.route('https://cg.test/**',r=>{let p=new URL(r.request().url()).pathname;if(p.endsWith('/'))p+='index.html';const f=path.join(ROOT,p);if(!fs.existsSync(f))return r.fulfill({status:404,body:''});r.fulfill({status:200,contentType:p.endsWith('.html')?'text/html':'image/png',body:fs.readFileSync(f)});});
 await ctx.route('https://sdk.crazygames.com/**',r=>r.abort());
 const p=await ctx.newPage(); p.on('pageerror',e=>console.log('ERR',e.message));
 await p.addInitScript(t=>{localStorage.setItem('flipper-table',t);localStorage.setItem('nachtfalter-gfx','2');localStorage.setItem('flipper-tag','Video');
  const rRaf=window.requestAnimationFrame.bind(window), rNow=performance.now.bind(performance); let q=[];
  window.__man=false; window.__t=0;
  window.requestAnimationFrame=cb=>{ if(!window.__man) return rRaf(cb); q.push(cb); return q.length; };
  performance.now=()=>window.__man?window.__t:rNow();
  window.__tick=ms=>{ window.__t+=ms; const c=q; q=[]; c.forEach(f=>f(window.__t)); };
  window.__start=()=>{ window.__t=rNow(); window.__man=true; };
  try{ speechSynthesis.speak=()=>{}; }catch(e){}
  for(const C of [WebGLRenderingContext,WebGL2RenderingContext]){ const g=C.prototype.getParameter; C.prototype.getParameter=function(x){ return (x===37446||x===0x1F01)?'ANGLE (NVIDIA GeForce)':g.call(this,x); }; }
 },tbl);
 await p.goto('https://cg.test/?lang=en'); await p.waitForFunction(()=>window.__flipperReady,null,{timeout:90000});
 await p.waitForTimeout(1500);
 await p.evaluate(()=>{ __start(); __pin.newGame(); });
 await p.evaluate(()=>{ for(let i=0;i<20;i++) __tick(1000/120); });
 fs.mkdirSync(OUT,{recursive:true});
 const N=+SEC*FPS; const t0=Date.now();
 for(let fi=0;fi<N;fi++){
  await p.evaluate(([SUB,fi,MB])=>{
   const {S,flips}=__pin; window.__hold=window.__hold||[0,0]; const hold=__hold;
   for(let k=0;k<SUB;k++){
    if(S.over){ S.entry=null; __pin.newGame(); }
    for(const b of __pin.balls) if(b.x>356&&b.y>670&&Math.abs(b.vy)<5&&!b.hold){ S.charge=.75+Math.random()*.25; __pin.launch(); }
    const want=[false,false];
    for(const b of __pin.balls){ if(b.y>570&&b.y<630&&b.vy>-50){ if(b.x>95&&b.x<185) want[0]=true; if(b.x>185&&b.x<275) want[1]=true; } }
    for(const s of [0,1]){ if(want[s]&&hold[s]<=0) hold[s]=.16; hold[s]-=1/120; flips.filter(f=>f.side===s).forEach(f=>f.held=hold[s]>0); }
    __tick(1000/120);
   }
   if(fi===+MB){ try{ __pin.startMultiball(0);}catch(e){} }
  },[SUB,fi,MB]);
  await p.screenshot({path:`${OUT}/f${String(fi).padStart(4,'0')}.jpg`,type:'jpeg',quality:92});
  if(fi%60===0) console.log(fi,'/',N,((Date.now()-t0)/1000|0)+'s');
 }
 await b.close();})();
