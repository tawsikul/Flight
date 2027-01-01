// Closes the page off from others, which browsers ask for before they give a page helpers (threads). See shell.html
self.addEventListener('install', () => self.skipWaiting()); self.addEventListener('activate', e => e.waitUntil(self.clients.claim()));
self.addEventListener('fetch', e => {
  const q = e.request; if (q.method !== 'GET' || !q.url.startsWith(self.registration.scope) || q.url.includes('/parts/') || (q.cache === 'only-if-cached' && q.mode !== 'same-origin')) return;
  e.respondWith(fetch(q).then(r => { if (!r.status || r.type === 'opaque') return r; const h = new Headers(r.headers); h.set('Cross-Origin-Opener-Policy', 'same-origin'); h.set('Cross-Origin-Embedder-Policy', 'require-corp'); h.set('Cross-Origin-Resource-Policy', 'same-origin');
    return new Response(r.body, { status: r.status, statusText: r.statusText, headers: h }); }));
});
