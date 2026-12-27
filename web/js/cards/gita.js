import { el, icon, store } from '../ui.js';
import book from '../gitadata.js';

export const chapters = book.chapters;
/** The first chapter follows the last. */
export const turned = (at, step) => (at + step + chapters.length) % chapters.length;
const wide = i => `extras/gita/wide${i + 1}.webp`;
const tall = i => `extras/gita/tall${i + 1}.webp`;
const line = (who, tag) => `<${tag} class="line ${who.toLowerCase()}"><img src="extras/gita/${who}.webp" alt="${who}"><span></span></${tag}>`;

export default {
  id: 'gita', name: 'Bhagavad Gita',
  html: `<img class="scene" alt=""><div class="turns"><button type="button" class="chapter"><b></b>${icon.chevron}</button><button type="button" class="turn-on" aria-label="Next chapter">${icon.forward}</button></div>
    <div class="body"><button type="button" class="talk">${line('Arjuna', 'span')}${line('Krishna', 'span')}</button><div class="chapters" role="group" aria-label="Chapters" hidden></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    let at = Math.min(chapters.length - 1, store.get('gita', 0)), listing = false;

    const draw = () => {
      const { title, question, answer } = chapters[at];
      if ($('.scene').getAttribute('src') !== wide(at)) $('.scene').src = wide(at);
      $('.arjuna span').textContent = question;
      $('.krishna span').textContent = answer;
      $('.talk').hidden = listing;
      $('.talk').setAttribute('aria-label', `${title}. Arjuna: ${question} Krishna: ${answer} Read the longer answer`);
      $('.chapter b').textContent = at + 1;
      $('.chapter').setAttribute('aria-label', `Chapter ${at + 1} of ${chapters.length}, choose a chapter`);
      $('.chapter').setAttribute('aria-expanded', listing);
      $('.chapters').hidden = !listing;
      if (!listing) return;
      $('.chapters').replaceChildren(...chapters.map(({ title: name }, i) => {
        const tile = el('<button type="button"><img alt=""><b></b></button>');
        tile.firstElementChild.src = tall(i);
        tile.lastElementChild.textContent = i + 1;
        tile.setAttribute('aria-label', `${i + 1}. ${name}`);
        if (i === at) tile.setAttribute('aria-current', 'true');
        tile.onclick = () => open(i);
        return tile;
      }));
    };
    const open = to => { at = to; listing = false; store.set('gita', at); draw(); };

    const read = () => {
      const { title, question, telling } = chapters[at];
      const scene = el('<img class="gita-scene" alt="">'), asks = el(line('Arjuna', 'div')), tells = el(line('Krishna', 'div'));
      scene.src = wide(at);
      scene.alt = `Old Indian painting for chapter ${at + 1}`;
      asks.lastElementChild.textContent = question;
      tells.lastElementChild.textContent = telling;
      const keys = el(`<div class="row reader-keys"><button type="button" aria-label="Previous chapter">${icon.back}</button><button type="button" aria-label="Next chapter">${icon.forward}</button></div>`);
      [-1, 1].forEach((step, i) => { keys.children[i].onclick = () => { open(turned(at, step)); read(); }; });
      app.sheet(`${at + 1}. ${title}`, '', [scene, asks, tells, keys]);
    };
    $('.talk').onclick = read;
    $('.chapter').onclick = () => { listing = !listing; draw(); };
    $('.turn-on').onclick = () => open(turned(at, 1));
    draw();
    return { options: () => [['Read the longer answer', read]] };
  },
};
