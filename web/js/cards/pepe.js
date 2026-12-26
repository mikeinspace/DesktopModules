import { el, fitText, icon, store } from '../ui.js';
import data from '../pepedata.js';

export const cards = data.cards.map(([name, series, number, kind, artist]) => ({ name, series, number, artist,
  art: data.bundled.includes(name) ? `extras/pepe/${name}.webp` : `https://rarepepes.com/wp-content/assets/rarepepe/${name}.${kind}` }));
const byName = new Map(cards.map(card => [card.name, card]));
export const pageOf = name => 'https://pepe.wtf/asset/' + name;

const decks = new Map();
/** Every card once, in an order that only the round decides. */
function deck(round) {
  if (decks.has(round)) return decks.get(round);
  let seed = Math.imul(round, 0x9e3779b1) + 283 | 0;
  const random = () => {
    seed = seed + 0x6d2b79f5 | 0;
    let mixed = Math.imul(seed ^ seed >>> 15, 1 | seed);
    mixed = mixed + Math.imul(mixed ^ mixed >>> 7, 61 | mixed) ^ mixed;
    return ((mixed ^ mixed >>> 14) >>> 0) / 2 ** 32;
  };
  const order = cards.map((_, i) => i);
  for (let i = order.length - 1; i > 0; i--) {
    const other = Math.floor(random() * (i + 1));
    [order[i], order[other]] = [order[other], order[i]];
  }
  decks.set(round, order);
  return order;
}

/** A new card each local day, with every card seen once before any comes back. The Mac app shuffles in its own order. */
export function daily(date) {
  const days = Math.round((Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) - Date.UTC(2026, 11, 13)) / 86_400_000);
  const round = Math.floor(days / cards.length), at = days - round * cards.length, order = deck(round);
  // The same card never comes up two days running.
  return cards[order[at < 2 && order[0] === deck(round - 1).at(-1) ? 1 - at : at]];
}

const outline = 'M25 297C24 246 -36 230 52 121C45 12 99 58 192 14C299 -28 328 58 423 47C487 41 503 63 504 126C532 200 594 179 585 269C577 298 534 338 515 375C480 449 432 468 411 520C378 573 318 592 228 615C124 622 84 585 51 498L58 290Z';
const lines = 'M25 297C24 246 -36 230 52 121C45 12 99 58 192 14C299 -28 328 58 423 47C487 41 503 63 504 126C532 200 594 179 585 269C577 298 534 338 515 375C480 449 432 468 411 520C378 573 318 592 228 615C124 622 84 585 51 498L58 290ZM58 288C61 234 52 208 69 177C138 180 121 89 192 99C230 104 256 84 279 74C332 108 360 117 407 127C437 200 359 195 392 290C444 386 368 365 387 449C434 499 419 365 451 343C477 326 522 325 515 375M457 404C461 384 460 364 491 363M79 124C94 86 129 66 165 64M366 99C398 113 433 96 449 82M159 146C246 166 265 109 370 175M75 244C112 200 139 211 160 224M232 205C285 200 321 206 343 240M24 302C51 280 124 283 165 309C153 387 123 390 59 385C25 383 21 343 24 302M165 309L192 312M192 298C293 270 345 311 330 364C324 397 243 389 217 376C195 367 189 327 192 298M329 324L420 302M65 291C70 333 128 323 148 308M217 294C228 335 285 328 303 304M88 303a9 9 0 1 0 18 0a9 9 0 1 0 -18 0M94 303a3 3 0 1 0 6 0a3 3 0 1 0 -6 0M242 303a9 9 0 1 0 18 0a9 9 0 1 0 -18 0M248 303a3 3 0 1 0 6 0a3 3 0 1 0 -6 0M134 374C103 439 152 397 156 422M217 376C257 441 201 432 183 409M129 420L82 484M237 413C262 461 283 488 273 508M86 508C125 490 117 408 269 518M112 487C135 458 191 474 246 500C212 538 182 487 112 498M316 469C325 538 282 535 280 587M110 544C166 520 201 540 256 561';
const medal = `<svg class="medal" viewBox="0 0 224 140" aria-hidden="true"><g fill="none" stroke-linecap="round" stroke-linejoin="round"><g stroke="#fff2cf"><circle cx="168.400" cy="76" r="49.300" stroke-width="1.150" opacity=".16"/><circle cx="168.300" cy="75.600" r="46.300" stroke-width=".55" opacity=".09"/></g><g stroke="#000" opacity=".58"><circle cx="168" cy="75" r="49.300" stroke-width="1.150"/><circle cx="168" cy="75" r="46.300" stroke-width=".55"/></g><g transform="translate(132.800 37.600) scale(.1218)"><path d="${outline}" fill="#000" opacity=".17"/><path d="${lines}" transform="translate(3 7.700)" stroke="#fff2cf" stroke-width="7.800" opacity=".15"/><path d="${lines}" stroke="#000" stroke-width="7.800" opacity=".58"/></g></g></svg>`;

export default {
  id: 'pepe', name: 'Rare Pepe of the Day',
  html: `${medal}<div class="body"><div class="portrait"><img alt="" referrerpolicy="no-referrer"><button type="button" class="retry" hidden>Tap to load the picture</button></div>
    <div class="side"><span class="date"></span><b class="r"></b><span class="number"></span><div class="row"><a class="view" target="_blank" rel="noopener">View card${icon.out}</a><button type="button" class="heart">${icon.heart}</button></div></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const image = $('img'), retry = $('.retry');
    let today;
    const loved = () => store.get('pepe.loved', []).filter(name => byName.has(name));
    const load = () => { retry.hidden = true; image.hidden = false; image.src = today.art; };
    const draw = () => {
      const now = new Date(), next = daily(now);
      if (next !== today) { today = next; load(); }
      $('.date').textContent = now.toLocaleDateString(undefined, { month: 'short', day: 'numeric' });
      $('b').textContent = today.name;
      fitText($('b'), 1.8);
      $('.number').textContent = `Series ${today.series}  ·  Card ${today.number}`;
      $('.view').href = pageOf(today.name);
      const on = loved().includes(today.name);
      $('.heart').setAttribute('aria-pressed', on);
      $('.heart').setAttribute('aria-label', on ? 'Remove from favorites' : 'Add to favorites');
    };
    const favorites = () => {
      const names = loved();
      app.sheet('Favorites', names.length ? 'Each one opens on pepe.wtf.' : 'Tap the heart on a card to keep it here.', names.map(name => {
        const { series, number } = byName.get(name), link = el('<a class="opt" target="_blank" rel="noopener"><span></span><small></small></a>');
        link.href = pageOf(name);
        link.firstElementChild.textContent = name;
        link.lastElementChild.textContent = `Series ${series}, card ${number}`;
        return link;
      }));
    };
    image.onerror = () => { image.hidden = true; retry.hidden = false; };
    retry.onclick = load;
    $('.heart').onclick = () => {
      const names = loved();
      if (!store.set('pepe.loved', names.includes(today.name) ? names.filter(name => name !== today.name) : [...names, today.name].sort())) app.toast('There’s no room to save this');
      draw();
    };
    draw();
    return {
      resize: draw,
      show() { draw(); if (!retry.hidden) load(); },
      options: () => [['Favorites…', favorites]],
    };
  },
};
