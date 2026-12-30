import { store } from '../ui.js';
import { play, soundOption } from '../fidget.js';
import digits from '../pidata.js';

export { digits };
/** Which decimal place a run of up to four digits first starts at, counted from 1. Every one turns up. */
export const placeOf = run => digits.indexOf(run) + 1;
/** Slices left of the pie. A fresh one is cut after every ten digits. */
export const slicesLeft = known => known && known % 10 === 0 ? 0 : 10 - known % 10;
/** A saved run, or a new one if it can't be read. */
export function readRun(saved) {
  const known = saved?.known;
  return Number.isInteger(known) && known >= 0 && known < digits.length ? { known, helped: saved.helped === true } : { known: 0, helped: false };
}

const at = (radius, turn) => { const angle = (turn - 90) * Math.PI / 180; return [75 + radius * Math.cos(angle), 75 + radius * Math.sin(angle)].map(value => value.toFixed(2)); };
const slice = i => {
  const crimps = [6, 18, 30].map(turn => { const [x, y] = at(61, i * 36 + turn); return `<circle cx="${x}" cy="${y}" r="6.600" fill="#e9b25f" stroke="#b9762c" stroke-width="1.500"/>`; }).join('');
  return `<g class="slice">${crimps}<path d="M75 75L${at(60, i * 36).join(' ')}A60 60 0 0 1 ${at(60, i * 36 + 36).join(' ')}Z" fill="url(#pi-crust)" stroke="#a9651f" stroke-width="1.500" stroke-linejoin="round"/><path d="M${at(33, i * 36 + 18).join(' ')}L${at(48, i * 36 + 18).join(' ')}" stroke="#7a1230" stroke-width="5" stroke-linecap="round"/></g>`;
};
const pie = `<svg class="pie" viewBox="0 0 150 150" role="img"><defs><radialGradient id="pi-crust"><stop stop-color="#f7cf86"/><stop offset=".75" stop-color="#eab35c"/><stop offset="1" stop-color="#d28f3a"/></radialGradient></defs><circle cx="75" cy="77" r="73" fill="#32000c" opacity=".35"/><circle cx="75" cy="75" r="72" fill="#eef1f2"/><circle cx="75" cy="75" r="59" fill="#d5dadd"/><circle cx="75" cy="75" r="55" fill="#e7ebed"/>${Array.from({ length: 10 }, (_, i) => slice(i)).join('')}<circle cx="75" cy="75" r="27" fill="#fff7e6" stroke="#a9651f" stroke-width="2"/><text x="75" text-anchor="middle" font-weight="700" fill="#7a1230"></text></svg>`;

export default {
  id: 'pi', name: 'Pi',
  html: `<div class="body"><div class="modes"><button type="button"><span>Recite</span></button><button type="button"><span>Find</span></button></div>
    <div class="places"><span></span><b></b><span></span></div>${pie}
    <div class="numbers">${[1, 2, 3, 4, 5, 6, 7, 8, 9, 0].map(digit => `<button type="button" class="key">${digit}</button>`).join('')}</div>
    <div class="row"><span class="status-line" aria-live="polite"></span><button type="button" class="key act"></button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), [recite, find] = card.querySelectorAll('.modes button'), [before, after] = card.querySelectorAll('.places span'), hit = $('.places b'), middle = $('.pie text'), slices = [...card.querySelectorAll('.slice')], keys = [...card.querySelectorAll('.numbers .key')];
    let { known, helped } = readRun(store.get('pi', null)), best = Math.max(0, Math.round(store.get('pi.best', 0)) || 0), finding = false, wrong = '', asked = '';
    const save = () => store.set('pi', { known, helped });
    const draw = () => {
      const place = finding && asked ? placeOf(asked) : 0, start = place - 1, left = finding ? 10 : slicesLeft(known), count = !finding && known ? String(known) : 'π';
      card.classList.toggle('finding', finding);
      card.classList.toggle('found', place > 0);
      card.classList.toggle('slipped', !finding && !!wrong);
      recite.setAttribute('aria-pressed', !finding);
      find.setAttribute('aria-pressed', finding);
      before.textContent = finding ? place ? start < 8 ? '3.' + digits.slice(0, start) : digits.slice(start - 8, start) : '3.' + digits.slice(0, 18) : ('3.' + digits.slice(0, known)).slice(wrong ? -18 : -19);
      hit.textContent = finding ? asked : wrong;
      after.textContent = place ? digits.slice(start + asked.length, start + asked.length + 8) : '';
      slices.forEach((node, i) => { node.style.opacity = i >= 10 - left ? 1 : 0; });
      middle.textContent = count;
      middle.setAttribute('y', count === 'π' ? 90 : count.length > 3 ? 82 : 84);
      middle.setAttribute('font-size', count === 'π' ? 46 : [28, 28, 28, 24, 20, 16][count.length]);
      $('.pie').setAttribute('aria-label', finding ? 'A whole pie' : `${left} of 10 slices left`);
      $('.status-line').textContent = finding ? place ? `Digit ${place.toLocaleString('en')}` : 'Birthday? 0704' : wrong ? `It was ${digits[known]}` : !known ? best ? `Your best is ${best}` : 'What’s next?' : helped ? `${known.toLocaleString('en')} hinted` : `${known.toLocaleString('en')} so far`;
      $('.act').textContent = finding ? 'Clear' : wrong ? 'Again' : 'Hint';
      keys.forEach(key => { key.disabled = !finding && !!wrong; });
    };
    const show = to => { finding = to; asked = ''; draw(); };
    recite.onclick = () => show(false);
    find.onclick = () => show(true);
    keys.forEach(key => {
      key.onclick = () => {
        const digit = key.textContent;
        if (finding) asked = (asked.length > 3 ? '' : asked) + digit;
        else if (digits[known] === digit) {
          known += 1;
          if (!helped && known > best) { best = known; store.set('pi.best', best); }
          save();
          play('bead');
        } else {
          wrong = digit;
          // The run is over at once, so opening the app again can't take the slip back.
          store.set('pi', { known: 0, helped: false });
          play('turn');
        }
        draw();
      };
    });
    const again = () => { known = 0; helped = false; wrong = ''; save(); draw(); };
    $('.act').onclick = () => {
      if (finding) { asked = ''; draw(); } else if (wrong) again();
      else { known += 1; helped = true; save(); draw(); }
    };
    draw();
    return { options: () => [['Start again', () => { finding = false; again(); app.close(); }], soundOption(app)] };
  },
};
