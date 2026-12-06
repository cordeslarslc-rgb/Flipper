const {chromium}=require('playwright');const fs=require('fs'),path=require('path');
const ROOT=process.cwd()+'/release/crazygames';const T={'.html':'text/html','.js':'text/javascript','.css':'text/css','.png':'image/png','.svg':'image/svg+xml','.woff2':'font/woff2'};
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const ctx=await b.newContext({viewport:{width:1100,height:760}});
await ctx.route('https://cg.test/**',r=>{let p=new URL(r.request().url()).pathname;if(p.endsWith('/'))p+='index.html';const f=path.join(ROOT,p);if(!fs.existsSync(f))return r.fulfill({status:404,body:''});r.fulfill({status:200,contentType:T[path.extname(f)]||'application/octet-stream',body:fs.readFileSync(f)})});
await ctx.route('https://sdk.crazygames.com/**',r=>r.fulfill({status:200,contentType:'text/javascript',body:fs.readFileSync('portal/sdkmock.js')}));
const p=await ctx.newPage();p.on('pageerror',e=>console.log('ERR',e.message));
await p.addInitScript(()=>localStorage.setItem('flipper-table','wildfang'));
await p.goto('https://cg.test/');await p.waitForFunction(()=>window.__flipperReady,null,{timeout:60000});await p.waitForTimeout(1000);
console.log('A',await p.evaluate(()=>__cglog.join(',')), await p.evaluate(()=>localStorage.getItem('nachtfalter-tag')));
// Spiel starten -> gameplayStart
await p.evaluate(()=>__pin.newGame()); await p.waitForTimeout(600);
console.log('B',await p.evaluate(()=>__cglog.slice(-2).join(',')));
// letzte Kugel verlieren -> Angebot Extra-Kugel
await p.evaluate(()=>{const S=__pin.S; S.score=50000; S.ballNo=S.balls; for(const b of __pin.balls){b.x=200;b.y=760;b.vx=0;b.vy=300;} });
await p.waitForTimeout(3500);
console.log('C revive shown', await p.evaluate(()=>!!document.getElementById('revive')), await p.evaluate(()=>__cglog.slice(-2).join(',')));
await p.screenshot({path:'portal/revive.png'});
await p.click('#rvYes'); await p.waitForTimeout(1600);
console.log('D', await p.evaluate(()=>[__cglog.slice(-3).join(','), __pin.S.ballNo, __pin.S.balls, __pin.S.over, __pin.balls.length]));
// nochmal verlieren -> kein zweites Angebot, Game Over
await p.evaluate(()=>{for(const b of __pin.balls){b.x=200;b.y=760;b.vx=0;b.vy=300;}});
await p.waitForTimeout(3000);
console.log('E', await p.evaluate(()=>[!!document.getElementById('revive'), __pin.S.over, CG.games]));
await p.waitForTimeout(6000);
// neues Spiel -> Midgame-Werbung nur wenn >150 s seit letzter
console.log('E2', await p.evaluate(()=>[!!__pin.S.entry, document.getElementById('menu').hidden])); await p.evaluate(()=>{__pin.S.entry=null; CG.lastAd=Date.now()-200000; __pin.newGame();}); await p.waitForTimeout(1500);
console.log('F', await p.evaluate(()=>[__cglog.slice(-4).join(','), __pin.S.over, __pin.S.ballNo]));
await p.screenshot({path:'portal/after.png'});
await b.close();})();
