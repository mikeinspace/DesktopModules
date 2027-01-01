// Draws the card picker's pictures from the cards themselves, with sample readings. Run it after adding a card or
// changing how one looks: node web/pictures.mjs [card id ...]. It needs Playwright, which the app itself doesn't use.
import { createServer } from 'node:http';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { categories } from './js/workspaces.js';

const { chromium } = createRequire(import.meta.url)('playwright');
const here = new URL('./', import.meta.url);
const types = { html: 'text/html', js: 'text/javascript', css: 'text/css', webp: 'image/webp', jpg: 'image/jpeg', png: 'image/png' };
/** Sharp in two columns on a phone with three pixels to a point. */
const width = 540;
const now = new Date('2026-10-20T14:09:30Z');

const server = createServer((request, response) => {
  const path = new URL(request.url, 'http://localhost').pathname.slice(1) || 'index.html';
  try {
    const file = readFileSync(new URL(path, here));
    response.writeHead(200, { 'content-type': types[path.split('.').pop()] ?? 'application/octet-stream' }).end(file);
  } catch { response.writeHead(404).end(); }
});
await new Promise(ready => { server.listen(0, '127.0.0.1', ready); });

const days = Array.from({ length: 7 }, (_, i) => new Date(now.getTime() + i * 86_400_000).toISOString().slice(0, 10));
const answers = [
  ['api.open-meteo.com', { current: { temperature_2m: 18, weather_code: 2, is_day: 1 }, daily: { time: days, temperature_2m_max: [21, 19, 17, 18, 22, 23, 20], temperature_2m_min: [12, 11, 10, 9, 12, 14, 13], weather_code: [2, 3, 61, 2, 0, 0, 80] } }],
  ['api.kraken.com', { error: [], result: { XXBTZCAD: Array.from({ length: 720 }, (_, i) => [now / 1000 - (719 - i) * 300, '', '', '', String(100_000 + i * 9 + Math.sin(i / 20) * 900 + Math.sin(i / 7) * 300), '', '', 1]), last: 1 } }],
  ['api.frankfurter.dev', { rate: 1.4, date: days[0] }],
  ['mempool-blocks', [{ medianFee: 6.2 }, { medianFee: 3.1 }]],
  ['fees/recommended', { fastestFee: 8, halfHourFee: 5, hourFee: 3 }],
  ['mempool.space', [{ id: '0'.repeat(20) + 'a'.repeat(44), height: 965_000, timestamp: now / 1000 - 540 }]],
];
const saved = {
  // Every card, three to a page.
  pages: Object.values(categories).flat().reduce((pages, id, i) => { if (i % 3) pages.at(-1).cards.push(id); else pages.push({ name: '', cards: [id] }); return pages; }, []),
  tip: { bill: 8640, rate: 18, people: 3, round: false },
  crossword: { day: now.toISOString().slice(0, 10), letters: [...'OWE  LAMP DRA  '].map(letter => letter.trim()) },
  cryptogram: { text: 'LOOK BEFORE|YOU LEAP', key: 'XZNYKRBWGQHVJTMUCEPFOLASDI', guesses: { O: 'O', E: 'E', L: 'L' } },
  sudoku: { givens: '052413100006520304340100065000003005', values: '652413134526520304340100065000003005' },
  memory: { deck: ['Sun', 'Fish', 'Key', 'Leaf', 'Heart', 'Sun', 'Moon', 'Mushroom', 'Fish', 'Boat', 'Leaf', 'Umbrella', 'Heart', 'Key', 'Mushroom', 'Umbrella', 'Moon', 'Boat'], found: ['Sun', 'Fish', 'Mushroom', 'Heart'], turns: 7 },
  sliding: { size: 3, tiles: [0, 1, 2, 4, 8, 5, 3, 6, 7], moves: 9, picture: 'Lighthouse' },
  stackreader: { sample: 'PondNotes', name: 'Pond Notes' },
  'sky.city': 'Europe/Lisbon',
  peaks: { table: [3, 17, 45, 8, 22, 36, 50, 11, 30, 40, 6, 19, 28, 33, 47, 1, 14, 25, null, 9, 31, 20, 48, 38, 4, 15, null, null], stock: [0, 2, 5, 7, 10, 12, 13, 16, 18, 21, 23, 24, 26], waste: 44 },
  typewriter: { marks: ['Dear Ada,', 'The harbor was loud', 'all night. Send tea,', 'and soon'].flatMap((line, row) => [...line].flatMap((letter, column) => letter === ' ' ? [] : [[row, column, letter, row === 3 && column > 3 ? 1 : 0]])), row: 3, column: 8 },
  escape: { level: 8, cells: 'BBI.JHH.G.HHCCEDDAAF', moves: 0 },
  cardfile: [['Alder Bikes', '555-0118', 'Ask for the repair desk'], ['Dr. Dunmore', '555-0164', 'Checkups, Tuesdays'], ['Harbor Bakery', '555-0142', 'Rye bread by noon'], ['Marlow Vet', '555-0127', 'Biscuit sees Dr. Finch'], ['Sparrow Taxi', '555-0190', 'Cash or card']],
  gist: { title: 'Frankenstein', part: 0 },
  mate: 2,
  pi: { known: 8, helped: false },
  bubbles: [0, 1, 9, 10, 18, 3, 27],
  launch: [['Maps', 'https://maps.apple.com/'], ['Music', 'music:'], ['Recipes', 'https://example.com/'], ['Library', 'https://library.example.com/'], ['Shortcuts', 'shortcuts:']].map(([name, link]) => ({ name, link })),
  notes: [{ text: 'Groceries\nMilk, eggs, coffee\nLibrary books', bold: false }],
  stamps: [['Email', 'hello@example.com'], ['Address', '12 Harbour Street'], ['Thanks', 'Thank you!'], ['Sign-off', 'Best wishes']].map(([name, text]) => ({ name, text })),
  'weather.place': { name: 'Lisbon', latitude: 38.7, longitude: -9.1 },
};

const browser = await chromium.launch();
const context = await browser.newContext({ viewport: { width: 393, height: 780 }, deviceScaleFactor: 3, hasTouch: true, isMobile: true, locale: 'en-CA', timezoneId: 'America/Toronto', serviceWorkers: 'block' });
await context.addInitScript(values => { for (const [key, value] of Object.entries(values)) localStorage.setItem('modules.' + key, JSON.stringify(value)); }, saved);
await context.route(url => url.hostname !== '127.0.0.1', route => {
  const answer = answers.find(([part]) => route.request().url().includes(part));
  return answer ? route.fulfill({ json: answer[1], headers: { 'access-control-allow-origin': '*' } }) : route.abort();
});
const page = await context.newPage();
await page.clock.setFixedTime(now);
await page.goto(`http://127.0.0.1:${server.address().port}/`);
// Photo Frame gets one of the Mac app's sample backgrounds, never a personal photo.
await page.evaluate(async data => {
  const { photos } = await import('/js/photos.js');
  photos.save([await photos.add(new Blob([Uint8Array.from(atob(data), letter => letter.charCodeAt(0))]))]);
}, readFileSync(new URL('../macOS/Resources/Backgrounds/Ridgeline.jpg', here)).toString('base64'));
await page.reload();
// The install hint would cover a card.
await page.addStyleTag({ content: '.toast{display:none!important}.card{border-radius:0!important}.card::after{display:none}' });
const all = await page.locator('.card').evaluateAll(cards => cards.map(card => card.classList[1]));
const wanted = process.argv.slice(2);
mkdirSync(new URL('img/cards/', here), { recursive: true });
for (const id of wanted.length ? wanted : all) {
  const card = page.locator(`.card.${id}`);
  await card.evaluate(node => node.scrollIntoView({ behavior: 'instant', inline: 'start', block: 'nearest' }));
  await page.waitForTimeout(700);
  if (id === 'compass') {
    // A computer has no compass, so give it a reading and let the card settle.
    await page.evaluate(() => { DeviceOrientationEvent.requestPermission = async () => 'granted'; });
    if (await card.locator('.key').textContent() === 'Turn on') await card.locator('.key').click();
    await page.evaluate(() => dispatchEvent(new DeviceOrientationEvent('deviceorientationabsolute', { alpha: 48, beta: 0, gamma: 0, absolute: true })));
    await page.waitForTimeout(5000);
  }
  if (id === 'level') {
    await page.evaluate(() => { DeviceOrientationEvent.requestPermission = async () => 'granted'; });
    if (await card.locator('.key').textContent() === 'Turn on') await card.locator('.key').click();
    await page.evaluate(() => dispatchEvent(new DeviceOrientationEvent('deviceorientation', { alpha: 0, beta: 0, gamma: -1.6 })));
    await page.waitForTimeout(6000);
  }
  if (id === 'wayback') {
    await page.evaluate(() => {
      DeviceOrientationEvent.requestPermission = async () => 'granted';
      const at = (latitude, longitude) => ({ coords: { latitude, longitude, accuracy: 6, heading: null, speed: 0 } });
      Object.defineProperty(navigator, 'geolocation', { configurable: true, value: { watchPosition(found) { window.walk = (...to) => found(at(...to)); walk(38.7, -9.1); return 1; }, clearWatch() {} } });
    });
    await card.locator('.key').click();
    await page.evaluate(() => { walk(38.69594, -9.10505); dispatchEvent(new DeviceOrientationEvent('deviceorientationabsolute', { alpha: 347, beta: 0, gamma: 0, absolute: true })); });
    await page.waitForTimeout(5000);
  }
  if (id === 'tuner') {
    // An A string, a little flat.
    await page.evaluate(() => { navigator.mediaDevices.getUserMedia = async () => {
      const context = new AudioContext(), out = context.createMediaStreamDestination(), string = new OscillatorNode(context, { type: 'sawtooth', frequency: 109.2 });
      string.connect(new GainNode(context, { gain: 0.2 })).connect(out);
      string.start();
      return out.stream;
    }; });
    await card.locator('.key').click();
    await page.waitForTimeout(2500);
  }
  if (id === 'magnifier') {
    await page.evaluate(() => { navigator.mediaDevices.getUserMedia = async () => {
      const canvas = document.createElement('canvas'), context = canvas.getContext('2d');
      [canvas.width, canvas.height] = [2160, 3840];
      const lines = ['Sow 5 cm deep and 20 cm apart, from', 'May to early July, once frosts are over.', 'Give each plant a cane 2 m tall. Water', 'well when the first flowers open, and', 'pick every two days while the pods are', 'young. Keep the packet cool and dry.'];
      const paint = () => {
        context.fillStyle = '#f6edd6';
        context.fillRect(0, 0, 2160, 3840);
        context.fillStyle = '#1f5a35';
        context.font = 'italic 84px Georgia,serif';
        context.fillText('Scarlet flowers, long tender pods', 480, 1670);
        context.fillStyle = '#2a2118';
        context.font = '56px Helvetica,Arial,sans-serif';
        lines.forEach((line, i) => context.fillText(line, 590, 1800 + i * 78));
      };
      paint();
      setInterval(paint, 100);
      return canvas.captureStream(10);
    }; });
    await card.locator('.magnifier-off .key').click();
    await page.waitForTimeout(1500);
  }
  const shot = (await card.screenshot()).toString('base64');
  const webp = await page.evaluate(async ([shot, width]) => {
    const image = new Image();
    image.src = 'data:image/png;base64,' + shot;
    await image.decode();
    const canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = Math.round(width / 1.6);
    const context = canvas.getContext('2d');
    context.imageSmoothingQuality = 'high';
    context.drawImage(image, 0, 0, canvas.width, canvas.height);
    return canvas.toDataURL('image/webp', 0.82).split(',')[1];
  }, [shot, width]);
  writeFileSync(new URL(`img/cards/${id}.webp`, here), Buffer.from(webp, 'base64'));
}
await browser.close();
server.close();
