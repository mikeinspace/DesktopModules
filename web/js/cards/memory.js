import { store } from '../ui.js';
import { playTune } from '../gamekit.js';
import { drawing, shuffled, tiles } from '../puzzles.js';

const pairs = 9;
const art = Object.fromEntries(tiles.map(({ name, shapes }) => [name, shapes]));

export class MemoryBoard {
  up = [];
  constructor({ deck, found = [], turns = 0 }) { Object.assign(this, { deck, found: new Set(found), turns }); }
  static deal(random = Math.random) {
    const names = shuffled(tiles.map(tile => tile.name), random).slice(0, pairs);
    return new MemoryBoard({ deck: shuffled([...names, ...names], random) });
  }
  static read(saved) {
    const { deck, found, turns } = saved ?? {};
    const good = Array.isArray(deck) && deck.length === pairs * 2 && deck.every(name => Object.hasOwn(art, name) && deck.filter(other => other === name).length === 2)
      && Array.isArray(found) && found.every(name => deck.includes(name)) && Number.isInteger(turns) && turns >= 0;
    return good ? new MemoryBoard({ deck, found, turns }) : null;
  }
  get saved() { return { deck: this.deck, found: [...this.found], turns: this.turns }; }
  get done() { return this.found.size === pairs; }
  shows(i) { return this.up.includes(i) || this.found.has(this.deck[i]); }
  /** Returns 'first', 'pair' or 'miss', or nothing when the tile can't be turned. */
  flip(i) {
    if (this.up.length > 1 || this.shows(i)) return null;
    this.up.push(i);
    if (this.up.length === 1) return 'first';
    this.turns++;
    if (this.deck[this.up[0]] !== this.deck[i]) return 'miss';
    this.found.add(this.deck[i]);
    this.up = [];
    return 'pair';
  }
}

const back = '<span class="hid"><svg viewBox="0 0 30 30" aria-hidden="true"><path d="M15 2l13 13-13 13L2 15z" fill="none" stroke="#ffb7a3" stroke-width="2.500"/><path d="M15 9.500l5.500 5.500-5.500 5.500L9.500 15z" fill="#ffb7a3"/></svg></span>';

export default {
  id: 'memory', name: 'Memory Match',
  html: `<div class="body"><div class="pairs">${`<button type="button">${back}<span class="art"></span></button>`.repeat(pairs * 2)}</div><div class="side"><span>Pairs</span><b role="status"></b><span>Turns</span><b></b><button type="button" class="key">New</button></div></div>`,
  run(card) {
    const buttons = [...card.querySelectorAll('.pairs button')];
    const [found, turns] = card.querySelectorAll('.side b');
    let board, wait;
    const draw = () => {
      buttons.forEach((button, i) => {
        const name = board.deck[i], shown = board.shows(i), matched = board.found.has(name), face = button.lastElementChild;
        button.className = [shown && 'turned', matched && 'found'].filter(Boolean).join(' ');
        // The picture stays until the tile has turned back.
        if (shown && face.dataset.name !== name) { face.dataset.name = name; face.innerHTML = drawing(art[name], 40); }
        button.setAttribute('aria-label', `Tile ${i + 1}, ${shown ? name.toLowerCase() + (matched ? ', matched' : '') : 'face down'}`);
      });
      found.textContent = `${board.found.size}/${pairs}`;
      turns.textContent = board.turns;
    };
    const lower = () => { clearTimeout(wait); board.up = []; draw(); };
    buttons.forEach((button, i) => {
      button.onclick = () => {
        // Turning another tile puts a missed pair back at once.
        if (board.up.length > 1) lower();
        const turned = board.flip(i);
        if (!turned) return;
        if (turned === 'miss') wait = setTimeout(lower, 900);
        if (turned === 'pair') playTune(board.done ? { notes: [523, 659, 784, 1047] } : { notes: [659, 880], gap: 0.08, length: 0.25 });
        if (turned !== 'first') store.set('memory', board.saved);
        draw();
      };
    });
    card.querySelector('.key').onclick = () => { clearTimeout(wait); board = MemoryBoard.deal(); store.set('memory', board.saved); draw(); };
    board = MemoryBoard.read(store.get('memory', null));
    if (!board) { board = MemoryBoard.deal(); store.set('memory', board.saved); }
    draw();
    return { hide: () => { if (board.up.length > 1) lower(); }, remove: () => clearTimeout(wait) };
  },
};
