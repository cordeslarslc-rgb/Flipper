const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();
for(const [m,w,h,out] of [['land',1920,1080,'cover-1920x1080.png'],['port',800,1200,'cover-800x1200.png'],['sq',800,800,'cover-800x800.png']]){
const p=await b.newPage({viewport:{width:w,height:h}});await p.goto('file://'+process.cwd()+'/cover.html?m='+m);await p.waitForTimeout(800);await p.screenshot({path:'/home/user/crazygames/'+out});await p.close();}
await b.close();})();
