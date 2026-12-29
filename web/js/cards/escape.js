import { stillness, store } from '../ui.js';
import { play, soundOption } from '../fidget.js';
import { playTune } from '../gamekit.js';
import { escapes } from '../puzzles.js';

export const across = 5, down = 4;
/** Each puzzle's rows, one after the other, with a letter for each block, and the fewest moves it takes. H is the big one, which leaves on the right. */
export const puzzles = escapes.map(line => { const [cells, fewest] = line.split(':'); return [cells, +fewest]; });

/** One puzzle under way. The Mac app follows the same rules. */
export class Escape {
  constructor(level = 0, cells = puzzles[level][0], moves = 0) { Object.assign(this, { level, cells, moves }); }
  /** A saved puzzle, if its blocks are still the ones it started with. */
  static read(saved) {
    const { level, cells, moves } = saved ?? {}, start = puzzles[level]?.[0];
    if (!Number.isInteger(level) || !start || typeof cells !== 'string' || cells.length !== start.length || !Number.isInteger(moves) || moves < 0) return null;
    const game = new Escape(level, cells, moves), first = new Escape(level);
    const shape = (one, name) => { const box = one.box(name); return box && `${box.width}x${box.height}`; };
    const count = text => [...text].sort().join('');
    return count(cells) === count(start) && game.names.every(name => shape(game, name) === shape(first, name)) ? game : null;
  }
  get best() { return puzzles[this.level][1]; }
  get names() { return [...new Set(this.cells.replaceAll('.', ''))].sort(); }
  get free() { return this.box('H').x === across - 2 && this.box('H').y === 1; }
  /** Where a block is. Nothing if its cells don't make one whole block. */
  box(name) {
    const at = [...this.cells].flatMap((cell, i) => cell === name ? [i] : []);
    const xs = at.map(i => i % across), ys = at.map(i => Math.floor(i / across)), x = Math.min(...xs), y = Math.min(...ys);
    const width = Math.max(...xs) - x + 1, height = Math.max(...ys) - y + 1;
    return width * height === at.length ? { x, y, width, height } : null;
  }
  /** Moves a block by one cell if there is room. */
  nudge(name, dx, dy) {
    if (this.free) return false;
    const { x, y, width, height } = this.box(name), cells = [...this.cells];
    if (x + dx < 0 || y + dy < 0 || x + dx + width > across || y + dy + height > down) return false;
    const spots = (left, top) => Array.from({ length: width * height }, (_, i) => (top + Math.floor(i / width)) * across + left + i % width);
    for (const i of spots(x, y)) cells[i] = '.';
    if (spots(x + dx, y + dy).some(i => cells[i] !== '.')) return false;
    for (const i of spots(x + dx, y + dy)) cells[i] = name;
    this.cells = cells.join('');
    return true;
  }
  /** Slides a block toward a place, cell by cell, as far as the others let it. */
  slide(name, x, y) {
    let moved = false;
    for (let i = 0; i < across * down; i++) {
      const now = this.box(name), dx = Math.sign(x - now.x), dy = Math.sign(y - now.y), wide = Math.abs(x - now.x) >= Math.abs(y - now.y);
      const tries = wide ? [[dx, 0], [0, dy]] : [[0, dy], [dx, 0]];
      if (!tries.some(([a, b]) => (a || b) && this.nudge(name, a, b))) break;
      moved = true;
    }
    return moved;
  }
}

export default {
  id: 'escape', name: 'Block Escape',
  html: `<div class="body"><div class="crate"><div class="floor"></div></div><div class="side"><span class="which-one"></span><b role="status"></b><span class="goal-moves"></span><div class="two"><button type="button" class="key undo">Undo</button></div><button type="button" class="key again">Restart</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), floor = $('.floor'), undo = $('.undo'), again = $('.again');
    let game = Escape.read(store.get('escape', null)) ?? new Escape(), past = [], blocks = {};
    const saved = store.get('escape.best', []);
    let best = Array.isArray(saved) ? saved : [];
    const save = () => store.set('escape', { level: game.level, cells: game.cells, moves: game.moves });
    const draw = () => {
      for (const [name, node] of Object.entries(blocks)) {
        const { x, y } = game.box(name);
        // The way out is on the right, so the big block slides through it.
        node.style.transform = `translate(${(x + (game.free && name === 'H' ? 2.6 : 0)) * 100 / game.box(name).width}%,${y * 100 / game.box(name).height}%)`;
        node.setAttribute('aria-label', `${name === 'H' ? 'Big block' : 'Block ' + name}, row ${y + 1}, column ${x + 1}`);
        node.disabled = game.free;
      }
      $('.which-one').textContent = `Puzzle ${game.level + 1}/${puzzles.length}`;
      $('[role=status]').textContent = game.free ? 'Escaped!' : game.moves === 1 ? '1 move' : `${game.moves} moves`;
      $('.goal-moves').textContent = game.free ? game.moves <= game.best ? 'Fewest moves!' : `${game.moves} moves` : best[game.level] ? `Your best: ${best[game.level]}` : `Fewest: ${game.best}`;
      undo.disabled = !past.length || game.free;
      again.textContent = game.free ? 'Next' : 'Restart';
      again.disabled = !game.free && !game.moves;
    };
    /** Ends one slide, which counts as one move however far it went. */
    const moved = before => {
      if (game.cells === before.cells) return;
      past.push(before);
      game.moves += 1;
      if (game.free) {
        best[game.level] = Math.min(best[game.level] || Infinity, game.moves);
        // Gaps would be saved as null.
        best = Array.from(best, count => count || 0);
        store.set('escape.best', best);
        playTune({ notes: [523, 659, 784, 1047] });
      }
      save(); draw();
    };
    const lay = () => {
      blocks = {};
      floor.replaceChildren(...game.names.map(name => {
        const { width, height } = game.box(name), node = Object.assign(document.createElement('button'), { type: 'button', className: `block${name === 'H' ? ' hero' : ''}` });
        node.style.width = `${width * 20}%`;
        node.style.height = `${height * 25}%`;
        node.append(document.createElement('i'));
        blocks[name] = node;
        let held = null;
        node.addEventListener('pointerdown', event => {
          if (event.button || held || game.free) return;
          try { node.setPointerCapture(event.pointerId); } catch { /* A made-up pointer can't be captured. */ }
          held = { id: event.pointerId, x: event.clientX, y: event.clientY, from: game.box(name), before: { cells: game.cells, moves: game.moves } };
        });
        node.addEventListener('pointermove', event => {
          if (event.pointerId !== held?.id || game.free) return;
          const cell = floor.clientWidth / across;
          if (game.slide(name, held.from.x + Math.round((event.clientX - held.x) / cell), held.from.y + Math.round((event.clientY - held.y) / cell))) { play('clack', 0.5); draw(); }
        });
        for (const end of ['pointerup', 'pointercancel']) node.addEventListener(end, event => { if (event.pointerId === held?.id) { const { before } = held; held = null; moved(before); } });
        node.onkeydown = event => {
          const by = { ArrowRight: [1, 0], ArrowLeft: [-1, 0], ArrowDown: [0, 1], ArrowUp: [0, -1] }[event.key];
          if (!by) return;
          event.preventDefault();
          event.stopPropagation();
          const before = { cells: game.cells, moves: game.moves };
          if (game.nudge(name, ...by)) { play('clack', 0.5); moved(before); }
        };
        return node;
      }));
      floor.classList.toggle('still-blocks', stillness());
      draw();
    };
    const open = level => { game = new Escape(level); past = []; save(); lay(); };
    undo.onclick = () => { Object.assign(game, past.pop()); save(); draw(); };
    again.onclick = () => open(game.free ? (game.level + 1) % puzzles.length : game.level);
    const choose = () => {
      const list = document.createElement('div');
      list.className = 'chips';
      list.append(...puzzles.map(([, fewest], i) => {
        const chip = Object.assign(document.createElement('button'), { type: 'button', textContent: `${i + 1}${best[i] ? ' ✓' : ''}`, onclick: () => { app.close(); open(i); } });
        chip.setAttribute('aria-label', `Puzzle ${i + 1}, ${best[i] ? `solved in ${best[i]}` : 'not solved'}, fewest moves ${fewest}`);
        chip.setAttribute('aria-pressed', i === game.level);
        return chip;
      }));
      app.sheet('Block Escape', 'They get harder as they go. Opening one starts it from the beginning.', [list]);
    };
    lay();
    return { options: () => [['Choose a puzzle…', choose], soundOption(app)] };
  },
};
