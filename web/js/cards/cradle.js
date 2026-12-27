import { drag } from '../ui.js';
import { spot } from '../calm.js';
import { canvasOf, H, play, soundOption, toy, W } from '../fidget.js';

const pivot = 74, long = 114, apart = 44.8, most = 0.95;
const middle = i => W / 2 + (i - 2) * apart;

/** Five balls on strings. Angles are from straight down, to the right. The Mac's CradleSwing works the same way. */
export class Swing {
  constructor() { this.angles = [0, 0, 0, 0, 0]; this.speeds = [0, 0, 0, 0, 0]; this.held = null; this.goal = 0; }

  place(i) { return [middle(i) + long * Math.sin(this.angles[i]), pivot + long * Math.cos(this.angles[i])]; }

  /** Takes the nearest ball, if one is under the finger. */
  grab([x, y]) {
    const far = this.angles.map((_, i) => { const [bx, by] = this.place(i); return Math.hypot(x - bx, y - by); }), near = Math.min(...far);
    if (near > 34) return false;
    this.held = far.indexOf(near);
    this.pull([x, y]);
    return true;
  }

  pull([x, y]) { this.goal = Math.max(-most, Math.min(most, Math.atan2(x - middle(this.held), Math.max(20, y - pivot)))); }
  letGo() { if (this.held !== null) this.speeds[this.held] *= 0.3; this.held = null; }

  /** Returns the hardest knock in this time, and whether anything still swings. */
  step(time) {
    const { angles, speeds, held } = this, parts = 10, part = time / parts;
    let knock = 0;
    for (let turn = 0; turn < parts; turn++) {
      for (let i = 0; i < 5; i++) {
        if (i === held) speeds[i] = Math.max(-14, Math.min(14, (this.goal - angles[i]) / 0.03));
        else speeds[i] += (-42 * Math.sin(angles[i]) - 0.09 * speeds[i]) * part;
        angles[i] += speeds[i] * part;
      }
      // A knock passes along the row, so go over the pairs until it has reached the end.
      for (let pass = 0; pass < 5; pass++) for (let k = 0; k < 4; k++) {
        const i = speeds[0] > 0 || pass % 2 ? k : 3 - k, j = i + 1, over = angles[i] - angles[j];
        if (over < 0) continue;
        const closing = speeds[i] - speeds[j];
        if (closing > 0) {
          if (i === held) speeds[j] = speeds[i];
          else if (j === held) speeds[i] = speeds[j];
          else { const mean = (speeds[i] + speeds[j]) / 2, bounce = closing * 0.994 / 2; speeds[i] = mean - bounce; speeds[j] = mean + bounce; }
          knock = Math.max(knock, closing);
        }
        if (i === held) angles[j] = angles[i];
        else if (j === held) angles[i] = angles[j];
        else { angles[i] -= over / 2; angles[j] += over / 2; }
      }
    }
    return { knock, moving: held !== null || angles.some((angle, i) => Math.abs(angle) > 0.006 || Math.abs(speeds[i]) > 0.03) };
  }

  rest() { this.angles.fill(0); this.speeds.fill(0); this.held = null; }
}

export default {
  id: 'cradle', name: 'Newton’s Cradle',
  html: canvasOf('Newton’s cradle with five steel balls. Pull one or more back and let go'),
  run(card, app) {
    const canvas = card.querySelector('canvas'), swing = new Swing();
    let touched = false, clacked = 0;
    const motion = toy(canvas, ['CradleWall', 'CradleFrame', 'CradleBall'], {
      step(time) {
        const { knock, moving } = swing.step(time);
        // Sounds can start only after a touch.
        if (knock > 0.25 && touched && performance.now() - clacked > 25) { clacked = performance.now(); play('clack', knock / 5); }
        return moving;
      },
      rest: () => swing.rest(),
      draw(c, { CradleWall, CradleFrame, CradleBall }) {
        c.drawImage(CradleWall, 0, 0, W, H);
        const string = (i, top, color, width) => {
          const [x, y] = swing.place(i), sin = Math.sin(swing.angles[i]), cos = Math.cos(swing.angles[i]);
          c.strokeStyle = color; c.lineWidth = width;
          c.beginPath(); c.moveTo(middle(i), top); c.lineTo(x - sin * 24, y - cos * 24); c.stroke();
        };
        for (let i = 0; i < 5; i++) {
          // The shadow on the base fades as its ball rises.
          const [x, y] = swing.place(i), low = 1 - Math.min(1, (188 - y) / 60);
          c.save(); c.translate(x + 4, 227); c.scale(1, 0.16);
          const dark = c.createRadialGradient(0, 0, 2, 0, 0, 25);
          dark.addColorStop(0, `rgba(0,0,0,${0.3 + 0.4 * low})`); dark.addColorStop(1, 'rgba(0,0,0,0)');
          c.fillStyle = dark; c.fillRect(-26, -26, 52, 52); c.restore();
        }
        for (let i = 0; i < 5; i++) string(i, 71, 'rgba(190,215,215,.5)', 0.9);
        for (let i = 0; i < 5; i++) {
          c.save(); c.translate(...swing.place(i));
          c.save(); c.rotate(-swing.angles[i]);
          c.fillStyle = '#8d979d'; c.fillRect(-2.2, -25.5, 4.4, 5);
          c.fillStyle = '#e8eef0'; c.fillRect(-1.6, -25.5, 1.4, 5);
          c.restore();
          c.beginPath(); c.arc(0, 0, 22.3, 0, 7); c.clip();
          c.drawImage(CradleBall, -28, -28, 56, 56);
          c.restore();
        }
        c.drawImage(CradleFrame, 0, 0, W, H);
        for (let i = 0; i < 5; i++) string(i, 79, 'rgba(232,244,244,.85)', 1);
      },
    });
    drag(canvas, event => { touched = true; if (swing.grab(spot(event, canvas, W, H))) motion.hold(true); },
      event => { if (swing.held !== null) swing.pull(spot(event, canvas, W, H)); },
      () => { swing.letGo(); motion.hold(false); });
    // It is already swinging when it first comes into view.
    swing.angles[0] = -0.72;
    motion.wake();
    return { show: motion.show, resize: motion.paint, hide: motion.hide, remove: motion.hide, options: () => [soundOption(app)] };
  },
};
