import { drag, fitCanvas, store } from '../ui.js';
import { between, calm, dayKey, layer, spot } from '../calm.js';

const W = 224, H = 140, floor = 119;
/** Clownfish, yellow tang, blue tang, anthias and chromis. The order is what a saved tank counts on. */
const kinds = [
  { file: 'Clownfish', size: 12 },
  { file: 'YellowTang', size: 11.5 },
  { file: 'BlueTang', size: 11 },
  { file: 'Anthias', size: 11 },
  { file: 'Chromis', size: 7.5 },
];
/** How near the glass each fish keeps, from 0 to 1. */
const near = [1, 0.62, 0.2, 0.8, 0.4, 0.1, 0.9, 0.5];
/** A fish's picture has eight strokes of the tail across and seven angles down, from side on to head on. */
export const strokes = 8, angles = 7;
/** Which angle to draw, and whether to mirror it, for a fish turned from 0 (facing right) to 180 (left). */
export const pose = turn => ({ mirrored: turn > 90, row: Math.min(angles - 1, Math.round((turn > 90 ? 180 - turn : turn) / 15)) });
/** Plants sway in strips, more toward the top. Their places match the reef's picture. */
const plants = [
  { file: 'Anemone', x: 56.17, y: 82.67, width: 50.17, height: 21.83, sway: 1.5, strips: 20 },
  { file: 'GrassLeft', x: 1.17, y: 59.5, width: 56.17, height: 68, sway: 3.4, strips: 40 },
  { file: 'GrassRight', x: 167.17, y: 56, width: 56.83, height: 72.17, sway: 3.4, strips: 40 },
];
const rays = [[18, 20, 0.16], [66, 34, 0.12], [128, 16, 0.17], [176, 28, 0.11]];
const make = i => ({ kind: i % kinds.length, near: near[i % near.length], x: between(30, 194), y: between(45, 105), vx: between(-8, 8), vy: 0, turn: Math.random() < 0.5 ? 0 : 180, fat: 0, wag: Math.random() * 6, goal: null, dart: 0 });

/** The bright net that ripples cast on the sand. It repeats without a seam. */
function ripples() {
  const n = 256, tile = layer(n, n), c = tile.getContext('2d'), image = c.createImageData(n, n);
  for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) {
    const px = i / n * 2 * Math.PI - 250, py = j / n * 2 * Math.PI - 250;
    let a = px, b = py, sum = 1;
    for (let k = 0; k < 5; k++) {
      const t = 3 * (1 - 3.5 / (k + 1)), next = px + Math.cos(t - a) + Math.sin(t + b);
      b = py + Math.sin(t - b) + Math.cos(t + a);
      a = next;
      sum += 1 / Math.hypot(px / (Math.sin(a + t) / 0.005), py / (Math.cos(b + t) / 0.005));
    }
    const light = Math.min(255, 255 * Math.abs(1.17 - (sum / 5) ** 1.4) ** 8), o = (j * n + i) * 4;
    image.data[o] = image.data[o + 1] = image.data[o + 2] = light;
    image.data[o + 3] = 255;
  }
  c.putImageData(image, 0, 0);
  return tile;
}

export default {
  id: 'tank', name: 'Fish Tank',
  html: '<canvas class="full" role="img" aria-label="Fish tank. Tap the water to drop food"></canvas><div class="fed" role="status"></div>',
  run(card, app) {
    const canvas = card.querySelector('canvas'), fed = card.querySelector('.fed');
    let count = Math.min(8, Math.max(1, Math.round(store.get('tank.fish', 5))));
    let fish = Array.from({ length: count }, (_, i) => make(i)), food = [], bubbles = [], clock = 0, tile = null;
    const net = layer(256, 256), strip = layer(512, 34), pictures = {};
    const today = () => { const saved = store.get('tank.fed', null); return saved?.day === dayKey() ? saved.count : 0; };
    const label = () => { const eaten = today(); fed.textContent = eaten ? `${eaten} ${eaten === 1 ? 'flake' : 'flakes'} eaten today` : 'Tap the water to feed them'; };
    const ready = name => pictures[name]?.naturalWidth > 0;
    /** The pictures download the first time the card shows. Any that failed get another try the next time. */
    const load = () => {
      for (const name of ['Reef', ...plants.map(plant => plant.file), ...kinds.map(kind => kind.file)]) {
        if (!pictures[name] || (pictures[name].complete && !ready(name))) pictures[name] = Object.assign(new Image(), { onload: () => motion.drawn(), src: `extras/scenes/${name}.webp` });
      }
    };

    const swim = (one, time) => {
      const { size } = kinds[one.kind], face = one.turn < 90 ? 1 : -1;
      const close = food.reduce((best, bit) => { const far = Math.hypot(bit.x - one.x, bit.y - one.y); return far < best[1] ? [bit, far] : best; }, [null, 130]);
      let speed = 9;
      if (close[0] && one.dart <= 0) {
        one.goal = [close[0].x - face * size * 0.8, close[0].y]; speed = 46;
        if (close[1] < size * 1.15) {
          food.splice(food.indexOf(close[0]), 1); one.fat = Math.min(1, one.fat + 0.22);
          store.set('tank.fed', { day: dayKey(), count: today() + 1 }); label();
        }
      } else if (!one.goal || Math.hypot(one.goal[0] - one.x, one.goal[1] - one.y) < 8 || Math.random() < time * 0.1) one.goal = [between(20, W - 20), between(42, floor - 13)];
      if (one.dart > 0) { one.dart -= time; speed = 95; }
      const dx = one.goal[0] - one.x, dy = one.goal[1] - one.y, far = Math.hypot(dx, dy) || 1;
      one.vx += (dx / far * speed - one.vx) * time * 2; one.vy += (dy / far * speed * 0.65 - one.vy) * time * 2;
      one.x = Math.min(W - 12, Math.max(12, one.x + one.vx * time)); one.y = Math.min(floor - 8, Math.max(34, one.y + one.vy * time));
      if (Math.abs(one.vx) > 1.5) { const left = (one.vx > 0 ? 0 : 180) - one.turn; one.turn += Math.sign(left) * Math.min(Math.abs(left), time * (one.dart > 0 ? 560 : 260)); }
      one.wag += time * (5 + Math.hypot(one.vx, one.vy) * 0.34);
      one.fat = Math.max(0, one.fat - time * 0.012);
      if (Math.random() < time * 0.06) bubbles.push([one.x + face * size, one.y, between(0.6, 1.2)]);
    };
    const sketch = (c, one) => {
      const { file, size } = kinds[one.kind];
      if (!ready(file)) return;
      const sheet = pictures[file], wide = sheet.naturalWidth / strokes, high = sheet.naturalHeight / angles, { mirrored, row } = pose(one.turn);
      const across = size * 3.55 * (0.86 + 0.2 * one.near), down = across * high / wide;
      c.save(); c.translate(one.x, one.y); if (mirrored) c.scale(-1, 1);
      c.rotate(Math.max(-0.45, Math.min(0.45, one.vy / (Math.abs(one.vx) + 14))) * Math.abs(Math.cos(one.turn * Math.PI / 180)));
      c.scale(1, 1 + one.fat * 0.14);
      // A pixel in from each side keeps the next frame out.
      c.drawImage(sheet, Math.floor(one.wag / (2 * Math.PI) * strokes) % strokes * wide + 1, row * high + 1, wide - 2, high - 2, -across / 2, -down / 2, across, down);
      c.restore();
    };
    const sway = (c, { file, x, y, width, height, sway, strips }) => {
      if (!ready(file)) return;
      const picture = pictures[file], tall = picture.naturalHeight / strips, step = height / strips;
      for (let i = 0; i < strips; i++) {
        const up = 1 - i / strips, more = i < strips - 1 ? 1 : 0;
        const by = sway * up ** 1.5 * (Math.sin(clock * 0.9 + x + up * 1.6) + 0.4 * Math.sin(clock * 1.7 + x * 2 + up * 3));
        c.drawImage(picture, 0, i * tall, picture.naturalWidth, tall + more, x + by, y + i * step, width, step + more * step / tall);
      }
    };
    /** Two nets drift across each other, and light shows where both are bright. They shrink toward the back. */
    const shimmer = c => {
      tile ??= ripples();
      const n = net.getContext('2d'), wrap = (x, y) => { x = (x % 256 + 256) % 256; y = (y % 256 + 256) % 256; for (const i of [0, -256]) for (const j of [0, -256]) n.drawImage(tile, x + i, y + j); };
      n.globalCompositeOperation = 'source-over'; wrap(clock * 7, clock * 5);
      n.globalCompositeOperation = 'darken'; wrap(90 - clock * 6, 40 + clock * 8);
      const s = strip.getContext('2d');
      s.clearRect(0, 0, 512, 34);
      for (let i = 0; i < 34; i++) {
        const wide = 512 / (0.5 + i / 40);
        s.globalAlpha = Math.min(1, i / 14);
        for (let x = 256 - wide * 1.5; x < 512; x += wide) if (x > -wide) s.drawImage(net, 0, i * 6 % 250, 256, 3, x, i, wide, 1);
      }
      c.save(); c.globalCompositeOperation = 'overlay'; c.globalAlpha = 0.5; c.drawImage(strip, 0, 0, 512, 34, 0, 106, W, 34); c.restore();
    };
    const draw = time => {
      clock += time;
      for (const one of fish) swim(one, time);
      food = food.filter(bit => { bit.age += time; if (bit.y < bit.floor) { bit.y += 9 * time; bit.x += Math.sin(bit.age * 3 + bit.r * 9) * 4 * time; } return bit.age < 24; });
      // The air stone sits behind the pot.
      if (Math.random() < time * 2) bubbles.push([171 + between(-1.5, 1.5), 104, between(0.8, 2.1)]);
      bubbles = bubbles.filter(b => { b[1] -= (14 + b[2] * 7) * time; b[0] += Math.sin(b[1] / 4 + b[2] * 9) * 3 * time; return b[1] > 3; });
      const c = fitCanvas(canvas, W, H);
      c.imageSmoothingQuality = 'high';
      if (ready('Reef')) c.drawImage(pictures.Reef, 0, 0, W, H);
      else { const water = c.createLinearGradient(0, 0, 0, H); water.addColorStop(0, '#1b87ad'); water.addColorStop(1, '#0a4a72'); c.fillStyle = water; c.fillRect(0, 0, W, H); }
      shimmer(c);
      c.save(); c.globalCompositeOperation = 'screen';
      for (const [x, wide, light] of rays) {
        const by = Math.sin(clock * 0.35 + x) * 7, beam = c.createLinearGradient(0, 0, 0, 118);
        beam.addColorStop(0, `rgba(170,235,245,${light * (0.4 + 0.14 * Math.sin(clock * 0.8 + x * 2))})`); beam.addColorStop(1, 'rgba(120,210,235,0)');
        c.fillStyle = beam;
        for (const inset of [0, 3, 6]) { c.beginPath(); c.moveTo(x + inset, -2); c.lineTo(x + wide - inset, -2); c.lineTo(x + wide * 1.7 + 26 + by - inset * 2, 118); c.lineTo(x + 20 + by + inset * 2, 118); c.fill(); }
      }
      c.restore();
      for (const one of fish) {
        // A soft shadow on the sand, fainter as the fish swims higher.
        const high = Math.max(0, (floor + 5 * one.near - one.y) / 80), r = kinds[one.kind].size * (1 + high * 0.6), dark = c.createRadialGradient(0, 0, 0, 0, 0, r);
        dark.addColorStop(0, `rgba(20,30,40,${Math.max(0, 0.34 * (1 - high * 0.75))})`); dark.addColorStop(1, 'rgba(20,30,40,0)');
        c.save(); c.translate(one.x + 5, 112 + 12 * one.near); c.scale(1, 0.2); c.fillStyle = dark; c.beginPath(); c.arc(0, 0, r, 0, 7); c.fill(); c.restore();
      }
      const order = [...fish].sort((a, b) => a.near - b.near);
      sway(c, plants[0]);
      for (const one of order) if (one.near < 0.5) sketch(c, one);
      sway(c, plants[1]); sway(c, plants[2]);
      for (const [x, y, r] of bubbles) {
        const skin = c.createRadialGradient(x - r * 0.3, y - r * 0.3, r * 0.1, x, y, r);
        skin.addColorStop(0, '#ffffff47'); skin.addColorStop(0.7, '#beebfa1a'); skin.addColorStop(0.93, '#ebfcffbf'); skin.addColorStop(1, '#ebfcff1a');
        c.fillStyle = skin; c.beginPath(); c.arc(x, y, r, 0, 7); c.fill();
        c.fillStyle = '#fffffff2'; c.beginPath(); c.arc(x - r * 0.38, y - r * 0.42, r * 0.2, 0, 7); c.fill();
      }
      for (const one of order) if (one.near >= 0.5) sketch(c, one);
      for (const bit of food) {
        c.save(); c.globalAlpha = Math.min(1, (24 - bit.age) / 3); c.translate(bit.x, bit.y); c.rotate(bit.age * 1.3 + bit.r * 9); c.scale(1, 0.35 + 0.6 * Math.abs(Math.sin(bit.age * 2 + bit.r * 5)));
        c.fillStyle = bit.color; c.beginPath();
        for (let i = 0; i < 7; i++) { const far = bit.r * (0.75 + 0.35 * Math.sin(i * 2.4 + bit.r * 20)); c.lineTo(Math.cos(i * 0.9) * far, Math.sin(i * 0.9) * far); }
        c.fill(); c.restore();
      }
      // Darker at the top, so the title stays easy to read.
      const top = c.createLinearGradient(0, 0, 0, 34); top.addColorStop(0, '#031e348c'); top.addColorStop(1, '#031e3400');
      c.fillStyle = top; c.fillRect(0, 0, W, 34);
    };
    const moving = calm(draw);
    let shown = false;
    const motion = { ...moving, show() { shown = true; load(); moving.show(); }, hide() { shown = false; moving.hide(); }, drawn() { if (shown) draw(0); } };
    drag(canvas, event => {
      const [x, y] = spot(event, canvas, W, H);
      motion.poke();
      const hit = fish.find(one => Math.hypot(one.x - x, (one.y - y) * 1.4) < kinds[one.kind].size * 1.2);
      if (hit) { hit.dart = 0.6; hit.goal = [x < W / 2 ? W - 20 : 20, between(45, 104)]; return; }
      if (food.length > 40) return;
      for (let i = 0; i < 5; i++) food.push({ x: Math.min(W - 6, Math.max(6, x + between(-9, 9))), y: Math.max(30, Math.min(y, 100)) + between(-4, 4), floor: between(116, 124), r: between(1, 1.8), age: 0, color: ['#d9742c', '#e6b352', '#b8402c'][i % 3] });
    }, () => {});
    const stock = by => () => { count += by; store.set('tank.fish', count); if (by > 0) fish.push(make(count - 1)); else fish.pop(); app.close(); motion.show(); };
    label();
    return { show() { label(); motion.show(); }, hide: motion.hide, remove: motion.hide, options: () => [...(count < 8 ? [['Add a fish', stock(1)]] : []), ...(count > 1 ? [['Take a fish out', stock(-1)]] : [])] };
  },
};
