import { drag, el, stillness, store } from '../ui.js';

export const columns = 8, rows = 5;
const round = 20;

/** Positions that belong to a line of three or more. */
export function matches(kinds) {
  const found = new Set();
  for (let i = 0; i < kinds.length; i++) {
    for (const [step, fits] of [[1, i % columns < columns - 2], [columns, i < (rows - 2) * columns]]) {
      if (fits && kinds[i] === kinds[i + step] && kinds[i] === kinds[i + 2 * step]) [i, i + step, i + 2 * step].forEach(j => found.add(j));
    }
  }
  return found;
}
export const adjacent = (a, b) => Math.abs(a - b) === columns || Math.abs(a - b) === 1 && Math.floor(a / columns) === Math.floor(b / columns);
export function hasMove(kinds) {
  const next = [...kinds];
  for (let i = 0; i < next.length; i++) for (const j of [i + 1, i + columns]) {
    if (j >= next.length || !adjacent(i, j)) continue;
    [next[i], next[j]] = [next[j], next[i]];
    const works = matches(next).size > 0;
    [next[i], next[j]] = [next[j], next[i]];
    if (works) return true;
  }
  return false;
}
export function deal(random = Math.random) {
  let kinds;
  do kinds = Array.from({ length: columns * rows }, () => Math.floor(random() * 5)); while (matches(kinds).size || !hasMove(kinds));
  return kinds;
}

const names = ['Humbug', 'Lemon', 'Lime', 'Twist', 'Jelly'];
/** What each sweet breaks into, from its light side to its dark one. */
const shards = [['#ff6a78', '#b30a22'], ['#ffe45c', '#d99a00'], ['#7df07a', '#178a2c'], ['#6cbcff', '#0f55c0'], ['#cf9bff', '#6320c0']];
const picture = (kind, part = '') => el(`<img src="extras/scenes/Sweet${names[kind]}${part}.webp" alt="" draggable="false">`);

export default {
  id: 'sweets', name: 'Boiled Sweets',
  html: `<div class="body"><div class="board" role="img"><div class="sweet-shades"></div><div class="sweet-rows"></div><div class="over r" hidden></div></div>
    <div class="side"><span>Score</span><b class="r sc"></b><span>Moves</span><b class="r mv"></b><button type="button" class="key">New</button></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    const board = $('.board'), tray = $('.sweet-rows'), shades = $('.sweet-shades');
    let tiles = [], score = 0, moves = round, busy = false, game = 0, best = store.get('sweets.best', 0);
    let from = null, startX, startY, selected = null;

    const wait = ms => new Promise(resolve => setTimeout(resolve, stillness() ? 0 : ms));
    // A sweet and its shadow are separate, so no shadow falls on top of a sweet.
    const both = (tile, change) => { change(tile.node); change(tile.shade); };
    const put = (tile, index, above = 0) => both(tile, node => { node.style.translate = `${index % columns * 100}% ${(Math.floor(index / columns) - above) * 100}%`; });
    const make = (kind, index, above) => {
      const tile = { kind, node: el('<span></span>'), shade: el('<span></span>') };
      const lying = picture(kind);
      // No two lie quite the same way.
      lying.style.rotate = `${(Math.random() * 14 - 7).toFixed(1)}deg`;
      tile.node.append(lying);
      tile.shade.append(picture(kind, 'Shade'));
      put(tile, index, above);
      tray.append(tile.node);
      shades.append(tile.shade);
      return tile;
    };
    const clear = tile => both(tile, node => node.remove());
    const shatter = index => {
      const { kind, node } = tiles[index];
      both(tiles[index], part => part.classList.add('gone'));
      if (stillness()) return;
      const burst = el('<span class="burst"></span>');
      burst.style.translate = node.style.translate;
      for (let i = 0; i < 8; i++) {
        const way = Math.random() * 2 * Math.PI, far = 0.5 + Math.random() * 1.1, size = 0.2 + Math.random() * 0.3;
        const piece = el('<i></i>');
        piece.style.cssText = `width:${size}rem;height:${size}rem;--x:${Math.cos(way) * far}rem;--y:${Math.sin(way) * far + 0.9}rem;--turn:${Math.random() * 500 - 250}deg;background:linear-gradient(135deg,#fff,${shards[kind][0]} 30%,${shards[kind][1]})`;
        burst.append(piece);
      }
      tray.append(burst);
      setTimeout(() => burst.remove(), 560);
    };
    const kinds = () => tiles.map(tile => tile.kind);
    const lay = () => { tiles.forEach(clear); tiles = deal().map((kind, i) => make(kind, i)); };
    const info = () => {
      $('.sc').textContent = score;
      $('.mv').textContent = moves;
      const over = moves === 0 && !busy;
      $('.over').hidden = !over;
      if (over) $('.over').textContent = `Round over\nBest ${best}`;
      board.setAttribute('aria-label', `Boiled Sweets board, score ${score}, ${moves} moves left`);
    };
    const mark = index => { tiles.forEach((tile, i) => both(tile, node => node.classList.toggle('hold', i === index))); };
    const restart = () => { game += 1; busy = false; score = 0; moves = round; selected = null; lay(); info(); };

    const swap = async (a, b) => {
      if (busy || !moves) return;
      busy = true;
      const mine = game;
      const flip = () => { [tiles[a], tiles[b]] = [tiles[b], tiles[a]]; put(tiles[a], a); put(tiles[b], b); };
      flip();
      await wait(210);
      if (mine !== game) return;
      let found = matches(kinds()), chain = 1;
      if (!found.size) { flip(); await wait(210); if (mine === game) busy = false; return; }
      moves -= 1;
      while (found.size) {
        score += found.size * 10 * chain++;
        info();
        found.forEach(shatter);
        await wait(190);
        if (mine !== game) return;
        for (let x = 0; x < columns; x++) {
          const kept = [];
          for (let y = 0; y < rows; y++) { const i = y * columns + x; if (found.has(i)) clear(tiles[i]); else kept.push(tiles[i]); }
          const missing = rows - kept.length;
          const fresh = Array.from({ length: missing }, (_, y) => make(Math.floor(Math.random() * 5), y * columns + x, missing));
          board.offsetWidth; // Lets the new sweets start above the board before they fall.
          [...fresh, ...kept].forEach((tile, y) => { tiles[y * columns + x] = tile; put(tile, y * columns + x); });
        }
        await wait(230);
        if (mine !== game) return;
        found = matches(kinds());
      }
      if (!hasMove(kinds())) lay();
      if (score > best) store.set('sweets.best', best = score);
      busy = false;
      info();
    };

    const cell = event => {
      const box = tray.getBoundingClientRect();
      const x = Math.floor((event.clientX - box.left) / box.width * columns), y = Math.floor((event.clientY - box.top) / box.height * rows);
      return Math.max(0, Math.min(rows - 1, y)) * columns + Math.max(0, Math.min(columns - 1, x));
    };
    drag(board, event => {
      if (busy || !moves) return;
      from = cell(event);
      startX = event.clientX;
      startY = event.clientY;
      if (selected === null) mark(from);
    }, event => {
      if (from === null) return;
      const x = event.clientX - startX, y = event.clientY - startY;
      if (Math.max(Math.abs(x), Math.abs(y)) < tray.clientWidth / columns * 0.5) return;
      const start = from, to = start + (Math.abs(x) > Math.abs(y) ? Math.sign(x) : Math.sign(y) * columns);
      from = selected = null;
      mark(null);
      if (to >= 0 && to < tiles.length && adjacent(start, to)) swap(start, to);
    }, (_, cancelled) => {
      if (from === null) return;
      const chosen = from;
      from = null;
      if (cancelled || selected === chosen) { selected = null; mark(null); return; }
      if (selected !== null && adjacent(selected, chosen)) { const first = selected; selected = null; mark(null); swap(first, chosen); return; }
      selected = chosen;
      mark(chosen);
    });
    $('.key').onclick = restart;
    restart();
    return {};
  },
};
