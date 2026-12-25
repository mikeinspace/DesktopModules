// Keeps the whole app on the phone, so it opens without a connection. `node web/release.mjs` writes the next two lines.
const VERSION = '7272ea428732';
const FILES = ["app.css","img/cloud.webp","img/icon-180.png","img/icon-192.png","img/icon-512.png","img/wood.jpg","img/woodbg.jpg","index.html","js/app.js","js/cards/bitcoin.js","js/cards/blockfall.js","js/cards/calculator.js","js/cards/clocks.js","js/cards/converter.js","js/cards/dice.js","js/cards/golf.js","js/cards/life.js","js/cards/minefield.js","js/cards/notepad.js","js/cards/qrmaker.js","js/cards/radio.js","js/cards/sweets.js","js/cards/timer.js","js/cards/weather.js","js/net.js","js/order.js","js/qr.js","js/sound.js","js/ui.js","manifest.webmanifest","sound/bell.wav"];

const cacheName = 'modules-' + VERSION;

self.addEventListener('install', event => {
  event.waitUntil(caches.open(cacheName)
    .then(cache => cache.addAll(['./', ...FILES].map(path => new Request(path, { cache: 'reload' }))))
    .then(() => self.skipWaiting()));
});

self.addEventListener('activate', event => {
  event.waitUntil(caches.keys()
    .then(names => Promise.all(names.filter(name => name.startsWith('modules-') && name !== cacheName).map(name => caches.delete(name))))
    .then(() => self.clients.claim()));
});

self.addEventListener('fetch', event => {
  const { request } = event;
  // Weather, prices and radio always go to their own services.
  if (request.method !== 'GET' || new URL(request.url).origin !== location.origin) return;
  event.respondWith(caches.open(cacheName)
    .then(cache => cache.match(request.mode === 'navigate' ? './' : request, { ignoreSearch: true }))
    .then(found => found ?? fetch(request)));
});
