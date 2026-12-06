// Englisch-Lauf über alle Tische: sammelt nicht übersetzte Texte
const {chromium}=require('playwright'); const fs=require('fs'), path=require('path');
const ROOT=process.cwd()+'/release/crazygames';
const TYPES={'.html':'text/html','.js':'text/javascript','.css':'text/css','.png':'image/png','.json':'application/json','.svg':'image/svg+xml','.woff2':'font/woff2'};
(async()=>{
 const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
 const all=new Set(); const errs=[];
 const tables=(process.env.TABLES||'nachtfalter,tiefsee,jaguar,buehnenbrand,goldrausch,behemoth,wildfang').split(',');
 for(const t of tables){
  const ctx=await b.newContext({viewport:{width:1100,height:760},locale:'en-US'});
  await ctx.route('https://cg.test/**',r=>{let p=new URL(r.request().url()).pathname; if(p.endsWith('/'))p+='index.html'; const f=path.join(ROOT,p); if(!fs.existsSync(f)) return r.fulfill({status:404,body:'nf'}); r.fulfill({status:200,contentType:TYPES[path.extname(f)]||'application/octet-stream',body:fs.readFileSync(f)});});
  await ctx.route('https://sdk.crazygames.com/**',r=>r.abort());
  const p=await ctx.newPage(); p.on('pageerror',e=>{errs.push(t+': '+e.message);console.log('ERR',e.message);}); p.on('console',m=>{if(m.type()==='error')console.log('CON',m.text().slice(0,200))});
  await p.addInitScript(t=>{localStorage.setItem('flipper-table',t);},t);
  await p.goto('https://cg.test/'); await p.waitForFunction(()=>window.__flipperReady,null,{timeout:30000});
  await p.waitForTimeout(800);
  // Menü-Reiter durchklicken
  const tabs=await p.$$eval('[data-tab]',a=>a.map(x=>x.dataset.tab));
  for(const tab of tabs){ try{ await p.evaluate(tb=>__pin.showTab(tb),tab); await p.waitForTimeout(250);}catch(e){} }
  await p.evaluate(()=>{ for(const pn of document.querySelectorAll('[data-pane]')) pn.hidden=false; });
  await p.waitForTimeout(300);
  // Spiel laufen lassen mit Bot
  await p.evaluate(async()=>{
   const {S,flips}=__pin; __pin.newGame(); const H=1/480; const hold=[0,0];
   for(let k=0;k<Number(240);k++){
    for(let i=0;i<480;i++){
     if(S.over){ S.entry=null; __pin.newGame(); }
     for(const b of __pin.balls) if(b.x>356&&b.y>670&&Math.abs(b.vy)<5&&!b.hold){ S.charge=.6+Math.random()*.4; __pin.launch(); }
     const want=[false,false];
     for(const b of __pin.balls){ if(b.y>575&&b.y<628&&b.vy>-50){ if(b.x>100&&b.x<185) want[0]=true; if(b.x>185&&b.x<270) want[1]=true; } }
     for(const s of [0,1]){ if(want[s]&&hold[s]<=0) hold[s]=.15; hold[s]-=H; flips.filter(f=>f.side===s).forEach(f=>f.held=hold[s]>0); }
     __pin.step(H);
     if(Math.random()<.00005){ try{ __pin.startMultiball(0);}catch(e){} }
    }
    if(k%20===0) await new Promise(r=>setTimeout(r,30));
   }
   S.balls=S.ballNo; for(const b of __pin.balls){ b.x=200; b.y=760; } for(let i=0;i<480*12;i++) __pin.step(H);
  });
  await p.waitForTimeout(9000);
  const m=await p.evaluate(()=>[...window.__miss]); m.forEach(x=>all.add(x));
  await p.evaluate(()=>{document.querySelectorAll('[data-pane]').forEach(pn=>pn.hidden=false)}); await p.waitForTimeout(300);
  (await p.evaluate(()=>[...window.__miss])).forEach(x=>all.add(x));
  if(t==='wildfang') await p.screenshot({path:'portal/en_shot.png'});
  await ctx.close();
 }
 fs.writeFileSync('portal/miss.json',JSON.stringify([...all],null,0));
 console.log('miss',all.size,'errs',errs.slice(0,5));
 await b.close();
})();
