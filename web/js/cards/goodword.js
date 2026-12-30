import { icon } from '../ui.js';
import { dayKey } from '../calm.js';
import { hush, say } from '../speech.js';
import data from '../learndata.js';

export const { words } = data;
/** The same word all day, by this phone's calendar. The Mac picks the same one. */
export const wordFor = day => (Math.round(Date.parse(day + 'T00:00:00Z') / 86_400_000) * 5 % words.length + words.length) % words.length;
const tabs = ['Meaning', 'Origin', 'In use'];

export default {
  id: 'goodword', name: 'Good Word',
  html: `<div class="body"><div class="headword"></div><div class="how"></div><p aria-live="polite"></p><div class="two low">${tabs.map(name => `<button type="button" class="key">${name}</button>`).join('')}<button type="button" class="key small hear" aria-label="Hear it">${icon.sound}</button><button type="button" class="key small another" aria-label="Another word">${icon.forward}</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), buttons = [...card.querySelectorAll('.key:not(.small)')];
    let day = dayKey(), at = wordFor(day), tab = 0;
    const draw = () => {
      const word = words[at];
      $('.headword').textContent = word.word;
      $('.how').textContent = `${word.say} · ${word.kind}`;
      $('p').textContent = [word.means, word.from, `“${word.used}”`][tab];
      buttons.forEach((button, i) => button.setAttribute('aria-pressed', i === tab));
    };
    buttons.forEach((button, i) => { button.onclick = () => { tab = i; draw(); }; });
    $('.hear').onclick = () => say(words[at].word, 'en-US', 'English', app);
    $('.another').onclick = () => { at = (at + 1) % words.length; tab = 0; draw(); };
    draw();
    return {
      show() { if (day !== dayKey()) { day = dayKey(); at = wordFor(day); tab = 0; draw(); } },
      hide: hush, remove: hush,
      options: () => [['Back to today’s word', () => { at = wordFor(day); tab = 0; draw(); app.close(); }]],
    };
  },
};
