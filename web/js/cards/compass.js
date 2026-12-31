import { stillness, store } from '../ui.js';

const winds = ['North', 'Northeast', 'East', 'Southeast', 'South', 'Southwest', 'West', 'Northwest'];
export const wrap = angle => (angle % 360 + 360) % 360;
/** The shorter way round from one angle to another, from -180 up to 180. */
export const between = (from, to) => { const turn = wrap(to - from); return turn > 180 ? turn - 360 : turn; };
export const windFor = heading => winds[Math.round(wrap(heading) / 45) % 8];

/**
 * Where the top of the screen points, clockwise from magnetic north, or null when this phone can't say.
 * An iPhone gives a heading itself. Others count the other way, and only an absolute reading starts from north.
 */
export function headingFrom({ webkitCompassHeading, alpha, absolute }, screenTurn = 0) {
  if (Number.isFinite(webkitCompassHeading)) return webkitCompassHeading < 0 ? null : wrap(webkitCompassHeading + screenTurn);
  return absolute && Number.isFinite(alpha) ? wrap(screenTurn - alpha) : null;
}
export function courseWords(heading, course) {
  const turn = between(Math.round(heading), course);
  return Math.abs(turn) < 3 ? 'On course' : `${Math.abs(turn)}° to the ${turn > 0 ? 'right' : 'left'}`;
}

/** The floating card. It lags behind the phone, swings a little past and settles, as it would in its oil. */
export class Rose {
  constructor(angle = 0) { this.angle = angle; this.speed = 0; }
  /** Moves toward an angle, and reports whether it is still moving. */
  step(target, time) {
    for (let left = time; left > 0; left -= 0.004) {
      const slice = Math.min(left, 0.004);
      this.speed += (20 * between(this.angle, target) - 4.2 * this.speed) * slice;
      this.angle += this.speed * slice;
    }
    if (Math.abs(between(this.angle, target)) > 0.05 || Math.abs(this.speed) > 0.3) return true;
    this.rest(target);
    return false;
  }
  rest(target) { this.angle = wrap(target); this.speed = 0; }
}

const readable = value => Number.isInteger(value) && value >= 0 && value < 360 ? value : null;
export const screenTurn = () => screen.orientation?.angle ?? wrap(window.orientation ?? 0);
export const asks = () => typeof window.DeviceOrientationEvent?.requestPermission === 'function';
/** An iPhone's yes lasts until the app is closed. */
let allowed = false;
const picture = name => `<img class="compass-${name}" src="extras/compass/${name[0].toUpperCase() + name.slice(1)}.webp" alt="" draggable="false">`;

export default {
  id: 'compass', name: 'Compass',
  html: `<div class="body"><div class="compass-bowl" role="img">${['rose', 'rim', 'cap', 'shine'].map(picture).join('')}<svg class="compass-mark" viewBox="0 0 24 20" aria-hidden="true"><path d="M12 18L2.500 2.500h19z" fill="#c3271f" stroke="#fff3e0" stroke-width="1.800" stroke-linejoin="round"/></svg></div><b class="compass-degrees"></b><b class="compass-wind"></b><span class="compass-note"></span><button type="button" class="key"></button></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    const turning = $('.compass-rose'), mark = $('.compass-mark'), key = $('.key');
    const rose = new Rose(232);
    // Off until it is turned on, then waiting for a first reading, then on. Some phones and most computers have none.
    let state = 'off', heading = 0, unsure = false, course = readable(store.get('compass.course', null));
    let shown = false, listening = false, frame = 0, last = 0, patience;
    const place = () => { turning.style.transform = `rotate(${rose.angle.toFixed(2)}deg)`; };
    const say = () => {
      const on = state === 'on', degrees = Math.round(heading) % 360;
      card.dataset.state = state;
      $('.compass-degrees').textContent = on ? `${degrees}°` : '– –';
      $('.compass-wind').textContent = on ? windFor(degrees) : '';
      $('.compass-note').textContent = { off: 'Uses your phone’s compass', wait: 'Looking for north…', refused: 'Reopen the app to ask again', none: 'No compass on this device' }[state]
        ?? (unsure ? 'Wave it in a figure 8' : course === null ? 'Magnetic north' : courseWords(degrees, course));
      key.textContent = !on ? 'Turn on' : course === null ? 'Set course' : 'Clear course';
      key.disabled = state === 'wait' || state === 'none';
      mark.style.opacity = on && course !== null ? 1 : 0;
      if (course !== null) mark.style.transform = `rotate(${between(heading, course).toFixed(1)}deg) translateY(-5.3rem)`;
      $('.compass-bowl').setAttribute('aria-label', on ? `Heading ${degrees} degrees, ${windFor(degrees).toLowerCase()}` : 'A ship’s compass');
    };
    const swing = now => {
      const moving = rose.step(-heading, Math.min(0.05, Math.max(0, (now - last) / 1000)));
      last = now;
      place();
      frame = moving ? requestAnimationFrame(swing) : 0;
    };
    const turn = () => {
      if (stillness()) { rose.rest(-heading); place(); return; }
      if (!frame) { last = performance.now(); frame = requestAnimationFrame(swing); }
    };
    const feel = event => {
      const now = headingFrom(event, screenTurn());
      if (now === null) return;
      const doubtful = event.webkitCompassAccuracy < 0;
      // A phone lying still wavers by a fraction of a degree.
      if (state === 'on' && doubtful === unsure && Math.abs(between(heading, now)) < 0.4) return;
      clearTimeout(patience);
      [state, heading, unsure] = ['on', now, doubtful];
      say();
      turn();
    };
    const listen = () => {
      if (listening || !shown) return;
      listening = true;
      if (state !== 'on') { state = 'wait'; say(); }
      for (const name of ['deviceorientation', 'deviceorientationabsolute']) addEventListener(name, feel);
      clearTimeout(patience);
      patience = setTimeout(() => { if (state === 'wait') { state = 'none'; say(); } }, 3000);
    };
    const rest = () => {
      listening = false;
      clearTimeout(patience);
      cancelAnimationFrame(frame);
      frame = 0;
      for (const name of ['deviceorientation', 'deviceorientationabsolute']) removeEventListener(name, feel);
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
      course = course === null ? Math.round(heading) % 360 : null;
      if (course === null) store.remove('compass.course'); else store.set('compass.course', course);
      say();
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
