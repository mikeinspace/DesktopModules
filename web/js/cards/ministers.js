import { fitWords, icon, store } from '../ui.js';
import { about, fileOf, ministers, portraits } from '../people.js';

export { ministers };
const inks = ['#7a1f2b', '#24507a', '#6b3d14', '#3b3f63', '#17604f', '#8a2a14', '#7a1f4f', '#4a2f80', '#1c5a78'];
/** A stamp's outline, with a bite at every perforation. */
function edge(wide, high, across, down, bite) {
  const x = wide / across, y = high / down, side = (count, part) => Array.from({ length: count }, (_, i) => part(i)).join('');
  return 'M0 0' + side(across, i => `H${(i * x + x / 2 - bite).toFixed(2)}a${bite} ${bite} 0 0 0 ${2 * bite} 0`) + `H${wide}`
    + side(down, i => `V${(i * y + y / 2 - bite).toFixed(2)}a${bite} ${bite} 0 0 0 0 ${2 * bite}`) + `V${high}`
    + side(across, i => `H${(wide - i * x - x / 2 + bite).toFixed(2)}a${bite} ${bite} 0 0 0 ${-2 * bite} 0`) + 'H0'
    + side(down, i => `V${(high - i * y - y / 2 + bite).toFixed(2)}a${bite} ${bite} 0 0 0 0 ${-2 * bite}`) + 'Z';
}
const mark = '<svg class="postmark" viewBox="0 0 92 92" aria-hidden="true"><g fill="none" stroke="#1c2630" stroke-opacity=".82" stroke-width="2.400"><circle cx="46" cy="46" r="38"/><circle cx="46" cy="46" r="31" stroke-width="1.400"/></g><text x="46" y="54" text-anchor="middle" font-size="24" font-weight="700" fill="#1c2630" fill-opacity=".88"></text></svg>';

export default {
  id: 'ministers', name: 'Canadian PMs',
  html: `<div class="body"><div class="one"><div class="stamp"><svg viewBox="0 0 160 200" aria-hidden="true"><path d="${edge(160, 200, 10, 12, 4.6)}" fill="#fbf8f0"/></svg><img alt="" draggable="false" hidden><button type="button" class="lost" hidden>Needs the internet the first time. Tap to retry.</button><b></b>${mark}</div>
    <div class="bio"><h3></h3><div class="years"></div><div class="party"></div><p aria-live="polite"></p></div>
    <div class="two low"><button type="button" class="key small" aria-label="Earlier prime minister">${icon.back}</button><button type="button" class="key open">Album</button><button type="button" class="key small" aria-label="Later prime minister">${icon.forward}</button></div></div>
    <div class="album" hidden>${ministers.map(({ name }) => `<button type="button" aria-label="${name}"><svg viewBox="0 0 46 62" aria-hidden="true"><path d="${edge(46, 62, 6, 8, 2)}" fill="#fbf8f0"/></svg></button>`).join('')}</div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), image = $('.stamp img'), album = [...card.querySelectorAll('.album button')];
    const show = portraits(image, $('.lost'), 'pm', ministers);
    let at = Math.min(ministers.length - 1, Math.max(0, Math.round(store.get('ministers', 6)) || 0)), all = false, seen = false;
    const fit = () => { fitWords($('.bio p'), $('.low')); };
    const draw = () => {
      const person = ministers[at];
      card.style.setProperty('--tint', inks[at % inks.length]);
      $('.stamp b').textContent = person.number;
      $('.postmark text').textContent = person.first;
      image.alt = `Stamp of ${person.name}`;
      $('h3').textContent = person.name;
      $('h3').classList.toggle('long', person.name.length > 17);
      $('.years').textContent = person.years;
      $('.party').textContent = person.party;
      $('.bio p').textContent = person.fact;
      $('.one').hidden = all;
      $('.album').hidden = !all;
      album.forEach((button, i) => {
        if (i === at) button.setAttribute('aria-current', 'true'); else button.removeAttribute('aria-current');
        if (!all || button.querySelector('img')) return;
        const small = new Image();
        small.alt = '';
        // Without the internet the stamp shows its number, and tries again next time.
        small.onerror = () => small.replaceWith(Object.assign(document.createElement('span'), { textContent: i + 1 }));
        button.querySelector('span')?.remove();
        small.src = fileOf('pm', ministers[i]);
        button.append(small);
      });
      fit();
      if (seen && !all) show(at);
    };
    const step = by => { at = (at + by + ministers.length) % ministers.length; store.set('ministers', at); draw(); };
    const [earlier, later] = card.querySelectorAll('.one .small');
    earlier.onclick = () => step(-1);
    later.onclick = () => step(1);
    $('.open').onclick = () => { all = true; draw(); album[at].focus({ preventScroll: true }); };
    album.forEach((button, i) => { button.onclick = () => { all = false; at = i; step(0); $('.open').focus({ preventScroll: true }); }; });
    draw();
    return {
      show() { seen = true; fit(); if (!all) show(at); },
      options: () => [[all ? 'Close the album' : 'Open the album', () => { app.close(); all = !all; draw(); }], ['Go to today’s prime minister', () => { app.close(); all = false; at = ministers.length - 1; step(0); }], about(app, ministers[at])],
    };
  },
};
