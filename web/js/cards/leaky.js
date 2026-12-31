import { icon, store } from '../ui.js';
import { play, soundOption } from '../fidget.js';
import { audio } from '../sound.js';

export const columns = 4, falls = 4, lives = 3;
/** Drips fall one place at a time, and a bucket under the last place catches them. */
export class LeakyRoof {
  constructor() { Object.assign(this, { bucket: 1, drops: [], score: 0, missed: 0, beats: 0 }); }
  get over() { return this.missed >= lives; }
  /** Seconds until the next move, which get shorter as the score goes up. */
  get pace() { return Math.max(0.24, 0.62 - this.score * 0.009); }
  move(by) { this.bucket = Math.min(columns - 1, Math.max(0, this.bucket + by)); }
  /** Moves every drip on and says what happened: 'caught', 'missed', 'tick' or nothing. */
  step(random = Math.random) {
    if (this.over) return null;
    let caught = 0, missed = 0;
    const falling = [];
    for (const [column, fall] of this.drops) {
      if (fall < falls - 1) falling.push([column, fall + 1]);
      else if (column === this.bucket) caught++; else missed++;
    }
    this.score += caught;
    this.missed += missed;
    this.beats++;
    if (this.beats % (this.score > 25 ? 2 : 3) === 1) {
      // Two drips in a row are never too far apart to catch both.
      const last = falling.at(-1)?.[0] ?? this.bucket;
      const near = Array.from({ length: columns }, (_, i) => i).filter(i => Math.abs(i - last) < 3);
      falling.push([near[Math.floor(random() * near.length)], 0]);
    }
    this.drops = falling;
    return missed ? 'missed' : caught ? 'caught' : falling.length ? 'tick' : null;
  }
}
/** The strokes of one seven-part number, whose left edge is at x. */
export function segments(number, x) {
  const flat = (a, b) => `M${x + a + 2} ${b}h9l2 2-2 2h-9l-2-2z`, tall = (a, b) => `M${x + a} ${b}l2 2v7l-2 2-2-2v-7z`;
  const parts = { a: flat(1, 4), b: tall(15, 7), c: tall(15, 19), d: flat(1, 28), e: tall(1, 19), f: tall(1, 7), g: flat(1, 16) };
  return [...['abcdef', 'bc', 'abged', 'abgcd', 'fgbc', 'afgcd', 'afgedc', 'abc', 'abcdefg', 'abcdfg'][number]].map(part => parts[part]).join('');
}
const xs = [26, 78, 130, 182], places = [124, 146, 176, 198], each = (count, make) => Array.from({ length: count }, (_, i) => make(i)).join('');
const drop = (column, fall) => `<use href="#lk-drop" x="${xs[column]}" y="${74 + fall * 21}"/>`, man = column => `<use href="#lk-man" x="${xs[column]}" y="162"/>`;

export default {
  id: 'leaky', name: 'Leaky Roof',
  html: `<div class="body"><div class="bezel"><svg viewBox="0 0 224 192" role="img"><defs><g id="lk-drop"><path d="M0-10C5-2 7 1 7 4a7 7 0 0 1-14 0C-7 1-5-2 0-10z"/></g><g id="lk-man"><path d="M-17-34h34l-5 17h-24z"/><path d="M-14-17L-7-4M14-17L7-4" stroke="currentColor" stroke-width="4" stroke-linecap="round" fill="none"/><circle cy="-8" r="7"/><path d="M-8 1h16l2 14h-6l1 11h-4l-1-10-1 10h-4l1-11h-6z"/></g></defs>
    <g opacity=".09"><path d="${places.map(x => segments(8, x)).join('')}"/>${each(columns, c => each(falls, f => drop(c, f)) + man(c))}</g><path d="M0 47h224v5H0zM20 52l6 7 6-7zM72 52l6 7 6-7zM124 52l6 7 6-7zM176 52l6 7 6-7zM0 188h224v4H0z"/><path d="${each(9, i => `M${6 + i * 24} 45l12-9`)}" stroke="currentColor" stroke-width="3"/><g class="live"></g></svg></div>
    <button type="button" class="key start"></button><i class="holes" aria-hidden="true"></i><button type="button" class="push left" aria-label="Move left">${icon.back}</button><button type="button" class="push right" aria-label="Move right">${icon.forward}</button></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), live = $('.live'), picture = $('.bezel svg');
    let game = null, timer, playing = false, shown = false, best = store.get('leaky.best', 0);
    const draw = () => {
      const now = new Date(), hour = now.getHours() % 12 || 12, minute = now.getMinutes();
      const clock = !game, score = game?.score ?? 0;
      const digits = clock ? [hour > 9 ? 1 : null, hour % 10, Math.floor(minute / 10), minute % 10] : [100, 10, 1].map(size => score >= size || size === 1 ? Math.floor(score / size) % 10 : null);
      const from = clock ? 0 : 1, drops = game?.drops ?? [[2, 1], [0, 2]];
      live.innerHTML = `<path d="${digits.map((digit, i) => digit === null ? '' : segments(digit, places[i + from])).join('')}${clock ? 'M166 12h5v5h-5zM166 21h5v5h-5z' : ''}"/>${each(game?.missed ?? 0, i => `<path transform="translate(${18 + i * 28} 18)" d="M0-9l3 6 7-1-5 5 4 6-7-2-2 6-3-6-7 1 5-5-4-6 7 2z"/>`)}${drops.map(([column, fall]) => drop(column, fall)).join('')}${man(game?.bucket ?? 1)}`;
      picture.setAttribute('aria-label', clock ? `Time ${hour}:${String(minute).padStart(2, '0')}` : `Score ${score}, ${game.missed} missed${game.over ? `, game over, best ${best}` : ''}`);
      $('.start').textContent = playing ? 'Pause' : game && !game.over ? 'Go on' : 'Start';
      card.querySelectorAll('.push').forEach(button => { button.disabled = !playing; });
    };
    const next = () => {
      clearTimeout(timer);
      if (!shown) return;
      timer = setTimeout(() => {
        if (playing) {
          const happened = game.step();
          if (happened) play(happened);
          if (game.over) {
            playing = false;
            if (game.score > best) { best = game.score; store.set('leaky.best', best); app.toast(`Best score: ${best}`); }
            // The score stays for a while, then the time comes back.
            timer = setTimeout(() => { if (game?.over) game = null; draw(); next(); }, 20_000);
            draw();
            return;
          }
        }
        draw();
        next();
      }, playing ? game.pace * 1000 : 1000);
    };
    const pause = () => { if (playing) { playing = false; draw(); next(); } };
    const start = () => {
      if (playing) { pause(); return; }
      audio();
      if (!game || game.over) game = new LeakyRoof();
      playing = true;
      draw(); next();
    };
    const move = by => { if (playing) { game.move(by); draw(); } };
    $('.start').onclick = start;
    // Moving on the press, not the release, keeps up with quick thumbs.
    for (const [side, by] of [['.left', -1], ['.right', 1]]) {
      const button = $(side);
      button.addEventListener('pointerdown', event => { if (!event.button) move(by); });
      button.onclick = event => { if (!event.detail) move(by); };
    }
    card.addEventListener('keydown', event => {
      const by = { ArrowLeft: -1, ArrowRight: 1 }[event.key];
      if (by && playing) { event.preventDefault(); event.stopPropagation(); move(by); }
    });
    draw();
    return { show() { shown = true; if (game?.over) game = null; draw(); next(); }, hide() { pause(); shown = false; clearTimeout(timer); }, cover: pause, remove() { playing = false; shown = false; clearTimeout(timer); }, options: () => [...best ? [[`Clear best score (${best})`, () => { best = 0; store.remove('leaky.best'); app.close(); }]] : [], soundOption(app)] };
  },
};
