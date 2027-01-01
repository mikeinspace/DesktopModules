// Keeps the whole app on the phone, so it opens without a connection. `node web/release.mjs` writes the next five lines.
const VERSION = '82f948a4560f';
const FILES = ["app.css","fonts/BodoniModa.woff2","fonts/ModuleBrush.woff2","fonts/ShareTechMono.woff2","fonts/SpecialElite.woff2","fonts/VT323.woff2","fonts/ZillaSlab.woff2","img/cards/artcard.webp","img/cards/asmr.webp","img/cards/bagatelle.webp","img/cards/bay.webp","img/cards/beads.webp","img/cards/beatbox.webp","img/cards/beeper.webp","img/cards/biology.webp","img/cards/blocks.webp","img/cards/breathe.webp","img/cards/btc.webp","img/cards/bubbles.webp","img/cards/calc.webp","img/cards/cardfile.webp","img/cards/cat.webp","img/cards/chemistry.webp","img/cards/clocks.webp","img/cards/codes.webp","img/cards/compass.webp","img/cards/convert.webp","img/cards/cradle.webp","img/cards/crossword.webp","img/cards/cryptogram.webp","img/cards/dice.webp","img/cards/eight.webp","img/cards/elements.webp","img/cards/escape.webp","img/cards/ferry.webp","img/cards/figures.webp","img/cards/filings.webp","img/cards/flash.webp","img/cards/fortune.webp","img/cards/gist.webp","img/cards/gita.webp","img/cards/globe.webp","img/cards/golf.webp","img/cards/goodword.webp","img/cards/honey.webp","img/cards/internet.webp","img/cards/knobs.webp","img/cards/labels.webp","img/cards/launch.webp","img/cards/lava.webp","img/cards/leaky.webp","img/cards/level.webp","img/cards/life.webp","img/cards/magnifier.webp","img/cards/mate.webp","img/cards/memory.webp","img/cards/mempool.webp","img/cards/metronome.webp","img/cards/mines.webp","img/cards/ministers.webp","img/cards/mixer.webp","img/cards/moon.webp","img/cards/musicbox.webp","img/cards/nixie.webp","img/cards/notepad.webp","img/cards/orrery.webp","img/cards/paint.webp","img/cards/paintchips.webp","img/cards/peaks.webp","img/cards/pepe.webp","img/cards/photos.webp","img/cards/phrases.webp","img/cards/physics.webp","img/cards/pi.webp","img/cards/pinart.webp","img/cards/pixels.webp","img/cards/pourover.webp","img/cards/presidents.webp","img/cards/primes.webp","img/cards/qr.webp","img/cards/radio.webp","img/cards/rain.webp","img/cards/sahur.webp","img/cards/selfie.webp","img/cards/sliding.webp","img/cards/slime.webp","img/cards/spin.webp","img/cards/stackreader.webp","img/cards/stamps.webp","img/cards/starmap.webp","img/cards/sudoku.webp","img/cards/sunclock.webp","img/cards/sweets.webp","img/cards/switches.webp","img/cards/synth.webp","img/cards/tank.webp","img/cards/telegraph.webp","img/cards/ticker.webp","img/cards/timer.webp","img/cards/tip.webp","img/cards/trivia.webp","img/cards/tuner.webp","img/cards/typewriter.webp","img/cards/wayback.webp","img/cards/weather.webp","img/cards/whitepaper.webp","img/cards/zen.webp","img/cloud.webp","img/crushed-velvet.webp","img/damascus-steel.webp","img/gold-leaf.webp","img/icon-180.png","img/icon-192.png","img/icon-512.png","img/sahur.webp","img/wood.jpg","index.html","js/app.js","js/arrange.js","js/artdata.js","js/backup.js","js/calm.js","js/cards/artcard.js","js/cards/asmr.js","js/cards/bagatelle.js","js/cards/bay.js","js/cards/beads.js","js/cards/beatbox.js","js/cards/beeper.js","js/cards/biology.js","js/cards/bitcoin.js","js/cards/blockfall.js","js/cards/breathe.js","js/cards/bubbles.js","js/cards/calculator.js","js/cards/cardfile.js","js/cards/cat.js","js/cards/chemistry.js","js/cards/clocks.js","js/cards/codes.js","js/cards/compass.js","js/cards/converter.js","js/cards/cradle.js","js/cards/crossword.js","js/cards/cryptogram.js","js/cards/dice.js","js/cards/eight.js","js/cards/elements.js","js/cards/escape.js","js/cards/ferry.js","js/cards/figures.js","js/cards/filings.js","js/cards/flash.js","js/cards/fortune.js","js/cards/gist.js","js/cards/gita.js","js/cards/globe.js","js/cards/golf.js","js/cards/goodword.js","js/cards/honey.js","js/cards/internet.js","js/cards/knobs.js","js/cards/labels.js","js/cards/launch.js","js/cards/lava.js","js/cards/leaky.js","js/cards/level.js","js/cards/life.js","js/cards/magnifier.js","js/cards/mate.js","js/cards/memory.js","js/cards/mempool.js","js/cards/metronome.js","js/cards/minefield.js","js/cards/ministers.js","js/cards/mixer.js","js/cards/moon.js","js/cards/musicbox.js","js/cards/nixie.js","js/cards/notepad.js","js/cards/orrery.js","js/cards/paint.js","js/cards/paintchips.js","js/cards/peaks.js","js/cards/pepe.js","js/cards/photoframe.js","js/cards/phrases.js","js/cards/physics.js","js/cards/pi.js","js/cards/pinart.js","js/cards/pixels.js","js/cards/pourover.js","js/cards/presidents.js","js/cards/primes.js","js/cards/qrmaker.js","js/cards/radio.js","js/cards/rain.js","js/cards/sahur.js","js/cards/selfie.js","js/cards/sliding.js","js/cards/slime.js","js/cards/spin.js","js/cards/stackreader.js","js/cards/stamps.js","js/cards/starmap.js","js/cards/sudoku.js","js/cards/sunclock.js","js/cards/sweets.js","js/cards/switches.js","js/cards/synth.js","js/cards/tank.js","js/cards/telegraph.js","js/cards/ticker.js","js/cards/timer.js","js/cards/tip.js","js/cards/trivia.js","js/cards/tuner.js","js/cards/typewriter.js","js/cards/wayback.js","js/cards/weather.js","js/cards/whitepaper.js","js/cards/zen.js","js/ferry.js","js/ferrydata.js","js/fidget.js","js/gamekit.js","js/gistdata.js","js/gitadata.js","js/globedata.js","js/keep.js","js/learndata.js","js/net.js","js/north.js","js/offline.js","js/offlinefiles.js","js/order.js","js/overview.js","js/paperdata.js","js/people.js","js/peopledata.js","js/pepedata.js","js/photos.js","js/pidata.js","js/place.js","js/puzzledata.js","js/puzzles.js","js/qr.js","js/sky.js","js/skydata.js","js/slides.js","js/slides/biology.js","js/slides/chemistry.js","js/slides/codes.js","js/slides/physics.js","js/slides/tools.js","js/sound.js","js/speech.js","js/stackfile.js","js/stackpaint.js","js/steps.js","js/textures.js","js/triviadata.js","js/ui.js","js/workspaces.js","manifest.webmanifest","sound/bell.wav","sound/knock.wav"];
const STEMS = '63fe1dc64978';
const MATERIALS = 'c5c8b682954f';
const EXTRAS = 'a3c8d1458141';

const cacheName = 'modules-' + VERSION;
// Each tune is kept after it first plays, and stays when a new version changes nothing in it.
const stemCache = 'stems-' + STEMS;
// So is each theme's material, once someone picks the theme.
const materialCache = 'materials-' + MATERIALS;
// And the whitepaper's pages, sample stacks and other files that only one card needs.
const extraCache = 'extras-' + EXTRAS;

self.addEventListener('install', event => {
  event.waitUntil(caches.open(cacheName)
    .then(cache => cache.addAll(['./', ...FILES].map(path => new Request(path, { cache: 'reload' }))))
    .then(() => self.skipWaiting()));
});

self.addEventListener('activate', event => {
  event.waitUntil(caches.keys()
    .then(names => Promise.all(names.filter(name => /^(modules|stems|materials|extras)-/.test(name) && ![cacheName, stemCache, materialCache, extraCache].includes(name)).map(name => caches.delete(name))))
    .then(() => self.clients.claim()));
});

self.addEventListener('fetch', event => {
  const { request } = event;
  // Weather, prices and radio always go to their own services.
  if (request.method !== 'GET' || new URL(request.url).origin !== location.origin) return;
  // Internet Monitor measures the connection, so its requests skip the kept copies.
  if (new URL(request.url).searchParams.has('fresh')) return;
  if (new URL(request.url).pathname.includes('/stems/')) return event.respondWith(kept(request, stemCache));
  if (new URL(request.url).pathname.includes('/materials/')) return event.respondWith(kept(request, materialCache));
  if (new URL(request.url).pathname.includes('/extras/')) return event.respondWith(kept(request, extraCache));
  event.respondWith(caches.open(cacheName)
    .then(cache => cache.match(request.mode === 'navigate' ? './' : request, { ignoreSearch: true }))
    .then(found => found ?? fetch(request)));
});

async function kept(request, name) {
  const cache = await caches.open(name);
  const found = await cache.match(request);
  if (found) return found;
  const answer = await fetch(request);
  // A full phone can refuse to keep it. It still plays or shows.
  if (answer.status === 200) await cache.put(request, answer.clone()).catch(() => {});
  return answer;
}
