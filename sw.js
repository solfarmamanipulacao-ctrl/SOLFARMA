// SolFarma — cache do shell para os apps abrirem sem internet.
// A rede sempre vence quando existe; o cache é só a rede de segurança.
// Caixa e administração ficam de fora de propósito: dado de dinheiro
// desatualizado engana mais do que ajuda.
const CACHE = 'solfarma-v5';
const SHELL = ['/', '/index.html', '/recepcao.html',
               '/brand.css', '/app.js', '/tema.js',
               '/logo.png', '/logo-navy.png', '/icon.svg',
               '/icon-192.png', '/icon-512.png', '/manifest.webmanifest'];

self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE).then(c => c.addAll(SHELL)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', e => {
  e.waitUntil(
    caches.keys()
      .then(ks => Promise.all(ks.filter(k => k !== CACHE).map(k => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

const SEM_CACHE = ['/caixa.html', '/adm.html'];

self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET') return;                        // POST/PATCH vão direto pra rede
  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;         // Supabase e CDN nunca do cache
  if (SEM_CACHE.includes(url.pathname)) return;            // dinheiro: só ao vivo
  e.respondWith(
    fetch(req)
      .then(res => {
        const copy = res.clone();
        caches.open(CACHE).then(c => c.put(req, copy));
        return res;
      })
      .catch(() => caches.match(req).then(hit => hit || caches.match('/index.html')))
  );
});
