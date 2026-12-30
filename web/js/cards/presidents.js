import { fitWords, icon, store } from '../ui.js';
import { about, choices, portraits, presidents } from '../people.js';

export { presidents };
/** A lathe pattern, as on engraved paper. */
const rose = r => 'M' + Array.from({ length: 180 }, (_, k) => {
  const turn = k * Math.PI / 90, reach = r * (1 + 0.16 * Math.cos(12 * turn + r / 9));
  return `${(330 + reach * Math.cos(turn)).toFixed(1)} ${(140 + reach * Math.sin(turn) * 0.92).toFixed(1)}`;
}).join('L') + 'Z';
const paper = `<svg class="paper" viewBox="0 0 448 280" aria-hidden="true"><path d="${Array.from({ length: 13 }, (_, i) => rose(30 + i * 13)).join('')}" fill="none" stroke="#2f6b4d" stroke-opacity=".26"/><rect x="7" y="7" width="434" height="266" rx="25" fill="none" stroke="#1d4a36" stroke-width="2"/></svg>`;

export default {
  id: 'presidents', name: 'US Presidents',
  html: `${paper}<div class="body"><b class="number"></b><div class="oval"><img alt="" draggable="false" hidden><button type="button" class="lost" hidden>Needs the internet the first time. Tap to retry.</button></div>
    <div class="bio"><h3></h3><div class="years"></div><div class="party"></div><p aria-live="polite"></p></div>
    <div class="two low steps"><button type="button" class="key small" aria-label="Earlier president">${icon.back}</button><button type="button" class="key quiz">Who’s this?</button><button type="button" class="key small" aria-label="Later president">${icon.forward}</button></div>
    <div class="names" hidden>${'<button type="button" class="key"></button>'.repeat(3)}</div>
    <div class="two low asking" hidden><span aria-live="polite"></span><button type="button" class="key done">Done</button><button type="button" class="key small another-face" aria-label="Next portrait">${icon.forward}</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), image = $('.oval img'), names = [...card.querySelectorAll('.names .key')];
    const show = portraits(image, $('.lost'), 'us', presidents);
    let at = Math.min(presidents.length - 1, Math.max(0, Math.round(store.get('presidents', 15)) || 0)), quiz = null, pick = null, right = 0, asked = 0, seen = false;
    const fit = () => { fitWords($('.bio p'), $('.steps')); };
    const draw = () => {
      const person = presidents[at], hidden = quiz && pick === null;
      $('.number').textContent = hidden ? '?' : person.number;
      $('.number').classList.toggle('long', !hidden && person.number.length > 2);
      image.alt = hidden ? 'Portrait of a president' : `Engraving of ${person.name}`;
      $('h3').textContent = person.name;
      $('h3').classList.toggle('long', person.name.length > 17);
      $('.years').textContent = person.years;
      $('.party').textContent = person.party;
      $('.bio p').textContent = person.fact;
      $('.bio').hidden = $('.steps').hidden = !!quiz;
      $('.names').hidden = $('.asking').hidden = !quiz;
      if (quiz) {
        names.forEach((button, i) => {
          const which = quiz[i];
          button.textContent = presidents[which].name;
          button.className = 'key' + (pick === null ? '' : which === at ? ' right' : which === pick ? ' wrong' : ' faded');
        });
        const won = pick === at;
        $('.asking span').textContent = pick === null ? asked ? `${right} of ${asked}` : 'Pick one' : `${won ? 'Yes!' : 'No.'} ${right} of ${asked}`;
      }
      fit();
      if (seen) show(at);
    };
    const step = by => { at = (at + by + presidents.length) % presidents.length; store.set('presidents', at); draw(); };
    const ask = () => {
      at = (at + 1 + Math.floor(Math.random() * (presidents.length - 1))) % presidents.length;
      quiz = choices(at, presidents.length, i => presidents[i].name);
      pick = null;
      draw();
    };
    const [earlier, later] = card.querySelectorAll('.steps .small');
    earlier.onclick = () => step(-1);
    later.onclick = () => step(1);
    $('.quiz').onclick = () => { right = asked = 0; ask(); };
    $('.another-face').onclick = ask;
    $('.done').onclick = () => { quiz = null; store.set('presidents', at); draw(); };
    names.forEach((button, i) => {
      button.onclick = () => {
        if (pick !== null) return;
        pick = quiz[i];
        asked += 1;
        if (pick === at) right += 1;
        draw();
      };
    });
    draw();
    return {
      show() { seen = true; fit(); show(at); },
      // The menu mustn't give the answer away.
      options: () => quiz && pick === null ? [] : [['Go to George Washington', () => { app.close(); quiz = null; at = 0; step(0); }], ['Go to today’s president', () => { app.close(); quiz = null; at = presidents.length - 1; step(0); }], about(app, presidents[at])],
    };
  },
};
