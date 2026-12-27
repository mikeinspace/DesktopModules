import { icon, store } from '../ui.js';
import { playTune, runSoundButton, soundButton } from '../gamekit.js';

/** Column and row of each card on the peaks. A card half a column over in the next row covers it. */
export const spots = [[1.5, 4.5, 7.5], [1, 2, 4, 5, 7, 8], [0.5, 1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5], [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]].flatMap((row, y) => row.map(x => [x, y]));
const covers = spots.map(([x, y]) => spots.flatMap(([a, b], i) => b === y + 1 && Math.abs(a - x) === 0.5 ? [i] : []));
export const ranks = ['A', '2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K'];
const rank = card => card % 13;

/** Cards are 0 to 51, thirteen to a suit. `table` has null where a card was cleared. */
export class Peaks {
  past = [];
  constructor({ table, stock, waste }) { Object.assign(this, { table, stock, waste }); }

  static deal(random = Math.random) {
    const deck = Array.from({ length: 52 }, (_, i) => i);
    for (let i = 51; i > 0; i--) { const j = Math.floor(random() * (i + 1)); [deck[i], deck[j]] = [deck[j], deck[i]]; }
    return new Peaks({ table: deck.slice(0, 28), waste: deck[28], stock: deck.slice(29) });
  }
  /** A saved game, if it still makes sense. */
  static read(saved) {
    if (!Array.isArray(saved?.table) || saved.table.length !== 28 || !Array.isArray(saved.stock) || saved.stock.length > 23) return null;
    const all = [...saved.table.filter(card => card !== null), ...saved.stock, saved.waste];
    const good = all.every(card => Number.isInteger(card) && card >= 0 && card < 52) && new Set(all).size === all.length;
    // A cleared card can't still be covered.
    return good && spots.every((_, i) => saved.table[i] !== null || covers[i].every(j => saved.table[j] === null)) ? new Peaks(saved) : null;
  }
  get state() { return { table: this.table, stock: this.stock, waste: this.waste }; }
  get left() { return this.table.filter(card => card !== null).length; }
  isOpen(spot) { return this.table[spot] !== null && covers[spot].every(other => this.table[other] === null); }
  /** One higher or one lower, and a king meets an ace. */
  fits(spot) { return this.isOpen(spot) && [1, 12].includes(Math.abs(rank(this.table[spot]) - rank(this.waste))); }
  get stuck() { return this.left > 0 && !this.stock.length && !spots.some((_, i) => this.fits(i)); }

  play(spot) {
    if (!this.fits(spot)) return false;
    this.past.push(this.state);
    this.waste = this.table[spot];
    this.table = this.table.with ? this.table.with(spot, null) : this.table.map((card, i) => i === spot ? null : card);
    return true;
  }
  turn() {
    if (!this.stock.length || !this.left) return false;
    this.past.push(this.state);
    [this.waste, ...this.stock] = this.stock;
    return true;
  }
  undo() { const last = this.past.pop(); if (last) Object.assign(this, last); return !!last; }
}

const suits = ['spades', 'hearts', 'clubs', 'diamonds'];
const drawings = ['M10 1C13 6 19 8 18 13C17 16 13 16 11 14L13 19H7L9 14C7 16 3 16 2 13C1 8 7 6 10 1z', 'M10 18C4 13 1 10 1 6.500C1 2 7 1 10 5.500C13 1 19 2 19 6.500C19 10 16 13 10 18z', 'M10 1a4.300 4.300 0 0 1 3.800 6.300a4.300 4.300 0 1 1-2.500 7.200L13 19H7l1.700-4.500a4.300 4.300 0 1 1-2.500-7.200A4.300 4.300 0 0 1 10 1z', 'M10 1l7 9-7 9-7-9z'];
const title = card => ranks[rank(card)] + ' of ' + suits[Math.floor(card / 13)];
const face = card => `<span>${ranks[rank(card)]}</span><svg viewBox="0 0 20 20" aria-hidden="true"><path d="${drawings[Math.floor(card / 13)]}" fill="currentColor"/></svg>`;

export default {
  id: 'peaks', name: 'Three Peaks',
  html: `<div class="body">${spots.map(([x, y]) => `<button type="button" class="play" style="left:${(x * 2.065).toFixed(3)}rem;top:${(y * 1.6 - 0.2).toFixed(1)}rem"></button>`).join('')}
    <button type="button" class="play pile" aria-label="Turn a new card"></button><div class="play waste"></div>
    <div class="low"><span class="tally" aria-live="polite"></span>${soundButton}<button type="button" class="key undo" aria-label="Undo">${icon.undo}</button><button type="button" class="key deal">New</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const plays = [...card.querySelectorAll('.play')].slice(0, 28);
    let game = Peaks.read(store.get('peaks', null)) ?? Peaks.deal(), run = 0;
    const letGo = runSoundButton($('.hush'));
    const draw = () => {
      plays.forEach((button, i) => {
        const value = game.table[i], open = game.isOpen(i);
        button.hidden = value === null;
        button.disabled = !open;
        button.classList.toggle('up', open);
        button.classList.toggle('red', open && Math.floor(value / 13) % 2 === 1);
        button.innerHTML = open ? face(value) : '';
        button.setAttribute('aria-label', open ? title(value) : 'Card face down');
      });
      $('.pile').hidden = !game.stock.length;
      $('.pile').setAttribute('aria-label', `Turn a new card, ${game.stock.length} left`);
      $('.waste').innerHTML = face(game.waste);
      $('.waste').className = 'play waste up' + (Math.floor(game.waste / 13) % 2 ? ' red' : '');
      $('.tally').textContent = !game.left ? 'You won!' : game.stuck ? 'No moves' : game.stock.length + ' in pile';
      $('.undo').disabled = !game.past.length;
    };
    const changed = () => { store.set('peaks', game.state); draw(); };
    plays.forEach((button, i) => {
      button.onclick = () => {
        if (!game.play(i)) return;
        // Each card cleared in a row sounds a little higher.
        playTune(game.left ? { notes: [440 * 2 ** ([0, 2, 4, 7, 9][run % 5] / 12 + Math.floor(Math.min(run, 14) / 5))], length: 0.25 } : { notes: [523, 659, 784, 1047] });
        run += 1;
        changed();
      };
    });
    $('.pile').onclick = () => { if (game.turn()) { run = 0; changed(); } };
    $('.undo').onclick = () => { if (game.undo()) { run = 0; changed(); } };
    $('.deal').onclick = () => {
      const before = game, started = game.past.length && game.left && !game.stuck;
      game = Peaks.deal();
      run = 0;
      changed();
      if (started) app.toast('New game dealt', 'Undo', () => { game = before; changed(); });
    };
    draw();
    return { remove: letGo };
  },
};
