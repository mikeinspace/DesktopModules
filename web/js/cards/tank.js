import { drag, fitCanvas, store } from '../ui.js';
import { between, calm, dayKey, spot } from '../calm.js';

const W = 224, H = 140, floor = 119;
const kinds = [
  { body: '#ff8a2b', back: '#e2571b', stripe: '#fff4e2', size: 12 },
  { body: '#ffd83d', back: '#f0a51f', stripe: '#3c3a66', size: 10 },
  { body: '#5fb4ff', back: '#2b62d9', stripe: '#d9f3ff', size: 9 },
  { body: '#ff7fa8', back: '#cf3f7a', stripe: '#ffd9e6', size: 11 },
  { body: '#b9f06a', back: '#55b04a', stripe: '#f6ffd9', size: 7 },
];
const make = i => ({ kind: i % kinds.length, x: between(30, 194), y: between(45, 105), vx: between(-8, 8), vy: 0, face: 1, fat: 0, turn: Math.random() * 9, goal: null, dart: 0 });

export default {
  id: 'tank', name: 'Fish Tank',
  html: '<canvas class="full" role="img" aria-label="Fish tank. Tap the water to drop food"></canvas><div class="fed" role="status"></div>',
  run(card, app) {
    const canvas = card.querySelector('canvas'), fed = card.querySelector('.fed');
    let count = Math.min(8, Math.max(1, Math.round(store.get('tank.fish', 5))));
    let fish = Array.from({ length: count }, (_, i) => make(i)), food = [], bubbles = [], clock = 0;
    const today = () => { const saved = store.get('tank.fed', null); return saved?.day === dayKey() ? saved.count : 0; };
    const label = () => { const eaten = today(); fed.textContent = eaten ? `${eaten} ${eaten === 1 ? 'flake' : 'flakes'} eaten today` : 'Tap the water to feed them'; };
    const weeds = [[14, 52, '#1f8a5b'], [22, 36, '#37b36c'], [31, 58, '#1c7a58'], [188, 44, '#2fa565'], [197, 66, '#1b7552'], [207, 40, '#3cbf74']];

    const swim = (one, time) => {
      const { size } = kinds[one.kind];
      const near = food.reduce((best, bit) => { const far = Math.hypot(bit.x - one.x, bit.y - one.y); return far < best[1] ? [bit, far] : best; }, [null, 130]);
      let speed = 11;
      if (near[0] && one.dart <= 0) {
        one.goal = [near[0].x - one.face * size * 0.8, near[0].y]; speed = 46;
        if (near[1] < size * 1.15) {
          food.splice(food.indexOf(near[0]), 1); one.fat = Math.min(1, one.fat + 0.22);
          store.set('tank.fed', { day: dayKey(), count: today() + 1 }); label();
        }
      } else if (!one.goal || Math.hypot(one.goal[0] - one.x, one.goal[1] - one.y) < 8 || Math.random() < time * 0.12) one.goal = [between(18, W - 18), between(36, floor - 12)];
      if (one.dart > 0) { one.dart -= time; speed = 95; }
      const dx = one.goal[0] - one.x, dy = one.goal[1] - one.y, far = Math.hypot(dx, dy) || 1;
      one.vx += (dx / far * speed - one.vx) * time * 2.2; one.vy += (dy / far * speed * 0.7 - one.vy) * time * 2.2;
      one.x = Math.min(W - 10, Math.max(10, one.x + one.vx * time)); one.y = Math.min(floor - 6, Math.max(30, one.y + one.vy * time));
      if (Math.abs(one.vx) > 1.5) one.face += (Math.sign(one.vx) - one.face) * Math.min(1, time * 6);
      one.turn += time * (4 + Math.hypot(one.vx, one.vy) * 0.28);
      one.fat = Math.max(0, one.fat - time * 0.012);
      if (Math.random() < time * 0.12) bubbles.push([one.x + one.face * size, one.y, between(0.8, 1.7)]);
    };
    const sketch = (c, one) => {
      const { body, back, stripe, size: s } = kinds[one.kind], wag = Math.sin(one.turn) * 0.32, tall = 0.56 + one.fat * 0.16;
      c.save(); c.translate(one.x, one.y); c.rotate(Math.max(-0.4, Math.min(0.4, one.vy / 70)) * Math.sign(one.face)); c.scale(Math.abs(one.face) < 0.15 ? (one.face < 0 ? -0.15 : 0.15) : one.face, 1);
      c.fillStyle = back;
      c.beginPath(); c.moveTo(-s * 0.75, 0); c.quadraticCurveTo(-s * 1.2, -s * 0.2, -s * 1.6, -s * (0.62 + wag * 0.4)); c.quadraticCurveTo(-s * 1.35, wag * s * 0.5, -s * 1.6, s * (0.62 - wag * 0.4)); c.quadraticCurveTo(-s * 1.2, s * 0.2, -s * 0.75, 0); c.fill();
      c.beginPath(); c.moveTo(-s * 0.5, -s * tall * 0.75); c.quadraticCurveTo(-s * 0.1, -s * (tall + 0.5), s * 0.35, -s * tall * 0.8); c.fill();
      c.beginPath(); c.moveTo(-s * 0.25, s * tall * 0.8); c.quadraticCurveTo(-s * 0.35, s * (tall + 0.35), s * 0.1, s * tall * 0.85); c.fill();
      const shade = c.createLinearGradient(0, -s * tall, 0, s * tall); shade.addColorStop(0, back); shade.addColorStop(0.45, body); shade.addColorStop(1, body);
      c.fillStyle = shade; c.beginPath(); c.moveTo(s, 0); c.bezierCurveTo(s * 0.7, -s * tall * 1.35, -s * 0.5, -s * tall * 1.25, -s, 0); c.bezierCurveTo(-s * 0.5, s * tall * 1.25, s * 0.7, s * tall * 1.35, s, 0); c.fill();
      c.save(); c.clip(); c.fillStyle = stripe;
      for (const x of [0.22, -0.42]) { c.beginPath(); c.ellipse(s * x, 0, s * 0.1, s, 0.08, 0, 7); c.fill(); }
      c.restore();
      c.fillStyle = back; c.beginPath(); c.ellipse(-s * 0.05, s * 0.14, s * 0.28, s * 0.14, 0.5 + wag, 0, 7); c.fill();
      c.fillStyle = '#fff'; c.beginPath(); c.arc(s * 0.6, -s * 0.12, s * 0.17, 0, 7); c.fill();
      c.fillStyle = '#14172b'; c.beginPath(); c.arc(s * 0.64, -s * 0.12, s * 0.09, 0, 7); c.fill();
      c.restore();
    };
    const draw = time => {
      clock += time;
      for (const one of fish) swim(one, time);
      food = food.filter(bit => { bit.age += time; if (bit.y < floor - 1) { bit.y += 9 * time; bit.x += Math.sin(bit.age * 3 + bit.r * 9) * 4 * time; } return bit.age < 24; });
      if (Math.random() < time * 1.6) bubbles.push([168 + between(-1, 1), floor - 8, between(0.7, 1.8)]);
      bubbles = bubbles.filter(b => { b[1] -= (14 + b[2] * 7) * time; b[0] += Math.sin(b[1] / 5) * 3 * time; return b[1] > 25; });
      const c = fitCanvas(canvas, W, H);
      const water = c.createLinearGradient(0, 0, 0, H); water.addColorStop(0, '#2aa7c4'); water.addColorStop(0.5, '#0f6f9c'); water.addColorStop(1, '#0a3d6b');
      c.fillStyle = water; c.fillRect(0, 0, W, H);
      c.fillStyle = '#ffffff12';
      for (const x of [20, 84, 150]) { const by = Math.sin(clock * 0.4 + x) * 6; c.beginPath(); c.moveTo(x, 0); c.lineTo(x + 26, 0); c.lineTo(x + 62 + by, H); c.lineTo(x + 14 + by, H); c.fill(); }
      c.fillStyle = '#0b2f55'; c.beginPath(); c.moveTo(0, floor); c.bezierCurveTo(40, 92, 74, 118, 104, 110); c.bezierCurveTo(140, 98, 180, 122, W, 100); c.lineTo(W, H); c.lineTo(0, H); c.fill();
      const leaf = ([x, high, color]) => {
        const by = Math.sin(clock * 1.1 + x) * 5; c.fillStyle = color;
        c.beginPath(); c.moveTo(x - 3, floor + 4); c.bezierCurveTo(x - 7, floor - high * 0.4, x + by - 3, floor - high * 0.6, x + by * 1.6, floor - high); c.bezierCurveTo(x + by + 5, floor - high * 0.5, x + 6, floor - high * 0.35, x + 3, floor + 4); c.fill();
      };
      weeds.forEach(leaf);
      const sandy = c.createLinearGradient(0, floor, 0, H); sandy.addColorStop(0, '#f0d49a'); sandy.addColorStop(1, '#b98d55');
      c.fillStyle = sandy; c.beginPath(); c.moveTo(0, floor + 2); c.quadraticCurveTo(60, floor - 5, 120, floor + 1); c.quadraticCurveTo(180, floor + 6, W, floor - 2); c.lineTo(W, H); c.lineTo(0, H); c.fill();
      // A clay pot, with the air stone behind it.
      c.fillStyle = '#a8512f'; c.beginPath(); c.moveTo(128, floor + 5); c.lineTo(133, floor - 15); c.lineTo(157, floor - 15); c.lineTo(162, floor + 5); c.fill();
      c.fillStyle = '#c96a3f'; c.fillRect(130, floor - 19, 30, 6); c.fillStyle = '#3a1a18'; c.beginPath(); c.arc(145, floor + 1, 7, Math.PI, 0); c.lineTo(152, floor + 5); c.lineTo(138, floor + 5); c.fill();
      for (const one of fish) sketch(c, one);
      for (const bit of food) { c.fillStyle = bit.color; c.globalAlpha = Math.min(1, (24 - bit.age) / 3); c.fillRect(bit.x - bit.r, bit.y - bit.r * 0.6, bit.r * 2, bit.r * 1.2); }
      c.globalAlpha = 1;
      c.lineWidth = 0.6; c.strokeStyle = '#ffffffb0'; c.fillStyle = '#ffffff26';
      for (const [x, y, r] of bubbles) { c.beginPath(); c.arc(x, y, r, 0, 7); c.fill(); c.stroke(); }
    };
    const motion = calm(draw);
    drag(canvas, event => {
      const [x, y] = spot(event, canvas, W, H);
      motion.poke();
      const hit = fish.find(one => Math.hypot(one.x - x, one.y - y) < kinds[one.kind].size);
      if (hit) { hit.dart = 0.6; hit.goal = [x < W / 2 ? W - 20 : 20, between(40, 105)]; return; }
      if (food.length > 40) return;
      for (let i = 0; i < 5; i++) food.push({ x: Math.min(W - 6, Math.max(6, x + between(-9, 9))), y: Math.max(30, Math.min(y, 100)) + between(-4, 4), r: between(1, 1.7), age: 0, color: ['#ff9f43', '#ffd66b', '#e2553d'][i % 3] });
    }, () => {});
    const stock = by => () => { count += by; store.set('tank.fish', count); if (by > 0) fish.push(make(count - 1)); else fish.pop(); app.close(); motion.show(); };
    label();
    return { show() { label(); motion.show(); }, hide: motion.hide, remove: motion.hide, options: () => [...(count < 8 ? [['Add a fish', stock(1)]] : []), ...(count > 1 ? [['Take a fish out', stock(-1)]] : [])] };
  },
};
