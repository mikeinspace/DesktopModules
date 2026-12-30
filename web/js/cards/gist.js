import { el, icon, store } from '../ui.js';
import { play, soundOption } from '../fidget.js';
import data from '../gistdata.js';

export const shelves = data.shelves;
export const notes = shelves.flatMap((shelf, on) => shelf.notes.map(note => ({ ...note, shelf: on })));
export const tabs = { book: ['Gist', 'Story', 'Ideas', 'Facts'], topic: ['Gist', 'How', 'Why', 'Facts'] };
export const headings = { Gist: 'The gist', Story: 'The story', Ideas: 'The big ideas', Facts: 'Worth knowing', How: 'How it works', Why: 'Why it matters' };
/** How tall each book on a shelf stands, in rem. */
const heights = [9.1, 10.2, 8.8, 9.6, 8.6, 9.9, 9.2, 8.9, 9.8];
const step = (side, label) => `<button type="button" class="${side}" aria-label="${label}">${side === 'last' ? icon.back : icon.forward}</button>`;

export default {
  id: 'gist', name: 'The Gist',
  html: `<div class="body"><div class="stand-by">${step('last', 'Previous shelf')}<b></b>${step('after', 'Next shelf')}</div><div class="books"></div>
    <div class="sheet-of"><div class="row"><h3></h3><span></span></div><button type="button" class="passage"><span aria-live="polite"></span></button><div class="two"></div></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), kept = store.get('gist', {});
    let at = Math.max(0, notes.findIndex(({ title }) => title === kept.title)), part = [0, 1, 2, 3].includes(kept.part) ? kept.part : 0, on = notes[at].shelf, open = !!kept.title;
    const save = () => store.set('gist', { title: notes[at].title, part });
    const draw = () => {
      const note = notes[at];
      $('.sheet-of').hidden = !open;
      $('.books').hidden = $('.stand-by').hidden = open;
      if (!open) {
        $('.stand-by b').textContent = shelves[on].name;
        $('.books').replaceChildren(...shelves[on].notes.map((book, i) => {
          const spine = el('<button type="button" class="spine"><span></span></button>');
          spine.style.cssText = `--cloth:${book.color};height:${book.spine.length > 12 ? 10.2 : heights[(i + on * 2) % 9]}rem`;
          spine.firstElementChild.textContent = book.spine;
          spine.setAttribute('aria-label', book.title);
          spine.classList.toggle('lastread', notes[at].title === book.title && !!store.get('gist', null));
          spine.onclick = () => { at = on * 9 + i; part = 0; open = true; play('page'); save(); draw(); };
          return spine;
        }));
        return;
      }
      $('.sheet-of').style.setProperty('--cloth', note.color);
      const tight = note.title.length + note.by.length > 32;
      $('h3').textContent = tight ? note.title.replace(' and ', ' & ') : note.title;
      $('h3').className = tight ? 'long' : '';
      $('.row span').textContent = note.by;
      $('.passage span').textContent = note.text[part];
      $('.two').replaceChildren(...tabs[note.kind].map((name, i) => {
        const button = Object.assign(document.createElement('button'), { type: 'button', className: 'key', textContent: name, onclick: () => { part = i; save(); draw(); } });
        button.setAttribute('aria-pressed', i === part);
        return button;
      }), Object.assign(document.createElement('button'), { type: 'button', className: 'key back', textContent: 'Shelf', onclick: () => { on = note.shelf; open = false; draw(); } }));
    };
    const whole = () => {
      const note = notes[at];
      app.sheet(note.title, note.by, note.text.flatMap((text, i) => [Object.assign(document.createElement('h4'), { textContent: headings[tabs[note.kind][i]] }), Object.assign(document.createElement('p'), { textContent: text })]));
    };
    const turn = by => () => { on = (on + by + shelves.length) % shelves.length; play('page'); draw(); };
    $('.last').onclick = turn(-1);
    $('.after').onclick = turn(1);
    $('.passage').onclick = whole;
    draw();
    return {
      options: () => [
        ...open ? [['Read the whole note', whole]] : [],
        ['Surprise me', () => { at = Math.floor(Math.random() * notes.length); part = 0; open = true; save(); draw(); app.close(); }],
        soundOption(app),
      ],
    };
  },
};
