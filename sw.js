// Keeps the game on the device, so it opens fast and works without internet. Every time the game opens it asks for
// the list of files and their fingerprints, and downloads only what changed.
const KEEP = 'flight-files', LIST = new URL('files.json', self.registration.scope).href, HOME = new URL('./', self.registration.scope).href, LIBS = /^https:\/\/(cdnjs\.cloudflare\.com|cdn\.jsdelivr\.net|fonts\.(googleapis|gstatic)\.com)\//;
let list = null, asked = null;
self.addEventListener('install', () => self.skipWaiting()); self.addEventListener('activate', e => e.waitUntil(self.clients.claim()));
async function newest() {      // the list now on the site, or the last one we saw when there is no internet
  const c = await caches.open(KEEP);
  try { const stop = new AbortController(), t = setTimeout(() => stop.abort(), 4000), r = await fetch(LIST + '?t=' + Date.now(), { cache: 'no-store', signal: stop.signal }); clearTimeout(t); if (!r.ok) throw 0; const j = await r.clone().json(); await c.put(LIST, r); list = j.files; tidy(c); } catch (e) { const r = await c.match(LIST); list = r ? (await r.json()).files : null; }
  return list;
}
async function tidy(c) { const good = new Set(Object.entries(list).map(([f, h]) => HOME + f + '?v=' + h)); for (const q of await c.keys()) if (q.url.startsWith(HOME) && q.url !== LIST && !good.has(q.url)) c.delete(q); }
async function file(name) {
  const c = await caches.open(KEEP), h = list && list[name]; if (!h) return null; const key = HOME + name + '?v=' + h, had = await c.match(key); if (had) return had;
  const r = await fetch(key, { cache: 'no-cache' }); if (r.ok) c.put(key, r.clone()).catch(() => {}); return r;
}
self.addEventListener('fetch', e => {
  const q = e.request, u = q.url.split(/[?#]/)[0]; if (q.method !== 'GET') return;
  if (q.mode === 'navigate' && (u === HOME || u === HOME + 'index.html')) { asked = newest(); e.respondWith(asked.then(() => file('index.html')).then(r => r || fetch(q))); return; }
  if (u.startsWith(HOME) && u !== LIST) { e.respondWith((async () => { if (asked) await asked; if (!list) await newest(); return (await file(decodeURIComponent(u.slice(HOME.length)))) || fetch(q); })()); return; }
  if (LIBS.test(q.url)) e.respondWith((async () => { const c = await caches.open(KEEP), had = await c.match(q.url); if (had) return had; const r = await fetch(q); if (r.ok) c.put(q.url, r.clone()).catch(() => {}); return r; })());
});
