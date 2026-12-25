import { el, icon, stillness, store } from '../ui.js';

const places = [
  [[50, 50]], [[32, 50], [68, 50]], [[21, 42], [50, 58], [79, 42]], [[29, 29], [68, 27], [33, 73], [72, 71]],
  [[18, 28], [80, 28], [49, 50], [20, 73], [79, 72]],
];
const pips = [[4], [0, 8], [0, 4, 8], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8]];
export const thrown = (random = Math.random) => ({ value: 1 + Math.floor(random() * 6), tilt: random() * 44 - 22, held: false });
/** Held dice stay where they are. */
export const tumble = dice => dice.map(die => die.held ? die : thrown());
const face = die => `<svg viewBox="0 0 62 62" aria-hidden="true"><rect x="1" y="1" width="60" height="60" rx="13" fill="${die.held ? '#c07f12' : '#cdbd9f'}"/><rect x="1" y="1" width="60" height="56" rx="13" fill="${die.held ? '#ffc24d' : '#fff8ea'}"/>${pips[die.value - 1].map(p => `<circle cx="${17 + p % 3 * 14}" cy="${16 + Math.floor(p / 3) * 13}" r="5.500" fill="#2a1014"/>`).join('')}</svg>`;

export default {
  id: 'dice', name: 'Dice Tray',
  html: `<div class="body"><div class="tray"></div><div class="side"><span>Total</span><b class="r" role="status"></b><div class="two"><button type="button" class="key" aria-label="One die fewer">${icon.minus}</button><button type="button" class="key" aria-label="One more die">${icon.plus}</button></div><button type="button" class="key roll">Roll</button></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    const [fewer, more] = card.querySelectorAll('.two button');
    let dice = Array.from({ length: Math.min(5, Math.max(1, store.get('dice.count', 4))) }, () => thrown());
    let rolling;
    const draw = () => {
      $('.tray').replaceChildren(...dice.map((die, i) => {
        const node = el(`<button type="button" class="die">${face(die)}</button>`);
        const [x, y] = places[dice.length - 1][i];
        node.style.cssText = `left:${x}%;top:${y}%;transform:translate(-50%,-50%) rotate(${die.tilt.toFixed(1)}deg)`;
        node.setAttribute('aria-label', `Die ${i + 1}, ${die.value}${die.held ? ', held' : ''}`);
        node.setAttribute('aria-pressed', die.held);
        node.onclick = () => { clearInterval(rolling); die.held = !die.held; draw(); $('.tray').children[i].focus({ preventScroll: true }); };
        return node;
      }));
      $('b').textContent = dice.reduce((sum, die) => sum + die.value, 0);
      fewer.disabled = dice.length === 1;
      more.disabled = dice.length === 5;
      store.set('dice.count', dice.length);
    };
    const roll = () => {
      clearInterval(rolling);
      dice = tumble(dice);
      draw();
      let left = stillness() ? 0 : 8;
      if (left) rolling = setInterval(() => { dice = tumble(dice); draw(); if (!--left) clearInterval(rolling); }, 65);
    };
    fewer.onclick = () => { clearInterval(rolling); dice.pop(); draw(); };
    more.onclick = () => { clearInterval(rolling); dice.push(thrown()); draw(); };
    $('.roll').onclick = roll;
    draw();
    return { remove: () => clearInterval(rolling) };
  },
};
