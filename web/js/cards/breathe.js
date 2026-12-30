import { stillness, store } from '../ui.js';
import { screenLock } from '../sound.js';

/** Each is a name, how it is read aloud, and the seconds to breathe in, hold, breathe out and hold. */
export const ways = [['Box', 'Box breathing, four of each', [4, 4, 4, 4]], ['4-7-8', 'In for 4, hold for 7, out for 8', [4, 7, 8, 0]], ['Even', 'Five in, five out', [5, 0, 5, 0]]];
/** The part of a breath after `seconds`, and how far into it that is. */
export function breath(way, seconds) {
  const lengths = ways[way][2], whole = lengths.reduce((sum, length) => sum + length);
  let left = seconds % whole;
  for (let part = 0; part < 4; part++) { if (left < lengths[part]) return { part, into: left, length: lengths[part], breaths: Math.floor(seconds / whole) }; left -= lengths[part]; }
}
const words = ['Breathe in', 'Hold', 'Breathe out', 'Hold'];

export default {
  id: 'breathe', name: 'Breathe',
  html: `<div class="body"><svg class="bloom" viewBox="-108 -108 216 216" aria-hidden="true">${Array.from({ length: 8 }, (_, i) => `<g class="petal"><circle r="50" fill="${i % 2 ? '#8fd0ff' : '#7ff0d8'}" opacity=".34"/></g>`).join('')}<circle r="104" fill="none" stroke="#e6fbf6" stroke-width="3" opacity=".22"/><circle class="arc" r="104" fill="none" stroke="#ffd9a0" stroke-width="5" stroke-linecap="round" pathLength="100" stroke-dasharray="0 200" transform="rotate(-90)"/></svg>
    <div class="pace"><b aria-live="polite"></b><strong></strong></div><div class="two">${ways.map(([name, label]) => `<button type="button" class="key" aria-label="${label}">${name}</button>`).join('')}</div><button type="button" class="key go">Start</button></div>`,
  run(card) {
    const $ = q => card.querySelector(q), petals = [...card.querySelectorAll('.petal')], keys = [...card.querySelectorAll('.two .key')], awake = screenLock();
    let way = Math.max(0, ways.findIndex(([name]) => name === store.get('breathe', 'Box'))), start = null, tick, last = '';
    const open = (size, seconds) => petals.forEach((petal, i) => {
      petal.style.transition = `transform ${seconds}s ${seconds > 1 ? 'ease-in-out' : 'ease-out'}`;
      petal.style.transform = `rotate(${i * 45 + size * 40}deg) translate(${size * 50}px) scale(${0.35 + size * 0.65})`;
    });
    const draw = () => {
      const on = start !== null, lengths = ways[way][2];
      keys.forEach((key, i) => key.setAttribute('aria-pressed', i === way));
      $('.go').textContent = on ? 'Stop' : 'Start';
      if (!on) {
        $('b').textContent = 'Ready?';
        $('strong').textContent = lengths.filter(Boolean).join(' ');
        $('.arc').setAttribute('stroke-dasharray', '0 200');
        open(stillness() ? 0.8 : 0.62, 0.6);
        last = '';
        return;
      }
      const { part, into, length, breaths } = breath(way, (performance.now() - start) / 1000), now = `${breaths}.${part}`;
      if (now !== last) {
        last = now;
        $('b').textContent = words[part];
        // Holding still leaves the flower as it is.
        if (!stillness() && part % 2 === 0) open(part ? 0.3 : 1, length);
      }
      $('strong').textContent = Math.ceil(length - into);
      $('.arc').setAttribute('stroke-dasharray', `${(Math.min(length, Math.floor(into) + 1) / length * 100).toFixed(1)} 200`);
    };
    const stop = () => { clearInterval(tick); tick = null; start = null; awake(false); draw(); };
    keys.forEach((key, i) => { key.onclick = () => { way = i; store.set('breathe', ways[i][0]); stop(); }; });
    $('.go').onclick = () => {
      if (tick) { stop(); return; }
      start = performance.now();
      tick = setInterval(draw, 100);
      awake(true);
      draw();
    };
    draw();
    return { hide() { if (tick) stop(); }, remove() { clearInterval(tick); awake(false); } };
  },
};
