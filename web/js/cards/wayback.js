import { stillness, store } from '../ui.js';
import { declination } from '../north.js';
import { asks, between, headingFrom, Rose, screenTurn, windFor, wrap } from './compass.js';

const radians = Math.PI / 180;
/** Meters between two places, along the ground. */
export function metersBetween(from, to) {
  const up = (to.latitude - from.latitude) * radians, over = (to.longitude - from.longitude) * radians;
  const part = Math.sin(up / 2) ** 2 + Math.cos(from.latitude * radians) * Math.cos(to.latitude * radians) * Math.sin(over / 2) ** 2;
  return 2 * 6_371_000 * Math.asin(Math.min(1, Math.sqrt(part)));
}
/** The way from one place to another, clockwise from true north. */
export function bearing(from, to) {
  const over = (to.longitude - from.longitude) * radians, a = from.latitude * radians, b = to.latitude * radians;
  return wrap(Math.atan2(Math.sin(over) * Math.cos(b), Math.cos(a) * Math.sin(b) - Math.sin(a) * Math.cos(b) * Math.cos(over)) / radians);
}
export const farWords = meters => meters < 995 ? `${meters < 100 ? Math.round(meters) : Math.round(meters / 5) * 5} m` : meters < 99_500 ? `${(meters / 1000).toFixed(meters < 9950 ? 1 : 0)} km` : `${Math.round(meters / 1000).toLocaleString('en-CA')} km`;
/** Which way to go, by how far the spot is from straight ahead. */
export function wayWords(turn) {
  const size = Math.abs(turn), side = turn > 0 ? 'right' : 'left';
  return size < 12 ? 'Straight ahead' : size < 60 ? `Ahead, to the ${side}` : size < 125 ? `To your ${side}` : size < 165 ? `Behind, to the ${side}` : 'Behind you';
}
/** A phone is rarely sure of its place to better than a few meters, so being back is a small circle and not a point. */
export const isBack = (meters, accuracy) => meters <= Math.min(25, Math.max(8, accuracy));
export function savedWords(at, now = new Date()) {
  const then = new Date(at), time = then.toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
  return then.toDateString() === now.toDateString() ? `Saved ${time}` : now - then < 6 * 86_400_000 ? `Saved ${then.toLocaleDateString([], { weekday: 'short' })} ${time}` : `Saved ${then.toLocaleDateString([], { month: 'short', day: 'numeric' })}`;
}
export const isSpot = value => !!value && ['latitude', 'longitude', 'at'].every(key => Number.isFinite(value[key])) && Math.abs(value.latitude) <= 90 && Math.abs(value.longitude) <= 180;

const marks = Array.from({ length: 36 }, (_, i) => `<path d="M308 ${i % 3 ? 55 : 61}V48" stroke-width="${i % 3 ? 1.4 : 3}" transform="rotate(${i * 10} 308 143)"/>`).join('');
const problems = { 1: 'Allow location for this app', 2: 'No signal here. Try outside', 3: 'No signal here. Try outside' };
/** An iPhone's yes to the compass lasts until the app is closed. */
let allowed = false;

export default {
  id: 'wayback', name: 'Way Back',
  html: `<div class="body"><svg class="wayback-dial" viewBox="0 0 448 280" aria-hidden="true"><g fill="none" stroke="#3b2a1a">${marks}<circle cx="308" cy="143" r="58" stroke-opacity=".35" stroke-width="1.2"/></g><path d="M308 51l9 15h-18z" fill="#3b2a1a"/><g font-family="Georgia,serif" font-weight="700" font-size="15" letter-spacing="1.5" fill="#3b2a1a" text-anchor="middle"><text x="308" y="82">AHEAD</text><text x="308" y="217">BEHIND</text></g></svg><img class="wayback-arrow wayback-shadow" src="extras/wayback/Arrow.webp" alt="" draggable="false"><img class="wayback-arrow" src="extras/wayback/Arrow.webp" alt="" draggable="false"><img class="wayback-glass" src="extras/compass/Shine.webp" alt="" draggable="false">
    <b class="wayback-far"></b><span class="wayback-way" role="status"></span><span class="wayback-when"></span><button type="button" class="key"></button></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const arrows = card.querySelectorAll('.wayback-arrow'), key = $('.key');
    let spot = store.get('wayback.spot', null);
    if (!isSpot(spot)) spot = null;
    // Following needs a tap each time the app opens, because an iPhone asks about its compass only after one.
    let following = false, saving = false, shown = false, watch = null, timer, problem = '';
    let here = null, heading = null, course = null, offset = 0, frame = 0, last = 0;
    const rose = new Rose(0);
    const put = (node, words) => { if (node.textContent !== words) node.textContent = words; };
    const far = () => metersBetween(here, spot);
    /** The arrow's angle from straight up. With no compass it uses the way the phone is moving, and then north as up. */
    const facing = () => heading !== null ? wrap(heading + offset) : course;
    const aim = () => !spot || !here || isBack(far(), here.accuracy) ? 0 : wrap(bearing(here, spot) - (facing() ?? 0));
    const place = () => { arrows.forEach((arrow, i) => { arrow.style.transform = `${i ? '' : 'translate(.2rem,.3rem) '}rotate(${rose.angle.toFixed(2)}deg)`; }); };
    const swing = now => {
      const moving = rose.step(aim(), Math.min(0.05, Math.max(0, (now - last) / 1000)));
      last = now;
      place();
      frame = moving ? requestAnimationFrame(swing) : 0;
    };
    const say = () => {
      const back = spot && here && isBack(far(), here.accuracy), live = following && here;
      card.dataset.state = saving ? 'saving' : live && spot ? 'on' : 'off';
      put($('.wayback-far'), !spot || saving ? '' : !live ? '– –' : back ? 'Here' : farWords(far()));
      put($('.wayback-way'), problem || (saving ? 'Finding where you are…' : !spot ? 'Save where you are, then follow the arrow back' : !following ? 'Tap to find your way' : !live ? 'Finding you…' : back ? 'This is your spot'
        : facing() === null ? `Go ${windFor(bearing(here, spot)).toLowerCase()}` : wayWords(between(0, aim()))));
      put($('.wayback-when'), saving || !spot ? '' : live && here.accuracy > 50 ? `Within ${farWords(here.accuracy)}` : savedWords(spot.at));
      put(key, saving ? 'Cancel' : !spot ? 'Save this spot' : following ? 'Clear spot' : 'Show the way');
      if (stillness()) { rose.rest(aim()); place(); } else if (!frame) { last = performance.now(); frame = requestAnimationFrame(swing); }
    };
    const feel = event => {
      const now = headingFrom(event, screenTurn());
      // A phone lying still wavers by a fraction of a degree.
      if (now === null || heading !== null && Math.abs(between(heading, now)) < 0.4) return;
      heading = now;
      if (spot && here) say();
    };
    const keepSpot = () => {
      clearTimeout(timer);
      spot = { latitude: here.latitude, longitude: here.longitude, at: Date.now() };
      saving = false;
      if (!store.set('wayback.spot', spot)) app.toast('There’s no room to save the spot, so it will be lost when the app closes');
      else if (here.accuracy > 30) app.toast(`Saved to within ${farWords(here.accuracy)}. Outside, it can be closer.`);
      say();
    };
    const found = ({ coords }) => {
      const first = !here;
      problem = '';
      here = { latitude: coords.latitude, longitude: coords.longitude, accuracy: coords.accuracy };
      if (first) offset = declination(here.latitude, here.longitude);
      // A phone that is hardly moving gives no useful course.
      if (Number.isFinite(coords.heading) && coords.speed > 0.7) course = coords.heading;
      if (saving && here.accuracy <= 10) keepSpot(); else say();
    };
    const lost = ({ code }) => {
      // A lost signal often comes back, so the watch goes on and the last place stays up. A refusal is final.
      if (code !== 1 && here) return;
      problem = problems[code] ?? problems[2];
      if (code === 1) { clearTimeout(timer); saving = following = false; rest(); }
      say();
    };
    const listen = () => {
      if (!shown || watch !== null) return;
      if (!navigator.geolocation) { lost({ code: 2 }); return; }
      for (const name of ['deviceorientation', 'deviceorientationabsolute']) addEventListener(name, feel);
      watch = navigator.geolocation.watchPosition(found, lost, { enableHighAccuracy: true, maximumAge: 0, timeout: 20_000 });
    };
    function rest() {
      for (const name of ['deviceorientation', 'deviceorientationabsolute']) removeEventListener(name, feel);
      if (watch !== null) navigator.geolocation.clearWatch(watch);
      watch = null;
      // The next place must be a fresh one, because the phone may have moved.
      here = heading = course = null;
    }
    /** Both questions must come from the same touch, so the compass's isn't waited for. */
    const start = () => {
      problem = '';
      if (asks() && !allowed) DeviceOrientationEvent.requestPermission().then(answer => { allowed = answer === 'granted'; }, () => {});
      following = true;
      listen();
    };
    const cancel = () => { clearTimeout(timer); saving = following = false; rest(); };
    key.onclick = () => {
      if (saving) cancel();
      else if (!spot) {
        saving = true;
        start();
        // The first place is often rough, so wait a little for a good one and then take the best there is.
        clearTimeout(timer);
        const settle = () => { if (here) keepSpot(); else timer = setTimeout(settle, 1000); };
        if (saving) timer = setTimeout(settle, 8000);
      } else if (!following) start();
      else {
        const old = spot;
        cancel();
        spot = null;
        store.remove('wayback.spot');
        app.toast('Spot cleared', 'Undo', () => { if (!spot && !saving) { spot = old; store.set('wayback.spot', spot); say(); } });
      }
      say();
    };
    place();
    say();
    return {
      show() { shown = true; if (following) listen(); },
      hide() { shown = false; if (saving) cancel(); rest(); cancelAnimationFrame(frame); frame = 0; say(); },
      remove() { shown = false; cancel(); cancelAnimationFrame(frame); },
    };
  },
};
