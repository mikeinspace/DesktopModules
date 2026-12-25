import { drag, el, fitCanvas, icon, roundRect } from '../ui.js';

export const columns = 34, rows = 12;
const at = (x, y) => (y + rows) % rows * columns + (x + columns) % columns;

export function advance(live) {
  const counts = new Uint8Array(columns * rows);
  for (const cell of live) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
    if (dx || dy) counts[at(cell % columns + dx, Math.floor(cell / columns) + dy)] += 1;
  }
  const next = new Set();
  counts.forEach((count, i) => { if (count === 3 || count === 2 && live.has(i)) next.add(i); });
  return next;
}
const glider = ['.*.', '..*', '***'];
export const patterns = {
  'Starter mix': [[5, 2, glider], [14, 3, ['....*.', '**..**', '**.**.', '..*...']], [25, 5, ['**..', '**..', '..**', '..**']]],
  Glider: [[16, 4, glider]], 'R-pentomino': [[16, 4, ['.**', '**.', '.*.']]], Random: null, 'Clear grid': [],
};
export function pattern(name) {
  const live = new Set();
  if (patterns[name] === null) { for (let i = 0; i < columns * rows; i++) if (Math.random() < 0.25) live.add(i); return live; }
  for (const [x, y, lines] of patterns[name]) lines.forEach((line, dy) => [...line].forEach((mark, dx) => { if (mark === '*') live.add(at(x + dx, y + dy)); }));
  return live;
}

export default {
  id: 'life', name: 'Game of Life',
  html: `<div class="body"><canvas role="img"></canvas><div class="tools"><button type="button" class="play"></button><button type="button" aria-label="Next generation">${icon.next}</button><button type="button" aria-label="Reset to starting pattern">${icon.undo}</button><button type="button" aria-label="Clear grid">${icon.trash}</button><button type="button" aria-label="Starter patterns">${icon.grid}</button><span class="gen"></span></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const canvas = $('canvas');
    const [play, next, reset, clear, more] = card.querySelectorAll('.tools button');
    let live = pattern('Starter mix'), seed = live, generation = 0, playing = null;
    const draw = () => {
      const context = fitCanvas(canvas, columns * 6, rows * 6.4);
      for (let i = 0; i < columns * rows; i++) {
        context.fillStyle = live.has(i) ? '#c7ff83' : '#ffffff1a';
        roundRect(context, i % columns * 6 + 0.6, Math.floor(i / columns) * 6.4 + 0.6, 4.8, 5.2, 1);
        context.fill();
      }
      $('.gen').textContent = 'Gen ' + generation;
      canvas.setAttribute('aria-label', `Conway’s Game of Life, ${live.size} live cells`);
    };
    const run = on => {
      clearInterval(playing);
      playing = on ? setInterval(step, 180) : null;
      play.innerHTML = on ? icon.pause : icon.play;
      play.setAttribute('aria-label', on ? 'Pause' : 'Play');
    };
    function step() {
      const after = advance(live);
      const settled = !after.size || after.size === live.size && [...after].every(cell => live.has(cell));
      live = after;
      generation += 1;
      if (settled) run(false);
      draw();
    }
    const load = cells => { run(false); live = seed = cells; generation = 0; draw(); };
    play.onclick = () => run(!playing);
    next.onclick = () => { run(false); step(); };
    reset.onclick = () => load(seed);
    clear.onclick = () => load(new Set());
    more.onclick = () => app.sheet('Starter patterns', 'You can also draw on the grid with a finger.', Object.keys(patterns).map(name => {
      const option = el('<button type="button" class="opt"></button>');
      option.textContent = name;
      option.onclick = () => { load(pattern(name)); app.close(); };
      return option;
    }));
    let previous, adding;
    const paint = event => {
      const box = canvas.getBoundingClientRect();
      const x = Math.floor((event.clientX - box.left) / box.width * columns), y = Math.floor((event.clientY - box.top) / box.height * rows);
      if (x < 0 || y < 0 || x >= columns || y >= rows) return;
      const start = previous ?? [x, y];
      if (!previous) adding = !live.has(at(x, y));
      else if (start[0] === x && start[1] === y) return;
      const steps = Math.max(1, Math.abs(x - start[0]), Math.abs(y - start[1]));
      const cells = new Set(live);
      for (let i = 1; i <= steps; i++) {
        const cell = at(start[0] + Math.round((x - start[0]) * i / steps), start[1] + Math.round((y - start[1]) * i / steps));
        if (adding) cells.add(cell); else cells.delete(cell);
      }
      previous = [x, y];
      load(cells);
    };
    drag(canvas, event => { previous = null; paint(event); }, paint);
    run(false);
    return { show: draw, resize: draw, hide: () => run(false), remove: () => run(false) };
  },
};
