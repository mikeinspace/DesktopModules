import { store } from '../ui.js';
import { play, soundOption } from '../fidget.js';

/** Every game has the same nine half-lives, in seconds, in a new order. */
export const halves = [2, 2, 3, 3, 4, 5, 6, 7, 8];
/** How likely the cat is still alive after so many seconds. */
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

/** The four pictures: the open box each way, and the shut one, whose two are mixed by the odds. */
const picture = name => `<img class="${name}" src="extras/cat/${name}.webp" alt="" draggable="false">`;
const blade = 'M-3.500 -6.100A7 7 0 0 1 3.500 -6.100L7.500 -13A15 15 0 0 0 -7.500 -13z';
const box = `<div class="cat-box" role="img">${['seen-alive', 'seen-dead', 'maybe-alive', 'maybe-dead'].map(picture).join('')}<svg viewBox="0 0 216 201" aria-hidden="true"><rect x="38" y="151.500" width="140" height="37" rx="3" fill="#2a1608" opacity=".45"/><rect x="37" y="150" width="140" height="37" rx="3" fill="#f3c521"/><rect x="39.500" y="152.500" width="135" height="32" rx="1.500" fill="none" stroke="#1c1710" stroke-width="1.500"/><g transform="translate(55 168.500) scale(.76)" fill="#1c1710"><circle r="3.500"/><path d="${blade}"/><path d="${blade}" transform="rotate(120)"/><path d="${blade}" transform="rotate(240)"/></g><text x="71" y="174.500" font-size="16.500" font-weight="700" fill="#1c1710"></text></svg></div>`;

export default {
  id: 'cat', name: 'Schrödinger’s Cat',
  html: `<div class="body"><b class="box-count"></b>${box}<div class="tally"><strong></strong><p aria-live="polite"></p><button type="button" class="key"></button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), ghost = $('.maybe-dead'), button = $('.key');
    let game = readGame(store.get('cat', null)) ?? newGame(), best = Math.max(0, Math.round(store.get('cat.best', 0)) || 0);
    // A step is ready, shut, alive, dead or done. `waited` leaves out time spent out of view.
    let step = 'ready', waited = 0, since = null, tick = 0, words = '', treats = 0, record = false;
    const seconds = () => waited + (since === null ? 0 : (performance.now() - since) / 1000);
    const count = () => {
      const odds = chance(seconds(), game.order[game.box]);
      ghost.style.opacity = Math.sqrt(1 - odds) * 0.8;
      $('strong').textContent = `+${treatsAfter(seconds())}`;
    };
    const draw = () => {
      card.dataset.step = step;
      $('.box-count').textContent = step === 'done' ? 'Over' : `${game.box + 1} of 9`;
      $('.cat-box text').textContent = `Half-life ${game.order[game.box]} s`;
      $('.cat-box').setAttribute('aria-label', step === 'shut' ? 'A shut box. The cat inside is alive and dead at once.' : step === 'dead' ? 'The cat is dead.' : 'The cat is alive and well.');
      $('p').textContent = step === 'ready' ? game.box ? `${game.total} saved. Ready for the next box?` : 'Shut the lid and treats pile up.' : step === 'shut' ? `Alive and dead. ${game.total} saved.` : step === 'done' ? record ? 'treats. A new best!' : `treats. Best ${best}.` : words;
      button.textContent = { ready: 'Shut the lid', shut: 'Open it', done: 'Play again' }[step] ?? (game.box === 8 ? 'Final score' : 'Next box');
      if (step === 'shut') { count(); return; }
      ghost.style.opacity = '';
      $('strong').textContent = step === 'ready' || step === 'done' ? game.total : `+${treats}`;
    };
    const run = () => { if (since === null) { since = performance.now(); tick = setInterval(count, 100); } };
    const pause = () => { if (since !== null) { waited = seconds(); since = null; clearInterval(tick); } };
    const shut = () => { step = 'shut'; waited = 0; since = null; run(); play('rockerOn'); draw(); };
    /** The only place luck comes in: until this runs, the cat is both alive and dead. */
    const look = () => {
      pause();
      const odds = chance(waited, game.order[game.box]), won = Math.random() < odds;
      treats = won ? treatsAfter(waited) : 0;
      game.total += treats;
      step = won ? 'alive' : 'dead';
      words = `${won ? 'Alive!' : 'Dead.'} It was ${Math.round((won ? odds : 1 - odds) * 100)}% likely. ${game.total} saved.`;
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
      options: () => [['How it works', () => app.sheet('Schrödinger’s Cat', 'Each box has an atom, a Geiger counter, a hammer and a flask of poison. If the atom decays, the counter drops the hammer, the flask breaks and the cat dies. After one half-life the odds are even. In Erwin Schrödinger’s 1935 thought experiment, the cat counts as both alive and dead until someone looks. Open the box while it’s alive to keep the treats.', [])], ['Start a new game', () => { fresh(); app.close(); }], soundOption(app)],
    };
  },
};
