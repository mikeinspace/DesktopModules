import { clamp, stillness, store } from '../ui.js';
import { asks, screenTurn } from './compass.js';

const radians = Math.PI / 180;
const angle = part => Math.asin(clamp(part, -1, 1)) / radians;

/**
 * How far the right side and the far side are raised, in degrees, as the screen is seen now.
 * Null when this phone can't say. A phone lying flat gives 0 and 0, and one standing up gives 90 for its far side.
 */
export function tiltFrom({ beta, gamma }, turn = 0) {
  if (!Number.isFinite(beta) || !Number.isFinite(gamma)) return null;
  // Which way is up, along the phone's own right and top edges, then along the screen's.
  const x = -Math.cos(beta * radians) * Math.sin(gamma * radians), y = Math.sin(beta * radians);
  const cos = Math.cos(turn * radians), sin = Math.sin(turn * radians);
  return [angle(x * cos - y * sin), angle(x * sin + y * cos)];
}
export const degrees = value => `${Math.abs(value).toFixed(1)}°`;
/** A sensor wavers by a tenth of a degree or so, and a phone standing on its edge has only one way to be level. */
export const isLevel = ([side, far]) => Math.abs(side) < 0.25 && (Math.abs(far) < 0.25 || Math.abs(far) > 60);

/** An air bubble in its tube. It runs to the high side, swings past and settles, stretching as it runs and quivering as it stops. */
export class Bubble {
  constructor(reach) { this.reach = reach; this.rest(0); }
  /** Where a tilt sends it. Five degrees takes it to the end of the tube. */
  goal(tilt) { return clamp(tilt / 5, -1, 1) * this.reach; }
  /** Moves toward its goal, and reports whether it is still moving. */
  step(tilt, time) {
    const goal = this.goal(tilt), end = this.reach + 0.1;
    for (let left = time; left > 0; left -= 0.004) {
      const slice = Math.min(left, 0.004);
      this.speed += (24 * (goal - this.at) - 3.7 * this.speed) * slice;
      this.at += this.speed * slice;
      if (Math.abs(this.at) > end) {
        // It bumps the end of the tube and squashes a little.
        this.at = Math.sign(this.at) * end;
        if (this.at * this.speed > 0) { this.quiver -= Math.abs(this.speed) * 0.24; this.speed *= -0.3; }
      }
      this.quiver += (260 * (Math.min(0.2, Math.abs(this.speed) / 55) - this.stretch) - 7 * this.quiver) * slice;
      this.stretch = clamp(this.stretch + this.quiver * slice, -0.16, 0.24);
    }
    if (Math.abs(goal - this.at) > 0.004 || Math.abs(this.speed) > 0.03 || Math.abs(this.stretch) > 0.003 || Math.abs(this.quiver) > 0.03) return true;
    this.rest(tilt);
    return false;
  }
  rest(tilt) { this.at = this.goal(tilt); this.speed = this.stretch = this.quiver = 0; }
}

export const isZero = value => Array.isArray(value) && value.length === 2 && value.every(part => Number.isFinite(part) && Math.abs(part) <= 90);
/** An iPhone's yes lasts until the app is closed. */
let allowed = false;
const lines = (across, spots) => spots.map(([spot, width]) => [-spot, spot].map(at => `<path d="${across ? `M${170 + at} 87v46` : `M368 ${160 + at}h46`}" stroke-width="${width}"/>`).join('')).join('');
const etched = lines(true, [[47, 2.4], [65, 1.5]]) + lines(false, [[30, 2.4], [43, 1.5]]);
const reading = (name, words) => `<div class="level-${name}"><b>– –</b><span>${words}</span></div>`;

export default {
  id: 'level', name: 'Level',
  html: `<div class="body"><div class="level-tubes" role="img"><img class="level-across" src="extras/level/Bubble.webp" alt="" draggable="false"><img class="level-along" src="extras/level/BubbleUp.webp" alt="" draggable="false"><svg viewBox="0 0 448 280" fill="none" aria-hidden="true"><g stroke="#1c2c04" opacity=".22" transform="translate(2.5 0)">${etched}</g><g stroke="#141c06" opacity=".85">${etched}</g></svg></div>${reading('side', 'Side to side')}${reading('far', 'Front to back')}<button type="button" class="key"></button><p class="level-note" role="status"></p></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    const across = $('.level-across'), along = $('.level-along'), key = $('.key'), note = $('.level-note');
    const bubbles = [new Bubble(4.1), new Bubble(2.2)];
    // Off until it is turned on, then waiting for a first reading, then on. Most computers have no sensor.
    let state = 'off', tilt = [0, 0], shownTilt = [0, 0], zero = store.get('level.zero', null);
    let shown = false, listening = false, frame = 0, last = 0, patience;
    if (!isZero(zero)) zero = null;
    const from = value => value.map((part, i) => part - (zero?.[i] ?? 0));
    const place = () => {
      const [a, b] = bubbles;
      across.style.transform = `translateX(${a.at.toFixed(3)}rem) scale(${(1 + a.stretch).toFixed(4)},${(1 - a.stretch * 0.35).toFixed(4)})`;
      along.style.transform = `translateY(${(-b.at).toFixed(3)}rem) scale(${(1 - b.stretch * 0.35).toFixed(4)},${(1 + b.stretch).toFixed(4)})`;
    };
    const put = (node, words) => { if (node.textContent !== words) node.textContent = words; };
    const say = () => {
      const on = state === 'on', now = from(shownTilt), level = on && isLevel(now);
      card.dataset.state = state;
      ['.level-side', '.level-far'].forEach((name, i) => {
        put($(`${name} b`), on ? degrees(now[i]) : '– –');
        $(name).classList.toggle('level-true', on && Math.abs(now[i]) < 0.25);
      });
      put(note, { off: 'Follows your phone', wait: 'Finding level…', refused: 'Reopen the app to ask again', none: 'No tilt sensor on this device' }[state] ?? (level ? 'Level' : ''));
      note.classList.toggle('level-true', level);
      put(key, !on ? 'Turn on' : zero ? 'Clear zero' : 'Set zero');
      key.disabled = state === 'wait' || state === 'none';
      $('.level-tubes').setAttribute('aria-label', on ? `${degrees(now[0])} side to side, ${degrees(now[1])} front to back` : 'A machinist’s level');
    };
    const settle = now => {
      const time = Math.min(0.05, Math.max(0, (now - last) / 1000)), goal = from(tilt);
      last = now;
      let moving = false;
      // The numbers ease along too, so a hand's tremble doesn't make them flicker.
      shownTilt = shownTilt.map((part, i) => {
        const gap = tilt[i] - part;
        if (Math.abs(gap) < 0.02) return tilt[i];
        moving = true;
        return part + gap * Math.min(1, 9 * time);
      });
      bubbles.forEach((bubble, i) => { if (bubble.step(goal[i], time)) moving = true; });
      place();
      say();
      frame = moving ? requestAnimationFrame(settle) : 0;
    };
    const move = () => {
      if (stillness()) {
        shownTilt = tilt;
        bubbles.forEach((bubble, i) => bubble.rest(from(tilt)[i]));
        place();
        say();
      } else if (!frame) { last = performance.now(); frame = requestAnimationFrame(settle); }
    };
    const feel = event => {
      const now = tiltFrom(event, screenTurn());
      if (!now) return;
      if (state === 'on' && now.every((part, i) => Math.abs(part - tilt[i]) < 0.05)) return;
      clearTimeout(patience);
      if (state !== 'on') shownTilt = now;
      [state, tilt] = ['on', now];
      move();
    };
    const listen = () => {
      if (listening || !shown) return;
      listening = true;
      if (state !== 'on') { state = 'wait'; say(); }
      addEventListener('deviceorientation', feel);
      clearTimeout(patience);
      patience = setTimeout(() => { if (state === 'wait') { state = 'none'; say(); } }, 3000);
    };
    const rest = () => {
      listening = false;
      clearTimeout(patience);
      cancelAnimationFrame(frame);
      frame = 0;
      removeEventListener('deviceorientation', feel);
    };
    /** An iPhone asks its question only after a touch. Other phones have no question. */
    const start = async () => {
      if (asks()) {
        try { allowed = await DeviceOrientationEvent.requestPermission() === 'granted'; } catch { allowed = false; }
        if (!allowed) { state = 'refused'; say(); return; }
      }
      listen();
    };
    key.onclick = () => {
      if (state !== 'on') { start(); return; }
      zero = zero ? null : tilt.map(part => Math.round(part * 100) / 100);
      if (zero) store.set('level.zero', zero); else store.remove('level.zero');
      move();
    };
    place();
    say();
    return {
      show() { shown = true; if (allowed || !asks()) listen(); },
      hide() { shown = false; rest(); },
      remove: rest,
    };
  },
};
