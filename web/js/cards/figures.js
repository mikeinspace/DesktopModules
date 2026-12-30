import { fitWords, store } from '../ui.js';
import { about, figures, portraits } from '../people.js';

export { figures };
const tabs = ['Life', 'Legacy', 'Fact'];
const first = Math.max(0, figures.findIndex(({ id }) => id === 'newton'));

export default {
  id: 'figures', name: 'Historical Figures',
  html: `<img class="face" alt="" draggable="false" hidden><div class="body"><button type="button" class="lost" hidden>Needs the internet the first time. Tap to retry.</button>
    <div class="front"><h3></h3><div class="years"></div><p aria-live="polite"></p></div>
    <div class="story" hidden><h3></h3><p aria-live="polite"></p></div>
    <div class="two low travel"><input type="range" min="0" max="${figures.length - 1}" step="1" aria-label="Move through time"><button type="button" class="key open">Story</button></div>
    <div class="two low parts" hidden>${tabs.map(name => `<button type="button" class="key">${name}</button>`).join('')}<button type="button" class="key shut">Portrait</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), slider = $('input'), parts = [...card.querySelectorAll('.parts .key:not(.shut)')];
    const show = portraits($('.face'), $('.lost'), 'hf', figures);
    const found = figures.findIndex(({ id }) => id === store.get('figures', ''));
    let at = found < 0 ? first : found, part = -1;
    const fit = () => { if (part < 0) fitWords($('.front p'), $('.travel')); else fitWords($('.story p'), $('.parts')); };
    const draw = () => {
      const person = figures[at], reading = part >= 0;
      card.style.setProperty('--tone', person.color);
      card.classList.toggle('storied', reading);
      for (const heading of card.querySelectorAll('h3')) { heading.textContent = person.name; heading.classList.toggle('long', person.name.length > 17); }
      $('.years').textContent = person.years;
      $('.front p').textContent = person.claim;
      $('.story p').textContent = [person.life, person.legacy, person.fact][Math.max(0, part)];
      $('.front').hidden = $('.travel').hidden = reading;
      $('.story').hidden = $('.parts').hidden = !reading;
      parts.forEach((button, i) => button.setAttribute('aria-pressed', i === part));
      slider.value = at;
      slider.setAttribute('aria-valuetext', `${person.name}, ${person.years}`);
      $('.face').alt = `Portrait of ${person.name}`;
      fit();
      if (seen) show(at);
    };
    let seen = false;
    const move = to => { at = to; store.set('figures', figures[at].id); draw(); };
    slider.oninput = () => move(Number(slider.value));
    $('.open').onclick = () => { part = 0; draw(); };
    $('.shut').onclick = () => { part = -1; draw(); };
    parts.forEach((button, i) => { button.onclick = () => { part = i; draw(); }; });
    draw();
    const step = by => () => { app.close(); part = -1; move((at + by + figures.length) % figures.length); };
    return {
      show() { seen = true; fit(); show(at); },
      options: () => [['Surprise me', step(1 + Math.floor(Math.random() * (figures.length - 1)))], ['Next in time', step(1)], ['Previous in time', step(-1)], about(app, figures[at])],
    };
  },
};
