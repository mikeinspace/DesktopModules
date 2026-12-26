import { drag, fitCanvas, icon, store, svg } from '../ui.js';
import { layer, spot } from '../calm.js';

const W = 172, H = 102, fine = 4;
const looks = [['#6f716c', '#a9aba4'], ['#4d5356', '#878e90'], ['#7b6a5c', '#b5a493']];
const wave = (y, from = -6) => Array.from({ length: 48 }, (_, i) => [from + i * 4, y + Math.sin(i / 7) * 3]);
const sample = () => ({
  marks: [...[8, 25, 42, 59, 76, 93].map(y => ({ wide: true, path: wave(y) })), { ring: [48, 42, 15] }, { ring: [126, 68, 11] }],
  stones: [{ x: 48, y: 42, r: 15, look: 0 }, { x: 126, y: 68, r: 11, look: 1 }],
});
const rakeMark = svg('<path d="M12 21v-9M4 6v5a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1V6M9.300 6v6M14.700 6v6"/>', 'stroke-width="2.2"');
const stoneMark = svg('<path d="M3.500 17c0-5 4-9 8.500-9s8.500 4 8.500 8.500c0 2-1.500 2.500-4 2.500H7c-2.500 0-3.500-.5-3.500-2z" fill="currentColor"/><path d="M19 3v5M16.500 5.500h5"/>', 'stroke-width="2"');

export default {
  id: 'zen', name: 'Zen Garden',
  html: `<div class="body"><div class="bed"><canvas role="img" aria-label="Sand garden. Drag to rake it, or drag a stone"></canvas></div><div class="side"><button type="button" class="key rake">${rakeMark}<span></span></button><button type="button" class="key">${stoneMark}<span>Stone</span></button><button type="button" class="key">${icon.turn}<span>Smooth</span></button></div></div>`,
  run(card, app) {
    const canvas = card.querySelector('canvas'), [rake, stone, smooth] = card.querySelectorAll('.side button');
    let { marks, stones } = store.get('zen', null) ?? sample();
    let wide = true, held = null, path = null;
    const sand = layer(W * fine, H * fine), lines = layer(W * fine, H * fine);
    const grains = sand.getContext('2d');
    grains.fillStyle = '#e6d6b2';
    grains.fillRect(0, 0, sand.width, sand.height);
    for (let i = 0; i < 9000; i++) {
      grains.fillStyle = ['#c9b48a66', '#fff6dd88', '#a98f6444'][i % 3];
      grains.fillRect(Math.random() * sand.width, Math.random() * sand.height, 2, 2);
    }
    const ink = lines.getContext('2d');
    ink.scale(fine, fine);
    ink.lineCap = 'round';
    const groove = (ax, ay, bx, by) => {
      for (const [color, off, width] of [['#fffaeb', 0.75, 0.9], ['#a98d5f', 0, 1.05]]) {
        ink.strokeStyle = color;
        ink.lineWidth = width;
        ink.beginPath(); ink.moveTo(ax + off, ay + off); ink.lineTo(bx + off, by + off); ink.stroke();
      }
    };
    /** Rakes from one point to the next. Each tine carries on from where it was. */
    const pull = (run, x, y) => {
      const { from, wide } = run;
      if (!from) { run.from = [x, y]; return; }
      const dx = x - from[0], dy = y - from[1], far = Math.hypot(dx, dy);
      if (far < 1.5) return;
      let nx = -dy / far, ny = dx / far;
      if (run.nx !== undefined) { nx = run.nx * 0.55 + nx * 0.45; ny = run.ny * 0.55 + ny * 0.45; const l = Math.hypot(nx, ny) || 1; nx /= l; ny /= l; }
      const count = wide ? 5 : 3, gap = 3.4, half = (count - 1) / 2 * gap;
      const now = Array.from({ length: count }, (_, i) => [x + nx * (i * gap - half), y + ny * (i * gap - half)]);
      const old = run.old ?? now.map(([tx, ty]) => [tx - dx, ty - dy]);
      const e = 1 + 1.7 / half, out = (p, c) => [c[0] + (p[0] - c[0]) * e, c[1] + (p[1] - c[1]) * e];
      ink.globalCompositeOperation = 'destination-out';
      ink.beginPath();
      [out(old[0], from), out(now[0], [x, y]), out(now[count - 1], [x, y]), out(old[count - 1], from)].forEach((p, i) => i ? ink.lineTo(...p) : ink.moveTo(...p));
      ink.fill();
      ink.globalCompositeOperation = 'source-over';
      now.forEach((p, i) => groove(...old[i], ...p));
      Object.assign(run, { from: [x, y], old: now, nx, ny });
    };
    const ring = ([x, y, r]) => {
      ink.globalCompositeOperation = 'destination-out';
      ink.beginPath(); ink.arc(x, y, r + 14, 0, 7); ink.fill();
      ink.globalCompositeOperation = 'source-over';
      for (let i = 0; i < 4; i++) for (const [color, off, width] of [['#fffaeb', 0.75, 0.9], ['#a98d5f', 0, 1.05]]) {
        ink.strokeStyle = color; ink.lineWidth = width;
        ink.beginPath(); ink.ellipse(x + off, y + off, r + 2.5 + i * 3.4, (r + 2.5 + i * 3.4) * 0.92, 0, 0, 7); ink.stroke();
      }
    };
    const rebuild = () => {
      ink.clearRect(0, 0, W, H);
      for (const mark of marks) {
        if (mark.ring) ring(mark.ring);
        else { const run = { wide: mark.wide }; for (const [x, y] of mark.path) pull(run, x, y); }
      }
    };
    const draw = () => {
      const c = fitCanvas(canvas, W, H);
      c.drawImage(sand, 0, 0, W, H);
      c.drawImage(lines, 0, 0, W, H);
      for (const { x, y, r, look } of stones) {
        const lift = stones[held] && stones[held].x === x && stones[held].y === y ? 3 : 0, [dark, light] = looks[look % 3];
        const shape = (dx, dy, k = 1) => { c.beginPath(); c.moveTo(x + dx - r * k, y + dy + r * 0.1); c.bezierCurveTo(x + dx - r * k, y + dy - r * 0.75 * k, x + dx - r * 0.3, y + dy - r * 0.85 * k, x + dx + r * 0.2, y + dy - r * 0.8 * k); c.bezierCurveTo(x + dx + r * 0.9 * k, y + dy - r * 0.7 * k, x + dx + r * 1.05 * k, y + dy, x + dx + r * 0.9 * k, y + dy + r * 0.35 * k); c.bezierCurveTo(x + dx + r * 0.6, y + dy + r * 0.85 * k, x + dx - r * 0.9 * k, y + dy + r * 0.9 * k, x + dx - r * k, y + dy + r * 0.1); };
        c.fillStyle = '#5b431f66'; shape(2 + lift, 3 + lift); c.fill();
        const shade = c.createRadialGradient(x - r * 0.35, y - r * 0.45 - lift, r * 0.1, x, y - lift, r * 1.15);
        shade.addColorStop(0, light); shade.addColorStop(1, dark);
        c.fillStyle = shade; shape(0, -lift); c.fill();
        c.save(); c.clip(); c.strokeStyle = '#ffffff33'; c.lineWidth = r * 0.09;
        c.beginPath(); c.moveTo(x - r, y - r * 0.1 - lift); c.quadraticCurveTo(x, y - r * 0.5 - lift, x + r, y + r * 0.1 - lift); c.stroke(); c.restore();
      }
    };
    const save = () => { marks = marks.slice(-140); store.set('zen', { marks, stones }); };
    drag(canvas, event => {
      const [x, y] = spot(event, canvas, W, H);
      held = stones.findLastIndex(s => Math.hypot(s.x - x, s.y - y) < s.r + 4);
      if (held < 0) { held = null; path = { wide, points: [] }; path.run = { wide }; pull(path.run, x, y); path.points.push([x, y]); }
      draw();
    }, event => {
      const [x, y] = spot(event, canvas, W, H);
      if (held !== null) { stones[held].x = x; stones[held].y = y; }
      else if (path) {
        pull(path.run, x, y);
        // A rake skips shorter steps too, so saving them would only take room.
        if (Math.hypot(x - path.points.at(-1)[0], y - path.points.at(-1)[1]) >= 1.5) path.points.push([+x.toFixed(1), +y.toFixed(1)]);
      }
      draw();
    }, () => {
      if (held !== null) {
        const s = stones[held];
        if (s.x < -4 || s.y < -4 || s.x > W + 4 || s.y > H + 4) { stones.splice(held, 1); app.toast('Stone taken out'); }
        else { marks.push({ ring: [s.x, s.y, s.r] }); ring([s.x, s.y, s.r]); }
      } else if (path?.points.length > 1) marks.push({ wide: path.wide, path: path.points });
      held = path = null;
      draw(); save();
    });
    const label = () => { rake.lastElementChild.textContent = wide ? 'Wide' : 'Narrow'; rake.setAttribute('aria-label', wide ? 'Wide rake, change to narrow' : 'Narrow rake, change to wide'); };
    rake.onclick = () => { wide = !wide; label(); };
    stone.onclick = () => {
      if (stones.length > 6) return app.toast('Drag a stone off the sand to make room');
      const s = { x: 25 + Math.random() * (W - 50), y: 22 + Math.random() * (H - 44), r: 7 + Math.random() * 7, look: stones.length };
      stones.push(s); marks.push({ ring: [s.x, s.y, s.r] }); ring([s.x, s.y, s.r]); draw(); save();
    };
    smooth.onclick = () => {
      const old = marks;
      marks = []; rebuild(); draw(); save();
      app.toast('Sand smoothed', 'Undo', () => { marks = [...old, ...marks]; rebuild(); draw(); save(); });
    };
    label(); rebuild();
    return { show: draw, resize: draw };
  },
};
