// Saubere Tisch-Bilder (ohne Bedienelemente) für Cover
const {chromium}=require('playwright');const fs=require('fs'),path=require('path');
const ROOT=process.cwd()+'/release/crazygames';
const T={'.html':'text/html','.js':'text/javascript','.css':'text/css','.png':'image/png','.svg':'image/svg+xml','.woff2':'font/woff2'};
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
for(const job of JSON.parse(process.env.JOBS)){
 const [tbl,w,h,cam,out]=job;
 const ctx=await b.newContext({viewport:{width:w,height:h},deviceScaleFactor:1});
 await ctx.route('https://cg.test/**',r=>{let p=new URL(r.request().url()).pathname;if(p.endsWith('/'))p+='index.html';const f=path.join(ROOT,p);if(!fs.existsSync(f))return r.fulfill({status:404,body:''});r.fulfill({status:200,contentType:T[path.extname(f)]||'application/octet-stream',body:fs.readFileSync(f)})});
 await ctx.route('https://sdk.crazygames.com/**',r=>r.abort());
 const p=await ctx.newPage(); p.on('pageerror',e=>console.log('ERR',e.message));
 await p.addInitScript(t=>{localStorage.setItem('flipper-table',t);localStorage.setItem('nachtfalter-gfx','2');},tbl);
 await p.goto('https://cg.test/?lang=en'); await p.waitForFunction(()=>window.__flipperReady,null,{timeout:60000});
 await p.evaluate(()=>{__pin.newGame(); const st=document.createElement('style'); st.textContent='body>*:not(canvas):not(#c){visibility:hidden!important} canvas{visibility:visible!important}'; document.head.appendChild(st);});
 await p.evaluate(()=>{ const {S}=__pin; for(const b of __pin.balls){b.x=200;b.y=300;b.vx=120;b.vy=-200;} try{__pin.startMultiball(0);}catch(e){} __pin.sim(1.2); });
 if(cam) await p.evaluate(c=>window.__cam=c,cam);
 await p.waitForTimeout(2500); await p.screenshot({path:out}); console.log('ok',out);
 await ctx.close();}
await b.close();})();
