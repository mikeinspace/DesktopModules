import { icon, store } from '../ui.js';
import { dayKey } from '../calm.js';
import { playTune } from '../gamekit.js';
import { clues, grids, typing } from '../puzzles.js';

const side = 5;

/** The Mac counts days the same way, so both show the same puzzle. */
export const puzzleFor = (key, count = grids.length) => Math.round(Date.parse(key + 'T00:00:00Z') / 86_400_000) % count;

/** Every answer of two letters or more, numbered as in print: all the Across ones, then Down. */
export function entries(grid) {
  const at = (x, y) => x >= 0 && y >= 0 && x < side && y < side && grid[y * side + x] !== '#';
  const across = [], down = [];
  let number = 0;
  for (let i = 0; i < side * side; i++) {
    const x = i % side, y = Math.floor(i / side);
    if (!at(x, y)) continue;
    const starts = [[across, 1, 0], [down, 0, 1]].filter(([, dx, dy]) => !at(x - dx, y - dy) && at(x + dx, y + dy));
    if (starts.length) number++;
    for (const [list, dx, dy] of starts) {
      const cells = [];
      for (let n = 0; at(x + n * dx, y + n * dy); n++) cells.push(i + n * (dx + dy * side));
      const word = cells.map(cell => grid[cell]).join('');
      list.push({ number, way: dx ? 'Across' : 'Down', cells, word, clue: clues[word] });
    }
  }
  return [...across, ...down];
}

export class Crossword {
  constructor(grid, letters) {
    this.grid = grid;
    this.words = entries(grid);
    this.letters = Array.from({ length: side * side }, (_, i) => grid[i] !== '#' && /^[A-Z]$/.test(letters?.[i]) ? letters[i] : '');
    this.wrong = new Set();
    this.word = 0;
    this.go(0);
  }
  get solved() { return [...this.grid].every((letter, i) => letter === '#' || this.letters[i] === letter); }
  get entry() { return this.words[this.word]; }
  /** Goes to a clue's first empty square. */
  go(word) {
    this.word = (word + this.words.length) % this.words.length;
    this.cell = this.entry.cells.find(i => !this.letters[i]) ?? this.entry.cells[0];
  }
  /** Picking the same square again turns from Across to Down. */
  pick(cell) {
    const here = this.words.flatMap(({ cells }, i) => cells.includes(cell) ? [i] : []);
    if (!here.length) return;
    if (cell === this.cell) this.word = here.find(i => i !== this.word) ?? this.word;
    else if (!here.includes(this.word)) this.word = here[0];
    this.cell = cell;
  }
  put(letter) {
    if (this.solved) return;
    this.letters[this.cell] = letter;
    this.wrong.delete(this.cell);
    const { cells } = this.entry;
    this.cell = cells[Math.min(cells.indexOf(this.cell) + 1, cells.length - 1)];
  }
  erase() {
    if (this.solved) return;
    const { cells } = this.entry;
    if (!this.letters[this.cell]) this.cell = cells[Math.max(0, cells.indexOf(this.cell) - 1)];
    this.letters[this.cell] = '';
    this.wrong.delete(this.cell);
  }
  move(dx, dy) {
    const x = this.cell % side + dx, y = Math.floor(this.cell / side) + dy, to = y * side + x;
    if (x < 0 || y < 0 || x >= side || y >= side || this.grid[to] === '#') return;
    this.cell = to;
    const way = dx ? 'Across' : 'Down', word = this.words.findIndex(entry => entry.way === way && entry.cells.includes(to));
    this.word = word < 0 ? this.words.findIndex(entry => entry.cells.includes(to)) : word;
  }
  check() {
    this.wrong = new Set(this.letters.flatMap((letter, i) => letter && letter !== this.grid[i] ? [i] : []));
    return this.wrong.size;
  }
}

const arrows = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] };

export default {
  id: 'crossword', name: 'Mini Crossword',
  html: `<div class="body"><div class="squares">${'<button type="button"></button>'.repeat(side * side)}</div><div class="side"><b></b><p aria-live="polite"></p><div class="do"><button type="button" class="key" aria-label="Previous clue">${icon.back}</button><button type="button" class="key" aria-label="Next clue">${icon.forward}</button><button type="button" class="key check">Check</button></div></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const squares = [...card.querySelectorAll('.squares button')];
    const [back, next, check] = card.querySelectorAll('.do button');
    let day, game, said;
    const load = () => {
      day = dayKey();
      const saved = store.get('crossword', null);
      game = new Crossword(grids[puzzleFor(day)], saved?.day === day ? saved.letters : null);
      say('');
    };
    const say = words => {
      clearTimeout(said);
      check.textContent = words || 'Check';
      if (words) said = setTimeout(() => { check.textContent = 'Check'; }, 2200);
    };
    const draw = () => {
      const { solved, entry } = game;
      card.classList.toggle('solved', solved);
      squares.forEach((square, i) => {
        square.hidden = false;
        square.disabled = game.grid[i] === '#';
        square.className = solved ? '' : i === game.cell ? 'at' : entry.cells.includes(i) ? 'near' : '';
        square.classList.toggle('wrong', game.wrong.has(i));
        square.textContent = game.letters[i];
        if (square.disabled) square.setAttribute('aria-hidden', 'true'); else square.removeAttribute('aria-hidden');
        square.setAttribute('aria-label', `Row ${Math.floor(i / side) + 1}, column ${i % side + 1}, ${game.letters[i] || 'empty'}${game.wrong.has(i) ? ', wrong' : ''}`);
      });
      $('.side b').textContent = solved ? 'Solved!' : `${entry.number} ${entry.way}`;
      $('.side p').textContent = solved ? 'Come back tomorrow for a new one.' : entry.clue;
      for (const button of [back, next, check]) button.disabled = solved;
    };
    const changed = () => {
      store.set('crossword', { day, letters: game.letters });
      if (game.solved) { keys.close(); playTune({ notes: [523, 659, 784, 1047] }); }
      say('');
      draw();
    };
    const keys = typing($('.squares'), key => {
      if (game.solved) return;
      if (arrows[key]) { game.move(...arrows[key]); draw(); return; }
      if (key === 'Backspace') game.erase(); else game.put(key);
      changed();
    });
    squares.forEach((square, i) => { square.onclick = () => { if (!game.solved) { game.pick(i); keys.open(); draw(); } }; });
    $('.do').addEventListener('mousedown', event => event.preventDefault());
    back.onclick = () => { game.go(game.word - 1); draw(); };
    next.onclick = () => { game.go(game.word + 1); draw(); };
    check.onclick = () => {
      const wrong = game.check();
      draw();
      say(wrong ? `${wrong} wrong` : 'All good');
    };
    load();
    draw();
    return {
      show() { if (day !== dayKey()) { load(); draw(); } },
      hide: () => keys.close(),
      options: () => [
        ...(game.solved ? [] : [['Show this letter', () => { game.put(game.grid[game.cell]); changed(); app.close(); }]]),
        ['Start this puzzle over', () => {
          const before = game.letters;
          const put = letters => { game = new Crossword(game.grid, letters); changed(); };
          put(null);
          app.close();
          app.toast('Crossword cleared', 'Undo', () => put(before));
        }],
      ],
    };
  },
};
