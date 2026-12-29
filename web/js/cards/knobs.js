import { clamp, drag, fitCanvas, stillness, store } from '../ui.js';
import { play, soundOption } from '../fidget.js';
import { keep, saveArt } from '../keep.js';

/** The gray screen is 440 by 376, and a full turn of a knob moves the line 198. */
export const screen = [440, 376], edge = 8, reach = 0.55, longestLine = 6000;
/** One unbroken line. `dial` 0 draws across and 1 draws up. */
export class Line {
  constructor(points = [[220, 188]]) { this.points = points; }
  static read(saved) {
    const inside = (value, end) => Number.isFinite(value) && value >= edge && value <= end - edge;
    return Array.isArray(saved) && saved.length && saved.length <= longestLine && saved.every(point => Array.isArray(point) && point.length === 2 && inside(point[0], screen[0]) && inside(point[1], screen[1])) ? new Line(saved) : null;
  }
  get end() { return this.points.at(-1); }
  /** Moves the end by a turn in degrees. Going on in the same direction only makes the last stroke longer. */
  turn(dial, degrees) {
    const to = [...this.end], by = degrees * reach * (dial ? -1 : 1);
    to[dial] = Math.round(clamp(to[dial] + by, edge, screen[dial] - edge) * 100) / 100;
    const moved = to[dial] - this.end[dial], before = this.points.at(-2);
    if (!moved) return false;
    if (before && before[1 - dial] === to[1 - dial] && (this.end[dial] - before[dial]) * moved > 0) this.points[this.points.length - 1] = to;
    else this.points.push(to);
    if (this.points.length > longestLine) this.points.shift();
    return true;
  }
  shake() { this.points = [this.end]; }
}
/** The skyline a new sketch starts with. */
export const skyline = (() => {
  const line = [[20, 330]], go = (x, y) => line.push([line.at(-1)[0] + x, line.at(-1)[1] + y]), stairs = (count, x, y) => { for (let i = 0; i < count; i++) { go(x, 0); go(0, y); } };
  for (const [x, y] of [[40, 0], [0, -110], [50, 0], [0, -40], [14, 0], [0, 40], [26, 0], [0, 110], [46, 0], [0, -190]]) go(x, y);
  stairs(5, 8, -9); go(0, -34); go(0, 34); stairs(5, 8, 9);
  for (const [x, y] of [[0, 190], [30, 0], [0, -80]]) go(x, y);
  stairs(6, 8, -8); stairs(6, 8, 8);
  go(0, 80); go(8, 0);
  return line;
})();

const paint = (c, points) => {
  c.strokeStyle = '#3b3f3c'; c.lineWidth = 3.5; c.lineJoin = c.lineCap = 'round';
  c.beginPath(); points.forEach(([x, y], i) => i ? c.lineTo(x, y) : c.moveTo(x, y)); c.stroke();
};
const dial = (side, name, word) => `<div class="turnknob ${side}"><span>${word}</span><div role="slider" tabindex="0" aria-label="${name}"><i></i></div></div>`;

export default {
  id: 'knobs', name: 'Two-Knob Sketch',
  html: `<div class="body"><div class="pad"><canvas role="img" aria-label="Your drawing"></canvas></div><button type="button" class="key shake">Shake</button><button type="button" class="key save">Save</button>${dial('left', 'Across', 'Across')}${dial('right', 'Up and down', 'Up')}</div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), canvas = $('canvas');
    let line = Line.read(store.get('knobs', null)) ?? new Line(skyline.map(point => [...point]));
    const angles = [0, 0], dials = [...card.querySelectorAll('[role=slider]')];
    const draw = () => {
      const c = fitCanvas(canvas, ...screen), [x, y] = line.end;
      paint(c, line.points);
      c.fillStyle = '#17201f'; c.beginPath(); c.arc(x, y, 4.5, 0, 7); c.fill();
      dials.forEach((node, i) => {
        node.firstElementChild.style.transform = `rotate(${angles[i].toFixed(1)}deg)`;
        const [low, high] = [edge, screen[i] - edge], part = (line.end[i] - low) / (high - low) * 100;
        node.setAttribute('aria-valuenow', Math.round(i ? 100 - part : part));
      });
    };
    const save = () => saveArt(app, 'knobs', line.points);
    const turn = (i, degrees) => { angles[i] += degrees; line.turn(i, degrees); draw(); };
    dials.forEach((node, i) => {
      let last;
      const angle = event => { const box = node.getBoundingClientRect(); return Math.atan2(event.clientY - box.top - box.height / 2, event.clientX - box.left - box.width / 2) * 180 / Math.PI; };
      drag(node, event => { last = angle(event); }, event => {
        const now = angle(event), by = (now - last + 540) % 360 - 180;
        last = now;
        if (by) turn(i, by);
      }, save);
      node.onkeydown = event => {
        const by = { ArrowRight: 9, ArrowUp: 9, ArrowLeft: -9, ArrowDown: -9 }[event.key];
        if (!by) return;
        event.preventDefault();
        event.stopPropagation();
        turn(i, by);
        save();
      };
    });
    $('.shake').onclick = () => {
      const before = line.points;
      if (before.length < 2) return;
      line.shake();
      play('scatter');
      if (!stillness()) $('.pad').animate([0, -9, 8, -7, 6, -3, 0].map(x => ({ transform: `translate(${x / 20}rem,${-x / 40}rem)` })), { duration: 420 });
      draw(); save();
      app.toast('Sketch wiped', 'Undo', () => { line = new Line(before); draw(); save(); });
    };
    $('.save').onclick = () => {
      const copy = Object.assign(document.createElement('canvas'), { width: screen[0] * 2, height: screen[1] * 2 }), c = copy.getContext('2d');
      c.fillStyle = '#c3c7c0'; c.fillRect(0, 0, copy.width, copy.height);
      c.scale(2, 2);
      paint(c, line.points);
      keep(app, copy, 'Sketch');
    };
    return { show: draw, resize: draw, options: () => [soundOption(app)] };
  },
};
