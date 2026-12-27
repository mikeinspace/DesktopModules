import { drag } from '../ui.js';
import { spot } from '../calm.js';
import { canvasOf, H, play, soundOption, toy, W } from '../fidget.js';

const count = 2600, pole = 70, top = 58, bottom = 277, cell = 3, columns = 150, rows = 94;
/** Half the magnet's length and width, with a little room. */
const long = 78, thick = 20;

/** Iron filings around a bar magnet. The Mac's FilingBed works the same way. */
export class Filings {
  constructor(seed = 7) {
    this.x = new Float32Array(count); this.y = new Float32Array(count); this.angle = new Float32Array(count); this.size = new Float32Array(count);
    this.shade = new Uint8Array(count);
    this.taken = new Uint8Array(columns * rows);
    this.magnet = { x: 196, y: 172, upright: false };
    this.seed = seed;
    this.scatter();
  }

  chance() { this.seed = this.seed * 16807 % 2147483647; return this.seed / 2147483647; }

  scatter() {
    for (let i = 0; i < count; i++) {
      this.x[i] = 8 + this.chance() * 432; this.y[i] = 60 + this.chance() * 212;
      this.angle[i] = this.chance() * Math.PI; this.size[i] = 2.2 + this.chance() * 2.6; this.shade[i] = this.chance() * 4;
    }
  }

  put([x, y]) {
    const { magnet } = this, { upright } = magnet;
    magnet.x = Math.max(upright ? 26 : 84, Math.min(upright ? 422 : 364, x));
    magnet.y = Math.max(upright ? 140 : 82, Math.min(upright ? 196 : 254, y));
  }

  turn() { this.magnet.upright = !this.magnet.upright; this.put([this.magnet.x, this.magnet.y]); }

  covers([x, y]) {
    const { magnet } = this, across = Math.abs(x - magnet.x), down = Math.abs(y - magnet.y);
    return magnet.upright ? across < 32 && down < 90 : across < 90 && down < 32;
  }

  /** Turns each filing along the field and draws it toward the nearer pole, unless another is in the way. Returns how many moved. */
  step() {
    const { x, y, angle, taken, magnet: { x: mx, y: my, upright } } = this, ux = upright ? 0 : 1, uy = upright ? 1 : 0;
    let moved = 0;
    taken.fill(0);
    for (let i = 0; i < count; i++) taken[(y[i] / cell | 0) * columns + (x[i] / cell | 0)] = 1;
    for (let i = 0; i < count; i++) {
      const ax = x[i] - (mx - ux * pole), ay = y[i] - (my - uy * pole), bx = x[i] - (mx + ux * pole), by = y[i] - (my + uy * pole);
      const a = ax * ax + ay * ay + 60, b = bx * bx + by * by + 60, pushA = 1 / (a * Math.sqrt(a)), pushB = 1 / (b * Math.sqrt(b));
      const fx = ax * pushA - bx * pushB, fy = ay * pushA - by * pushB, field = Math.hypot(fx, fy);
      if (field > 1.5e-5) {
        let by = Math.atan2(fy, fx) - angle[i];
        by -= Math.PI * Math.round(by / Math.PI);
        by *= Math.min(0.45, field * 2600);
        angle[i] += by;
        if (Math.abs(by) > 0.02) moved++;
      }
      // One under the magnet comes out at the nearest side.
      const along = (x[i] - mx) * ux + (y[i] - my) * uy, side = (x[i] - mx) * uy + (y[i] - my) * ux, inLong = long - Math.abs(along), inThick = thick - Math.abs(side);
      if (inLong > 0 && inThick > 0) {
        const out = inThick < inLong ? (side < 0 ? -1 : 1) * (inThick + 1) : (along < 0 ? -1 : 1) * (inLong + 1);
        x[i] += out * (inThick < inLong ? uy : ux); y[i] += out * (inThick < inLong ? ux : uy);
        x[i] = Math.max(3, Math.min(W - 3, x[i])); y[i] = Math.max(top, Math.min(bottom, y[i]));
        moved++;
        continue;
      }
      const first = a < b, square = first ? a : b, force = 5200 / square;
      if (force < 0.16) continue;
      const far = Math.sqrt(square), px = -(first ? ax : bx) / far, py = -(first ? ay : by) / far, reach = Math.min(9, force * 2.2), from = (y[i] / cell | 0) * columns + (x[i] / cell | 0);
      for (let go = 0; go < 4; go++) {
        const bend = go ? (this.chance() - 0.5) * 3.7 : 0, cos = Math.cos(bend), sin = Math.sin(bend), by = go ? Math.min(reach, 3.2) : reach;
        const nx = x[i] + (px * cos - py * sin) * by, ny = y[i] + (px * sin + py * cos) * by;
        if (nx < 3 || nx > W - 3 || ny < top || ny > bottom) continue;
        if (Math.abs((nx - mx) * ux + (ny - my) * uy) < long && Math.abs((nx - mx) * uy + (ny - my) * ux) < thick) continue;
        const to = (ny / cell | 0) * columns + (nx / cell | 0);
        if (to !== from && taken[to]) continue;
        taken[from] = 0; taken[to] = 1;
        x[i] = nx; y[i] = ny;
        if (to !== from && !go) moved++;
        break;
      }
    }
    return moved;
  }

  /** Long enough for the pattern to form. */
  rest() { for (let i = 0; i < 70; i++) this.step(); }
}
const shades = ['#16181a', '#26292c', '#3a3e42', '#4d5257'];

export default {
  id: 'filings', name: 'Magnetic Sand',
  html: `${canvasOf('Iron filings around a bar magnet. Drag the magnet, or tap it to turn it')}<button type="button" class="key">Scatter</button>`,
  run(card, app) {
    const canvas = card.querySelector('canvas'), filings = new Filings(), spread = new Float32Array(count);
    let grip = null, quiet = 0, hissed = 0;
    filings.rest();
    const motion = toy(canvas, ['MagnetFlat', 'MagnetUpright'], {
      step() {
        const moved = filings.step(), now = performance.now();
        if (grip && moved > 420 && now - hissed > 45) { hissed = now; play('sand', moved / 1400); }
        // A few near the poles never quite settle.
        quiet = moved < 25 ? quiet + 1 : 0;
        return quiet < 20;
      },
      rest: () => filings.rest(),
      draw(c, { MagnetFlat, MagnetUpright }) {
        const { x, y, angle, size, shade, magnet } = filings, ux = magnet.upright ? 0 : pole, uy = magnet.upright ? pole : 0;
        // They stand up near the poles, so they look longer.
        for (let i = 0; i < count; i++) {
          const near = Math.min(Math.hypot(x[i] - magnet.x + ux, y[i] - magnet.y + uy), Math.hypot(x[i] - magnet.x - ux, y[i] - magnet.y - uy));
          spread[i] = size[i] * (1 + 1.1 * Math.max(0, 1 - near / 62));
        }
        c.lineCap = 'round';
        const pass = (color, width, dx, dy, share, only) => {
          c.strokeStyle = color; c.lineWidth = width; c.beginPath();
          for (let i = 0; i < count; i++) {
            if (only !== undefined && shade[i] !== only) continue;
            const cos = Math.cos(angle[i]) * spread[i] * share, sin = Math.sin(angle[i]) * spread[i] * share;
            c.moveTo(x[i] - cos + dx, y[i] - sin + dy); c.lineTo(x[i] + cos + dx, y[i] + sin + dy);
          }
          c.stroke();
        };
        pass('rgba(40,34,24,.2)', 1.9, 1.3, 1.7, 1);
        shades.forEach((color, i) => pass(color, 1.5, 0, 0, 1, i));
        pass('rgba(225,232,238,.75)', 0.45, -0.3, -0.35, 0.55, 2); pass('rgba(225,232,238,.5)', 0.4, -0.3, -0.35, 0.4, 0);
        if (magnet.upright) c.drawImage(MagnetUpright, magnet.x - 44, magnet.y - 103, 88, 206); else c.drawImage(MagnetFlat, magnet.x - 103, magnet.y - 44, 206, 88);
      },
    });
    drag(canvas, event => {
      const at = spot(event, canvas, W, H), on = filings.covers(at);
      grip = { start: at, off: on ? [filings.magnet.x - at[0], filings.magnet.y - at[1]] : [0, 0], on, far: 0 };
      if (!on) filings.put(at);
      quiet = 0; motion.hold(true);
    }, event => {
      const at = spot(event, canvas, W, H);
      grip.far = Math.max(grip.far, Math.hypot(at[0] - grip.start[0], at[1] - grip.start[1]));
      if (grip.far > 5) filings.put([at[0] + grip.off[0], at[1] + grip.off[1]]);
    }, () => {
      if (grip.on && grip.far <= 5) { filings.turn(); play('turn'); }
      grip = null;
      quiet = 0; motion.hold(false);
    });
    card.querySelector('.key').onclick = () => { filings.scatter(); play('scatter'); quiet = 0; motion.wake(); };
    return { show: motion.show, resize: motion.paint, hide: motion.hide, remove: motion.hide, options: () => [soundOption(app)] };
  },
};
