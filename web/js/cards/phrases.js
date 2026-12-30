import { icon, store } from '../ui.js';
import { hush, say } from '../speech.js';
import data from '../learndata.js';

/** Each language is a name, a code and two letters. A phrase's `says` has one entry for each, with how it sounds. */
export const { languages, phrases } = data;

export default {
  id: 'phrases', name: 'Phrase Book',
  html: `<div class="body"><div class="row"><button type="button" class="last" aria-label="Previous phrase">${icon.back}</button><span></span><button type="button" class="after" aria-label="Next phrase">${icon.forward}</button></div>
    <div class="spoken"><b aria-live="polite"></b><span></span><button type="button" aria-label="Hear it">${icon.sound}</button></div>
    <div class="two low">${languages.map(([name, , short]) => `<button type="button" class="key" aria-label="${name}">${short}</button>`).join('')}</div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), keys = [...card.querySelectorAll('.key')];
    let at = 0, language = Math.max(0, languages.findIndex(([name]) => name === store.get('phrases', 'French')));
    const draw = () => {
      const [text, how] = phrases[at].says[language], line = $('b'), wide = [...text].reduce((sum, letter) => sum + (letter > '\u2fff' ? 1.9 : 1), 0);
      $('.row span').textContent = phrases[at].en;
      line.textContent = text;
      line.lang = languages[language][1];
      line.className = wide > 22 ? 'longest' : wide > 15 ? 'long' : '';
      $('.spoken span').textContent = how;
      keys.forEach((key, i) => key.setAttribute('aria-pressed', i === language));
    };
    const turn = by => () => { at = (at + by + phrases.length) % phrases.length; draw(); };
    $('.last').onclick = turn(-1);
    $('.after').onclick = turn(1);
    $('.spoken button').onclick = () => say(phrases[at].says[language][0], languages[language][1], languages[language][0], app);
    keys.forEach((key, i) => { key.onclick = () => { language = i; store.set('phrases', languages[i][0]); draw(); }; });
    draw();
    return { hide: hush, remove: hush };
  },
};
