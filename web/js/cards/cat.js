import { store } from '../ui.js';
import { play, soundOption } from '../fidget.js';

/** Every game has the same nine half-lives, in seconds, in a new order. */
export const halves = [2, 2, 3, 3, 4, 5, 6, 7, 8];
/** How likely the cat is still awake after so many seconds. */
export const chance = (seconds, half) => 2 ** (-seconds / half);
export const treatsAfter = seconds => Math.floor(seconds * 3);
export function newGame(random = Math.random) {
  const order = [...halves];
  for (let i = order.length - 1; i; i--) { const j = Math.floor(random() * (i + 1)); [order[i], order[j]] = [order[j], order[i]]; }
  return { order, box: 0, total: 0 };
}
/** A saved game, or null if it can't be read. */
export function readGame(saved) {
  const { order, box, total } = saved ?? {};
  const fair = Array.isArray(order) && [...order].sort((a, b) => a - b).join() === halves.join();
  return fair && Number.isInteger(box) && box >= 0 && box < halves.length && Number.isInteger(total) && total >= 0 ? { order: [...order], box, total } : null;
}

const fur = '#f08a35', dark = '#b9551a', cream = '#ffe3c0';
const awake = `<path d="M146 128c26 4 34-16 26-32-4-9 4-14 9-8" fill="none" stroke="${fur}" stroke-width="11" stroke-linecap="round"/><path d="M76 138c-3-30 8-54 32-54s35 24 32 54z" fill="${fur}"/><path d="M92 138c-2-20 4-34 16-34s18 14 16 34z" fill="${cream}"/><path d="M80 112l10 3M79 122l10 2M136 112l-10 3M137 122l-10 2" stroke="${dark}" stroke-width="4" stroke-linecap="round"/><ellipse cx="96" cy="136" rx="11" ry="6" fill="${cream}"/><ellipse cx="120" cy="136" rx="11" ry="6" fill="${cream}"/><path d="M77 62l-3-30 24 13h20l24-13-3 30c4 22-12 34-31 34s-35-12-31-34z" fill="${fur}" stroke="${fur}" stroke-width="4" stroke-linejoin="round"/><path d="M80 50l-1-11 10 6zM136 50l1-11-10 6z" fill="#ffb3a0"/><path d="M108 46v11M99 47l2 8M117 47l-2 8" stroke="${dark}" stroke-width="4" stroke-linecap="round"/><ellipse cx="108" cy="82" rx="15" ry="10" fill="${cream}"/><ellipse cx="93" cy="67" rx="8.500" ry="9.500" fill="#d9f26b"/><ellipse cx="123" cy="67" rx="8.500" ry="9.500" fill="#d9f26b"/><ellipse cx="93" cy="67" rx="3.400" ry="8" fill="#1d1420"/><ellipse cx="123" cy="67" rx="3.400" ry="8" fill="#1d1420"/><path d="M104 77h8l-4 4z" fill="#8a2f2f"/><path d="M108 81c0 5-7 6-9 2M108 81c0 5 7 6 9 2" fill="none" stroke="#5a2a1a" stroke-width="2" stroke-linecap="round"/><path d="M88 80l-20-3M88 84l-19 4M128 80l20-3M128 84l19 4" stroke="#fff" stroke-opacity=".75" stroke-width="1.800" stroke-linecap="round"/>`;
const asleep = (coat, stripe, muzzle) => `<path d="M52 122c0-26 26-40 58-40 36 0 58 16 58 38 0 14-14 20-34 20H80c-18 0-28-6-28-18z" fill="${coat}"/><path d="M118 84l-3 13M133 88l-5 12M147 95l-7 11" stroke="${stripe}" stroke-width="5" stroke-linecap="round"/><path d="M164 122c0 16-26 18-52 16" fill="none" stroke="${stripe}" stroke-width="11" stroke-linecap="round"/><path d="M45 104l-1-22 17 9h16l17-9-1 22c2 18-10 27-24 27s-26-9-24-27z" fill="${coat}" stroke="${coat}" stroke-width="4" stroke-linejoin="round"/><path d="M69 92v8M62 93l1 6M76 93l-1 6" stroke="${stripe}" stroke-width="3.500" stroke-linecap="round"/><ellipse cx="69" cy="120" rx="12" ry="8" fill="${muzzle}"/><path d="M51 110q6 5 11 0M76 110q6 5 11 0" fill="none" stroke="#2a1420" stroke-width="3" stroke-linecap="round"/><path d="M66 115h6l-3 3z" fill="#7a2c3a"/><path d="M100 72h10l-10 11h10M120 50h14l-14 15h14" fill="none" stroke="#e9f0ff" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>`;
const box = `<svg class="cat-box" viewBox="0 0 216 201" role="img"><ellipse cx="108" cy="190" rx="98" ry="9" fill="#3d1230" opacity=".25"/><path class="flaps" d="M20 38L2 12l84-7 22 33zM196 38l18-26-84-7-22 33z" fill="#dba362" stroke="#8f5a22" stroke-width="2.500" stroke-linejoin="round"/>
  <rect x="20" y="36" width="176" height="152" rx="5" fill="#c98a45"/><rect class="inside" x="32" y="38" width="152" height="104"/><g class="wide-awake">${awake}</g><g class="maybe">${asleep('#7f9cff', '#4c63c9', '#dfe6ff')}</g><g class="nap">${asleep(fur, dark, cream)}</g>
  <rect x="20" y="140" width="176" height="48" fill="#d69a54"/><path d="M20 140h176" stroke="#8f5a22" stroke-width="2.500"/><rect x="20" y="36" width="176" height="152" rx="5" fill="none" stroke="#8f5a22" stroke-width="2.500"/><g class="lid"><rect x="13" y="26" width="190" height="20" rx="4" fill="#dba362" stroke="#8f5a22" stroke-width="2.500"/><rect x="92" y="26" width="32" height="27" fill="#f4e3b8" opacity=".9"/></g>
  <g transform="translate(46 164)" fill="none" stroke="#7a4a1a" stroke-width="2.500"><ellipse rx="17" ry="6"/><ellipse rx="17" ry="6" transform="rotate(60)"/><ellipse rx="17" ry="6" transform="rotate(120)"/><circle r="3.500" fill="#7a4a1a"/></g><text x="69" y="172" font-size="20.600" font-weight="700" fill="#5a3210"></text></svg>`;

export default {
  id: 'cat', name: 'Schrödinger’s Cat',
  html: `<div class="body"><b class="box-count"></b>${box}<div class="tally"><strong></strong><p aria-live="polite"></p><button type="button" class="key"></button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), up = $('.wide-awake'), maybe = $('.maybe'), button = $('.key');
    let game = readGame(store.get('cat', null)) ?? newGame(), best = Math.max(0, Math.round(store.get('cat.best', 0)) || 0);
    // A step is ready, shut, awake, asleep or done. `waited` leaves out time spent out of view.
    let step = 'ready', waited = 0, since = null, tick = 0, words = '', treats = 0, record = false;
    const seconds = () => waited + (since === null ? 0 : (performance.now() - since) / 1000);
    const count = () => {
      const odds = chance(seconds(), game.order[game.box]);
      up.style.opacity = Math.sqrt(odds) * 0.92;
      maybe.style.opacity = Math.sqrt(1 - odds) * 0.92;
      $('strong').textContent = `+${treatsAfter(seconds())}`;
    };
    const draw = () => {
      card.dataset.step = step;
      $('.box-count').textContent = step === 'done' ? 'Over' : `${game.box + 1} of 9`;
      $('.cat-box text').textContent = `Half-life ${game.order[game.box]} s`;
      $('.cat-box').setAttribute('aria-label', step === 'shut' ? 'A shut box. The cat inside is awake and asleep at once.' : step === 'asleep' ? 'The cat is fast asleep.' : 'The cat is wide awake.');
      $('p').textContent = step === 'ready' ? game.box ? `${game.total} saved. Ready for the next box?` : 'Shut the lid and treats pile up.' : step === 'shut' ? `Awake and asleep. ${game.total} saved.` : step === 'done' ? record ? 'treats. A new best!' : `treats. Best ${best}.` : words;
      button.textContent = { ready: 'Shut the lid', shut: 'Open it', done: 'Play again' }[step] ?? (game.box === 8 ? 'Final score' : 'Next box');
      if (step === 'shut') { count(); return; }
      up.style.opacity = maybe.style.opacity = '';
      $('strong').textContent = step === 'ready' || step === 'done' ? game.total : `+${treats}`;
    };
    const run = () => { if (since === null) { since = performance.now(); tick = setInterval(count, 100); } };
    const pause = () => { if (since !== null) { waited = seconds(); since = null; clearInterval(tick); } };
    const shut = () => { step = 'shut'; waited = 0; since = null; run(); play('rockerOn'); draw(); };
    /** The only place luck comes in: until this runs, the cat is neither awake nor asleep. */
    const look = () => {
      pause();
      const odds = chance(waited, game.order[game.box]), won = Math.random() < odds;
      treats = won ? treatsAfter(waited) : 0;
      game.total += treats;
      step = won ? 'awake' : 'asleep';
      words = `${won ? 'Awake!' : 'Asleep.'} It was ${Math.round((won ? odds : 1 - odds) * 100)}% likely. ${game.total} saved.`;
      if (game.box === 8) {
        record = game.total > best;
        if (record) { best = game.total; store.set('cat.best', best); }
        store.remove('cat');
      } else store.set('cat', { ...game, box: game.box + 1 });
      play(won ? 'bead' : 'settle');
      draw();
    };
    const fresh = () => { pause(); game = newGame(); store.remove('cat'); step = 'ready'; draw(); };
    button.onclick = () => {
      if (step === 'ready') shut();
      else if (step === 'shut') look();
      else if (step === 'done') fresh();
      else if (game.box === 8) { step = 'done'; draw(); } else { game.box += 1; shut(); }
    };
    draw();
    return {
      show() { if (step === 'shut') run(); },
      hide: pause,
      remove: pause,
      options: () => [['Start a new game', () => { fresh(); app.close(); }], soundOption(app)],
    };
  },
};
