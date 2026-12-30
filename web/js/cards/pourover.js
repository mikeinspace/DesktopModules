import { icon, store, clamp } from '../ui.js';
import { ring, soundOption } from '../fidget.js';
import { screenLock } from '../sound.js';

export const most = 3, finish = 180;
/** Grams of coffee, then what the scale reads after each pour. The water is about 16 times the coffee. */
export function recipe(cups) {
  const dose = 15 * cups, all = 250 * cups;
  return { dose, bloom: dose * 3, middle: Math.round(all * 0.6 / 10) * 10, all };
}
const part = (time, from, to, low, high) => low + (high - low) * clamp((time - from) / (to - from), 0, 1);
/** What should be happening `time` seconds in. `step` changes at each instruction. */
export function brew(cups, time) {
  const { bloom, middle, all } = recipe(cups);
  const poured = time < 45 ? part(time, 0, 12, 0, bloom) : time < 80 ? part(time, 45, 70, bloom, middle) : part(time, 80, 105, middle, all);
  const through = time < 45 ? part(time, 15, 45, 0, bloom * 0.35) : time < 80 ? part(time, 45, 80, bloom * 0.35, middle * 0.7) : part(time, 80, 170, middle * 0.7, all * 0.94);
  const step = [12, 45, 70, 80, 105, finish].findIndex(end => time < end);
  return {
    poured, through, step: step < 0 ? 6 : step, pouring: [0, 2, 4].includes(step),
    say: [`Pour to ${bloom}\u00a0g and wet all the coffee`, 'Wait while it blooms. Next pour at 0:45', `Pour in circles to ${middle}\u00a0g`, 'Wait. Next pour at 1:20', `Last pour, to ${all}\u00a0g`, 'Let it drip through until 3:00', 'Done. Lift the cone and pour.'][step < 0 ? 6 : step],
  };
}
export const minutes = time => `${Math.floor(time / 60)}:${String(Math.floor(time % 60)).padStart(2, '0')}`;

const pot = 'M56 122h60l22 74q3 16-13 16H47q-16 0-13-16z';
export default {
  id: 'pourover', name: 'Pour Over',
  html: `<div class="body"><svg class="brewer" viewBox="0 0 172 222" role="img" aria-label="Coffee dripper"><defs><clipPath id="pour-cone"><path d="M22 34h128l-44 66H66z"/></clipPath><clipPath id="pour-pot"><path d="${pot}"/></clipPath></defs>
    <g clip-path="url(#pour-pot)"><path d="M20 120h132v96H20z" fill="#fff" opacity=".45"/><g class="level"><path d="M20 0h132v110H20z" fill="#5a2d14"/><path d="M20 0h132v4H20z" fill="#9a5a2c"/></g></g><path d="${pot}" fill="none" stroke="#fff" stroke-width="4"/><rect x="52" y="114" width="68" height="12" rx="5" fill="#14302a"/>
    <rect class="drip" x="84" y="100" width="4" height="40" fill="#5a2d14"/><g clip-path="url(#pour-cone)"><path d="M20 30h132v72H20z" fill="#fdf8ee"/><path d="M20 66h132v40H20z" fill="#4a2410"/><g class="slurry"><path d="M20 0h132v80H20z" fill="#7a451f"/><path d="M20 0h132v5H20z" fill="#d9a56a"/></g></g>
    <path d="M16 32h140M22 34l44 66h40l44-66" fill="none" stroke="#fff" stroke-width="8" stroke-linejoin="round" stroke-linecap="round"/><rect x="46" y="98" width="80" height="10" rx="5" fill="#fff"/><rect class="stream" x="82" width="8" height="70" rx="4" fill="#4aa8dc"/></svg>
    <div class="readout"><div class="row"><b></b><span></span></div><p aria-live="polite"></p></div><div class="cups"><button type="button" aria-label="Fewer cups">${icon.minus}</button><span></span><button type="button" aria-label="More cups">${icon.plus}</button></div><button type="button" class="key go">Start</button></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), [fewer, more] = card.querySelectorAll('.cups button'), awake = screenLock();
    let cups = clamp(Math.round(store.get('pourover', 1)) || 1, 1, most), start = null, tick, told = -1;
    const draw = () => {
      const { dose, all } = recipe(cups), time = start === null ? 0 : Math.min(finish, (Date.now() - start) / 1000), now = brew(cups, time), on = start !== null, held = on && now.step < 6 ? (now.poured - now.through) / all : 0;
      $('b').textContent = `${Math.round(on ? now.poured : all)} g`;
      $('.row span').textContent = minutes(time);
      const step = on ? now.step : -1, words = on ? now.say : `${dose} g of coffee, ground medium`;
      if ($('p').textContent !== words) $('p').textContent = words;
      $('.cups span').textContent = cups === 1 ? '1 cup' : `${cups} cups`;
      fewer.disabled = cups === 1;
      more.disabled = cups === most;
      $('.level').setAttribute('transform', `translate(0 ${(212 - (on ? now.through : 0) / all * 76).toFixed(1)})`);
      $('.slurry').setAttribute('transform', `translate(0 ${(64 - held * 75).toFixed(1)})`);
      $('.slurry').style.opacity = held > 0.03 ? 1 : 0;
      $('.stream').style.opacity = on && now.pouring ? 1 : 0;
      $('.drip').style.opacity = on && time > 15 && time < 172 ? 1 : 0;
      $('.go').textContent = !on ? 'Start' : now.step === 6 ? 'Again' : 'Stop';
      if (on && step !== told && step > 0 && store.get('games.sound', true)) ring(step === 6 ? 'beeps' : 'peg');
      told = step;
      if (on && now.step === 6 && tick) { clearInterval(tick); tick = null; awake(false); }
    };
    const stop = () => { clearInterval(tick); tick = null; start = null; awake(false); draw(); };
    const set = by => () => { cups = clamp(cups + by, 1, most); store.set('pourover', cups); stop(); };
    fewer.onclick = set(-1);
    more.onclick = set(1);
    $('.go').onclick = () => {
      if (tick) { stop(); return; }
      start = Date.now();
      told = -1;
      tick = setInterval(draw, 100);
      awake(true);
      draw();
    };
    draw();
    // The coffee doesn't wait, so it keeps time on other pages. Coming back to the app takes the screen lock again.
    return { show() { if (tick) awake(true); draw(); }, remove() { clearInterval(tick); awake(false); }, options: () => [soundOption(app)] };
  },
};
