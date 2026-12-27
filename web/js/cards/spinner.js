import { drag, store } from '../ui.js';
import { layer, spot } from '../calm.js';
import { canvasOf, H, play, soundOption, toy, W, whirLength, whirs } from '../fidget.js';

const fastest = 9000, middle = [124, 166];
/** Its picture has 30 frames, six across, that turn it a third of the way round. It looks the same again after that. */
export const frames = 30, across = 6, side = 440;

/** Angles are in degrees, clockwise. */
export class Spin {
  constructor() { this.angle = 14; this.speed = 0; this.time = 0; this.held = false; this.trail = []; }

  hold() { this.held = true; this.time = 0; this.trail = []; }

  /** Turns it by hand. `now` is in seconds. */
  turn(by, now) {
    this.angle += by;
    this.trail = [...this.trail.filter(([then]) => now - then < 0.09), [now, by]];
  }

  /** It keeps the speed of the finger, times three to make a flick worthwhile. */
  letGo(now) {
    this.held = false;
    const last = this.trail.filter(([then]) => now - then < 0.09);
    if (last.length > 1) this.push(last.reduce((sum, [, by]) => sum + by, 0) / Math.max(0.02, now - last[0][0]) * 3);
    this.trail = [];
  }

  push(speed) { this.speed = Math.max(-fastest, Math.min(fastest, speed)); }

  flick() {
    if (Math.abs(this.speed) < 300) this.time = 0;
    this.push((Math.abs(this.speed) + 4200) * (this.speed < 0 ? -1 : 1));
  }

  step(time) {
    if (this.held) { this.speed *= Math.exp(-9 * time); return true; }
    const quick = Math.abs(this.speed);
    this.speed -= Math.sign(this.speed) * Math.min(quick, (26 + quick * 0.055) * time);
    this.angle += this.speed * time;
    if (quick > 40) this.time += time;
    if (Math.abs(this.speed) < 1) this.speed = 0;
    return this.speed !== 0;
  }

  get turnsAMinute() { return Math.round(Math.abs(this.speed) / 6); }

  /** The frames to lay over each other, as a fast spinner blurs, and how far to turn them all. */
  blur(shutter) {
    const count = Math.max(1, Math.min(frames, Math.round(Math.abs(this.speed) * shutter / 4)));
    const angle = (this.angle % 120 + 120) % 120, first = Math.round(angle / 4);
    return { turn: angle - first * 4, list: Array.from({ length: count }, (_, i) => ((first - Math.sign(this.speed) * i) % frames + frames) % frames) };
  }
}

export const clock = seconds => `${Math.floor(seconds / 60)}:${String(Math.floor(seconds) % 60).padStart(2, '0')}`;

export default {
  id: 'spinner', name: 'Fidget Spinner',
  html: `${canvasOf('Fidget spinner. Drag around it to spin it')}<div class="read"><b></b><span>turns a minute</span><p><span>This spin</span><i></i></p><p><span>Longest</span><i></i></p><button type="button" class="key">Flick</button></div>`,
  run(card, app) {
    const canvas = card.querySelector('canvas'), [now, longest] = card.querySelectorAll('i'), rate = card.querySelector('b');
    const spin = new Spin(), blend = layer(side, side);
    let best = store.get('spinner.best', 0), finger = 0, whirred = 0, wrote = 0;
    const write = () => {
      if (spin.time > best) best = spin.time;
      rate.textContent = spin.turnsAMinute.toLocaleString();
      now.textContent = clock(spin.time);
      longest.textContent = clock(best);
    };
    const save = () => { if (Math.floor(best) > store.get('spinner.best', 0)) store.set('spinner.best', Math.floor(best)); };
    const motion = toy(canvas, ['Spinner'], {
      step(time) {
        const moving = spin.step(time), quick = Math.abs(spin.speed), at = performance.now() / 1000;
        if (quick > 150 && at - whirred > whirLength / 2) {
          whirred = at;
          play('whir', Math.min(1, 0.15 + quick / 5000), Math.min(whirs - 1, Math.floor(quick / 5000 * whirs)));
        }
        if (!moving || at - wrote > 0.1) { wrote = at; write(); }
        if (!moving) save();
        return moving;
      },
      rest() { spin.speed = 0; write(); save(); },
      draw(c, { Spinner }) {
        const b = blend.getContext('2d'), { turn, list } = spin.blur(1 / 86);
        b.setTransform(1, 0, 0, 1, 0, 0); b.clearRect(0, 0, side, side);
        b.translate(side / 2, side / 2); b.rotate(turn * Math.PI / 180);
        b.globalCompositeOperation = 'lighter'; b.globalAlpha = 1 / list.length;
        for (const frame of list) b.drawImage(Spinner, frame % across * side, Math.floor(frame / across) * side, side, side, -side / 2, -side / 2, side, side);
        c.drawImage(blend, middle[0] - side / 4, middle[1] - side / 4, side / 2, side / 2);
      },
    });
    const angleOf = event => { const [x, y] = spot(event, canvas, W, H); return [Math.atan2(y - middle[1], x - middle[0]) * 180 / Math.PI, Math.hypot(x - middle[0], y - middle[1])]; };
    drag(canvas, event => {
      const [angle, far] = angleOf(event);
      if (far > 108) return;
      save();
      finger = angle; spin.hold(); motion.hold(true);
    }, event => {
      if (!spin.held) return;
      const [angle] = angleOf(event), by = angle - finger;
      finger = angle;
      spin.turn(by - 360 * Math.round(by / 360), performance.now() / 1000);
    }, () => { if (spin.held) { spin.letGo(performance.now() / 1000); motion.hold(false); } });
    card.querySelector('.key').onclick = () => { spin.flick(); play('flick'); motion.wake(); };
    write();
    return { show: motion.show, resize: motion.paint, hide() { motion.hide(); save(); }, remove: motion.hide, options: () => [soundOption(app)] };
  },
};
