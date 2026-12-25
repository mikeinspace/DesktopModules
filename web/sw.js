// Keeps the whole app on the phone, so it opens without a connection. `node web/release.mjs` writes the next three lines.
const VERSION = '48afbd03108b';
const FILES = ["app.css","img/cloud.webp","img/icon-180.png","img/icon-192.png","img/icon-512.png","img/wood.jpg","img/woodbg.jpg","index.html","js/app.js","js/arrange.js","js/cards/bay.js","js/cards/beatbox.js","js/cards/bitcoin.js","js/cards/blockfall.js","js/cards/calculator.js","js/cards/clocks.js","js/cards/converter.js","js/cards/dice.js","js/cards/golf.js","js/cards/honey.js","js/cards/life.js","js/cards/mempool.js","js/cards/minefield.js","js/cards/mixer.js","js/cards/moon.js","js/cards/notepad.js","js/cards/qrmaker.js","js/cards/radio.js","js/cards/stamps.js","js/cards/sweets.js","js/cards/timer.js","js/cards/weather.js","js/gamekit.js","js/net.js","js/order.js","js/overview.js","js/qr.js","js/sound.js","js/ui.js","manifest.webmanifest","sound/bell.wav"];
const STEMS = '63fe1dc64978';

const cacheName = 'modules-' + VERSION;
// Each tune is kept after it first plays, and stays when a new version changes nothing in it.
const stemCache = 'stems-' + STEMS;

self.addEventListener('install', event => {
  event.waitUntil(caches.open(cacheName)
    .then(cache => cache.addAll(['./', ...FILES].map(path => new Request(path, { cache: 'reload' }))))
    .then(() => self.skipWaiting()));
});

self.addEventListener('activate', event => {
  event.waitUntil(caches.keys()
    .then(names => Promise.all(names.filter(name => /^(modules|stems)-/.test(name) && ![cacheName, stemCache].includes(name)).map(name => caches.delete(name))))
    .then(() => self.clients.claim()));
});

self.addEventListener('fetch', event => {
  const { request } = event;
  // Weather, prices and radio always go to their own services.
  if (request.method !== 'GET' || new URL(request.url).origin !== location.origin) return;
  if (new URL(request.url).pathname.includes('/stems/')) return event.respondWith(stem(request));
  event.respondWith(caches.open(cacheName)
    .then(cache => cache.match(request.mode === 'navigate' ? './' : request, { ignoreSearch: true }))
    .then(found => found ?? fetch(request)));
});

async function stem(request) {
  const cache = await caches.open(stemCache);
  const found = await cache.match(request);
  if (found) return found;
  const answer = await fetch(request);
  // A full phone can refuse to keep it. The tune still plays.
  if (answer.status === 200) await cache.put(request, answer.clone()).catch(() => {});
  return answer;
}
