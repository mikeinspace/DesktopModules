import { drag, store, clamp } from '../ui.js';
import { spot } from '../calm.js';
import data from '../learndata.js';

/** Each is a symbol, a name and a mass. */
export const { elements } = data;
export const families = {
  alkali: ['Alkali metal', '#ff8a73'], earth: ['Alkaline earth metal', '#ffbf66'], transition: ['Transition metal', '#ffe08a'], other: ['Other metal', '#a9d6c0'],
  metalloid: ['Metalloid', '#6fd0b0'], nonmetal: ['Nonmetal', '#7cc4ff'], halogen: ['Halogen', '#a6a8ff'], noble: ['Noble gas', '#e09bf0'],
  lanthanide: ['Lanthanide', '#f5a9c4'], actinide: ['Actinide', '#d9a58c'], unknown: ['Not known yet', '#98a5b0'],
};
const members = { nonmetal: [1, 6, 7, 8, 15, 16, 34], alkali: [3, 11, 19, 37, 55, 87], earth: [4, 12, 20, 38, 56, 88], halogen: [9, 17, 35, 53, 85], noble: [2, 10, 18, 36, 54, 86], metalloid: [5, 14, 32, 33, 51, 52], other: [13, 31, 49, 50, 81, 82, 83, 84, 114] };
export function familyOf(number) {
  for (const [name, list] of Object.entries(members)) if (list.includes(number)) return name;
  if (number >= 57 && number <= 71) return 'lanthanide';
  if (number >= 89 && number <= 103) return 'actinide';
  return number >= 109 && number !== 112 ? 'unknown' : 'transition';
}
/** The column and row of an element. The two rows below the table are 7 and 8. */
export function placeOf(number) {
  const ends = [0, 2, 10, 18, 36, 54, 86, 118], row = ends.findIndex(end => number <= end) - 1, along = number - ends[row];
  if (row === 0) return [number === 1 ? 0 : 17, 0];
  if (row < 3) return [along < 3 ? along - 1 : along + 9, row];
  if (row < 5 || along < 3) return [along - 1, row];
  return along < 18 ? [along, row + 2] : [along - 15, row];
}
const corner = number => { const [column, row] = placeOf(number); return [column * 22.9, row * 23 + (row > 6 ? 9 : 0)]; };
/** The element under a point, or null when none is close. */
export function elementAt([x, y]) {
  let best = null, near = 20;
  elements.forEach((_, i) => { const [left, top] = corner(i + 1), away = Math.hypot(left + 11 - x, top + 11 - y); if (away < near) { near = away; best = i + 1; } });
  return best;
}

export default {
  id: 'elements', name: 'Elements',
  html: `<div class="body"><div class="family"></div><div class="tile-of"><b></b><span><strong></strong><i></i></span></div><div class="table" role="slider" tabindex="0" aria-label="Periodic table" aria-valuemin="1" aria-valuemax="118"><svg viewBox="0 0 412 216" aria-hidden="true">${elements.map((_, i) => { const [x, y] = corner(i + 1); return `<rect x="${x + 1}" y="${y + 1}" width="20.5" height="20.5" rx="4" fill="${families[familyOf(i + 1)][1]}"/>`; }).join('')}<rect class="ring" width="22.5" height="22.5" rx="5" fill="none" stroke="#fff" stroke-width="3"/></svg></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q), table = $('.table');
    let at = clamp(Math.round(store.get('elements', 79)) || 79, 1, 118);
    const pick = number => {
      if (!number) return;
      at = number;
      const [symbol, name, mass] = elements[at - 1], [family, color] = families[familyOf(at)], [x, y] = corner(at);
      $('.body').style.setProperty('--family', color);
      $('.family').textContent = family;
      $('b').textContent = symbol;
      $('strong').textContent = name;
      $('strong').className = name.length > 10 ? 'long' : '';
      $('.tile-of i').textContent = `${at} · ${mass}`;
      $('.ring').setAttribute('transform', `translate(${x} ${y})`);
      table.setAttribute('aria-valuenow', at);
      table.setAttribute('aria-valuetext', `${name}, ${symbol}, ${family}`);
    };
    const touch = event => pick(elementAt(spot(event, table, 412, 216)));
    drag(table, touch, touch, () => store.set('elements', at));
    table.onkeydown = event => {
      const by = { ArrowLeft: -1, ArrowRight: 1, ArrowUp: -1, ArrowDown: 1 }[event.key];
      if (!by) return;
      event.preventDefault();
      pick(clamp(at + by, 1, 118));
      store.set('elements', at);
    };
    pick(at);
    return {};
  },
};
