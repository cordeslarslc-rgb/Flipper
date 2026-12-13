// Kugelblitz – Zwischenspeicher fürs schnelle Starten
// Seite: zuerst aus dem Netz (neueste Version), bei schwachem Netz nach 3 s die gespeicherte.
// Bilder, Schriften, Modelle, Klänge: sofort aus dem Speicher, im Hintergrund aufgefrischt.
const CACHE = 'kugelblitz-v2';
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', e => e.waitUntil((async () => {
  for (const k of await caches.keys()) if (k !== CACHE) await caches.delete(k);
  await self.clients.claim();
})()));
self.addEventListener('fetch', e => {
  const r = e.request, u = new URL(r.url);
  if (r.method !== 'GET' || u.origin !== location.origin || r.headers.has('range') || u.pathname.endsWith('/sw.js')) return;
  const page = r.mode === 'navigate' || u.pathname.endsWith('/') || u.pathname.endsWith('.html');
  e.respondWith((async () => {
    const cache = await caches.open(CACHE);
    const old = await cache.match(r, { ignoreSearch: page });
    const net = fetch(r, page ? { cache: 'no-cache' } : {}).then(res => {
      if (res.ok && res.status === 200 && res.type === 'basic') res.clone().arrayBuffer().then(buf => { if (buf.byteLength) cache.put(r, new Response(buf, { status: 200, headers: { 'Content-Type': res.headers.get('Content-Type') || '' } })); }).catch(() => {});   // leere Antworten (kaputter GitHub-Zwischenspeicher) nie übernehmen
      return res;
    });
    e.waitUntil(net.then(() => {}, () => {}));
    if (!old) return net;
    if (!page) return old;
    return Promise.race([net.catch(() => old), new Promise(ok => setTimeout(() => ok(old), 3000))]);
  })());
});
