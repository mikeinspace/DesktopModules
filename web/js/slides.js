// A card of short talks: a list of them, then slides with a moving picture and a few words. Each subject is one card.
import { calm } from './calm.js';
import { draw } from './slides/tools.js';
import { el, fitCanvas, icon, roundRect, stillness, store } from './ui.js';

/** The list shows this many talks at a time. */
export const shown = 4;
/** Reads a saved place, or gives null for the list. */
export function readPlace(talks, value) {
  const talk = talks.findIndex(({ id }) => id === value?.talk);
  return talk >= 0 && Number.isInteger(value.at) && value.at >= 0 && value.at < talks[talk].slides.length ? { talk, at: value.at } : null;
}
/** The slide after or before this one. Past either end is the list. */
export function step(talks, { talk, at }, by) {
  const to = at + by;
  return to >= 0 && to < talks[talk].slides.length ? { talk, at: to } : null;
}

export const slideCard = ({ id, name, talks, pictures }) => ({
  id, name,
  html: `<div class="body slides"><div class="talks"></div><canvas aria-hidden="true"></canvas><button type="button" class="onward"></button><p aria-live="polite"></p>
    <div class="steps"><button type="button" class="last">${icon.back}</button><button type="button" class="count"></button><button type="button" class="after">${icon.forward}</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), canvas = $('canvas'), title = $('h2'), pages = Math.ceil(talks.length / shown);
    let place = readPlace(talks, store.get(id, null)), page = place ? Math.floor(place.talk / shown) : 0, time = 0, waited = 0;
    const onPage = () => talks.slice(page * shown, (page + 1) * shown);
    const paint = () => {
      const context = fitCanvas(canvas, 448, 280), clock = time + 1.6;
      // A slide fades in, but only where it can move.
      context.globalAlpha = stillness() ? 1 : Math.min(1, 0.15 + time * 3);
      if (place) draw(context, pictures[talks[place.talk].slides[place.at][0]], [0, 46, 448, 132], clock, talks[place.talk].colors);
      else onPage().forEach(({ emblem, colors }, i) => {
        const left = 18 + i % 2 * 210, top = 60 + Math.floor(i / 2) * 107;
        context.save();
        // The name goes below, so a picture stops short of it.
        roundRect(context, left, top, 202, 67, 18);
        context.clip();
        draw(context, pictures[emblem], [left + 55, top + 5, 92, 60], clock, colors);
        context.restore();
      });
    };
    // Thirty pictures a second look the same here as sixty, for half the work.
    const moving = calm(passed => {
      time += passed;
      waited += passed;
      if (passed && waited < 0.03) return;
      waited = 0;
      paint();
    });
    const show = () => {
      // With Reduce Motion the picture holds still at a moment that shows the idea.
      time = stillness() ? 4.6 : 0;
      const talk = place && talks[place.talk], first = !place?.at, end = place?.at === talk?.slides.length - 1;
      card.classList.toggle('talking', !!place);
      title.textContent = talk ? talk.name : name;
      title.classList.toggle('long', title.textContent.length > 16);
      if (talk) card.style.setProperty('--card', talk.back); else card.style.removeProperty('--card');
      $('.talks').hidden = !!place;
      $('.onward').hidden = $('p').hidden = !place;
      $('.steps').hidden = !place && pages < 2;
      $('p').textContent = talk ? talk.slides[place.at][1] : '';
      $('.count').textContent = talk ? `${place.at + 1}/${talk.slides.length}` : `${page + 1}/${pages}`;
      $('.count').setAttribute('aria-label', talk ? `Slide ${place.at + 1} of ${talk.slides.length}. All talks` : `Page ${page + 1} of ${pages}`);
      $('.count').disabled = !talk;
      $('.last').setAttribute('aria-label', !talk ? 'Previous talks' : first ? 'All talks' : 'Previous slide');
      $('.after').setAttribute('aria-label', !talk ? 'More talks' : end ? 'All talks' : 'Next slide');
      $('.onward').setAttribute('aria-label', end ? 'All talks' : 'Next slide');
      if (!talk) {
        $('.talks').replaceChildren(...onPage().map((item, i) => {
          const button = el('<button type="button"><span></span></button>');
          button.firstElementChild.textContent = item.name;
          button.style.background = item.back;
          button.onclick = () => go({ talk: page * shown + i, at: 0 });
          return button;
        }));
      }
      paint();
    };
    const go = to => {
      if (!to && place) page = Math.floor(place.talk / shown);
      place = to;
      if (place) store.set(id, { talk: talks[place.talk].id, at: place.at }); else store.remove(id);
      show();
    };
    const turn = by => () => { if (place) go(step(talks, place, by)); else { page = (page + by + pages) % pages; show(); } };
    $('.last').onclick = turn(-1);
    $('.after').onclick = $('.onward').onclick = turn(1);
    $('.count').onclick = () => go(null);
    show();
    return {
      show: moving.show, hide: moving.hide, remove: moving.hide,
      options: () => place ? [
        ['Read the whole talk', () => { const { name: heading, slides } = talks[place.talk]; app.sheet(heading, name, slides.map(([, words]) => Object.assign(document.createElement('p'), { textContent: words }))); }],
        ['All talks', () => { go(null); app.close(); }],
      ] : [],
    };
  },
});
