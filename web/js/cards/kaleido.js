import { drag, fitCanvas, store } from '../ui.js';
import { calm, layer } from '../calm.js';
import { keep } from '../keep.js';

export const glasses = {
  'Bright glass': ['#ff4d6d', '#ffb703', '#3ddbd9', '#7b5cff', '#fff1d0', '#ff7a2f'],
  'Sea glass': ['#0fa3b1', '#b5e2fa', '#f7a072', '#eddea4', '#1d5c99', '#f9f7f3'],
  'Stained glass': ['#c1121f', '#f4a300', '#2a9d5c', '#fdf0d5', '#7a0c3a', '#ffd24a'],
};
const names = Object.keys(glasses);
const wedges = 12, slice = 2 * Math.PI / wedges;

/** The pieces of glass for a seed, the same here and on the Mac. */
export function pieces(seed) {
  let state = seed;
  const next = () => { state = state * 48_271 % 2_147_483_647; return state / 2_147_483_647; };
  next(); next();
  return Array.from({ length: 26 }, (_, i) => ({ far: 30 + next() * 430, turn: next() * 6.3, size: 46 + next() * 70, sides: 3 + Math.floor(next() * 3), speed: (next() - 0.5) * 2.4 + 0.3, color: i % 6, cover: 0.62 + next() * 0.3 }));
}

function paint(context, width, height, glass, shards, angle, scale = 1) {
  const reach = Math.hypot(width, height) / 2 / scale + 4, home = context.getTransform();
  context.fillStyle = '#160826';
  context.fillRect(0, 0, width, height);
  for (let i = 0; i < wedges; i++) {
    context.save();
    context.setTransform(home);
    context.translate(width / 2, height / 2);
    context.scale(scale, scale);
    // Every other wedge is a mirror image.
    context.rotate((i % 2 ? i + 1 : i) * slice);
    if (i % 2) context.scale(1, -1);
    context.beginPath();
    context.moveTo(0, 0);
    context.lineTo(reach * 1.05, -1.5);
    context.lineTo(reach * 1.05 * Math.cos(slice), reach * 1.05 * Math.sin(slice) + 1.5);
    context.closePath();
    context.clip();
    context.strokeStyle = '#fff';
    context.lineWidth = 2;
    for (const { far, turn, size, sides, speed, color, cover } of shards) {
      const at = turn + angle * speed, lean = (Math.sin(at) * 0.5 + 0.5) * slice, x = far * Math.cos(lean), y = far * Math.sin(lean);
      context.beginPath();
      for (let corner = 0; corner < sides; corner++) {
        const spin = at * 1.7 + corner / sides * 2 * Math.PI;
        context[corner ? 'lineTo' : 'moveTo'](x + size * Math.cos(spin), y + size * Math.sin(spin));
      }
      context.closePath();
      context.globalAlpha = cover;
      context.fillStyle = glass[color];
      context.fill();
      context.globalAlpha = 0.5;
      context.stroke();
    }
    context.restore();
  }
}

export default {
  id: 'kaleido', name: 'Kaleidoscope',
  html: `<div class="body"><canvas class="pattern" role="img" aria-label="Kaleidoscope pattern. Drag to turn it."></canvas><div class="low">${names.map(name => `<button type="button" class="pane" aria-label="${name}" style="background:linear-gradient(90deg,${glasses[name].slice(0, 3).map((color, i) => `${color} ${i * 33.4}% ${(i + 1) * 33.4}%`).join(',')})"></button>`).join('')}<button type="button" class="key shuffle">Shuffle</button><button type="button" class="key save">Save</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const canvas = $('canvas'), keys = [...card.querySelectorAll('.pane')];
    const saved = store.get('kaleido', null);
    let glass = names.includes(saved?.glass) ? saved.glass : names[0];
    let seed = Number.isInteger(saved?.seed) && saved.seed > 0 && saved.seed < 2_147_483_647 ? saved.seed : 11;
    let angle = Number.isFinite(saved?.angle) ? saved.angle : 0.6;
    let shards = pieces(seed), held = null;
    const save = () => store.set('kaleido', { glass, seed, angle: Math.round(angle * 1000) / 1000 });
    const draw = () => paint(fitCanvas(canvas, 896, 304), 896, 304, glasses[glass], shards, angle);
    const motion = calm(time => { if (held === null) angle += time * 0.05; draw(); });
    const pick = () => keys.forEach((key, i) => key.setAttribute('aria-pressed', names[i] === glass));
    drag(canvas, event => { held = event.clientX; }, event => {
      angle += (event.clientX - held) / canvas.clientWidth * 3.6;
      held = event.clientX;
      draw();
    }, () => { held = null; save(); });
    keys.forEach((key, i) => { key.onclick = () => { glass = names[i]; pick(); draw(); save(); }; });
    $('.shuffle').onclick = () => { seed = 1 + Math.floor(Math.random() * 2_147_483_645); shards = pieces(seed); draw(); save(); };
    $('.save').onclick = () => {
      const picture = layer(1200, 1200);
      paint(picture.getContext('2d'), 1200, 1200, glasses[glass], shards, angle, 1.8);
      keep(app, picture, 'Kaleidoscope', { note: 'The pattern also stays on its card until you turn it.' });
    };
    pick();
    return { show: motion.show, resize: draw, hide() { motion.hide(); save(); }, remove: motion.hide };
  },
};
