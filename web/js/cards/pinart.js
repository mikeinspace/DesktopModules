import { drag } from '../ui.js';
import { layer, spot } from '../calm.js';
import { canvasOf, H, play, soundOption, toy, W } from '../fidget.js';

const across = 35, down = 25, apart = 8.3;
/** The frame around the pins: left, top, width and height. */
const frame = [18, 58, 312, 212];

/** How high a rounded bar from one point to another lifts a pin, from 0 to 1. */
function bar(x, y, ax, ay, bx, by, radius) {
  const u = bx - ax, v = by - ay, along = Math.max(0, Math.min(1, ((x - ax) * u + (y - ay) * v) / (u * u + v * v)));
  const far = Math.hypot(x - ax - u * along, y - ay - v * along) / radius;
  return far < 1 ? Math.sqrt(1 - far * far) : 0;
}
const fingers = [[150, 190, 128, 128, 10.5], [168, 184, 160, 108, 11], [187, 184, 193, 106, 11], [204, 192, 224, 122, 10.5], [145, 218, 106, 180, 12]];
export const shapes = {
  Hand: (x, y) => Math.max(...fingers.map(finger => 0.8 * bar(x, y, ...finger)), bar(x, y, 164, 206, 190, 206, 31), 0.9 * bar(x, y, 176, 220, 177, 262, 25)),
  Heart(x, y) {
    const a = (x - 181) / 66, b = (172 - y) / 62 + 0.12, inside = -((a * a + b * b - 1) ** 3 - a * a * b ** 3);
    return inside > 0 ? Math.min(1, 0.45 + 0.75 * Math.sqrt(Math.min(1, inside * 1.2))) : 0;
  },
  Flat: () => 0,
};

/** A bed of pins, each pushed out from 0 to 1. The Mac's PinBed works the same way. */
export class Bed {
  constructor(shape = 'Hand') {
    this.pins = Array.from({ length: across * down }, (_, i) => {
      const row = Math.floor(i / across);
      return { x: 31 + i % across * apart + row % 2 * apart / 2, y: 77 + row * apart * 0.9, out: 0, goal: 0, shine: i * 0.618 % 1 };
    });
    this.press(shape);
    this.rest();
  }

  press(shape) { for (const pin of this.pins) pin.goal = shapes[shape](pin.x, pin.y); }

  /** Pushes a fingertip along a line. Pins only go further out. Returns how many moved. */
  push([x0, y0], [x, y]) {
    const steps = Math.max(1, Math.ceil(Math.hypot(x - x0, y - y0) / 5));
    let moved = 0;
    for (let i = 1; i <= steps; i++) {
      const tx = x0 + (x - x0) * i / steps, ty = y0 + (y - y0) * i / steps;
      for (const pin of this.pins) {
        const far = Math.hypot(pin.x - tx, pin.y - ty) / 19;
        if (far >= 1) continue;
        const out = 0.95 * Math.sqrt(1 - far * far);
        if (out > pin.goal + 0.03) { pin.goal = out; moved++; }
      }
    }
    return moved;
  }

  step(time) {
    let moving = false;
    for (const pin of this.pins) {
      const left = pin.goal - pin.out;
      if (Math.abs(left) > 0.004) { pin.out += left * Math.min(1, time * (left > 0 ? 22 : 9)); moving = true; } else pin.out = pin.goal;
    }
    return moving;
  }

  rest() { for (const pin of this.pins) pin.out = pin.goal; }
}

/** Sixteen pin heads, from deep in the bed to nearest the light. */
const makeHeads = () => Array.from({ length: 16 }, (_, i) => {
  const head = layer(40, 40), c = head.getContext('2d'), light = 0.34 + 0.66 * i / 15;
  const gray = value => `rgb(${Math.round(value * light)},${Math.round(value * light * 1.01)},${Math.min(255, Math.round(value * light * 1.04))})`;
  const steel = c.createRadialGradient(14, 12, 1, 20, 20, 17);
  for (const [at, value] of [[0, 255], [0.28, 228], [0.62, 150], [0.9, 62], [1, 105]]) steel.addColorStop(at, gray(value));
  c.fillStyle = steel; c.beginPath(); c.arc(20, 20, 15.2, 0, 7); c.fill();
  return head;
});

export default {
  id: 'pinart', name: 'Pin Art',
  html: `${canvasOf('Bed of metal pins. Drag to push them out')}<div class="side">${Object.keys(shapes).map(name => `<button type="button" class="key">${name === 'Flat' ? 'Flatten' : name}</button>`).join('')}</div>`,
  run(card, app) {
    const canvas = card.querySelector('canvas'), bed = new Bed();
    let heads = null, from = null;
    const motion = toy(canvas, [], {
      step: time => bed.step(time),
      rest: () => bed.rest(),
      draw(c) {
        heads ??= makeHeads();
        c.fillStyle = '#0b0d10'; c.beginPath(); c.roundRect(...frame, 14); c.fill();
        const edge = c.createLinearGradient(0, frame[1], 0, frame[1] + frame[3]);
        edge.addColorStop(0, '#7a838d'); edge.addColorStop(0.5, '#3a4047'); edge.addColorStop(1, '#5b636c');
        c.strokeStyle = edge; c.lineWidth = 2; c.stroke(); c.clip();
        c.fillStyle = '#000'; c.beginPath();
        for (const { x, y } of bed.pins) { c.moveTo(x + 3, y); c.arc(x, y, 3, 0, 7); }
        c.fill();
        const line = (x0, y0, x, y, color, width) => { c.strokeStyle = color; c.lineWidth = width; c.beginPath(); c.moveTo(x0, y0); c.lineTo(x, y); c.stroke(); };
        // The ones pushed furthest cover the rest.
        for (const { x, y, out, shine } of [...bed.pins].sort((a, b) => a.out - b.out || a.y - b.y)) {
          const tx = x - out * 5, ty = y - out * 12.5, size = 9.2 + out * 1.3;
          if (out > 0.06) {
            line(x + 1.2, y + 1, tx + 1.2, ty + 1, 'rgba(0,0,0,.55)', 3.4);
            line(x, y, tx, ty, '#8c959e', 1.7);
            line(x - 0.5, y, tx - 0.5, ty, '#d9e0e6', 0.6);
          }
          c.drawImage(heads[Math.min(15, Math.round(3 + out * 11.5 + shine * 1.2))], tx - size / 2, ty - size / 2, size, size);
        }
      },
    });
    const push = event => {
      const to = spot(event, canvas, W, H), moved = bed.push(from ?? to, to);
      from = to;
      if (moved) { play('pins', Math.min(1, 0.4 + moved / 12)); motion.wake(); }
    };
    drag(canvas, event => { const [x, y] = spot(event, canvas, W, H); if (x < frame[0] + frame[2] && y > frame[1]) push(event); }, event => { if (from) push(event); }, () => { from = null; });
    card.querySelectorAll('.key').forEach((key, i) => { key.onclick = () => { bed.press(Object.keys(shapes)[i]); play('bed'); motion.wake(); }; });
    return { show: motion.show, resize: motion.paint, hide: motion.hide, remove: motion.hide, options: () => [soundOption(app)] };
  },
};
