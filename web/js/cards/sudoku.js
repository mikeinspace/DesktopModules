import { el, store } from '../ui.js';
import { playTune } from '../gamekit.js';
import { shuffled } from '../puzzles.js';

const side = 6, cells = side * side;
const digits = [1, 2, 3, 4, 5, 6];
/** Boxes are three across and two down. */
const box = i => Math.floor(i / 12) * 2 + Math.floor(i % side / 3);
export const related = (a, b) => a !== b && (a % side === b % side || Math.floor(a / side) === Math.floor(b / side) || box(a) === box(b));
const peers = Array.from({ length: cells }, (_, i) => Array.from({ length: cells }, (_, j) => j).filter(j => related(i, j)));
const fits = (grid, i, digit) => peers[i].every(j => grid[j] !== digit);

/** Counts a grid's solutions, up to `limit`. Leaves the last one it found in `grid` when `keep` is set. */
export function solutions(grid, limit = 2, order = digits, keep = false) {
  let best = -1, choices = null;
  for (let i = 0; i < cells; i++) {
    if (grid[i]) continue;
    const open = order.filter(digit => fits(grid, i, digit));
    if (!choices || open.length < choices.length) { best = i; choices = open; }
  }
  if (!choices) return 1;
  let found = 0;
  for (const digit of choices) {
    grid[best] = digit;
    found += solutions(grid, limit - found, order, keep);
    if (found >= limit) { if (!keep) grid[best] = 0; return found; }
    grid[best] = 0;
  }
  return found;
}

/** A puzzle with one answer, made by clearing squares from a full grid. */
export function makeSudoku(givens = 17, random = Math.random) {
  const grid = Array(cells).fill(0);
  // A shuffled first row gives a different grid each time, and every first row has an answer.
  shuffled(digits, random).forEach((digit, i) => { grid[i] = digit; });
  solutions(grid, 1, shuffled(digits, random), true);
  let left = cells;
  for (const i of shuffled(grid.keys(), random)) {
    if (left <= givens) break;
    const digit = grid[i];
    grid[i] = 0;
    if (solutions([...grid]) === 1) left--; else grid[i] = digit;
  }
  return grid;
}

export class Sudoku {
  constructor(givens, values = givens) {
    this.givens = givens;
    this.values = [...values];
    this.at = Math.max(0, this.values.indexOf(0));
  }
  static read(saved) {
    const row = text => typeof text === 'string' && /^[0-6]{36}$/.test(text) ? [...text].map(Number) : null;
    const givens = row(saved?.givens), values = row(saved?.values);
    return givens && values && givens.every((digit, i) => !digit || digit === values[i]) && solutions([...givens]) === 1 ? new Sudoku(givens, values) : null;
  }
  get saved() { return { givens: this.givens.join(''), values: this.values.join('') }; }
  get left() { return this.values.filter(digit => !digit).length; }
  get solved() { return !this.left && !this.values.some((_, i) => this.clashes(i)); }
  clashes(i) { return !!this.values[i] && peers[i].some(j => this.values[j] === this.values[i]); }
  /** Placing the same number again takes it away. */
  put(digit) { if (!this.givens[this.at] && !this.solved) this.values[this.at] = this.values[this.at] === digit ? 0 : digit; }
  move(dx, dy) {
    const x = this.at % side + dx, y = Math.floor(this.at / side) + dy;
    if (x >= 0 && y >= 0 && x < side && y < side) this.at = y * side + x;
  }
}

const arrows = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] };

export default {
  id: 'sudoku', name: 'Mini Sudoku',
  html: `<div class="body"><div class="squares">${'<button type="button"></button>'.repeat(cells)}</div><div class="side"><div class="pad">${digits.map(digit => `<button type="button" class="key">${digit}</button>`).join('')}</div><div class="do"><button type="button" class="key erase">Erase</button><button type="button" class="key">New</button></div></div><span class="unseen" role="status"></span></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const squares = [...card.querySelectorAll('.squares button')], pad = [...card.querySelectorAll('.pad button')];
    const [erase, fresh] = card.querySelectorAll('.do button');
    let game;
    const draw = () => {
      const { solved } = game;
      card.classList.toggle('solved', solved);
      squares.forEach((square, i) => {
        const digit = game.values[i], clash = game.clashes(i);
        square.className = [game.givens[i] && 'given', clash && 'clash', !solved && (i === game.at ? 'at' : related(i, game.at) && 'near')].filter(Boolean).join(' ');
        square.textContent = digit || '';
        square.setAttribute('aria-label', `Row ${Math.floor(i / side) + 1}, column ${i % side + 1}, ${digit || 'empty'}${clash ? ', clash' : ''}`);
      });
      pad.forEach((button, i) => {
        const placed = game.values.filter(digit => digit === i + 1).length >= side;
        button.classList.toggle('placed', placed);
        button.setAttribute('aria-label', `${i + 1}${placed ? ', all placed' : ''}`);
      });
      erase.textContent = solved ? 'Solved!' : 'Erase';
      $('[role=status]').textContent = solved ? 'Solved!' : '';
    };
    const changed = () => { store.set('sudoku', game.saved); draw(); };
    const put = digit => {
      const before = game.solved;
      game.put(digit);
      if (!before && game.solved) playTune({ notes: [523, 659, 784, 1047] });
      changed();
    };
    squares.forEach((square, i) => { square.onclick = () => { game.at = i; draw(); }; });
    pad.forEach((button, i) => { button.onclick = () => put(i + 1); });
    erase.onclick = () => put(0);
    fresh.onclick = () => {
      const before = game, started = !game.solved && game.values.some((digit, i) => digit !== game.givens[i]);
      game = new Sudoku(makeSudoku());
      changed();
      if (started) app.toast('New sudoku', 'Undo', () => { game = before; changed(); });
    };
    $('.body').addEventListener('keydown', event => {
      if (event.metaKey || event.ctrlKey || event.altKey) return;
      if (arrows[event.key]) { game.move(...arrows[event.key]); squares[game.at].focus(); draw(); }
      else if (/^[1-6]$/.test(event.key)) { if (game.values[game.at] !== Number(event.key)) put(Number(event.key)); }
      else if (event.key === 'Backspace') put(0);
      else return;
      event.preventDefault();
    });
    game = Sudoku.read(store.get('sudoku', null));
    if (!game) { game = new Sudoku(makeSudoku()); store.set('sudoku', game.saved); }
    draw();
    return { options: () => [['Start this puzzle over', () => {
      const before = game;
      game = new Sudoku(game.givens);
      changed();
      app.close();
      app.toast('Sudoku cleared', 'Undo', () => { game = before; changed(); });
    }]] };
  },
};
