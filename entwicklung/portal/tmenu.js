const {chromium}=require('playwright');const fs=require('fs'),path=require('path');
const ROOT=process.cwd()+'/release/crazygames';const T={'.html':'text/html','.js':'text/javascript','.css':'text/css','.png':'image/png','.svg':'image/svg+xml','.woff2':'font/woff2'};
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
for(const [vw,vh,mob] of [[1100,760,false],[390,844,true]]){
const ctx=await b.newContext({viewport:{width:vw,height:vh},isMobile:mob,hasTouch:mob});
await ctx.route('https://cg.test/**',r=>{let p=new URL(r.request().url()).pathname;if(p.endsWith('/'))p+='index.html';const f=path.join(ROOT,p);if(!fs.existsSync(f))return r.fulfill({status:404,body:''});r.fulfill({status:200,contentType:T[path.extname(f)]||'application/octet-stream',body:fs.readFileSync(f)})});
await ctx.route('https://sdk.crazygames.com/**',r=>r.abort());
const p=await ctx.newPage();p.on('pageerror',e=>console.log('ERR',e.message));
await p.addInitScript(()=>localStorage.setItem('flipper-table','wildfang'));
await p.goto('https://cg.test/'+(process.env.Q||''));await p.waitForFunction(()=>window.__flipperReady,null,{timeout:60000});await p.waitForTimeout(800);
await p.evaluate(()=>{const w=document.querySelector('.gpuwarn,#gpuWarn'); document.querySelectorAll('[id*=gpu],[class*=gpu]').forEach(e=>e.remove());});
for(const tab of ['home','hs','more']){ await p.evaluate(t=>__pin.showTab(t),tab); await p.waitForTimeout(400); await p.screenshot({path:`portal/m_${vw}_${tab}.png`}); }
await ctx.close();}
await b.close();})();
