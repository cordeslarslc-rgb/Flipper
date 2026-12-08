# Baut die CrazyGames-Version aus der Website (../index.html) -> release/crazygames (+ ZIP). Aufruf im Ordner entwicklung/
import json, os, re, shutil, sys
SRC = '..'; DST = 'release/crazygames'
s = open(SRC + '/index.html').read()
def r(a, b, n=1):
    global s
    c = s.count(a); assert c == n, (c, a[:90]); s = s.replace(a, b)
def rx(p, b, n=1):
    global s
    s, c = re.subn(p, b, s); assert c == n, (c, p[:90])

D = json.load(open('portal/en.json')); P = json.load(open('portal/pats.json')); ON = json.load(open('portal/online.json'))
head = open('portal/head.js').read().replace('__DICT__', json.dumps(D, ensure_ascii=False)).replace('__PATS__', json.dumps(P, ensure_ascii=False))
head = head.replace('</', '<\\/')

# ---- Kopf: Titel, Manifest raus, SDK + Sprache rein
rx(r'<html lang="de">', '<html lang="en">')
rx(r'<link rel="manifest"[^\n]*\n', '')
rx(r'<meta name="apple-mobile-web-app[^\n]*\n', '', 3)
rx(r'<meta property="og:[^\n]*\n', '', 3)
rx(r'<meta name="description" content="[^"]*">', '<meta name="description" content="Kugelblitz – 3D pinball with eight tables, multiball, wizard modes and an online leaderboard.">')
r('<style>\n', '<script>\n' + head + '</script>\n<style>\n')

# ---- Portal-Schalter
r("const ONLINE = { url: 'https://xbfjsbmfxathxhshukxt.supabase.co', key: 'sb_publishable_bcU-wtswU51cb5QKVKDSsQ__9H5_NZv' };",
  "const PORTAL = true;\nconst ONLINE = { url: %s, key: %s };" % (json.dumps(ON['url']), json.dumps(ON['key'])))
assert 'xbfjsbmfxathxhshukxt' not in s
r("const LIVE_OK = !!(ONLINE.url && ONLINE.key) && !(window.claude && window.claude.use);", "const LIVE_OK = false;")
r("function profileSave(soon) {\n  if (!CLOUD.web", "function profileSave(soon) {\n  if (PORTAL || !CLOUD.web")
# keine Bezahl-Links
rx(r"paypal: 'https://paypal\.me/[^']*'", "paypal: ''")
rx(r"function premiumCard\(\) \{[\s\S]*?\n\}\nfunction premiumWire", "function premiumCard() { return ''; }\nfunction premiumWire")
s = s.replace('(PayPal.me + Freischalt-Code)', '')
# Sprache: Zahlen, Datum, Stimme
s = s.replace("'de-DE'", "__LOC")
r("new SpeechSynthesisUtterance(text); u.lang = __LOC;", "new SpeechSynthesisUtterance(__tr(text)); u.lang = __LOC;")
r("v.lang.toLowerCase().startsWith('de')", "v.lang.toLowerCase().startsWith(__LANG)")
# Namen: Schimpfwort-Filter
r("const cleanName = v => String(v || '')", "const cleanName0 = v => String(v || '')")
r("let playerTag = '';", "const BADN = /" + open('portal/badwords.txt').read().strip() + "/i;\nconst cleanName = v => { const n = cleanName0(v); const k = n.toLowerCase().replace(/[ ._-]/g, '').replace(/0/g, 'o').replace(/1/g, 'i').replace(/3/g, 'e').replace(/4/g, 'a').replace(/5/g, 's').replace(/7/g, 't').replace(/ä/g, 'a').replace(/ö/g, 'o').replace(/ü/g, 'u'); return BADN.test(k) ? '' : n; };\nlet playerTag = '';", 1)


# ---- Battles mit Gast-Konto (ohne Anmeldung)
r("const ACC_OK = LIVE_OK;", "const ACC_OK = !!(ONLINE.url && ONLINE.key);")
r("async function accBoot() {", """const autoName = () => { try { return localStorage.getItem('kb-autoname') === '1'; } catch (e) { return false; } };
let guestT = 0;
function guestName(n) {
  n = cleanName(n); if (!n || n.length < 2) return;
  try { localStorage.setItem('kb-autoname', ''); } catch (e) {}
  if (!ACC.token || n === ACC.name) return;
  clearTimeout(guestT);
  guestT = setTimeout(() => rpc('acc_rename', { p_token: ACC.token, p_name: n }).then(d => { if (d && d.name) { ACC.name = d.name; try { localStorage.setItem('flipper-acc-name', d.name); } catch (e) {} } }).catch(() => {}), 800);
}
async function guestBoot() {
  const tok = accStore.get();
  if (tok) {
    ACC.token = tok; try { ACC.name = localStorage.getItem('flipper-acc-name') || ''; } catch (e) {}
    try { const d = await rpc('acc_me', { p_token: tok }); if (d && d.name) { accReady(d); return; } } catch (e) { return; }
    accStore.del(); ACC.token = '';
  }
  let n = cleanName(playerTag) || (CG.user && cleanName(CG.user.username)) || '', auto = false;
  if (n.length < 2) { n = (__LANG === 'en' ? 'Player' : 'Spieler') + (1000 + Math.floor(Math.random() * 9000)); auto = true; }
  try {
    const d = await rpc('acc_guest', { p_name: n });
    ACC.token = d.token; accStore.set(d.token, true); try { localStorage.setItem('kb-autoname', auto ? '1' : ''); localStorage.setItem('flipper-acc-name', d.name); } catch (e) {}
    accReady(d);
  } catch (e) {}
}
async function accBoot() {
  if (PORTAL) { if (ACC_OK && !VIEW) return guestBoot(); return; }""")
r("function accSettings() {\n  const on = !!(", "function accSettings() {\n  const on = !PORTAL && !!(")
r("if (ACC_OK && ACC.token && ACC.name) { entryOk(ACC.name);", "if (ACC_OK && ACC.token && ACC.name && !(PORTAL && autoName())) { entryOk(ACC.name);")
r("if (name !== '???') { playerTag = name;", "if (name !== '???') { if (PORTAL) guestName(name); playerTag = name;")
s = s.replace("$('tagInput').addEventListener('keydown', e => e.stopPropagation());", "$('tagInput').addEventListener('keydown', e => e.stopPropagation()); $('tagInput').addEventListener('change', e => guestName(e.target.value));", 1)

r('<div class="bwho"><span>Angemeldet als <b>', '<div class="bwho"><span>Du spielst als <b>')
# Spieler online über die Datenbank (ohne Echtzeit-Verbindung)
r("""  if (LIVE_OK && !VIEW) h = '<div class="onlrow">""", """  if ((LIVE_OK || (PORTAL && ONLINE.url)) && !VIEW) h = '<div class="onlrow">""")
r("function onlineUi() {", """const HERE2 = { n: 0, ok: false, timer: 0 };
function portalOnl() { document.querySelectorAll('.onl-n').forEach(e => { const t = HERE2.ok ? String(Math.max(1, HERE2.n)) : '…'; if (e.textContent !== t) e.textContent = t; }); }
function herePing(on) {
  if (!PORTAL || !ONLINE.url) return;
  rpc('here_ping', { p_dev: HERE.id, p_on: on }, !on).then(n => { if (typeof n === 'number') { HERE2.n = n; HERE2.ok = true; portalOnl(); } }).catch(() => {});
}
if (PORTAL && ONLINE.url) {
  herePing(true);
  setInterval(() => { if (document.visibilityState !== 'hidden') herePing(true); }, 45000);
  setInterval(portalOnl, 1500);
  document.addEventListener('visibilitychange', () => herePing(document.visibilityState !== 'hidden'));
  addEventListener('pagehide', () => herePing(false));
}
function onlineUi() { if (PORTAL) return portalOnl();""")
# ---- CrazyGames-Abläufe
# Laden fertig
r("window.__flipperReady = true;", "window.__flipperReady = true; CG.loaded(); if (CG.user) cgUser();")
# Gameplay an/aus
r("  sync(dt); updateCamera(dt); hud(); watchPerf(raw); musicTick();\n",
  "  sync(dt); updateCamera(dt); hud(); watchPerf(raw); musicTick();\n  CG.play(!S.over && !S.paused && !S.entry && !menuOpen() && !document.hidden && !portalAsk);\n")
# Werbung zwischen zwei Spielen
r("function newGame() {", """function newGame() {
  if (portalAsk) return;
  if (CG.sdk && CG.games > 0 && Date.now() - CG.lastAd > 150000) { CG.ad('midgame', () => newGame0()); return; }
  newGame0();
}
function newGame0() {
  S.revived = false;""")
# Extrakugel per Werbung beim letzten Ball
r("function endBall() {\n  if (S.over || balls.length) return;", "function endBall() {\n  if (S.over || balls.length || portalAsk || CG.adBusy) return;")
r("  if (S.ballNo >= S.balls) { gameOver(); return; }\n", "  if (S.ballNo >= S.balls) { if (portalRevive()) return; gameOver(); return; }\n")
r("function gameOver() {", """let portalAsk = null;
function portalRevive() {
  if (!CG.sdk || S.revived || S.tilted || BATTLE || S.score < 1000) return false;
  S.revived = true;
  const box = document.createElement('div'); box.id = 'revive';
  box.innerHTML = '<div class="rv"><p class="eyebrow">' + (__LANG === 'en' ? 'Last ball lost' : 'Letzte Kugel weg') + '</p><h2>' + (__LANG === 'en' ? 'One more ball?' : 'Noch eine Kugel?') + '</h2><p>' + (__LANG === 'en' ? 'Watch a short ad and keep your score.' : 'Schau kurz Werbung und spiel mit deinen Punkten weiter.') + '</p><div class="rvb"><button class="btn-primary" id="rvYes">' + (__LANG === 'en' ? '▶ Extra ball' : '▶ Extra-Kugel') + '</button><button id="rvNo">' + (__LANG === 'en' ? 'No thanks' : 'Nein danke') + ' <span id="rvT">8</span></button></div></div>';
  document.body.appendChild(box);
  let t = 8; const tick = setInterval(() => { t--; const e = document.getElementById('rvT'); if (e) e.textContent = t; if (t <= 0) done(false); }, 1000);
  const done = watch => {
    clearInterval(tick); if (!portalAsk) return; portalAsk = null; box.remove();
    if (!watch) { gameOver(); return; }
    CG.ad('rewarded', ok => {
      if (ok) { S.balls++; S.ballNo++; serve(); say(__LANG === 'en' ? 'BONUS BALL!' : 'BONUS-KUGEL!', 2.2); jingle([523, 659, 784, 1047]); }
      else gameOver();
    });
  };
  portalAsk = { done };
  box.querySelector('#rvYes').onclick = () => done(true);
  box.querySelector('#rvNo').onclick = () => done(false);
  return true;
}
// Ton während der Werbung aus
window.addEventListener('cg-ad', e => {
  try { if (e.detail) { ac && ac.suspend(); window.speechSynthesis && speechSynthesis.cancel(); } else if (ac && soundMode > 0) ac.resume(); } catch (er) {}
});
// CrazyGames-Name übernehmen, wenn noch keiner gesetzt ist
const cgUser = () => { const n = CG.user && cleanName(CG.user.username); if (n && (!playerTag || autoName())) { guestName(n); playerTag = n; if ($('tagInput')) $('tagInput').value = n; try { localStorage.setItem('nachtfalter-tag', n); } catch (e) {} } };
window.addEventListener('cg-user', () => cgUser());
function gameOver() {
  CG.games++; if (S.score > (hiscores[0]?.s || 0)) CG.happy();""")
# Stil für das Extra-Kugel-Fenster + Sprachumschalter
r("</style>", """#revive { position: fixed; inset: 0; z-index: 60; display: grid; place-items: center; background: rgba(8,4,16,.55); }
#revive .rv { background: var(--solid); border: 1px solid var(--line); border-radius: 14px; padding: 18px 22px; max-width: 320px; text-align: center; color: #fff; }
#revive h2 { margin: 4px 0 6px; } #revive .rvb { display: flex; gap: 10px; justify-content: center; margin-top: 12px; flex-wrap: wrap; }
#revive button { font: inherit; padding: 9px 14px; border-radius: 10px; border: 1px solid var(--line); background: var(--card1); color: #fff; cursor: pointer; }
</style>""", 1)

# Sprachumschalter in den Einstellungen
r('        <span class="liveset">Live-Liste</span>\n', '        <span>Sprache · Language</span>\n        <div class="seg" role="group" aria-label="Language"><button data-lang="en">English</button><button data-lang="de">Deutsch</button></div>\n        <span class="liveset">Live-Liste</span>\n')
r("window.__flipperReady = true; CG.loaded();", "window.__flipperReady = true; CG.loaded(); document.querySelectorAll('[data-lang]').forEach(b => { b.setAttribute('aria-pressed', String(b.dataset.lang === __LANG)); b.onclick = () => { if (b.dataset.lang === __LANG) return; try { localStorage.setItem('kb-lang', b.dataset.lang); } catch (e) {} location.reload(); }; });")

if '--test' in sys.argv:
    s = s.replace("function updateCamera(dt) {", "function updateCamera(dt) { if (window.__cam) { camera.position.set(...window.__cam[0]); camera.lookAt(...window.__cam[1]); return; }", 1)
    s = s.replace("requestAnimationFrame(frame);\n}\n", "requestAnimationFrame(frame);\n}\nwindow.__pin = { S, get balls() { return balls; }, newGame, launch, openMenu, showTab, step, flips, startMultiball, nudge, sim(sec) { for (let i = 0; i < sec * 480; i++) step(1 / 480); } };\n", 1)

# Schriften direkt einbetten (CDN-Portale blockieren sonst ggf. Schriftdateien)
import base64, re as _re
s = _re.sub(r'<link rel="preload" href="fonts/[^"]+"[^>]*>\n', '', s)
for fn in os.listdir('../fonts'):
    b64 = base64.b64encode(open('../fonts/' + fn, 'rb').read()).decode()
    s = s.replace('url("fonts/' + fn + '")', 'url(data:font/woff2;base64,' + b64 + ')')
assert 'fonts/' not in s, 'Schriftverweis übrig'
# Fehlerfang: nur echte Fehler des Spiels zählen, fremde (SDK, Portal) nur merken
a = s.index("  window.addEventListener('error', function (e) {")
b = s.index("  window.addEventListener('unhandledrejection'")
s = s[:a] + """  var foreign = '';
  function own(u) { return !u || String(u).indexOf(location.origin) === 0 || /^(blob|data):/.test(String(u)); }
  window.addEventListener('error', function (e) {
    var t = e && e.target;
    if (t && t !== window && t.nodeType === 1) {
      var u = t.src || t.href || '';
      if (t.tagName === 'SCRIPT' && u && own(u)) return fail('Datei nicht geladen (' + String(u).split('/').pop() + ')');
      foreign = foreign || ('Element ' + t.tagName + ' ' + String(u).split('/').pop()); return;
    }
    var m = e && e.message || '', f = e && e.filename || '';
    if (!m || /^script error/i.test(m) || !own(f)) { foreign = foreign || (m || 'Fremdfehler') + (f ? ' [' + f.split('/').pop() + ']' : ''); return; }
    var st = e.error && e.error.stack ? String(e.error.stack).split('\\n').slice(0, 2).join(' | ') : '';
    fail(m + ' [' + f.split('/').pop() + ':' + e.lineno + ':' + e.colno + ']' + (st ? ' ' + st.slice(0, 160) : ''));
  }, true);
""" + s[b:]
s = s.replace("'Die 3D-Engine lädt nicht. Lade die Seite neu oder öffne sie über einen Webserver (nicht per Doppelklick).'", "'Die 3D-Engine lädt nicht. Lade die Seite neu.' + (foreign ? ' (' + foreign + ')' : '')", 1)
assert "(foreign ? ' ('" in s

# 3D-Modelle (Piratenbucht) direkt einbetten: GLTF-Lader aus dem Bündel, .glb und Texturen als data:-URLs
import base64 as _b64
MOD = {}
for dp, dn, fn in os.walk('../modelle'):
    for f in fn:
        if f.endswith('.glb') or f.endswith('.png'):
            rel = os.path.relpath(os.path.join(dp, f), '../modelle').replace(os.sep, '/')
            MOD[rel] = ('data:model/gltf-binary;base64,' if f.endswith('.glb') else 'data:image/png;base64,') + _b64.b64encode(open(os.path.join(dp, f), 'rb').read()).decode()
r("pirLoader = import('./vendor/three/addons/loaders/GLTFLoader.js').then(({ GLTFLoader }) => new GLTFLoader());",
  "pirLoader = Promise.resolve(window.__V).then(({ GLTFLoader }) => { const mg = new THREE.LoadingManager(); mg.setURLModifier(u => { const i = String(u).lastIndexOf('modelle/'); return i >= 0 && window.__MOD[u.slice(i + 8)] || u; }); return new GLTFLoader(mg); });")
s = s.replace('<script type="module">', '<script>window.__MOD = ' + json.dumps(MOD) + ';</script>\n<script type="module">', 1)

# three.js direkt einbetten (keine separaten Modul-Dateien, die Portale nicht laden)
import subprocess, re as _re2
subprocess.run('cd vb && npx esbuild entry.js --bundle --format=iife --minify --target=es2019 --outfile=vendor.js --log-level=warning', shell=True, check=True)
vjs = open('vb/vendor.js').read().replace('</script', '<\\/script')
s = _re2.sub(r'<link rel="modulepreload"[^>]*>\n', '', s)
imp = _re2.search(r"import \* as THREE from './vendor/three/three.module.js';\n(import \{ \w+ \} from './vendor/[^']+';\n)+", s)
assert imp, 'imports nicht gefunden'
names = _re2.findall(r"import \{ (\w+) \}", imp.group(0))
s = s[:imp.start()] + 'const THREE = window.__V.THREE;\nconst { ' + ', '.join(names) + ' } = window.__V;\n' + s[imp.end():]
s = s.replace('<script type="module">', '<script>' + vjs + '</script>\n<script type="module">', 1)
assert 'vendor/' not in s, 'vendor-Verweis übrig'

# ---- Ausgabe
if os.path.exists(DST): shutil.rmtree(DST)
os.makedirs(DST)
for f in ['lizenzen']: shutil.copytree('../' + f, DST + '/' + f)
shutil.copy('../modelle/piraten/LIZENZ-Kenney-CC0.txt', DST + '/lizenzen/Kenney-CC0.txt')
for f in ['icon.svg', 'icon-180.png', 'icon-192.png', 'icon-512.png']: shutil.copy(SRC + '/' + f, DST + '/' + f)
open(DST + '/index.html', 'w').write(s)
if '--zip' in sys.argv:
    if os.path.exists('kugelblitz-crazygames.zip'): os.remove('kugelblitz-crazygames.zip')
    shutil.make_archive('kugelblitz-crazygames', 'zip', DST)
print('ok', len(s))
