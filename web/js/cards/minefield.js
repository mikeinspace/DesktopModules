import { el } from '../ui.js';

/** Mines are laid on the first dig, so it always opens a clear patch. */
export class MineBoard {
  static columns = 8;
  static rows = 5;
  mines = new Set(); open = new Set(); flags = new Set(); outcome = 'playing'; struck = null;

  get cells() { return MineBoard.columns * MineBoard.rows; }
  get mineCount() { return this.mines.size || Math.floor(this.cells * 3 / 20); }
  get unmarked() { return this.mineCount - this.flags.size; }

  neighbors(index) {
    const x = index % MineBoard.columns, y = Math.floor(index / MineBoard.columns), found = [];
    for (let j = Math.max(0, y - 1); j <= Math.min(MineBoard.rows - 1, y + 1); j++) {
      for (let i = Math.max(0, x - 1); i <= Math.min(MineBoard.columns - 1, x + 1); i++) if (i !== x || j !== y) found.push(j * MineBoard.columns + i);
    }
    return found;
  }
  count(index) { return this.neighbors(index).filter(i => this.mines.has(i)).length; }
  toggleFlag(index) {
    if (this.outcome !== 'playing' || this.open.has(index)) return;
    if (!this.flags.delete(index)) this.flags.add(index);
  }
  dig(index, random = Math.random) {
    if (this.outcome !== 'playing' || this.open.has(index) || this.flags.has(index)) return;
    if (!this.mines.size) {
      const clear = new Set([index, ...this.neighbors(index)]);
      const free = Array.from({ length: this.cells }, (_, i) => i).filter(i => !clear.has(i));
      for (let left = this.mineCount; left > 0; left--) this.mines.add(free.splice(Math.floor(random() * free.length), 1)[0]);
    }
    if (this.mines.has(index)) { this.outcome = 'hit'; this.struck = index; return; }
    const waiting = [index];
    while (waiting.length) {
      const next = waiting.pop();
      if (this.open.has(next)) continue;
      this.open.add(next);
      this.flags.delete(next);
      if (this.count(next) === 0) waiting.push(...this.neighbors(next).filter(i => !this.open.has(i)));
    }
    if (this.open.size === this.cells - this.mines.size) { this.outcome = 'cleared'; this.flags = new Set(this.mines); }
  }
}

const mine = '<svg viewBox="0 0 30 30" aria-hidden="true"><path d="M15 2v26M2 15h26M6 6l18 18M24 6L6 24" stroke="#0a1118" stroke-width="3" stroke-linecap="round"/><circle cx="15" cy="15" r="9" fill="#0a1118"/><circle cx="12" cy="12" r="2.500" fill="#fff"/></svg>';
const flag = '<svg viewBox="0 0 30 30" aria-hidden="true"><path d="M9 4v23" stroke="#ffb13d" stroke-width="3" stroke-linecap="round"/><path d="M9 5q8-4 15 1v11q-7-5-15-1z" fill="#ffb13d"/></svg>';
const inks = ['#0a5fb5', '#0f6b3c', '#b3261e', '#5b2a9d', '#7a3b00'];

export default {
  id: 'mines', name: 'Minefield',
  html: `<div class="body"><div class="field">${'<button type="button"></button>'.repeat(40)}</div><div class="side"><span class="what"></span><b role="status"></b><button type="button" class="key flag">Flag</button><button type="button" class="key new">New</button></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    const squares = [...card.querySelectorAll('.field button')];
    let board = new MineBoard(), flagging = false;
    const draw = () => {
      squares.forEach((square, i) => {
        const shown = board.outcome === 'hit' && board.mines.has(i), open = board.open.has(i), flagged = board.flags.has(i) && !shown;
        const count = open ? board.count(i) : 0;
        square.className = board.struck === i ? 'struck' : open || shown ? 'open' : '';
        square.innerHTML = shown ? mine : flagged ? flag : count || '';
        square.style.color = count ? inks[Math.min(count, inks.length) - 1] : '';
        square.setAttribute('aria-label', `${board.struck === i ? 'Mine, the one you hit' : shown ? 'Mine' : flagged ? 'Flagged' : !open ? 'Covered' : count ? count + ' nearby' : 'Clear'}, row ${Math.floor(i / 8) + 1}, column ${i % 8 + 1}`);
      });
      $('.what').textContent = board.outcome === 'playing' ? 'Mines' : 'Result';
      $('b').textContent = { playing: board.unmarked, cleared: 'Clear!', hit: 'Boom' }[board.outcome];
      $('.flag').setAttribute('aria-pressed', flagging);
    };
    squares.forEach((square, i) => {
      let hold, held = false;
      // A long press flags a square, as a right-click does on the Mac.
      square.addEventListener('pointerdown', event => {
        held = false;
        clearTimeout(hold);
        if (!event.button) hold = setTimeout(() => { held = true; board.toggleFlag(i); draw(); }, 420);
      });
      for (const name of ['pointerup', 'pointercancel', 'pointerleave']) square.addEventListener(name, () => clearTimeout(hold));
      square.addEventListener('contextmenu', event => { event.preventDefault(); if (event.pointerType === 'mouse') { clearTimeout(hold); board.toggleFlag(i); draw(); } });
      square.onclick = () => {
        if (held) { held = false; return; }
        if (flagging) board.toggleFlag(i); else board.dig(i);
        draw();
      };
    });
    $('.flag').onclick = () => { flagging = !flagging; draw(); };
    $('.new').onclick = () => { board = new MineBoard(); flagging = false; draw(); };
    draw();
    return {};
  },
};
