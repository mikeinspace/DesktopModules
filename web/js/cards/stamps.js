import { store } from '../ui.js';

const slots = 4;
const blank = () => ({ name: '', text: '' });

/** Always four stamps, whatever was saved. */
export const readStamps = saved => Array.from({ length: slots }, (_, i) => {
  const { name, text } = (Array.isArray(saved) ? saved[i] : null) ?? {};
  return typeof text === 'string' && text ? { name: String(name ?? ''), text } : blank();
});
/** Names a stamp after its first two words when the name is left out. */
export const makeStamp = (name, text) => text.trim() ? { name: name.trim() || text.trim().split(/\s+/).slice(0, 2).join(' '), text } : blank();

const shape = '<svg viewBox="0 0 95 84" aria-hidden="true"><path class="wood" d="M47.500 2C59 2 64.500 8 64.500 17C64.500 30 53 32 54.500 48H40.500C42 32 30.500 30 30.500 17C30.500 8 36 2 47.500 2z" stroke="#4d2108" stroke-width="2"/><path d="M38 13Q41 8 47 8" fill="none" stroke="#fff" stroke-opacity=".55" stroke-width="4" stroke-linecap="round"/><rect x="4" y="48" width="87" height="27" rx="4" fill="#8a4a1f" stroke="#4d2108" stroke-width="2"/><path d="M8 51h79v3H8z" fill="#c98a50"/><path class="ink" d="M6 75h83v8H6z"/></svg>';

export default {
  id: 'stamps', name: 'Rubber Stamps',
  html: `<div class="body"><div class="rack">${`<button type="button">${shape}<span></span></button>`.repeat(slots)}</div><div class="slip"><span></span><b role="status"></b></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const buttons = [...card.querySelectorAll('.rack button')];
    let stamps = readStamps(store.get('stamps', null));
    let chosen = null;

    const draw = () => {
      buttons.forEach((button, i) => {
        const { name, text } = stamps[i];
        button.classList.toggle('blank', !text);
        button.classList.toggle('chosen', chosen === i);
        button.lastElementChild.textContent = text ? name : 'Add';
        button.setAttribute('aria-label', text ? 'Copy ' + name : `Add text to stamp ${i + 1}`);
      });
      const text = chosen === null ? '' : stamps[chosen].text;
      $('.slip span').textContent = text || (stamps.some(stamp => stamp.text) ? 'Press a stamp to copy its text.' : 'Save text you use often, then press to copy it.');
      $('.slip').classList.toggle('hint', !text);
      $('.slip b').textContent = text ? 'Copied' : '';
    };
    const change = to => {
      const saved = store.set('stamps', to);
      stamps = to;
      chosen = null;
      draw();
      if (!saved) app.toast('There’s no room to save this stamp');
    };
    const edit = i => {
      const old = stamps[i];
      app.ask({
        title: old.text ? 'Edit stamp' : 'New stamp', confirm: 'Save',
        note: 'Stamps are saved on this phone as plain text. Don’t keep passwords here.' + (old.text ? ' Leave the text empty to clear the stamp.' : ''),
        fields: [{ label: 'Name', value: old.name }, { label: 'Text to copy', value: old.text, long: true }],
        done([name, text]) {
          const before = stamps;
          change(stamps.map((stamp, at) => at === i ? makeStamp(name, text) : stamp));
          if (old.text && !stamps[i].text) app.toast('Stamp cleared', 'Undo', () => change(before));
        },
      });
    };
    buttons.forEach((button, i) => {
      button.onclick = async () => {
        if (!stamps[i].text) return edit(i);
        chosen = null;
        draw();
        try { await navigator.clipboard.writeText(stamps[i].text); } catch { return app.toast('The text couldn’t be copied'); }
        chosen = i;
        draw();
      };
    });
    draw();
    return { options: () => stamps.map(({ name, text }, i) => [text ? `Edit “${name}”…` : `Add text to stamp ${i + 1}…`, () => edit(i)]) };
  },
};
