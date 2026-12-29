import { store } from '../ui.js';

/** Each number is one bent wire, in a space 36 wide and 60 high. */
export const wires = ['M18 3C6 3 4 16 4 30S6 57 18 57 32 44 32 30 30 3 18 3Z', 'M10 14L20 4V57', 'M5 15C5 7 11 3 18 3S31 8 31 16C31 30 8 40 5 57H32', 'M6 4H30L16 24C26 23 32 31 32 40C32 51 25 57 17 57S5 52 4 46', 'M25 57V3L4 41H33', 'M29 4H9L7 27C10 24 14 22 18 22C27 22 32 29 32 39S26 57 17 57 5 53 4 47', 'M26 3C14 10 4 24 4 40C4 51 10 57 18 57S32 50 32 40 26 23 18 23 5 31 4 38', 'M4 4H32L14 57', 'M18 3C10 3 6 9 6 15S11 27 18 28 32 35 32 43 26 57 18 57 4 51 4 43 11 29 18 28 30 21 30 15 26 3 18 3Z', 'M10 57C22 50 32 36 32 20C32 9 26 3 18 3S4 10 4 20 10 37 18 37 31 29 32 22'];

/** What the six tubes show. */
export function tubes(now, date, whole) {
  const hour = now.getHours();
  const parts = date ? [now.getMonth() + 1, now.getDate(), now.getFullYear() % 100] : [whole ? hour : hour % 12 || 12, now.getMinutes(), now.getSeconds()];
  return parts.map(part => String(part).padStart(2, '0')).join('');
}
const place = i => 8 + i * 62 + Math.floor(i / 2) * 16;
const tube = i => `<g transform="translate(${place(i)} 0)"><path d="M0 29a29 29 0 0 1 58 0V127q0 7-7 7H7q-7 0-7-7z" fill="url(#nx-glow)" stroke="#ffdcbe" stroke-opacity=".28" stroke-width="2"/><path d="M29 0v7" stroke="#d9c7b5" stroke-width="5" stroke-linecap="round" opacity=".5"/><path d="M14 114h30M18 114v12M29 114v12M40 114v12" stroke="#b9a390" stroke-width="2" opacity=".6"/><g transform="translate(9 34) scale(1.11)" fill="none" stroke-linecap="round" stroke-linejoin="round"><path d="${wires[8]}${wires[3]}${wires[4]}" stroke="#d6a88a" stroke-width="1.4" opacity=".24"/><path class="wire" stroke="#ff5a10" stroke-width="13" opacity=".17"/><path class="wire" stroke="#ff6d1c" stroke-width="7" opacity=".5"/><path class="wire" stroke="#ffd09a" stroke-width="3"/></g><path d="M7 32Q8 12 20 7M7 40V104" fill="none" stroke="#fff0e1" stroke-width="4" stroke-linecap="round" opacity=".28"/></g>`;
const dots = [1, 3].map(i => `<g class="dots" transform="translate(${place(i) + 68} 0)"><circle cy="60" r="8" fill="#ff6418" opacity=".35"/><circle cy="60" r="4.500" fill="#ffb068"/><g class="lower"><circle cy="96" r="8" fill="#ff6418" opacity=".35"/><circle cy="96" r="4.500" fill="#ffb068"/></g></g>`).join('');

export default {
  id: 'nixie', name: 'Nixie Clock',
  html: `<div class="body"><svg class="tubes" viewBox="0 0 412 148" role="img"><defs><radialGradient id="nx-glow" cx=".5" cy=".52" r=".62"><stop offset="0" stop-color="#ff701c" stop-opacity=".36"/><stop offset=".62" stop-color="#3c1406" stop-opacity=".6"/><stop offset="1" stop-color="#0c0503" stop-opacity=".85"/></radialGradient><linearGradient id="nx-brass" x2="0" y2="1"><stop stop-color="#f6dd94"/><stop offset=".45" stop-color="#c5963a"/><stop offset="1" stop-color="#8a611a"/></linearGradient></defs><rect y="122" width="412" height="26" rx="7" fill="url(#nx-brass)"/>${[0, 1, 2, 3, 4, 5].map(tube).join('')}${dots}</svg>
    <div class="two low"><button type="button" class="key">Time</button><button type="button" class="key">Date</button><button type="button" class="key"></button></div></div>`,
  run(card) {
    const picture = card.querySelector('.tubes'), sets = [...picture.querySelectorAll('svg > g:not(.dots)')], [time, date, hours] = card.querySelectorAll('.key');
    let dated = store.get('nixie.date', false) === true, whole = store.get('nixie.whole', false) === true, shown = '', timer;
    const draw = () => {
      const digits = tubes(new Date(), dated, whole);
      if (digits !== shown) {
        [...digits].forEach((digit, i) => { if (digit !== shown[i]) sets[i].querySelectorAll('.wire').forEach(wire => wire.setAttribute('d', wires[digit])); });
        shown = digits;
        // Seconds stay out of the spoken label, which would never stop changing.
        const label = dated ? `Date ${digits.slice(0, 2)}/${digits.slice(2, 4)}/${digits.slice(4)}` : `Time ${digits.slice(0, 2)}:${digits.slice(2, 4)}`;
        if (picture.getAttribute('aria-label') !== label) picture.setAttribute('aria-label', label);
      }
      picture.classList.toggle('dated', dated);
      time.setAttribute('aria-pressed', !dated);
      date.setAttribute('aria-pressed', dated);
      hours.textContent = whole ? '24 hour' : '12 hour';
    };
    const set = (to, all) => { dated = to; whole = all; store.set('nixie.date', dated); store.set('nixie.whole', whole); draw(); };
    time.onclick = () => set(false, whole);
    date.onclick = () => set(true, whole);
    hours.onclick = () => set(false, !whole);
    /** Turns over as each second does. */
    const run = () => { draw(); timer = setTimeout(run, 1005 - Date.now() % 1000); };
    const stop = () => clearTimeout(timer);
    draw();
    return { show() { stop(); run(); }, hide: stop, remove: stop };
  },
};
