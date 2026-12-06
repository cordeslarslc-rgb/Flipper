// Portal-Version: Sprache (DE/EN) und CrazyGames-SDK. Läuft vor dem Spiel.
(function () {
  var q = '', saved = '';
  try { q = (new URLSearchParams(location.search).get('lang') || '').slice(0, 2); } catch (e) {}
  try { saved = localStorage.getItem('kb-lang') || ''; } catch (e) {}
  var nav = (navigator.languages && navigator.languages[0]) || navigator.language || 'en';
  var lang = q === 'de' || q === 'en' ? q : saved === 'de' || saved === 'en' ? saved : /^de\b/i.test(nav) ? 'de' : 'en';
  var EN = lang === 'en';
  window.__LANG = lang; window.__LOC = EN ? 'en-US' : 'de' + '-DE';
  document.documentElement.lang = lang;
  var D = __DICT__, P = __PATS__;
  var OUT = new Set(), ENW = new Set(); for (var k in D) { OUT.add(D[k]); String(D[k]).toLowerCase().split(/[^a-z]+/).forEach(function (w) { ENW.add(w); }); }
  function looksDe(c) { if (/[äöüß]/i.test(c)) return true; var ws = c.toLowerCase().split(/[^a-zäöüß]+/); for (var i = 0; i < ws.length; i++) if (ws[i].length > 2 && !ENW.has(ws[i])) return true; return false; }
  var RX = P.map(function (p) { return [new RegExp('^' + p[0] + '$'), p[1]]; });
  var miss = window.__miss = new Set(), cache = new Map();
  function num(x) { return /^[+−-]?\d{1,3}(\.\d{3})+$/.test(x) ? x.replace(/\./g, ',') : x; }
  function sub(g) {
    var m = /^(\s*)([\s\S]*?)(\s*)$/.exec(g || ''), c = m[2];
    if (!c || !/[A-Za-zÄÖÜäöüß]{2}/.test(c) || OUT.has(c)) return g || '';
    var t = core(c); return t == null ? null : m[1] + t + m[3];
  }
  var depth = 0;
  function core(c) {
    if (Object.prototype.hasOwnProperty.call(D, c)) return D[c];
    if (depth > 12) return null;
    depth++;
    try {
      for (var i = 0; i < RX.length; i++) {
        var m = RX[i][0].exec(c); if (!m) continue;
        var bad = false;
        var r = RX[i][1].replace(/\{(\d)\}|\$(\d)|#(\d)/g, function (_, a, b, n) { if (a) { var t = sub(m[+a]); if (t == null) { bad = true; return ''; } return t; } return b ? (m[+b] || '') : num(m[+n] || ''); });
        if (!bad) return r;
      }
    } finally { depth--; }
    return null;
  }
  function tr(s) {
    if (!EN || typeof s !== 'string' || !s) return s;
    var hit = cache.get(s); if (hit !== undefined) return hit;
    var m = /^(\s*)([\s\S]*?)(\s*)$/.exec(s), c = m[2], r = s;
    if (c && !OUT.has(c)) {
      var t = core(c);
      if (t == null) { if (looksDe(c)) miss.add(c); }
      else { r = m[1] + t + m[3]; OUT.add(t); }
    }
    if (cache.size > 20000) cache.clear();
    cache.set(s, r); return r;
  }
  window.__tr = tr;
  if (!EN) return;
  // Leinwand-Text (Anzeigetafel, Beschriftungen auf dem Tisch)
  var C = CanvasRenderingContext2D.prototype;
  ['fillText', 'strokeText', 'measureText'].forEach(function (f) {
    var o = C[f]; C[f] = function (t) { var a = Array.prototype.slice.call(arguments); a[0] = tr(String(t)); return o.apply(this, a); };
  });
  // Seiten-Text
  var ATTR = ['placeholder', 'aria-label', 'title'];
  function doText(n) { var v = n.nodeValue, t = tr(v); if (t !== v) n.nodeValue = t; }
  function doEl(el) { for (var i = 0; i < ATTR.length; i++) { var a = el.getAttribute(ATTR[i]); if (a) { var t = tr(a); if (t !== a) el.setAttribute(ATTR[i], t); } } }
  function walk(root) {
    if (root.nodeType === 3) { doText(root); return; }
    if (root.nodeType !== 1 || root.tagName === 'SCRIPT' || root.tagName === 'STYLE') return;
    doEl(root);
    var w = document.createTreeWalker(root, 5, { acceptNode: function (n) { var p = n.nodeType === 3 ? n.parentNode : n; return p && (p.tagName === 'SCRIPT' || p.tagName === 'STYLE') ? 2 : 1; } });
    var n; while ((n = w.nextNode())) { if (n.nodeType === 3) doText(n); else doEl(n); }
  }
  var mo = new MutationObserver(function (list) {
    for (var i = 0; i < list.length; i++) {
      var r = list[i];
      if (r.type === 'characterData') doText(r.target);
      else if (r.type === 'attributes') doEl(r.target);
      else for (var j = 0; j < r.addedNodes.length; j++) walk(r.addedNodes[j]);
    }
  });
  function start() { walk(document.documentElement); mo.observe(document.documentElement, { subtree: true, childList: true, characterData: true, attributes: true, attributeFilter: ATTR }); }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start); else start();
  var ti = document.title; document.title = tr(ti);
})();
// CrazyGames SDK v3 (falls nicht geladen, läuft das Spiel einfach ohne)
window.CG = {
  sdk: null, playing: false, adBusy: false, lastAd: Date.now(), games: 0, user: null,
  init: function () {
    var self = this, s = window.CrazyGames && window.CrazyGames.SDK;
    if (!s) return;
    try {
      Promise.resolve(s.init()).then(function () {
        self.sdk = s;
        try { s.game.loadingStart(); } catch (e) {}
        if (window.__flipperReady) self.loaded();
        try { s.user && s.user.getUser && s.user.getUser().then(function (u) { self.user = u || null; window.dispatchEvent(new Event('cg-user')); }).catch(function () {}); } catch (e) {}
      }).catch(function () {});
    } catch (e) {}
  },
  loaded: function () { if (this.sdk && !this._ld) { this._ld = true; try { this.sdk.game.loadingStop(); } catch (e) {} } },
  play: function (on) {
    if (!this.sdk || this.playing === on) return; this.playing = on;
    try { on ? this.sdk.game.gameplayStart() : this.sdk.game.gameplayStop(); } catch (e) {}
  },
  happy: function () { try { this.sdk && this.sdk.game.happytime(); } catch (e) {} },
  ad: function (type, done) {
    var self = this;
    if (!this.sdk || this.adBusy) { done(false); return; }
    this.adBusy = true; var fin = false;
    var end = function (ok) { if (fin) return; fin = true; self.adBusy = false; self.lastAd = Date.now(); window.dispatchEvent(new CustomEvent('cg-ad', { detail: false })); done(ok); };
    try {
      this.sdk.ad.requestAd(type, {
        adStarted: function () { window.dispatchEvent(new CustomEvent('cg-ad', { detail: true })); },
        adFinished: function () { end(true); },
        adError: function () { end(false); }
      });
    } catch (e) { end(false); }
  }
};
(function () { var sc = document.createElement('script'); sc.src = 'https://sdk.crazygames.com/crazygames-sdk-v3.js'; sc.onload = function () { window.CG.init(); }; document.head.appendChild(sc); })();
