import { drag } from '../ui.js';
import { spot } from '../calm.js';
import { canvasOf, H, play, soundOption, toy, W } from '../fidget.js';

const wide = 47.5, left = 49, right = 399;

/** Six beads on a cord that sags in the middle. The Mac's BeadCord works the same way. */
export class Cord {
  constructor(top, places) { this.top = top; this.beads = places.map(x => ({ x, speed: 0 })); this.held = null; this.goal = 0; this.knock = 0; }

  y(x) { return this.top + 13 * (1 - ((x - W / 2) / (W / 2)) ** 2); }
  grab(i) { this.held = i; this.goal = this.beads[i].x; }
  letGo() { this.held = null; }

  hit(speed) { this.knock = Math.max(this.knock, speed); }

  /** Returns the hardest knock in this time, and whether anything still slides. */
  step(time) {
    const { beads, held } = this, last = beads.length - 1, part = time / 4;
    this.knock = 0;
    for (let turn = 0; turn < 4; turn++) {
      beads.forEach((bead, i) => {
        if (i === held) {
          const goal = Math.max(left + wide * i, Math.min(right - wide * (last - i), this.goal));
          bead.speed = Math.max(-2600, Math.min(2600, (goal - bead.x) / 0.02));
        } else {
          bead.speed *= Math.exp(-2.6 * part);
          const drag = 60 * part;
          bead.speed = Math.abs(bead.speed) <= drag ? 0 : bead.speed - Math.sign(bead.speed) * drag;
        }
        bead.x += bead.speed * part;
      });
      if (held !== null) {
        // The held bead pushes the others ahead of it.
        for (let i = held + 1; i <= last; i++) if (beads[i].x < beads[i - 1].x + wide) {
          this.hit(beads[i - 1].speed - beads[i].speed);
          beads[i].x = beads[i - 1].x + wide; beads[i].speed = Math.max(beads[i].speed, beads[i - 1].speed);
        }
        for (let i = held - 1; i >= 0; i--) if (beads[i].x > beads[i + 1].x - wide) {
          this.hit(beads[i].speed - beads[i + 1].speed);
          beads[i].x = beads[i + 1].x - wide; beads[i].speed = Math.min(beads[i].speed, beads[i + 1].speed);
        }
      }
      for (let pass = 0; pass < 3; pass++) {
        for (let i = 0; i < last; i++) {
          const a = beads[i], b = beads[i + 1], over = a.x + wide - b.x;
          if (over <= 0 || i === held || i + 1 === held) continue;
          a.x -= over / 2; b.x += over / 2;
          const closing = a.speed - b.speed;
          if (closing > 0) { const mean = (a.speed + b.speed) / 2; a.speed = mean - closing * 0.36; b.speed = mean + closing * 0.36; this.hit(closing); }
        }
        if (beads[0].x < left) {
          beads[0].x = left;
          if (beads[0].speed < 0) { this.hit(-beads[0].speed); beads[0].speed *= -0.35; }
          for (let i = 1; i <= last; i++) beads[i].x = Math.max(beads[i].x, beads[i - 1].x + wide);
        }
        if (beads[last].x > right) {
          beads[last].x = right;
          if (beads[last].speed > 0) { this.hit(beads[last].speed); beads[last].speed *= -0.35; }
          for (let i = last - 1; i >= 0; i--) beads[i].x = Math.min(beads[i].x, beads[i + 1].x - wide);
        }
      }
    }
    return { knock: this.knock, moving: held !== null || beads.some(bead => Math.abs(bead.speed) > 1) };
  }

  rest() { for (const bead of this.beads) bead.speed = 0; this.held = null; }
}
export const makeCords = () => [new Cord(112, [60, 108, 156, 300, 348, 396]), new Cord(206, [52, 100, 244, 292, 340, 388])];
const stones = ['BeadAmber', 'BeadTurquoise'];

export default {
  id: 'beads', name: 'Worry Beads',
  html: canvasOf('Amber and turquoise beads on two cords. Drag or flick one along'),
  run(card, app) {
    const canvas = card.querySelector('canvas'), cords = makeCords();
    let grip = null, clicked = 0;
    const motion = toy(canvas, ['BeadCloth', 'BeadCap', ...stones.flatMap(stone => [0, 1, 2].map(i => stone + i))], {
      step(time) {
        const all = cords.map(cord => cord.step(time)), knock = Math.max(...all.map(one => one.knock));
        if (knock > 25 && performance.now() - clicked > 22) { clicked = performance.now(); play('bead', 0.25 + knock / 900); }
        return all.some(one => one.moving);
      },
      rest: () => cords.forEach(cord => cord.rest()),
      draw(c, pictures) {
        c.drawImage(pictures.BeadCloth, 0, 0, W, H);
        c.lineCap = 'round';
        cords.forEach((cord, row) => {
          const line = (dx, dy, color, width) => {
            c.strokeStyle = color; c.lineWidth = width;
            c.beginPath(); c.moveTo(dx - 10, cord.y(-10) + dy);
            for (let x = 0; x <= 460; x += 10) c.lineTo(x + dx, cord.y(x) + dy);
            c.stroke();
          };
          line(5, 8, 'rgba(0,0,0,.28)', 7); line(0, 0, '#4d1010', 5.5); line(-0.3, -0.6, '#8e2420', 3.6);
          // The twist of the cord.
          c.strokeStyle = 'rgba(255,176,150,.55)'; c.lineWidth = 1.1; c.beginPath();
          for (let x = -6; x < 456; x += 4.5) { const y = cord.y(x); c.moveTo(x - 1.5, y + 1.8); c.lineTo(x + 1.5, y - 2.2); }
          c.stroke();
          const all = [{ x: 13, picture: 'BeadCap' }, ...cord.beads.map(({ x }, i) => ({ x, picture: stones[row] + i % 3 })), { x: 435, picture: 'BeadCap' }];
          for (const { x, picture } of all) {
            const cap = picture === 'BeadCap', r = cap ? 13 : 26;
            c.save(); c.translate(x + 7, cord.y(x) + 11);
            const dark = c.createRadialGradient(0, 0, r * 0.45, 0, 0, r * 1.15);
            // Light through the amber warms its shadow.
            dark.addColorStop(0, 'rgba(0,0,0,.6)'); dark.addColorStop(0.6, row || cap ? 'rgba(0,0,0,.36)' : 'rgba(40,14,0,.38)'); dark.addColorStop(1, 'rgba(0,0,0,0)');
            c.fillStyle = dark; c.fillRect(-34, -34, 68, 68); c.restore();
          }
          for (const { x, picture } of all) {
            c.save(); c.translate(x, cord.y(x)); c.rotate(Math.atan(-26 * (x - W / 2) / (W / 2) ** 2));
            c.drawImage(pictures[picture], -36, -36, 72, 72); c.restore();
          }
        });
      },
    });
    drag(canvas, event => {
      const [x, y] = spot(event, canvas, W, H);
      let near = 40;
      for (const cord of cords) cord.beads.forEach((bead, i) => {
        const far = Math.hypot(x - bead.x, y - cord.y(bead.x));
        if (far < near) { near = far; grip = { cord, i, off: bead.x - x }; }
      });
      if (grip) { grip.cord.grab(grip.i); motion.hold(true); }
    }, event => { if (grip) grip.cord.goal = spot(event, canvas, W, H)[0] + grip.off; }, () => {
      grip?.cord.letGo();
      grip = null;
      motion.hold(false);
    });
    return { show: motion.show, resize: motion.paint, hide: motion.hide, remove: motion.hide, options: () => [soundOption(app)] };
  },
};
