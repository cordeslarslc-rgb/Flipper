const {chromium}=require('playwright');const fs=require('fs'),path=require('path');
const ROOT=process.cwd()+'/release/crazygames';const T={'.html':'text/html','.js':'text/javascript','.css':'text/css','.png':'image/png','.svg':'image/svg+xml','.woff2':'font/woff2'};
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const ctx=await b.newContext({viewport:{width:1100,height:760}});
await ctx.route('https://cg.test/**',r=>{let p=new URL(r.request().url()).pathname;if(p.endsWith('/'))p+='index.html';const f=path.join(ROOT,p);if(!fs.existsSync(f))return r.fulfill({status:404,body:''});r.fulfill({status:200,contentType:T[path.extname(f)]||'application/octet-stream',body:fs.readFileSync(f)})});
await ctx.route('https://sdk.crazygames.com/**',r=>r.fulfill({status:200,contentType:'text/javascript',body:fs.readFileSync('portal/sdkmock.js')}));
const calls=[]; let joins=0;
await ctx.route('https://wanmigkspajugmobcjev.supabase.co/**',r=>{const u=new URL(r.request().url()); const fn=u.pathname.split('/').pop(); let body=null; try{body=JSON.parse(r.request().postData()||'null')}catch(e){}
 calls.push(fn+(body&&body.p_name?'('+body.p_name+')':''));
 const J=o=>r.fulfill({status:200,contentType:'application/json',body:JSON.stringify(o)});
 if(fn==='acc_guest') return J({token:'tok1',name:body.p_name,id:'11111111-1111-4111-8111-111111111111'});
 if(fn==='acc_me') return J({name:'MockUser',id:'11111111-1111-4111-8111-111111111111'});
 if(fn==='acc_rename') return J({name:body.p_name,id:'1'});
 if(fn==='battle_stats') return J({playing:2,searching:1});
 if(fn==='battle_list') return J({stats:{won:1,lost:0,draw:0,open:0},items:[]});
 if(fn==='battle_join'){ joins++; if(joins<2) return J({queued:true,waiting:1}); return J({id:'b1',tbl:'wildfang',created:new Date().toISOString(),me:[],opp:[],run:false,left:false,oleft:false,oname:'Gegnerin'}); }
 if(fn==='battle_get'||fn==='battle_ping') return J({id:'b1',tbl:'wildfang',created:new Date().toISOString(),me:[],opp:[],run:false,left:false,oleft:false,oname:'Gegnerin'});
 if(fn==='battle_start') return J({id:'b1',tbl:'wildfang',me:[],opp:[],run:true,left:false,oleft:false,oname:'Gegnerin'});
 if(fn==='battle_leave') return J(null); if(fn==='here_ping') return J(7);
 return J([]);});
const p=await ctx.newPage();p.on('pageerror',e=>console.log('ERR',e.message));
await p.addInitScript(()=>localStorage.setItem('flipper-table','wildfang'));
await p.goto('https://cg.test/'+(process.env.Q||''));await p.waitForFunction(()=>window.__flipperReady,null,{timeout:60000});await p.waitForTimeout(2500);
console.log('calls',calls.join(' '));
console.log('tag',await p.evaluate(()=>[localStorage.getItem('nachtfalter-tag'),localStorage.getItem('kb-autoname'),!!document.getElementById('battleBox')]));
await p.evaluate(()=>document.querySelectorAll('[id*=gpu],[class*=gpu]').forEach(e=>e.remove()));
await p.screenshot({path:'portal/b_home.png'});
const btn=await p.$('#battleBox button'); if(btn){ await btn.click(); await p.waitForTimeout(7000); await p.screenshot({path:'portal/b_search.png'}); }
console.log('calls2',calls.slice(-6).join(' '));
console.log('miss',JSON.stringify(await p.evaluate(()=>[...__miss])));
await b.close();})();
