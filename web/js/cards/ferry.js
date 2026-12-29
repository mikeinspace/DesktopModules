import { store } from '../ui.js';
import { Voyage } from '../ferry.js';

export default {
  id: 'ferry', name: 'Night Ferry',
  html: `<div class="monitor"><div class="glow"><div class="told" aria-live="polite"><p class="asked"></p><p class="answer"></p></div><form><span aria-hidden="true">&gt;</span><input aria-label="Command" autocomplete="off" autocorrect="off" autocapitalize="none" spellcheck="false" enterkeyhint="go" maxlength="40"><button type="submit">Enter</button></form></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), field = $('input');
    let voyage = Voyage.read(store.get('ferry', null)) ?? new Voyage(), asked = '';
    const draw = () => {
      $('.asked').textContent = asked ? '> ' + asked : '';
      $('.answer').textContent = voyage.text;
      field.placeholder = voyage.moves || voyage.home ? '' : 'type help';
    };
    $('form').onsubmit = event => {
      event.preventDefault();
      const typed = field.value.trim();
      if (!typed && !voyage.home) return;
      voyage.enter(typed);
      asked = voyage.moves ? typed : '';
      field.value = '';
      if (voyage.home) store.set('ferry.best', Math.min(voyage.moves, store.get('ferry.best', Infinity) ?? Infinity));
      store.set('ferry', voyage.saved);
      draw();
    };
    $('.told').onclick = () => field.focus({ preventScroll: true });
    const restart = () => {
      const before = voyage;
      voyage = new Voyage(); asked = '';
      store.set('ferry', voyage.saved);
      draw(); app.close();
      if (before.moves) app.toast('New voyage', 'Undo', () => { voyage = before; store.set('ferry', voyage.saved); draw(); });
    };
    draw();
    const best = () => store.get('ferry.best', 0);
    return { hide: () => field.blur(), options: () => [[best() ? `Start again (best: ${best()} moves)` : 'Start again', restart]] };
  },
};
