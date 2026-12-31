import { drag, icon, stillness, store } from '../ui.js';
import { choose, cropLimit, cropMove, photos } from '../photos.js';

const interval = 20_000;
const print = '<svg class="print" viewBox="0 0 70 62" aria-hidden="true"><circle cx="51" cy="17" r="8" fill="#fff" opacity=".9"/><path d="M0 32Q16 48 31 32T63 32L70 37V62H0z" fill="#83577b"/><path d="M0 54Q8 38 18 46T46 46 70 44V62H0z" fill="#32345c"/></svg>';

export default {
  id: 'photos', name: 'Photo Frame',
  html: `<div class="body"><img alt="" class="behind" hidden><img alt="" class="front" hidden><button type="button" class="face"></button>
    <div class="turn"><button type="button" aria-label="Previous photo">${icon.back}</button><button type="button" aria-label="Next photo">${icon.forward}</button></div>
    <div class="count"><button type="button" class="hold"></button><span class="n"></span></div>
    <div class="none">${print}<button type="button" class="key">Add photos</button></div>
    <div class="crop" hidden><span>Drag to move</span><button type="button" class="center">Center</button><button type="button" class="ok">Done</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const over = $('.front'), under = $('.behind'), face = $('.face'), crop = $('.crop'), hold = $('.hold');
    let list = photos.list(), index = Math.max(0, list.findIndex(photo => photo.id === store.get('photos.now', '')));
    let paused = store.get('photos.paused', false), shown = null, seen = false, timer, hiding, start = null;

    const set = (image, { x, y }) => { image.style.objectPosition = `${50 - x * 50}% ${50 - y * 50}%`; };
    const wait = () => {
      clearTimeout(timer);
      if (seen && !paused && list.length > 1 && crop.hidden) timer = setTimeout(() => step(1), interval);
    };
    const controls = on => {
      clearTimeout(hiding);
      card.classList.toggle('showing', on);
      if (on) hiding = setTimeout(() => controls(false), 5000);
    };
    const draw = async () => {
      const photo = list[index];
      card.classList.toggle('empty', !photo);
      card.classList.toggle('one', list.length < 2);
      hold.innerHTML = paused ? icon.play : icon.pause;
      hold.setAttribute('aria-label', paused ? 'Play slideshow' : 'Pause slideshow');
      $('.n').textContent = `${index + 1} of ${list.length}`;
      face.setAttribute('aria-label', `Photo ${index + 1} of ${list.length}, show controls`);
      wait();
      if (!photo) { over.hidden = under.hidden = true; shown = null; return; }
      store.set('photos.now', photo.id);
      if (shown === photo.id) return set(over, photo);
      const next = new Image();
      try {
        const link = await photos.link(photo.id);
        if (!link) return lose(photo);
        next.src = link;
        await next.decode();
      } catch { if (list[index] === photo) app.toast('This photo couldn’t be opened'); return; }
      if (list[index] !== photo) return;
      // The old photo stays underneath, so the card never flashes empty.
      under.hidden = !shown;
      if (shown) { under.src = over.src; under.style.objectPosition = over.style.objectPosition; }
      over.src = next.src;
      over.hidden = false;
      set(over, photo);
      if (shown && !stillness()) over.animate({ opacity: [0, 1] }, { duration: 550, easing: 'ease-in-out' });
      shown = photo.id;
    };
    /** The phone can clear stored pictures when it runs out of room. */
    const lose = photo => {
      list = list.filter(other => other !== photo);
      index = Math.min(index, Math.max(0, list.length - 1));
      save();
      app.toast('A photo is no longer on this phone');
      draw();
    };
    const step = by => { index = (index + by + list.length) % list.length; draw(); };
    const save = () => { if (!photos.save(list)) app.toast('There’s no room to save this'); };
    const add = () => choose(true, async files => {
      app.close();
      if (files.length > 3) app.toast(`Adding ${files.length} photos…`);
      let failed = 0;
      const first = list.length;
      for (const file of files) try { list.push(await photos.add(file)); } catch { failed++; }
      if (list.length > first) { index = first; save(); draw(); }
      if (failed) app.toast(failed === 1 ? 'One photo couldn’t be added' : `${failed} photos couldn’t be added`);
    });
    const placing = on => {
      controls(false);
      crop.hidden = !on;
      card.classList.toggle('placing', on);
      if (!on) save();
      wait();
    };
    const remove = () => {
      const [gone] = list.splice(index, 1), at = index;
      index = list.length ? index % list.length : 0;
      app.close(); save(); draw();
      app.toast('Photo removed', 'Undo', () => { list.splice(Math.min(at, list.length), 0, gone); index = list.indexOf(gone); save(); draw(); });
    };

    /** Another card can add a photo. */
    const refresh = () => {
      const fresh = photos.list();
      if (fresh.map(photo => photo.id).join() === list.map(photo => photo.id).join()) return;
      const now = list[index]?.id;
      list = fresh;
      index = Math.max(0, list.findIndex(photo => photo.id === now));
      draw();
    };
    document.addEventListener('photos', refresh);
    face.onclick = () => controls(!card.classList.contains('showing'));
    $('.none .key').onclick = add;
    const [back, forward] = card.querySelectorAll('.turn button');
    back.onclick = () => { step(-1); controls(true); };
    forward.onclick = () => { step(1); controls(true); };
    hold.onclick = () => { paused = !paused; store.set('photos.paused', paused); draw(); controls(true); };
    $('.ok').onclick = () => placing(false);
    $('.center').onclick = () => { Object.assign(list[index], { x: 0, y: 0 }); set(over, list[index]); };
    // A drag would take the press away from them.
    for (const button of crop.querySelectorAll('button')) button.addEventListener('pointerdown', event => event.stopPropagation());
    drag(crop, event => {
      start = { x: event.clientX, y: event.clientY, from: { ...list[index] }, limit: cropLimit({ width: over.naturalWidth, height: over.naturalHeight }, over.getBoundingClientRect()) };
    }, event => {
      if (!start) return;
      Object.assign(list[index], cropMove(start.from, { x: event.clientX - start.x, y: event.clientY - start.y }, start.limit));
      set(over, list[index]);
    }, () => { start = null; });

    draw();
    return {
      show() { seen = true; wait(); },
      hide() { seen = false; wait(); if (!crop.hidden) placing(false); },
      cover() { controls(false); },
      remove() { document.removeEventListener('photos', refresh); clearTimeout(timer); clearTimeout(hiding); },
      options: () => [
        ['Add photos…', add],
        ...(list.length ? [['Position this photo', () => { app.close(); placing(true); }], ['Remove this photo', remove]] : []),
        ...(list.length > 1 ? [[paused ? 'Play slideshow' : 'Pause slideshow', () => { app.close(); hold.onclick(); controls(false); }]] : []),
      ],
    };
  },
};
