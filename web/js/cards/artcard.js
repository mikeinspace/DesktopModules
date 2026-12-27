import artists from '../artdata.js';
import { icon, stillness, store } from '../ui.js';

const interval = 7000;
const drift = 8000;
export { artists };
export const fileOf = name => `extras/art/${name}.webp`;
/** The year is left out when the line would be too long for the card. */
export const lineOf = ([, title, year]) => title.length + year.length > 21 ? title : `${title}, ${year}`;
/** Where the drift down a tall painting starts and ends, as percentages. */
const downOf = ([, , , down = [0.22, 0.58]]) => down.map(part => part * 100);
/** Where a saved tour left off, or the start of one. */
export function placeOf(saved) {
  const artist = Math.max(0, artists.findIndex(({ id }) => id === (saved?.artist ?? 'vangogh')));
  return { artist, index: Math.max(0, artists[artist].works.findIndex(([file]) => file === saved?.work)) };
}

export default {
  id: 'artcard', name: 'Art Gallery',
  html: `<div class="body"><div class="wall" role="img"></div><button type="button" class="lost" hidden>This painting needs the internet the first time. Tap to try again.</button>
    <div class="caption"><button type="button" class="who"><b></b><span></span></button><button type="button" class="go" aria-label="Previous painting">${icon.back}</button><button type="button" class="go hold"></button><button type="button" class="go" aria-label="Next painting">${icon.forward}</button></div>
    <div class="artists" role="group" aria-label="Artists">${artists.map(({ name, short }) => `<button type="button" aria-label="${name}"><span>${short}</span></button>`).join('')}</div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const wall = $('.wall'), who = $('.who'), hold = $('.hold'), lost = $('.lost'), tiles = [...card.querySelectorAll('.artists button')];
    const saved = store.get('art', null);
    let { artist, index } = placeOf(saved), paused = saved?.paused === true, seen = false, shown = '', wanted = 0, timer;

    const works = () => artists[artist].works;
    const wait = () => {
      clearTimeout(timer);
      if (seen && !paused && !card.classList.contains('choosing')) timer = setTimeout(() => step(1), interval);
    };
    const words = () => {
      const { name } = artists[artist], work = works()[index];
      who.firstElementChild.textContent = name;
      who.firstElementChild.insertAdjacentHTML('beforeend', icon.chevron);
      who.lastElementChild.textContent = lineOf(work);
      who.setAttribute('aria-label', `Choose an artist, now ${name}`);
      wall.setAttribute('aria-label', `${work[1]} by ${name}, ${work[2]}`);
      hold.innerHTML = paused ? icon.play : icon.pause;
      hold.setAttribute('aria-label', paused ? 'Play' : 'Pause');
    };
    /** Shows the chosen painting over the last one, once it has arrived. */
    const draw = async () => {
      words();
      const file = works()[index][0], turn = ++wanted;
      if (shown === file) { lost.hidden = true; return wait(); }
      clearTimeout(timer);
      const image = new Image();
      image.alt = '';
      image.src = fileOf(file);
      try { await image.decode(); } catch {
        if (turn !== wanted) return;
        // The words name the painting that didn't arrive, so the last one can't stay.
        wall.replaceChildren();
        shown = '';
        lost.hidden = false;
        return wait();
      }
      if (turn !== wanted) return;
      lost.hidden = true;
      const first = !shown;
      while (wall.children.length > 1) wall.firstElementChild.remove();
      wall.append(image);
      shown = file;
      const [from, to] = downOf(works()[index]);
      // With Reduce Motion the painting rests where its drift would end, which is where a face shows best.
      image.style.objectPosition = `65% ${to}%`;
      if (!stillness()) {
        image.animate({ objectPosition: [`35% ${from}%`, `65% ${to}%`] }, { duration: drift, fill: 'forwards' });
        if (!first) image.animate({ opacity: [0, 1] }, { duration: 900, easing: 'ease-in-out' });
      }
      wait();
    };
    const save = () => store.set('art', { artist: artists[artist].id, work: works()[index][0], paused });
    const step = by => { index = (index + by + works().length) % works().length; save(); draw(); };
    const choosing = on => {
      card.classList.toggle('choosing', on);
      if (on) {
        tiles.forEach((tile, i) => {
          tile.setAttribute('aria-pressed', i === artist);
          if (tile.querySelector('img')) return;
          const image = new Image();
          image.alt = '';
          // Without the internet the tile is plain, and tries again next time.
          image.onerror = () => image.remove();
          image.style.objectPosition = `50% ${Math.min(...downOf(artists[i].works[0]))}%`;
          image.src = fileOf(artists[i].id);
          tile.prepend(image);
        });
        tiles[artist].focus({ preventScroll: true });
      }
      wait();
    };
    const choose = next => {
      if (next !== artist) { artist = next; index = 0; save(); }
      choosing(false);
      draw();
      who.focus({ preventScroll: true });
    };
    const toggle = () => { paused = !paused; save(); words(); wait(); };

    const [previous, , next] = card.querySelectorAll('.go');
    previous.onclick = () => step(-1);
    next.onclick = () => step(1);
    hold.onclick = toggle;
    who.onclick = () => choosing(true);
    lost.onclick = draw;
    tiles.forEach((tile, i) => { tile.onclick = () => choose(i); });
    card.addEventListener('keydown', event => { if (event.key === 'Escape' && card.classList.contains('choosing')) { choosing(false); who.focus({ preventScroll: true }); } });
    words();
    return {
      show() { seen = true; draw(); },
      hide() { seen = false; clearTimeout(timer); },
      remove() { seen = false; wanted++; clearTimeout(timer); },
      options: () => [['Choose an artist…', () => { app.close(); choosing(true); }], [paused ? 'Play' : 'Pause', () => { app.close(); toggle(); }]],
    };
  },
};
