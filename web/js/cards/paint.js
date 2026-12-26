import { drag, icon, store, svg } from '../ui.js';
import { spot } from '../calm.js';
import { finished, keep, saveArt } from '../keep.js';

const W = 304, H = 150;
const colors = ['#000000', '#ffffff', '#7f7f7f', '#8a4b22', '#e8261c', '#ff8a14', '#ffe11f', '#25a53a', '#1fb4e8', '#2438c9', '#8d2bb8', '#ff8fc4'];
const names = ['Black', 'White', 'Gray', 'Brown', 'Red', 'Orange', 'Yellow', 'Green', 'Sky blue', 'Blue', 'Purple', 'Pink'];
const tools = {
  Pencil: icon.pencil,
  Brush: svg('<path d="M20 3L10.500 13.500M10.500 13c-3-1-5.500 1-5.500 4 0 1.500-1 3-2 3.500 4 1 9 0 9.500-4 .2-1.500-.7-3-2-3.500z" fill="currentColor"/>', 'stroke-width="2.2"'),
  'Spray can': svg('<path d="M8 21V11l2-2h5l2 2v10zM10.500 9V6h4v3"/><path d="M7 4h.01M4 2.500h.01M4 6h.01M1.500 4h.01" stroke-width="2.4"/>', 'stroke-width="2"'),
  Fill: svg('<path d="M4 12l8-8 7 7-8 8z" fill="currentColor"/><path d="M9 7L6 3M21 15c1.500 2.500 1.500 5 0 5s-1.500-2.500 0-5z" fill="currentColor"/>', 'stroke-width="2"'),
  Eraser: svg('<path d="M9 20l-5-5L14 5l6 6-9 9zM9 10l6 6M9 20h11"/>', 'stroke-width="2.2"'),
};

/** Fills every touching cell of one color with another. Reports whether anything changed. */
export function fill(cells, wide, x, y, to) {
  const high = cells.length / wide, from = cells[y * wide + x];
  if (x < 0 || y < 0 || x >= wide || y >= high || from === to) return false;
  const stack = [y * wide + x];
  while (stack.length) {
    const at = stack.pop();
    if (cells[at] !== from) continue;
    cells[at] = to;
    const column = at % wide;
    if (column) stack.push(at - 1);
    if (column < wide - 1) stack.push(at + 1);
    if (at >= wide) stack.push(at - wide);
    if (at < wide * (high - 1)) stack.push(at + wide);
  }
  return true;
}

export default {
  id: 'paint', name: 'Paint',
  html: `<div class="body"><div class="kit">${Object.entries(tools).map(([name, mark]) => `<button type="button" aria-label="${name}">${mark}</button>`).join('')}<button type="button" aria-label="Undo">${icon.undo}</button><button type="button" aria-label="Clear">${icon.trash}</button><button type="button" aria-label="Save or share">${icon.share}</button></div><div class="sheetlet"><canvas width="${W}" height="${H}" role="img" aria-label="Drawing"></canvas><div class="pots">${colors.map((color, i) => `<button type="button" aria-label="${names[i]}" style="background:${color}"></button>`).join('')}</div></div></div>`,
  run(card, app) {
    const canvas = card.querySelector('canvas'), c = canvas.getContext('2d', { willReadFrequently: true });
    const kit = [...card.querySelectorAll('.kit button')], pots = [...card.querySelectorAll('.pots button')], [undo, clear, share] = kit.slice(5);
    let tool = 'Pencil', color = colors[4], last = null, spraying, past = [];
    const dot = (x, y, r) => {
      x = Math.round(x); y = Math.round(y);
      for (let dy = -r; dy <= r; dy++) { const half = Math.floor(Math.sqrt(r * r + r * 0.8 - dy * dy)); c.fillRect(x - half, y + dy, half * 2 + 1, 1); }
    };
    const line = (ax, ay, bx, by, r) => { const steps = Math.max(1, Math.ceil(Math.max(Math.abs(bx - ax), Math.abs(by - ay)))); for (let i = 0; i <= steps; i++) dot(ax + (bx - ax) * i / steps, ay + (by - ay) * i / steps, r); };
    const flood = (x, y) => {
      const image = c.getImageData(0, 0, W, H), [r, g, b] = [1, 3, 5].map(i => parseInt(c.fillStyle.slice(i, i + 2), 16));
      if (fill(new Uint32Array(image.data.buffer), W, Math.floor(x), Math.floor(y), (255 << 24 | b << 16 | g << 8 | r) >>> 0)) c.putImageData(image, 0, 0);
    };
    const remember = () => { past.push(c.getImageData(0, 0, W, H)); if (past.length > 25) past.shift(); undo.disabled = false; };
    const record = () => saveArt(app, 'paint', canvas.toDataURL());
    const blank = () => { c.fillStyle = '#ffffff'; c.fillRect(0, 0, W, H); };
    const pick = () => {
      kit.slice(0, 5).forEach((button, i) => button.setAttribute('aria-pressed', Object.keys(tools)[i] === tool));
      pots.forEach((pot, i) => pot.setAttribute('aria-pressed', colors[i] === color));
    };
    const sample = () => {
      blank();
      const ink = (value, ...marks) => { c.fillStyle = value; for (const [ax, ay, bx, by, r = 1] of marks) line(ax, ay, bx, by, r); };
      ink('#000000', [0, 112, 60, 98], [60, 98, 150, 108], [150, 108, 230, 96], [230, 96, 303, 106]);
      c.fillStyle = '#1fb4e8'; flood(5, 5); c.fillStyle = '#25a53a'; flood(5, 145);
      c.fillStyle = '#ffe11f'; dot(258, 32, 15); ink('#ffe11f', [258, 6, 258, 12], [258, 52, 258, 58], [232, 32, 238, 32], [278, 32, 284, 32], [240, 14, 244, 18], [272, 46, 276, 50], [276, 14, 272, 18], [244, 46, 240, 50]);
      c.fillStyle = '#ffffff'; c.fillRect(92, 70, 68, 54);
      ink('#000000', [92, 70, 92, 124], [160, 70, 160, 124], [92, 124, 160, 124], [84, 72, 126, 40], [126, 40, 168, 72], [84, 72, 168, 72], [118, 124, 118, 96], [118, 96, 134, 96], [134, 96, 134, 124], [140, 82, 152, 82], [152, 82, 152, 92], [152, 92, 140, 92], [140, 92, 140, 82], [100, 82, 111, 82], [111, 82, 111, 92], [111, 92, 100, 92], [100, 92, 100, 82]);
      c.fillStyle = '#e8261c'; flood(126, 60);
            c.fillStyle = '#8a4b22'; flood(126, 110); c.fillStyle = '#ffe11f'; flood(146, 87); flood(105, 87);
      ink('#8a4b22', [212, 118, 212, 84, 3]); c.fillStyle = '#25a53a'; for (const [x, y] of [[212, 66], [200, 76], [224, 76]]) dot(x, y, 13);
      c.fillStyle = '#e8261c'; for (const [x, y] of [[204, 70], [218, 62], [226, 78], [210, 80]]) dot(x, y, 2);
      c.fillStyle = '#ffffff'; for (const [x, y, r] of [[40, 30, 9], [52, 26, 11], [66, 31, 8]]) dot(x, y, r);
      ink('#ff8fc4', [20, 132, 20, 132, 3], [48, 126, 48, 126, 3], [256, 128, 256, 128, 3], [284, 136, 284, 136, 3]);
    };
    const saved = store.get('paint', null);
    if (saved) { const image = new Image(); image.onload = () => c.drawImage(image, 0, 0); image.src = saved; } else sample();
    const mist = () => { const [x, y] = last; for (let i = 0; i < 16; i++) { const a = Math.random() * 6.283, far = Math.sqrt(Math.random()) * 11; c.fillRect(Math.round(x + Math.cos(a) * far), Math.round(y + Math.sin(a) * far), 1, 1); } };
    const wide = () => ({ Pencil: 1, Brush: 4, Eraser: 7 })[tool];
    drag(canvas, event => {
      remember();
      last = spot(event, canvas, W, H);
      c.fillStyle = tool === 'Eraser' ? '#ffffff' : color;
      if (tool === 'Fill') flood(...last);
      else if (tool === 'Spray can') { mist(); spraying = setInterval(mist, 25); }
      else line(...last, ...last, wide());
    }, event => {
      if (tool === 'Fill') return;
      const now = spot(event, canvas, W, H);
      if (tool === 'Spray can') { last = now; mist(); return; }
      line(...last, ...now, wide());
      last = now;
    }, () => { clearInterval(spraying); record(); });
    kit.slice(0, 5).forEach((button, i) => { button.onclick = () => { tool = Object.keys(tools)[i]; pick(); }; });
    pots.forEach((pot, i) => { pot.onclick = () => { color = colors[i]; if (tool === 'Eraser') tool = 'Pencil'; pick(); }; });
    undo.disabled = true;
    undo.onclick = () => { const image = past.pop(); if (image) c.putImageData(image, 0, 0); undo.disabled = !past.length; record(); };
    clear.onclick = () => { remember(); blank(); record(); };
    share.onclick = () => keep(app, finished(canvas, '#ffffff', 4), 'Paint picture');
    pick();
    return { remove: () => clearInterval(spraying) };
  },
};
