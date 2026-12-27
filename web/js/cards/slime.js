import { drag } from '../ui.js';
import { layer, spot } from '../calm.js';
import { canvasOf, H, play, soundOption, toy, W } from '../fidget.js';

/** Its thickness is worked out on a grid of half the drawing's units, then lit at three times that. */
const across = W / 2, down = H / 2, fine = 3, ball = 256;

/** Soft matter: points held together by springs, each drawn back to its own place. The Mac's SlimeBody works the same way. */
export class Blob {
  constructor() {
    this.points = [];
    for (let row = -7; row <= 7; row++) for (let i = -12; i <= 12; i++) {
      const x = i * 13 + (row & 1) * 6.5, y = row * 11.3, turn = Math.atan2(y, x), edge = 1 + 0.07 * Math.sin(3 * turn + 1) + 0.05 * Math.sin(5 * turn);
      if (Math.hypot(x / 132, y / 78) < edge) this.points.push({ x: 224 + x, y: 168 + y, homeX: 224 + x, homeY: 168 + y, vx: 0, vy: 0, grip: 0, offX: 0, offY: 0 });
    }
    this.links = this.points.flatMap((a, i) => this.points.slice(i + 1).map(b => [a, b, Math.hypot(a.x - b.x, a.y - b.y)]).filter(([, , far]) => far < 16));
    this.dents = [];
    this.finger = null;
  }

  /** Takes hold of the slime near a place, if there is any there. */
  grab([x, y]) {
    if (!this.points.some(point => Math.hypot(point.x - x, point.y - y) < 24)) return false;
    const dent = { x, y, deep: 0 };
    this.dents.push(dent);
    this.finger = { x, y, from: [x, y], far: 0, dent };
    for (const point of this.points) {
      const far = Math.hypot(point.x - x, point.y - y);
      point.grip = far < 44 ? (1 - far / 44) ** 0.7 : 0;
      point.offX = (point.x - x) * 1.06; point.offY = (point.y - y) * 1.06;
    }
    return true;
  }

  pull([x, y]) { const { finger } = this; if (finger) Object.assign(finger, { x, y, far: Math.hypot(x - finger.from[0], y - finger.from[1]) }); }
  letGo() { this.finger = null; for (const point of this.points) point.grip = 0; }

  step(time) {
    const { points, links, finger } = this, part = time / 3, slow = Math.exp(-3.2 * part);
    for (let turn = 0; turn < 3; turn++) {
      for (const point of points) { point.vx += (point.homeX - point.x) * 13 * part; point.vy += (point.homeY - point.y) * 13 * part; }
      for (let pass = 0; pass < 2; pass++) for (const [a, b, rest] of links) {
        const x = b.x - a.x, y = b.y - a.y, far = Math.hypot(x, y) || 0.01, pull = (far - rest) / far * (far < rest ? 300 : 170) * part / 2;
        const dx = x * pull + (b.vx - a.vx) * 0.1, dy = y * pull + (b.vy - a.vy) * 0.1;
        a.vx += dx; a.vy += dy; b.vx -= dx; b.vy -= dy;
      }
      for (const point of points) {
        point.vx *= slow; point.vy *= slow;
        if (point.grip && finger) {
          const hold = Math.min(1, point.grip * part * 28);
          point.vx += ((finger.x + point.offX - point.x) * 16 - point.vx) * hold; point.vy += ((finger.y + point.offY - point.y) * 16 - point.vy) * hold;
        }
        point.x = Math.max(24, Math.min(424, point.x + point.vx * part)); point.y = Math.max(72, Math.min(255, point.y + point.vy * part));
      }
    }
    for (const dent of this.dents) {
      if (finger?.dent === dent) {
        Object.assign(dent, { x: finger.x, y: finger.y });
        dent.deep += (Math.max(0.25, 1 - finger.far / 70) - dent.deep) * Math.min(1, time * 14);
      } else dent.deep *= Math.exp(-2.2 * time);
    }
    this.dents = this.dents.filter(dent => dent.deep > 0.01 || finger?.dent === dent);
    return !!finger || this.dents.length > 0 || points.some(point => Math.abs(point.vx) + Math.abs(point.vy) > 0.6 || Math.abs(point.x - point.homeX) + Math.abs(point.y - point.homeY) > 0.5);
  }

  rest() {
    this.letGo();
    this.dents = [];
    for (const point of this.points) Object.assign(point, { x: point.homeX, y: point.homeY, vx: 0, vy: 0 });
  }
}

/** The light on a ball of slime from every side, with a window's reflection. Each slope of the surface looks its color up here. */
function lightBall() {
  const colors = new Float32Array(ball * ball * 3), pane = (value, half) => Math.max(0, Math.min(1, (half - Math.abs(value)) * 22));
  for (let j = 0; j < ball; j++) for (let i = 0; i < ball; i++) {
    const x = (i - 127.5) / 127.5, y = (j - 127.5) / 127.5, out = Math.min(1, x * x + y * y), z = Math.sqrt(1 - out);
    const front = Math.max(0, -0.45 * x - 0.55 * y + 0.7 * z), through = Math.max(0, 0.5 * x + 0.62 * y) * out ** 1.2, rim = (1 - z) ** 3;
    const a = (x + 0.42) * 0.88 + (y + 0.5) * 0.47, b = (y + 0.5) * 0.88 - (x + 0.42) * 0.47;
    const glass = pane(a, 0.17) * pane(b, 0.19) * Math.max(0, 1 - 0.75 * pane(a, 0.022) - 0.75 * pane(b, 0.022)), glint = Math.max(0, 1 - Math.hypot(x - 0.58, y - 0.52) * 7);
    const white = Math.min(1, glass * 0.95 + glint * 0.7);
    [[26 + 95 * front + 90 * through + 30 * rim, 255], [112 + 120 * front + 110 * through + 60 * rim, 255], [14 + 30 * front + 20 * through + 50 * rim, 250]]
      .forEach(([color, most], k) => { colors[(j * ball + i) * 3 + k] = color + (most - color) * white; });
  }
  return colors;
}

/** Turns the points into a lit surface. */
class Surface {
  constructor() {
    this.amount = new Float32Array(across * down); this.thick = new Float32Array(across * down); this.spare = new Float32Array(across * down);
    this.light = lightBall();
    this.sheet = layer(1, 1);
    this.under = layer(across, down);
  }

  /** Works out how thick the slime is everywhere. Returns the box it covers. */
  shape({ points, dents }) {
    const { amount, thick, spare } = this, reach = 15, box = [across, down, 0, 0];
    amount.fill(0); thick.fill(0);
    for (const point of points) {
      const x = point.x / 2, y = point.y / 2, x0 = Math.max(0, Math.ceil(x - reach)), x1 = Math.min(across - 1, Math.floor(x + reach)), y1 = Math.min(down - 1, Math.floor(y + reach));
      for (let j = Math.max(0, Math.ceil(y - reach)); j <= y1; j++) for (let i = x0; i <= x1; i++) {
        const near = 1 - ((i - x) ** 2 + (j - y) ** 2) / (reach * reach);
        if (near > 0) amount[j * across + i] += near * near * near;
      }
    }
    for (let j = 1; j < down - 1; j++) for (let i = 1; i < across - 1; i++) {
      const over = amount[j * across + i] - 0.9;
      if (over <= -0.25) continue;
      box[0] = Math.min(box[0], i); box[1] = Math.min(box[1], j); box[2] = Math.max(box[2], i); box[3] = Math.max(box[3], j);
      if (over > 0) { const full = 1 - Math.exp(-0.62 * over); thick[j * across + i] = 21 * Math.sqrt(full) + 1.5 * full * Math.sin(i * 0.105 + 1.3) * Math.cos(j * 0.13 + i * 0.03); }
    }
    for (const dent of dents) {
      const x = dent.x / 2, y = dent.y / 2;
      for (let j = Math.max(1, Math.floor(y - 19)); j < Math.min(down - 1, y + 19); j++) for (let i = Math.max(1, Math.floor(x - 19)); i < Math.min(across - 1, x + 19); i++) {
        const far = Math.hypot(i - x, j - y), k = j * across + i;
        // A finger's hollow, with a low ridge around it.
        if (thick[k] > 0) thick[k] = Math.max(1.5, thick[k] - dent.deep * (15 * Math.exp(-far * far / 42) - 3.5 * Math.exp(-((far - 12) ** 2) / 14)));
      }
    }
    for (let pass = 0; pass < 2; pass++) {
      for (let k = across; k < across * (down - 1); k++) {
        spare[k] = thick[k] ? (thick[k] * 4 + (thick[k - 1] + thick[k + 1] + thick[k - across] + thick[k + across]) * 2
          + thick[k - across - 1] + thick[k - across + 1] + thick[k + across - 1] + thick[k + across + 1]) / 16 : 0;
      }
      thick.set(spare);
    }
    return box;
  }

  draw(c, blob) {
    const box = this.shape(blob), { amount: F, thick: T, light, sheet } = this, N = across;
    const x0 = Math.max(1, box[0] - 1), y0 = Math.max(1, box[1] - 1), x1 = Math.min(across - 2, box[2] + 2), y1 = Math.min(down - 2, box[3] + 2), wide = (x1 - x0) * fine, high = (y1 - y0) * fine;
    if (wide <= 0 || high <= 0) return;
    Object.assign(sheet, { width: wide, height: high });
    const s = sheet.getContext('2d'), image = s.createImageData(wide, high), bytes = image.data;
    for (let j = 0; j < high; j++) {
      const fy = y0 + j / fine, row = fy | 0, v = fy - row;
      for (let i = 0; i < wide; i++) {
        const fx = x0 + i / fine, column = fx | 0, u = fx - column, k = row * N + column, a = (1 - u) * (1 - v), b = u * (1 - v), d = (1 - u) * v, e = u * v;
        const solid = Math.min(1, (F[k] * a + F[k + 1] * b + F[k + N] * d + F[k + N + 1] * e - 0.8) * 5.5);
        if (solid <= 0) continue;
        const deep = T[k] * a + T[k + 1] * b + T[k + N] * d + T[k + N + 1] * e;
        const nx = -0.62 * ((T[k + 1] - T[k - 1]) * a + (T[k + 2] - T[k]) * b + (T[k + N + 1] - T[k + N - 1]) * d + (T[k + N + 2] - T[k + N]) * e);
        const ny = -0.62 * ((T[k + N] - T[k - N]) * a + (T[k + N + 1] - T[k - N + 1]) * b + (T[k + 2 * N] - T[k]) * d + (T[k + 2 * N + 1] - T[k + 1]) * e);
        const flat = 127 / Math.sqrt(1 + nx * nx + ny * ny), m = ((ny * flat + 127.5 | 0) * ball + (nx * flat + 127.5 | 0)) * 3, o = (j * wide + i) * 4, shade = 0.8 + Math.min(0.24, deep * 0.011);
        bytes[o] = light[m] * shade; bytes[o + 1] = light[m + 1] * shade; bytes[o + 2] = light[m + 2] * shade; bytes[o + 3] = solid * (208 + Math.min(47, deep * 3));
      }
    }
    s.putImageData(image, 0, 0);
    // The shadow is soft, so a small drawing of it will do. The slime itself covers the rest.
    const under = this.under.getContext('2d');
    under.clearRect(0, 0, across, down);
    under.shadowColor = 'rgba(14,2,40,.62)'; under.shadowBlur = 6.5; under.shadowOffsetX = 3; under.shadowOffsetY = 4.4;
    under.drawImage(sheet, x0, y0, wide / fine, high / fine);
    c.drawImage(this.under, 0, 0, W, H);
    c.drawImage(sheet, x0 * 2, y0 * 2, wide * 2 / fine, high * 2 / fine);
  }
}

export default {
  id: 'slime', name: 'Slime',
  html: canvasOf('A blob of green slime. Poke it, or drag to stretch it'),
  run(card, app) {
    const canvas = card.querySelector('canvas'), blob = new Blob();
    const air = Array.from({ length: 26 }, (_, i) => { const part = by => (i + 1) * by % 1; return { point: blob.points[Math.floor(part(0.618) * blob.points.length)], x: part(0.755) * 10 - 5, y: part(0.57) * 10 - 5, r: 0.8 + part(0.414) ** 2 * 3 }; });
    let surface = null;
    const motion = toy(canvas, [], {
      step: time => blob.step(time),
      rest: () => blob.rest(),
      draw(c) {
        surface ??= new Surface();
        surface.draw(c, blob);
        for (const { point, x: dx, y: dy, r } of air) {
          const x = point.x + dx, y = point.y + dy;
          if (surface.amount[(y / 2 | 0) * across + (x / 2 | 0)] < 2.2) continue;
          c.fillStyle = 'rgba(20,90,8,.28)'; c.beginPath(); c.arc(x, y, r, 0, 7); c.fill();
          c.strokeStyle = 'rgba(235,255,190,.55)'; c.lineWidth = 0.8; c.beginPath(); c.arc(x, y, r, 0.2, 1.9); c.stroke();
          c.fillStyle = 'rgba(255,255,255,.7)'; c.fillRect(x - r * 0.45, y - r * 0.45, 0.8, 0.8);
        }
      },
    });
    drag(canvas, event => { if (blob.grab(spot(event, canvas, W, H))) { play('squish'); motion.hold(true); } }, event => {
      if (!blob.finger) return;
      const before = blob.finger.far;
      blob.pull(spot(event, canvas, W, H));
      if (Math.floor(blob.finger.far / 45) > Math.floor(before / 45)) play('squish', 0.4);
    }, () => {
      if (!blob.finger) return;
      play(blob.finger.far > 30 ? 'snap' : 'settle');
      blob.letGo();
      motion.hold(false);
    });
    return { show: motion.show, resize: motion.paint, hide: motion.hide, remove: motion.hide, options: () => [soundOption(app)] };
  },
};
