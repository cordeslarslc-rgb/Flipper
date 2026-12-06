window.__cglog=[];
window.CrazyGames={SDK:{environment:'local',
 init(){__cglog.push('init');return Promise.resolve();},
 game:{loadingStart(){__cglog.push('loadingStart')},loadingStop(){__cglog.push('loadingStop')},gameplayStart(){__cglog.push('gameplayStart')},gameplayStop(){__cglog.push('gameplayStop')},happytime(){__cglog.push('happytime')}},
 ad:{requestAd(t,cb){__cglog.push('ad:'+t);setTimeout(()=>cb.adStarted&&cb.adStarted(),100);setTimeout(()=>cb.adFinished&&cb.adFinished(),900);}},
 user:{getUser(){return Promise.resolve({username:'MockUser'})}}}};
