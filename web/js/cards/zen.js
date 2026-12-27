import { drag, icon, store, svg } from '../ui.js';
import { spot } from '../calm.js';

const W = 172, H = 102, fine = 4, gap = 3.4, deep = 0.5;
const width = W * fine, height = H * fine;
/** How far a stone's picture reaches from its middle, shadow and all, in the stone's own radius. */
const reach = 2.4;
const wave = y => Array.from({ length: 48 }, (_, i) => [i * 4 - 6, y + Math.sin(i / 7) * 3]);
const sample = () => ({
  marks: [...[8, 25, 42, 59, 76, 93].map(y => ({ wide: true, path: wave(y) })), { ring: [48, 42, 15] }, { ring: [126, 68, 11] }],
  stones: [{ x: 48, y: 42, r: 15, look: 0 }, { x: 126, y: 68, r: 11, look: 1 }],
});
const ease = t => t * t * (3 - 2 * t);

/** Sand as a height at every point, lit from the upper left. The Mac app's SandBed in ZenGarden.swift works the same way. */
export class Sand {
  constructor() {
    this.height = new Float32Array(width * height);
    this.grain = new Float32Array(width * height);
    let seed = 7;
    for (let i = 0; i < this.grain.length; i++) { seed = Math.imul(seed, 1664525) + 1013904223 >>> 0; this.grain[i] = seed / 4294967296; }
    this.level();
  }

  /** Smooth sand, with the faint swells a hand leaves. */
  level() {
    for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) this.height[y * width + x] = 0.16 * Math.sin(x / width * 7 + y / height * 3) * Math.cos(y / height * 6 - x / width * 2);
  }

  /** Pulls a rake to a point. Returns the box of pixels it changed, if it went far enough to leave a mark. */
  pull(run, x, y) {
    if (!run.at) { run.at = [x, y]; return; }
    const [ax, ay] = run.at, dx = x - ax, dy = y - ay, far = Math.hypot(dx, dy);
    if (far < 1.5) return;
    const first = run.nx === undefined;
    let nx = -dy / far, ny = dx / far;
    const ox = first ? nx : run.nx, oy = first ? ny : run.ny;
    // The rake turns with a little drag.
    if (!first) { nx = ox * 0.55 + nx * 0.45; ny = oy * 0.55 + ny * 0.45; const l = Math.hypot(nx, ny) || 1; nx /= l; ny /= l; }
    const tines = run.wide ? 5 : 3, half = tines * gap / 2, edge = half + 1.6;
    const box = [Math.max(0, Math.floor((Math.min(ax, x) - edge) * fine)), Math.max(0, Math.floor((Math.min(ay, y) - edge) * fine)), Math.min(width, Math.ceil((Math.max(ax, x) + edge) * fine)), Math.min(height, Math.ceil((Math.max(ay, y) + edge) * fine))];
    for (let py = box[1]; py < box[3]; py++) for (let px = box[0]; px < box[2]; px++) {
      const ux = px / fine - ax, uy = py / fine - ay;
      let t = (ux * dx + uy * dy) / (far * far);
      if (t < (first ? -0.25 : -0.06) || t > 1.05) continue;
      t = Math.max(0, Math.min(1, t));
      const across = (ux - dx * t) * (ox + (nx - ox) * t) + (uy - dy * t) * (oy + (ny - oy) * t), off = Math.abs(across);
      if (off > edge) continue;
      const i = py * width + px, level = off < half ? -deep * Math.cos(2 * Math.PI * (across / gap + (tines % 2 ? 0 : 0.5))) : deep;
      this.height[i] += (level - this.height[i]) * ease(off < half ? 1 : 1 - (off - half) / 1.6);
    }
    Object.assign(run, { at: [x, y], nx, ny });
    return box;
  }

  /** Four rings round a stone. Returns the box of pixels it changed. */
  ring([x, y, r]) {
    const end = r + gap * 4, edge = r + 15.2;
    const box = [Math.max(0, Math.floor((x - edge) * fine)), Math.max(0, Math.floor((y - edge) * fine)), Math.min(width, Math.ceil((x + edge) * fine)), Math.min(height, Math.ceil((y + edge) * fine))];
    for (let py = box[1]; py < box[3]; py++) for (let px = box[0]; px < box[2]; px++) {
      const far = Math.hypot(px / fine - x, py / fine - y);
      if (far > edge) continue;
      const i = py * width + px, level = far < r - 1 ? -0.4 : -deep * Math.cos(2 * Math.PI * (far - r - 1.6) / gap);
      this.height[i] += (level - this.height[i]) * ease(far < end ? 1 : 1 - (far - end) / (edge - end));
    }
    return box;
  }

  /** The light on a box of pixels, as red, green, blue and opacity bytes. */
  light([x0, y0, x1, y1], bytes) {
    const { height: high, grain } = this;
    let j = 0;
    for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++, j += 4) {
      const i = y * width + x, left = x ? i - 1 : i, right = x < width - 1 ? i + 1 : i, up = y ? i - width : i, down = y < height - 1 ? i + width : i;
      const sx = (high[right] - high[left]) * fine * 0.5 + (grain[right] - grain[left]) * 0.42, sy = (high[down] - high[up]) * fine * 0.5 + (grain[down] - grain[up]) * 0.42;
      const lit = Math.max(0, 0.6 * sx + 0.52 * sy + 0.62) / Math.sqrt(1 + sx * sx + sy * sy);
      const shade = (0.42 + 0.74 * lit) * (0.8 + 0.2 * Math.min(1, Math.max(0, high[i] + 0.7)));
      // A few dark and pale grains among the rest.
      const speck = grain[(i * 7 + 13) % grain.length], tone = speck > 0.985 ? 0.62 : speck > 0.95 ? 0.82 : speck < 0.05 ? 1.1 : 0.95 + 0.08 * grain[i];
      bytes[j] = Math.min(255, (243 * shade + 10) * tone); bytes[j + 1] = Math.min(255, (219 * shade + 9) * tone); bytes[j + 2] = Math.min(255, (174 * shade + 14) * tone); bytes[j + 3] = 255;
    }
  }
}

const rakeMark = svg('<path d="M12 21v-9M4 6v5a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1V6M9.300 6v6M14.700 6v6"/>', 'stroke-width="2.2"');
const stoneMark = svg('<path d="M3.500 17c0-5 4-9 8.500-9s8.500 4 8.500 8.500c0 2-1.500 2.500-4 2.500H7c-2.500 0-3.500-.5-3.500-2z" fill="currentColor"/><path d="M19 3v5M16.500 5.500h5"/>', 'stroke-width="2"');

export default {
  id: 'zen', name: 'Zen Garden',
  html: `<div class="body"><div class="bed"><canvas role="img" aria-label="Sand garden. Drag to rake it, or drag a stone"></canvas></div><div class="side"><button type="button" class="key rake">${rakeMark}<span></span></button><button type="button" class="key">${stoneMark}<span>Stone</span></button><button type="button" class="key">${icon.turn}<span>Smooth</span></button></div></div>`,
  run(card, app) {
    const canvas = card.querySelector('canvas'), [rake, stone, smooth] = card.querySelectorAll('.side button');
    let { marks, stones } = store.get('zen', null) ?? sample();
    let wide = true, held = null, path = null, sand = null, sheet = null, pictures = [];
    const relight = ([x0, y0, x1, y1]) => {
      // The light on a pixel depends on its neighbours too.
      const box = [Math.max(0, x0 - 2), Math.max(0, y0 - 2), Math.min(width, x1 + 2), Math.min(height, y1 + 2)];
      if (box[2] <= box[0] || box[3] <= box[1]) return;
      const lit = sheet.createImageData(box[2] - box[0], box[3] - box[1]);
      sand.light(box, lit.data);
      sheet.putImageData(lit, box[0], box[1]);
    };
    const rebuild = () => {
      sand.level();
      for (const mark of marks) {
        if (mark.ring) sand.ring(mark.ring);
        else { const run = { wide: mark.wide }; for (const [x, y] of mark.path) sand.pull(run, x, y); }
      }
      relight([0, 0, width, height]);
    };
    const ring = place => { marks.push({ ring: place }); relight(sand.ring(place)); };
    const draw = () => {
      if (!sheet) return;
      if (canvas.width !== width || canvas.height !== height) Object.assign(canvas, { width, height });
      const c = canvas.getContext('2d');
      c.setTransform(1, 0, 0, 1, 0, 0);
      c.drawImage(sheet.canvas, 0, 0);
      c.setTransform(fine, 0, 0, fine, 0, 0);
      c.imageSmoothingQuality = 'high';
      stones.forEach(({ x, y, r, look }, i) => {
        const picture = pictures[look % 4], up = i === held ? 2 : 0, size = r * reach * (up ? 1.06 : 1);
        if (picture?.naturalWidth) c.drawImage(picture, x - size, y - size - up, 2 * size, 2 * size);
        else { c.fillStyle = '#5d6467'; c.beginPath(); c.ellipse(x, y - up, r, r * 0.9, 0, 0, 7); c.fill(); }
      });
    };
    /** The sand waits until the card is first in view. */
    const show = () => {
      if (!sand) {
        sand = new Sand();
        sheet = Object.assign(document.createElement('canvas'), { width, height }).getContext('2d');
        rebuild();
      }
      if (!pictures.length || pictures.some(picture => picture.complete && !picture.naturalWidth)) {
        pictures = [0, 1, 2, 3].map(i => Object.assign(new Image(), { onload: draw, src: `extras/scenes/Stone${i}.webp` }));
      }
      draw();
    };
    const save = () => { marks = marks.slice(-140); store.set('zen', { marks, stones }); };
    drag(canvas, event => {
      const [x, y] = spot(event, canvas, W, H);
      held = stones.findLastIndex(s => Math.hypot(s.x - x, s.y - y) < s.r + 4);
      if (held < 0) { held = null; path = { wide, points: [[x, y]], run: { wide } }; sand.pull(path.run, x, y); }
      draw();
    }, event => {
      const [x, y] = spot(event, canvas, W, H);
      if (held !== null) { stones[held].x = x; stones[held].y = y; }
      else if (path) {
        const box = sand.pull(path.run, x, y);
        // A rake skips shorter steps, so saving them would only take room.
        if (box) { relight(box); path.points.push([+x.toFixed(1), +y.toFixed(1)]); }
      }
      draw();
    }, () => {
      if (held !== null) {
        const s = stones[held];
        if (s.x < -4 || s.y < -4 || s.x > W + 4 || s.y > H + 4) { stones.splice(held, 1); app.toast('Stone taken out'); }
        else ring([s.x, s.y, s.r]);
      } else if (path?.points.length > 1) marks.push({ wide: path.wide, path: path.points });
      held = path = null;
      draw(); save();
    });
    const label = () => { rake.lastElementChild.textContent = wide ? 'Wide' : 'Narrow'; rake.setAttribute('aria-label', wide ? 'Wide rake, change to narrow' : 'Narrow rake, change to wide'); };
    rake.onclick = () => { wide = !wide; label(); };
    stone.onclick = () => {
      if (stones.length > 6) return app.toast('Drag a stone off the sand to make room');
      const s = { x: 25 + Math.random() * (W - 50), y: 22 + Math.random() * (H - 44), r: 7 + Math.random() * 7, look: stones.length };
      stones.push(s); ring([s.x, s.y, s.r]); draw(); save();
    };
    smooth.onclick = () => {
      const old = marks;
      marks = []; rebuild(); draw(); save();
      app.toast('Sand smoothed', 'Undo', () => { marks = [...old, ...marks]; rebuild(); draw(); save(); });
    };
    label();
    return { show, resize: draw };
  },
};
