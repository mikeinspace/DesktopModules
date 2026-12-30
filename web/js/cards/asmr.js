import { layer, spot } from '../calm.js';
import { canvasOf, H, toy, W } from '../fidget.js';
import { asMusic, audio, finish, screenLock, solo } from '../sound.js';
import { hand, prepare, setLoudness, textures } from '../textures.js';

const wide = 136, high = 100, fine = 3;
/** The left and top of a tray compartment. The pictures have them in the same places. */
export const corner = cell => [12 + 144 * (cell % 3), 60 + 108 * Math.floor(cell / 3)];
/** Which compartment is under a point, or -1. The wood between two belongs to the nearer one. */
export function cellAt([x, y]) {
  const column = Math.floor((x - 8) / 144), row = Math.floor((y - 56) / 108);
  return column < 0 || column > 2 || row < 0 || row > 1 ? -1 : row * 3 + column;
}
/** A stroke to the left, or straight up, smooths a texture down again. */
export const smooths = (dx, dy) => Math.abs(dx) > Math.abs(dy) * 0.6 ? dx < 0 : dy < 0;
/** How many of the wood's ridges a move crosses. */
export const ridges = (from, to) => Math.abs(Math.floor((to - 15) / 8.35) - Math.floor((from - 15) / 8.35));

/** Hands-free: an unhurried hand that visits one texture after another. It lifts for a moment in between. */
export class Wanderer {
  constructor(chance = Math.random) { this.chance = chance; this.cell = -1; this.rest(0); }
  rest(seconds) { this.down = false; this.left = seconds; }
  /** Where the hand is, or null while it is lifted. */
  step(time) {
    this.left -= time;
    if (this.left <= 0) {
      if (this.down) this.rest(0.5 + this.chance() * 0.7);
      else {
        // Never the same one twice in a row.
        this.cell = this.cell < 0 ? Math.floor(this.chance() * 6) : (this.cell + 1 + Math.floor(this.chance() * 5)) % 6;
        Object.assign(this, { down: true, left: 6 + this.chance() * 5, time: 0, pace: 2.4 + this.chance() * 1.4, lean: this.chance() * 6 });
      }
    }
    if (!this.down) return null;
    this.time += time;
    const [x, y] = corner(this.cell), turn = this.time * this.pace;
    return [x + wide / 2 + 46 * Math.sin(turn), y + high / 2 + 27 * Math.sin(turn * 0.37 + this.lean)];
  }
}
/** Hands-free lasts this many seconds and fades through the last minute. */
export const session = 30 * 60;
export const loudnessAt = left => Math.min(1, Math.max(0, left / 60)) ** 1.5;

export default {
  id: 'asmr', name: 'ASMR',
  html: `${canvasOf('Six textures in a wooden tray: velvet, foil, sequins, ridged wood, glass beads and bristles. Stroke or tap them. With a keyboard, the arrow keys pick one and Space taps it')}<button type="button" class="free"><span>Hands-free</span></button>`,
  run(card) {
    const canvas = card.querySelector('canvas'), free = card.querySelector('.free'), hands = new Map(), stayAwake = screenLock();
    const tray = layer(W * fine, H * fine), patch = layer(1, 1);
    let pictures = null, glows = [], picked = -1, wanderer = null, left = 0, playing = false, idle, making;
    canvas.tabIndex = 0;

    const silence = () => {
      clearTimeout(idle);
      for (const id of [...hands.keys()]) letGo(id);
      stopWandering();
      finish(silence);
      if (playing) asMusic(false);
      playing = false;
    };
    /** The radio, mixer and rain stop, as they do for the synth. */
    const begin = () => {
      clearTimeout(idle);
      if (!playing) { solo(silence); asMusic(true); playing = true; }
    };
    const settle = () => { clearTimeout(idle); if (!hands.size && !wanderer) idle = setTimeout(silence, 3000); };

    const put = (id, at) => {
      begin();
      const sound = hand(), cell = cellAt(at), one = { at, cell: -1, sound, pace: 0, seen: performance.now(), rolled: 0 };
      hands.set(id, one);
      place(one);
      enter(one, cell);
      sound?.tap(textures[cell], id === 'wanderer' ? 0.6 : 1);
      motion.hold(true);
      return one;
    };
    const place = ({ at: [x, y], sound }) => { const side = (x - W / 2) / (W / 2); sound?.place(side * 1.25, (H / 2 - y) / 420, Math.abs(side) * 0.35 - 0.45); };
    const enter = (one, cell) => {
      if (one.cell === cell) return;
      one.cell = cell;
      if (cell < 0) one.sound?.lift(); else one.sound?.on(textures[cell]);
    };
    const move = (one, at, lift = 1) => {
      const now = performance.now(), [x, y] = one.at, dx = at[0] - x, dy = at[1] - y, far = Math.hypot(dx, dy);
      enter(one, cellAt(at));
      one.pace = one.pace * 0.6 + 0.4 * Math.min(2, lift * far / Math.max(0.004, (now - one.seen) / 1000) / 750);
      one.seen = now;
      const force = Math.min(1, one.pace), name = textures[one.cell];
      if (name === 'wood') {
        const crossed = Math.min(5, ridges(x, at[0]));
        for (let i = 0; i < crossed; i++) one.sound?.tap('wood', 0.16 + 0.3 * force, i * 0.012);
      } else if (name === 'beads') {
        one.rolled += far;
        if (one.rolled > 13) { one.rolled = 0; one.sound?.tap('beads', (0.12 + 0.3 * force) * Math.random()); }
      } else if (name && far > 0.4) {
        const count = Math.ceil(far / 6), way = smooths(dx, dy) ? 'Smooth' : 'Stroked';
        for (let i = 1; i <= count; i++) stroke(one.cell, x + dx * i / count, y + dy * i / count, way);
      }
      one.at = at;
      place(one);
    };
    const letGo = id => {
      const one = hands.get(id);
      if (!one) return;
      one.sound?.end();
      hands.delete(id);
      glows.push({ at: one.at, cell: one.cell, share: 1 });
      if (!hands.size && !wanderer) motion.hold(false);
      settle();
    };

    const c2 = tray.getContext('2d'), p = patch.getContext('2d');
    /** Copies a soft patch of one picture onto the tray, so a stroke stays where it was made. */
    const stroke = (cell, x, y, way) => {
      if (!pictures) return;
      const sequins = textures[cell] === 'sequins', r = sequins ? 17 : 21, size = 2 * r * fine, [left, top] = corner(cell);
      patch.width = patch.height = size;
      // The pictures have the tray's proportions, whatever their size.
      const image = pictures['asmr/' + way], scale = image.naturalWidth / W;
      p.drawImage(image, (x - r) * scale, (y - r) * scale, 2 * r * scale, 2 * r * scale, 0, 0, size, size);
      p.globalCompositeOperation = 'destination-in';
      const edge = p.createRadialGradient(size / 2, size / 2, 0, size / 2, size / 2, size / 2);
      edge.addColorStop(sequins ? 0.86 : 0.45, '#000'); edge.addColorStop(1, 'transparent');
      p.fillStyle = edge; p.fillRect(0, 0, size, size);
      c2.save();
      c2.beginPath(); c2.roundRect(left * fine, top * fine, wide * fine, high * fine, 14 * fine); c2.clip();
      c2.drawImage(patch, (x - r) * fine, (y - r) * fine);
      c2.restore();
    };
    /** A few strokes to start with show what a finger does. */
    const lay = () => {
      c2.drawImage(pictures['asmr/Smooth'], 0, 0, W * fine, H * fine);
      for (const [cell, x, y, dx, dy] of [[0, 34, 140, 74, -64], [2, 318, 82, 106, 50], [2, 330, 140, 74, 0], [5, 320, 246, 100, -58]]) {
        for (let i = 0; i <= 24; i++) stroke(cell, x + dx * i / 24, y + dy * i / 24 + 9 * Math.sin(i / 4), 'Stroked');
      }
    };

    const motion = toy(canvas, ['asmr/Smooth', 'asmr/Stroked'], {
      step(time) {
        if (wanderer) {
          left -= time;
          if (left <= 0) stopWandering();
          else {
            if (left < 61) setLoudness(loudnessAt(left));
            const at = wanderer.step(time), one = hands.get('wanderer');
            if (!at) letGo('wanderer'); else if (one) move(one, at, 2.5); else put('wanderer', at);
          }
        }
        for (const one of hands.values()) {
          one.sound?.speed(Math.min(1, one.pace));
          if (performance.now() - one.seen > 50) one.pace *= 0.72;
        }
        glows = glows.filter(glow => (glow.share -= time * 3) > 0);
        return hands.size > 0 || !!wanderer || glows.length > 0;
      },
      rest() { glows = []; },
      draw(c, found) {
        if (!pictures) { pictures = found; lay(); }
        c.drawImage(tray, 0, 0, W, H);
        for (const { at: [x, y], cell, share = 1 } of [...hands.values(), ...glows]) {
          if (cell < 0) continue;
          c.save();
          c.beginPath(); c.roundRect(...corner(cell), wide, high, 14); c.clip();
          c.globalAlpha = share;
          const press = c.createRadialGradient(x, y + 3, 0, x, y + 3, 17);
          press.addColorStop(0, 'rgba(0,0,0,.42)'); press.addColorStop(1, 'rgba(0,0,0,0)');
          c.fillStyle = press; c.fillRect(x - 20, y - 20, 40, 44);
          c.globalCompositeOperation = 'soft-light';
          const light = c.createRadialGradient(x, y, 12, x, y, 52);
          light.addColorStop(0, 'rgba(255,240,210,.9)'); light.addColorStop(1, 'rgba(255,240,210,0)');
          c.fillStyle = light; c.fillRect(x - 52, y - 52, 104, 104);
          c.restore();
        }
        if (picked >= 0) { c.lineWidth = 4; c.strokeStyle = '#fff6ea'; c.beginPath(); c.roundRect(...corner(picked), wide, high, 14); c.stroke(); }
      },
    });

    const label = () => free.setAttribute('aria-pressed', !!wanderer);
    const stopWandering = () => {
      if (!wanderer) return;
      wanderer = null;
      letGo('wanderer');
      if (!hands.size) motion.hold(false);
      stayAwake(false);
      label();
      settle();
    };
    free.onclick = () => {
      if (wanderer) return stopWandering();
      begin();
      setLoudness(1);
      wanderer = new Wanderer(); left = session;
      stayAwake(true);
      label();
      motion.hold(true);
    };

    // Two fingers can stroke at once, so this keeps track of each.
    canvas.addEventListener('pointerdown', event => {
      const at = spot(event, canvas, W, H);
      if (event.button || cellAt(at) < 0) return;
      try { canvas.setPointerCapture(event.pointerId); } catch { /* A made-up pointer can't be captured. */ }
      picked = -1;
      setLoudness(1);
      put(event.pointerId, at);
    });
    canvas.addEventListener('pointermove', event => { const one = hands.get(event.pointerId); if (one) move(one, spot(event, canvas, W, H)); });
    for (const name of ['pointerup', 'pointercancel']) canvas.addEventListener(name, event => {
      // An iPhone may allow sound only once the first touch ends.
      if (hands.has(event.pointerId)) audio();
      letGo(event.pointerId);
    });
    canvas.addEventListener('keydown', event => {
      const by = { ArrowRight: 1, ArrowLeft: -1, ArrowDown: 3, ArrowUp: -3 }[event.key];
      if (!by && event.key !== ' ') return;
      event.preventDefault();
      event.stopPropagation();
      if (by) picked = picked < 0 ? 0 : (picked + by + 6) % 6;
      else if (picked >= 0 && !event.repeat) {
        const [x, y] = corner(picked);
        letGo('key');
        put('key', [x + wide / 2, y + high / 2]);
        setTimeout(() => letGo('key'), 300);
      }
      motion.paint();
    });
    canvas.addEventListener('blur', () => { picked = -1; motion.paint(); });
    label();
    const hide = () => { clearTimeout(making); silence(); motion.hide(); };
    return {
      show() {
        motion.show();
        // The sounds are made a few at a time, so the card stays smooth.
        const make = () => { if (prepare()) making = setTimeout(make, 40); };
        clearTimeout(making);
        making = setTimeout(make, 400);
      },
      resize: motion.paint, hide, remove: hide,
    };
  },
};
