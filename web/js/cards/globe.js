import { clamp, drag, icon, stillness } from '../ui.js';
import { spot } from '../calm.js';
import { choosePlace, skyPlace, timeIn, watchPlace } from '../place.js';
import { sun } from '../sky.js';
import data from '../globedata.js';

const turn = Math.PI / 180, size = 424;
/** Each has a name, a latitude and longitude, and a time zone. */
export const { cities } = data;
const wrap = degrees => ((degrees + 180) % 360 + 360) % 360 - 180;

/** Kilometers between two places over the ground. */
export function distance([a, b], [c, d]) {
  return 12_742 * Math.asin(Math.min(1, Math.sqrt(Math.sin((c - a) * turn / 2) ** 2 + Math.cos(a * turn) * Math.cos(c * turn) * Math.sin((d - b) * turn / 2) ** 2)));
}
/** In the reader's own unit, rounded because cities are wide. */
export function distanceText(from, to, language = globalThis.navigator?.language ?? 'en-US') {
  const region = (() => { try { return new Intl.Locale(language).maximize().region; } catch { return 'US'; } })(), miles = ['US', 'GB', 'LR', 'MM'].includes(region);
  const far = Math.round(distance(from, to) * (miles ? 0.621371 : 1) / 10) * 10;
  return far < 50 ? 'Close to home' : `${far.toLocaleString(language)} ${miles ? 'miles' : 'km'} away`;
}
/** Where the sun is straight overhead. */
export function overhead(date) {
  const [ra, dec] = sun(date), days = date.getTime() / 86_400_000 - 10_957.5;
  return [dec, wrap(ra - 280.46062 - 360.98564737 * days)];
}
/** Where a place is on a globe of radius 1 seen from above `view`. The third value is above zero on the near side. */
export function project([latitude, longitude], [up, across]) {
  const a = latitude * turn, b = (longitude - across) * turn, l = up * turn;
  return [Math.cos(a) * Math.sin(b), Math.cos(l) * Math.sin(a) - Math.sin(l) * Math.cos(a) * Math.cos(b), Math.sin(l) * Math.sin(a) + Math.cos(l) * Math.cos(a) * Math.cos(b)];
}

let land;
/** Land as one byte for each quarter of a degree. It is drawn once and shared. */
function landMap() {
  if (land) return land;
  const canvas = Object.assign(document.createElement('canvas'), { width: 1440, height: 720 }), c = canvas.getContext('2d', { willReadFrequently: true });
  c.beginPath();
  for (const ring of data.land.split('Z')) {
    const points = ring.slice(1).split(' ').map(Number);
    for (let i = 0; i + 1 < points.length; i += 2) if (i) c.lineTo(points[i], points[i + 1]); else c.moveTo(points[i], points[i + 1]);
    c.closePath();
  }
  c.fill('evenodd');
  const pixels = c.getImageData(0, 0, 1440, 720).data;
  land = new Uint8Array(1440 * 720);
  for (let i = 0; i < land.length; i++) land[i] = pixels[i * 4 + 3];
  return land;
}

/** Draws the globe a pixel at a time: land, sea, ice, and the night side. */
function paint(canvas, view, date) {
  const map = landMap(), c = canvas.getContext('2d'), image = c.createImageData(size, size), out = image.data, half = size / 2;
  const [sx, sy, sz] = project(overhead(date), view), up = view[0] * turn, sin = Math.sin(up), cos = Math.cos(up);
  for (let j = 0; j < size; j++) {
    for (let i = 0; i < size; i++) {
      const x = (i + 0.5) / half - 1, y = 1 - (j + 0.5) / half, q = x * x + y * y;
      if (q > 1) continue;
      const z = Math.sqrt(1 - q), latitude = Math.asin(Math.max(-1, Math.min(1, z * sin + y * cos))) / turn, longitude = view[1] + Math.atan2(x, z * cos - y * sin) / turn;
      const column = Math.floor(((longitude + 180) % 360 + 360) % 360 * 4) % 1440, row = Math.min(719, Math.floor((90 - latitude) * 4));
      const ground = map[row * 1440 + column] / 255, day = Math.max(0, Math.min(1, (x * sx + y * sy + z * sz) * 5 + 0.5)), light = (0.42 + 0.58 * day) * (0.62 + 0.38 * z);
      const ice = row > 600 ? 1 : Math.max(0, Math.min(1, (124 - row) / 44)), o = (j * size + i) * 4;
      out[o] = (38 + (84 + 110 * ice) * ground) * light;
      out[o + 1] = (112 + (64 + 64 * ice) * ground) * light;
      out[o + 2] = (190 + (150 * ice - 94) * ground) * light + (1 - day) * 26;
      out[o + 3] = 255;
    }
  }
  c.putImageData(image, 0, 0);
}

export default {
  id: 'globe', name: 'Pocket Globe',
  html: `<div class="body"><canvas class="world" width="${size}" height="${size}" role="img"></canvas><i class="city-pin"></i><div class="where-at"><b></b><strong></strong><span></span><span></span></div><div class="two low"><button type="button" class="key">Surprise</button><button type="button" class="key small" aria-label="Go home">${icon.undo}</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), world = $('.world'), [far, day] = [...card.querySelectorAll('.where-at span')].reverse(), [surprise, back] = card.querySelectorAll('.key');
    let home = skyPlace(), place, view, frame = 0, minute, shown = false;
    const own = () => ({ name: home.name, at: home.spot, zone: home.zone, home: true });
    const lean = latitude => clamp(latitude * 0.8, -55, 55);
    const write = () => {
      const now = new Date();
      $('b').textContent = place.name;
      $('b').className = place.name.length > 11 ? 'long' : '';
      $('strong').textContent = timeIn(now, place.zone);
      day.textContent = now.toLocaleDateString(undefined, { timeZone: place.zone, weekday: 'long' });
      far.textContent = place.home ? 'Home' : distanceText(home.spot, place.at);
      world.setAttribute('aria-label', `Globe, showing ${place.name}`);
    };
    const draw = () => {
      paint(world, view, new Date());
      const [x, y, near] = project(place.at, view);
      $('.city-pin').style.cssText = `left:${(-0.2 + 5.3 * (1 + x)).toFixed(2)}rem;top:${(-0.2 + 5.3 * (1 - y)).toFixed(2)}rem;opacity:${near > 0 ? 1 : 0}`;
    };
    const fly = next => {
      cancelAnimationFrame(frame);
      place = next;
      write();
      const from = view, to = [lean(place.at[0]), place.at[1]], across = wrap(to[1] - from[1]), start = performance.now();
      if (stillness() || !shown) { view = to; draw(); return; }
      const step = now => {
        const part = clamp((now - start) / 900, 0, 1), ease = 1 - (1 - part) ** 3;
        view = [from[0] + (to[0] - from[0]) * ease, wrap(from[1] + across * ease)];
        draw();
        if (part < 1) frame = requestAnimationFrame(step);
      };
      frame = requestAnimationFrame(step);
    };
    let hold;
    drag(world, event => {
      cancelAnimationFrame(frame);
      hold = { from: spot(event, world, 212, 212), view, moved: 0 };
    }, event => {
      const [x, y] = spot(event, world, 212, 212), dx = x - hold.from[0], dy = y - hold.from[1];
      hold.moved = Math.max(hold.moved, Math.hypot(dx, dy));
      if (hold.moved < 5) return;
      view = [clamp(hold.view[0] + dy * 0.55, -80, 80), wrap(hold.view[1] - dx * 0.55)];
      cancelAnimationFrame(frame);
      frame = requestAnimationFrame(draw);
    }, (event, stopped) => {
      if (stopped || hold.moved >= 5) return;
      const [x, y] = spot(event, world, 212, 212);
      let best = null, near = 40;
      for (const city of [own(), ...cities]) {
        const [a, b, side] = project(city.at, view), away = Math.hypot(106 * (1 + a) - x, 106 * (1 - b) - y);
        if (side > 0 && away < near) { near = away; best = city; }
      }
      if (best) fly(best);
    });
    surprise.onclick = () => { const others = cities.filter(({ name }) => name !== place.name && name !== home.name); fly(others[Math.floor(Math.random() * others.length)]); };
    back.onclick = () => fly(own());
    place = own();
    view = [lean(place.at[0]), place.at[1]];
    write();
    const stop = watchPlace(() => { home = skyPlace(); fly(own()); });
    const hide = () => { shown = false; clearInterval(minute); cancelAnimationFrame(frame); };
    return {
      show() { hide(); shown = true; if (place.home) { home = skyPlace(); place = own(); } write(); draw(); minute = setInterval(() => { write(); draw(); }, 10_000); },
      hide, remove() { hide(); stop(); },
      options: () => [['Choose your city', () => choosePlace(app)]],
    };
  },
};
