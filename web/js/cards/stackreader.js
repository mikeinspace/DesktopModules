import { el, icon, store } from '../ui.js';
import { buttonsOn, largestFile, StackError, StackFile, StackReader } from '../stackfile.js';
import { paintCard, shrink } from '../stackpaint.js';

/** Original stacks that come with the app, by file name. Settings keep the file name, so don't rename one. */
export const samples = { PondNotes: 'Pond Notes', BlockByBlock: 'Block by Block', LowTide: 'Low Tide', WinterSky: 'Winter Sky' };
const reasons = {
  notAStack: 'That isn’t a HyperCard stack.', tooOld: 'HyperCard 1 stacks can’t be read. HyperCard 2 can convert them.', locked: 'This stack is locked with a password.',
  damaged: 'This stack is damaged and has no readable cards.', tooLarge: 'Stacks over 64 MB can’t be opened.',
};
/** The owner's last stack is kept here, to open again next time. */
const shelf = 'opened-stack', kept = 'stack';

export default {
  id: 'stackreader', name: 'Stack Reader',
  html: `<div class="body"><div class="easel"></div><div class="side"><span class="n"></span><div class="two"><button type="button" class="key" aria-label="Previous card">${icon.back}</button><button type="button" class="key" aria-label="Next card">${icon.forward}</button></div><button type="button" class="key">Open</button><button type="button" class="key">Script</button><button type="button" class="key">Enlarge</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const reader = new StackReader(), views = new Set();
    let title = 'Stack Reader', woken = false, latest = 0;

    /** A page with its buttons, and any text or note above it. */
    const view = () => {
      const node = el('<div class="stackpage"><canvas role="img"></canvas><div class="hotspots"></div><p class="reader-note" role="status" hidden></p><div class="reader-text" hidden><pre tabindex="0"></pre><button type="button" aria-label="Back to the page">×</button></div></div>');
      const canvas = node.querySelector('canvas'), note = node.querySelector('p'), panel = node.querySelector('.reader-text');
      let shown, large;
      const fit = () => { if (large && canvas.clientWidth) shrink(large, canvas, Math.round(canvas.clientWidth * (window.devicePixelRatio || 1))); };
      const draw = () => {
        const { stack, card: page } = reader;
        if (page && page !== shown) {
          shown = page;
          node.style.aspectRatio = `${stack.width}/${stack.height}`;
          node.style.setProperty('--shape', stack.width / stack.height);
          canvas.setAttribute('aria-label', stack.searchable(page).trim() || 'Page');
          const painted = paintCard(stack, page);
          large = painted.page;
          fit();
          const readings = painted.readings.map(({ name, frame, text }) => ({ name, frame, press: () => { reader.overlay = text; } }));
          const buttons = buttonsOn(stack, page).map(({ name, frame, action }) => ({ name, frame, press: () => reader.follow(action) }));
          node.querySelector('.hotspots').replaceChildren(...[...readings, ...buttons].map(({ name, frame, press }) => {
            const spot = el('<button type="button"></button>');
            spot.setAttribute('aria-label', name);
            Object.assign(spot.style, { left: frame.x / stack.width * 100 + '%', top: frame.y / stack.height * 100 + '%', width: frame.width / stack.width * 100 + '%', height: frame.height / stack.height * 100 + '%' });
            spot.onclick = () => { press(); turned(); };
            return spot;
          }));
        }
        note.textContent = reader.note;
        note.hidden = !reader.note;
        panel.hidden = reader.overlay === null;
        if (panel.firstElementChild.textContent !== reader.overlay) panel.firstElementChild.textContent = reader.overlay ?? '';
      };
      // Old buttons are small for a finger, so a near miss counts.
      node.querySelector('.hotspots').onclick = event => {
        if (event.target !== event.currentTarget) return;
        const away = spot => { const box = spot.getBoundingClientRect(); return Math.hypot(Math.max(box.left - event.clientX, 0, event.clientX - box.right), Math.max(box.top - event.clientY, 0, event.clientY - box.bottom)); };
        const [near] = [...event.currentTarget.children].map(spot => [away(spot), spot]).sort((a, b) => a[0] - b[0]);
        if (near?.[0] < 14) near[1].click();
      };
      panel.lastElementChild.onclick = () => { reader.overlay = null; draw(); };
      return { node, draw, fit };
    };
    const small = view();
    $('.easel').append(small.node);
    views.add(small);

    const draw = () => {
      for (const one of views) if (one === small || one.node.isConnected) one.draw(); else views.delete(one);
      const place = reader.count ? `${reader.index + 1} of ${reader.count}` : '';
      $('.n').textContent = place;
      for (const key of card.querySelectorAll('.two .key')) key.disabled = reader.count < 2;
      document.dispatchEvent(new CustomEvent('stackpage', { detail: place }));
    };
    const turned = () => {
      const saved = store.get('stackreader', {});
      if (reader.card && saved.card !== reader.card.id) store.set('stackreader', { ...saved, card: reader.card.id });
      draw();
    };
    const step = by => { reader.step(by); turned(); };
    const script = () => { reader.overlay = reader.overlay === null ? reader.scripts : null; draw(); };

    /** Shows a stack, or says why it can't. A newer request wins. */
    const open = async (get, place, at) => {
      const mine = ++latest;
      try {
        const stack = new StackFile(new Uint8Array(await get()));
        if (mine !== latest) return false;
        title = place.name;
        reader.show(stack, at);
        store.set('stackreader', { ...place, card: reader.card.id });
        draw();
        return true;
      } catch (error) {
        if (mine !== latest) return false;
        app.toast(error instanceof StackError ? reasons[error.reason] : 'The stack couldn’t be read. Check the connection and try again.');
        return false;
      }
    };
    const openSample = (sample, at) => open(async () => {
      const answer = await fetch(`extras/stacks/${sample}.stack`);
      if (!answer.ok) throw new Error('HTTP ' + answer.status);
      return answer.arrayBuffer();
    }, { sample, name: samples[sample] }, at);
    const openFile = async file => {
      if (file.size > largestFile) { app.toast(reasons.tooLarge); return; }
      const name = file.name.replace(/\.(bin|stack|stk)$/i, '') || 'Stack';
      if (!await open(() => file.arrayBuffer(), { sample: '', name })) return;
      // Without room to keep it, the stack is still open for now.
      try { await (await caches.open(shelf)).put(kept, new Response(file)); } catch { /* It opens the sample next time. */ }
    };
    const choose = () => {
      const input = el('<input type="file" hidden>');
      input.onchange = () => { app.close(); openFile(input.files[0]); input.remove(); };
      input.oncancel = () => input.remove();
      document.body.append(input);
      input.click();
    };
    const wake = async () => {
      woken = true;
      const saved = store.get('stackreader', {});
      if (saved.sample === '') {
        const file = await caches.open(shelf).then(cache => cache.match(kept)).catch(() => undefined);
        if (reader.stack) return;
        if (file && await open(() => file.arrayBuffer(), { sample: '', name: saved.name }, saved.card)) return;
      }
      const sample = Object.hasOwn(samples, saved.sample ?? '') ? saved.sample : 'PondNotes';
      if (!reader.stack) woken = await openSample(sample, saved.card);
    };
    const list = () => {
      const now = store.get('stackreader', {});
      const row = (name, on, run) => {
        const button = el('<button type="button" class="opt"><span></span><small></small></button>');
        button.firstElementChild.textContent = name;
        button.lastElementChild.textContent = on ? 'Open now' : '';
        button.onclick = run;
        return button;
      };
      app.sheet('Open a stack', 'Reads HyperCard 2 stacks that have been copied out of their disk image or archive. A MacBinary copy also keeps a stack’s icons.', [
        row('Choose a file…', false, choose),
        ...Object.entries(samples).map(([sample, name]) => row(name, reader.stack && now.sample === sample, () => { app.close(); openSample(sample); })),
      ]);
    };
    const enlarge = () => {
      if (!reader.stack) return;
      const large = view();
      large.node.classList.add('large');
      const row = el(`<div class="row reader-keys"><button type="button" aria-label="Previous card">${icon.back}</button><span class="n" role="status"></span><button type="button" aria-label="Next card">${icon.forward}</button><button type="button">Script</button></div>`);
      const [back, place, next, read] = row.children;
      const count = ({ detail }) => { if (place.isConnected) place.textContent = detail; else document.removeEventListener('stackpage', count); };
      back.onclick = () => step(-1);
      next.onclick = () => step(1);
      read.onclick = script;
      const form = el('<form class="find"><input type="search" aria-label="Find in this stack" placeholder="Find in this stack" autocomplete="off" enterkeyhint="search"><button type="submit" class="main">Find</button></form>');
      form.onsubmit = event => { event.preventDefault(); reader.find(form.firstElementChild.value); turned(); };
      app.sheet(title, '', [large.node, row, form]);
      views.add(large);
      document.addEventListener('stackpage', count);
      draw();
    };
    const [back, next, opener, read, larger] = card.querySelectorAll('.key');
    back.onclick = () => step(-1);
    next.onclick = () => step(1);
    opener.onclick = list;
    read.onclick = () => { if (reader.stack) script(); };
    larger.onclick = enlarge;
    draw();
    return { show() { if (!woken) wake(); }, resize() { for (const { fit } of views) fit(); } };
  },
};
