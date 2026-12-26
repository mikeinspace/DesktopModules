import { icon, stillness, store } from '../ui.js';

const rates = [15, 18, 20, 25];
/** What each person pays, in cents. Shares round up, so the table never comes up short. */
export function split({ bill, rate, people, round }) {
  const tip = Math.round(bill * rate / 100), share = Math.ceil((bill + tip) / people / (round ? 100 : 1)) * (round ? 100 : 1);
  return { tip: share * people - bill, total: share * people, share };
}
/** Reads an amount such as 86.40, $86.4 or 86,40, in cents. */
export function centsIn(text) {
  const digits = text.replace(/[^\d.,]/g, ''), mark = Math.max(digits.lastIndexOf('.'), digits.lastIndexOf(','));
  const before = digits.slice(0, Math.max(0, mark)).replace(/\D/g, ''), after = digits.slice(mark + 1);
  // Only the last mark can be a decimal one, and three digits after it make it a thousands mark.
  const value = parseFloat(mark < 0 || after.length === 3 && before ? before + after : `${before}.${after}`);
  return Number.isFinite(value) ? Math.min(9_999_999, Math.round(value * 100)) : 0;
}
const money = cents => '$' + (cents / 100).toLocaleString('en-CA', { minimumFractionDigits: 2, maximumFractionDigits: 2 });

export default {
  id: 'tip', name: 'Tip Splitter',
  html: `<div class="body"><div class="till"><label class="bill"><span>$</span><input inputmode="decimal" autocomplete="off" placeholder="0.00" aria-label="Bill"></label><div class="seg">${rates.map(rate => `<button type="button" class="key">${rate}%</button>`).join('')}</div><div class="row"><button type="button" class="key" aria-label="One person fewer">${icon.minus}</button><b role="status"></b><button type="button" class="key" aria-label="One more person">${icon.plus}</button></div><button type="button" class="key whole">Round up shares</button></div><div class="printer"><div class="slotline"></div><div class="feed"><div class="receipt" role="status"></div></div></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q), input = $('input'), picks = [...card.querySelectorAll('.seg button')], [fewer, more] = card.querySelectorAll('.till .row button');
    let state = { bill: 0, rate: 18, people: 3, round: false, ...store.get('tip', {}) }, printing;
    const draw = () => {
      const { tip, total, share } = split(state), paid = state.bill ? tip / state.bill * 100 : 0;
      $('.receipt').innerHTML = [['Bill', money(state.bill)], [`Tip ${Math.round(paid || state.rate)}%`, money(tip)], ['Total', money(total)]].map(([a, b]) => `<p><span>${a}</span><span>${b}</span></p>`).join('') + `<hr><small>${state.people === 1 ? 'You pay' : `Each pays`}</small><strong>${money(share)}</strong>`;
      picks.forEach((button, i) => button.setAttribute('aria-pressed', rates[i] === state.rate));
      $('.till .row b').textContent = state.people === 1 ? '1 person' : `${state.people} people`;
      fewer.disabled = state.people < 2; more.disabled = state.people > 19;
      $('.whole').setAttribute('aria-pressed', state.round);
    };
    const print = () => {
      store.set('tip', state); draw();
      if (stillness()) return;
      const paper = $('.receipt');
      printing?.cancel();
      printing = paper.animate([{ transform: 'translateY(-55%)' }, { transform: 'none' }], { duration: 480, easing: 'steps(9)' });
    };
    const fillIn = () => { input.value = state.bill ? (state.bill / 100).toFixed(2) : ''; };
    fillIn();
    input.onfocus = () => input.select();
    input.oninput = () => { state.bill = centsIn(input.value); store.set('tip', state); draw(); };
    input.onchange = () => { fillIn(); print(); };
    input.onkeydown = event => { if (event.key === 'Enter') input.blur(); };
    picks.forEach((button, i) => { button.onclick = () => { state.rate = rates[i]; print(); }; });
    fewer.onclick = () => { state.people--; print(); };
    more.onclick = () => { state.people++; print(); };
    $('.whole').onclick = () => { state.round = !state.round; print(); };
    draw();
  },
};
