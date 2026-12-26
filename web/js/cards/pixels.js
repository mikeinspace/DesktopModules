import { drag, icon, store, svg } from '../ui.js';
import { layer, spot } from '../calm.js';
import { finished, keep, saveArt } from '../keep.js';

const size = 16;
const colors = ['#14182b', '#ffffff', '#ff4f5e', '#ff9d3c', '#ffe05c', '#5fdc6a', '#3fb8ff', '#6a5cff', '#ff86cf'];
const names = ['Ink', 'White', 'Red', 'Orange', 'Yellow', 'Green', 'Blue', 'Violet', 'Pink'];
// A slime that squashes, then hops. A dot is an empty square, and a digit is a color.
const poses = [
  ['................', '................', '................', '................', '.....555555.....', '...5551155555...', '..551155555555..', '..555555555555..', '.55505555550555.', '.55505555550555.', '.58555000555855.', '.55555555555555.', '..555555555555..', '................', '................', '................'],
  ['................', '................', '................', '................', '................', '................', '....55555555....', '..555115555555..', '.55115555555555.', '5555055555505555', '5555055555505555', '5585550005558555', '5555555555555555', '................', '................', '................'],
  ['................', '.....555555.....', '....55115555....', '...5511555555...', '...5555555555...', '..555055550555..', '..555055550555..', '..585550055585..', '..555555555555..', '...5555555555...', '....55555555....', '................', '................', '................', '................', '................'],
  ['......5555......', '....55115555....', '...5511555555...', '...5555555555...', '...5505555055...', '...5505555055...', '...8555005558...', '...5555555555...', '....55555555....', '.....555555.....', '................', '................', '................', '................', '................', '................'],
];
const sample = () => poses.map(rows => rows.join('').split('').map((mark, i) => {
  if (mark !== '.') return +mark;
  return i >= 13 * size ? 7 : null;
}));

export default {
  id: 'pixels', name: 'Pixel Pad',
  html: `<div class="body"><canvas class="grid16" width="${size * 20}" height="${size * 20}" role="img" aria-label="Pixel drawing, 16 by 16"></canvas><div class="side"><div class="inks">${colors.map((color, i) => `<button type="button" aria-label="${names[i]}" style="background:${color}"></button>`).join('')}<button type="button" class="none" aria-label="Eraser">${svg('<path d="M5 19L19 5"/>', 'stroke-width="2.4"')}</button></div><div class="reel">${[1, 2, 3, 4].map(n => `<button type="button" aria-label="Frame ${n}"><canvas width="16" height="16"></canvas></button>`).join('')}</div><div class="do"><button type="button" class="key play"></button><button type="button" class="key" aria-label="Copy the frame before">${svg('<rect x="8" y="8" width="12" height="12" rx="2"/><path d="M4 15V6a2 2 0 0 1 2-2h9"/>', 'stroke-width="2.2"')}</button><button type="button" class="key" aria-label="Clear frame">${icon.trash}</button><button type="button" class="key" aria-label="Save or share">${icon.share}</button></div></div></div>`,
  run(card, app) {
    const board = card.querySelector('.grid16'), inks = [...card.querySelectorAll('.inks button')], reel = [...card.querySelectorAll('.reel button')];
    const [play, copy, clear, save] = card.querySelectorAll('.do button');
    let frames = store.get('pixels', null) ?? sample(), at = 0, ink = 2, playing = null, last = null;
    const dab = (c, frame, scale) => { c.clearRect(0, 0, size * scale, size * scale); frame.forEach((value, i) => { if (value === null) return; c.fillStyle = colors[value]; c.fillRect(i % size * scale, Math.floor(i / size) * scale, scale, scale); }); };
    const draw = () => {
      const c = board.getContext('2d');
      dab(c, frames[at], 20);
      if (!playing) { c.fillStyle = '#ffffff24'; for (let i = 1; i < size; i++) { const w = i % 4 ? 1 : 2; c.fillRect(i * 20 - w / 2, 0, w, 320); c.fillRect(0, i * 20 - w / 2, 320, w); } }
      reel.forEach((button, i) => { dab(button.firstElementChild.getContext('2d'), frames[i], 1); button.setAttribute('aria-pressed', i === at); });
      inks.forEach((button, i) => button.setAttribute('aria-pressed', i === (ink ?? 9)));
      play.innerHTML = playing ? icon.stop : icon.play;
      play.setAttribute('aria-label', playing ? 'Stop' : 'Play');
      copy.disabled = !at;
    };
    const run = on => {
      clearInterval(playing); playing = null;
      if (on) playing = setInterval(() => { for (let i = 0; i < 4; i++) { at = (at + 1) % 4; if (frames[at].some(v => v !== null)) break; } draw(); }, 190);
      draw();
    };
    const change = () => saveArt(app, 'pixels', frames);
    const dot = event => {
      const [x, y] = spot(event, board, size, size).map(Math.floor), from = last ?? [x, y], steps = Math.max(1, Math.abs(x - from[0]), Math.abs(y - from[1]));
      for (let i = 0; i <= steps; i++) {
        const px = Math.round(from[0] + (x - from[0]) * i / steps), py = Math.round(from[1] + (y - from[1]) * i / steps);
        if (px >= 0 && py >= 0 && px < size && py < size) frames[at][py * size + px] = ink;
      }
      last = [x, y]; draw();
    };
    drag(board, event => { if (playing) run(false); last = null; dot(event); }, dot, change);
    inks.forEach((button, i) => { button.onclick = () => { ink = i === 9 ? null : i; draw(); }; });
    reel.forEach((button, i) => { button.onclick = () => { at = i; run(false); }; });
    play.onclick = () => run(!playing);
    copy.onclick = () => { run(false); frames[at] = [...frames[at - 1]]; change(); draw(); };
    clear.onclick = () => { run(false); const n = at, old = frames[n]; frames[n] = Array(256).fill(null); change(); draw(); app.toast(`Frame ${n + 1} cleared`, 'Undo', () => { frames[n] = old; change(); draw(); }); };
    save.onclick = () => { run(false); const big = layer(640, 640); dab(big.getContext('2d'), frames[at], 40); keep(app, finished(big, '#191338'), 'Pixel picture'); };
    draw();
    const restart = () => {
      run(false);
      const old = frames;
      frames = old.map(() => Array(256).fill(null)); at = 0;
      change(); draw(); app.close();
      app.toast('All frames cleared', 'Undo', () => { frames = old; change(); draw(); });
    };
    return { options: () => [['Clear all frames', restart]], hide: () => { if (playing) run(false); }, remove: () => clearInterval(playing) };
  },
};
