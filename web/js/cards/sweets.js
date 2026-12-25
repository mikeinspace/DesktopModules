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

const looks = [
  ['#ff5c6e', '#c91b37', '#8f1024', '<circle cx="19" cy="19" r="15" X/>', 'M10 25Q21 21 24 10M17 31Q27 27 30 18'],
  ['#ffdf5e', '#f5ae0c', '#a56a00', '<path d="M19 3L34 19 19 35 4 19z" X/>', 'M14 25l5 5 10-11'],
  ['#86e68a', '#3fae4c', '#1f7a32', '<path d="M11 5h16l8 14-8 14H11L3 19z" X/>', 'M13 27h12l5-8'],
  ['#74c3ff', '#2388e6', '#0f4f98', '<path d="M10 13L2 8v22l8-5q9 9 18 0l8 5V8l-8 5q-9-9-18 0z" X/>', 'M15 26q5-7 8-14'],
  ['#c095ff', '#8848ea', '#5423a8', '<rect x="5" y="5" width="28" height="28" rx="6" X/>', 'M13 27h14V15'],
];

export default {
  id: 'sweets', name: 'Boiled Sweets',
  html: `<div class="body"><div class="board" role="img"><svg style="width:0;height:0" aria-hidden="true"><defs>${looks.map((k, i) => `<linearGradient id="sweet${i}" x2="0" y2="1"><stop stop-color="${k[0]}"/><stop offset="1" stop-color="${k[1]}"/></linearGradient>`).join('')}</defs></svg><div class="over r" hidden></div></div>
    <div class="side"><small>SCORE</small><b class="r sc"></b><small>MOVES</small><b class="r mv"></b><button type="button" class="key">New</button></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    const board = $('.board');
    let tiles = [], score = 0, moves = round, busy = false, game = 0, best = store.get('sweets.best', 0);
    let from = null, startX, startY, selected = null;

    const wait = ms => new Promise(resolve => setTimeout(resolve, stillness() ? 0 : ms));
    const put = (tile, index, above = 0) => { tile.node.style.transform = `translate(${index % columns * 100}%,${(Math.floor(index / columns) - above) * 100}%)`; };
    const make = (kind, index, above) => {
      const look = looks[kind];
      const node = el(`<svg viewBox="0 0 38 38" aria-hidden="true">${look[3].replace('X', `fill="url(#sweet${kind})" stroke="${look[2]}" stroke-width="2" stroke-linejoin="round"`)}<path d="${look[4]}" fill="none" stroke="#fff" stroke-opacity=".62" stroke-width="3.200" stroke-linecap="round" stroke-linejoin="round"/><rect x="10" y="9.500" width="8" height="3" rx="1.500" fill="#fff" opacity=".85" transform="rotate(-28 14 11)"/></svg>`);
      const tile = { kind, node };
      put(tile, index, above);
      board.insertBefore(node, $('.over'));
      return tile;
    };
    const kinds = () => tiles.map(tile => tile.kind);
    const lay = () => { tiles.forEach(tile => tile.node.remove()); tiles = deal().map((kind, i) => make(kind, i)); };
    const info = () => {
      $('.sc').textContent = score;
      $('.mv').textContent = moves;
      const over = moves === 0 && !busy;
      $('.over').hidden = !over;
      if (over) $('.over').textContent = `Round over\nBest ${best}`;
      board.setAttribute('aria-label', `Boiled Sweets board, score ${score}, ${moves} moves left`);
    };
    const mark = index => { tiles.forEach((tile, i) => tile.node.classList.toggle('hold', i === index)); };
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
        found.forEach(i => tiles[i].node.classList.add('gone'));
        await wait(190);
        if (mine !== game) return;
        for (let x = 0; x < columns; x++) {
          const kept = [];
          for (let y = 0; y < rows; y++) { const i = y * columns + x; if (found.has(i)) tiles[i].node.remove(); else kept.push(tiles[i]); }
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
      const box = board.getBoundingClientRect();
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
      if (Math.max(Math.abs(x), Math.abs(y)) < board.clientWidth / columns * 0.5) return;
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
