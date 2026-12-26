import { el, icon, store } from '../ui.js';

/** What these addresses open would run in this app, or never open at all. */
const refused = ['javascript:', 'data:', 'blob:', 'file:', 'about:', 'vbscript:'];
/** Turns what someone types into an address, or nothing. An app's own link, such as spotify:, stays as it is. */
export function address(text) {
  const typed = text.trim(), [, scheme] = typed.match(/^([a-z][a-z\d+-]*):(?!\d)/i) ?? [];
  let url;
  try { url = new URL(scheme ? typed : 'https://' + typed); } catch { return null; }
  if (refused.includes(url.protocol)) return null;
  if (['https:', 'http:'].includes(url.protocol) && !/[^.]\.[^.]|^\[|^localhost$/.test(url.hostname)) return null;
  return url.href;
}
export const nameFor = href => { const url = new URL(href); return url.hostname.replace(/^www\./, '') || url.protocol.slice(0, -1); };
export const readLinks = saved => (Array.isArray(saved) ? saved : []).filter(link => typeof link?.name === 'string' && typeof link.link === 'string' && address(link.link) === link.link);

const colors = ['#ffbc88', '#a1ddff', '#c9f29b', '#ffd66b', '#ff9fb2', '#d3bcff', '#8fe8d0'];
const colorOf = text => colors[[...text].reduce((sum, letter) => sum * 31 + letter.codePointAt(0) >>> 0, 7) % colors.length];

export default {
  id: 'launch', name: 'Quick Launch',
  html: `<div class="body"><div class="shelf"></div><button type="button" class="first">${icon.globe}<b>Add a website or app</b></button></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    let links = readLinks(store.get('launch', []));
    const change = to => {
      if (!store.set('launch', to)) { app.toast('There’s no room to save this'); return; }
      links = to;
      draw();
    };
    const edit = i => {
      const old = links[i];
      app.ask({
        title: old ? 'Edit link' : 'Add a website or app', confirm: old ? 'Save' : 'Add',
        note: old ? 'Leave the address empty to remove it.' : 'Many websites open in their own app if you have it. An app’s own link works too, such as spotify: or shortcuts:.',
        fields: [{ label: 'Address', value: old?.link, type: 'url', placeholder: 'example.com' }, { label: 'Name', value: old?.name, placeholder: 'Optional' }],
        done([text, name]) {
          const before = links;
          if (old && !text.trim()) {
            change(links.filter(link => link !== old));
            app.toast(`${old.name} removed`, 'Undo', () => change(before));
            return '';
          }
          const link = address(text);
          if (!link) return 'That doesn’t look like an address that can be opened.';
          const made = { name: name.trim() || nameFor(link), link };
          change(old ? links.map(other => other === old ? made : other) : [...links, made]);
          return '';
        },
      });
    };
    const draw = () => {
      $('.first').hidden = links.length > 0;
      $('.shelf').hidden = !links.length;
      const more = el(`<button type="button" class="tile-link" aria-label="Add a website or app">${icon.plus}</button>`);
      more.onclick = () => edit();
      $('.shelf').replaceChildren(...links.map(({ name, link }) => {
        const tile = el('<a class="tile-link" rel="noopener"><i></i><span></span></a>');
        tile.href = link;
        // An app's link opens the app. A blank page would stay behind it.
        if (/^https?:/.test(link)) tile.target = '_blank';
        tile.firstElementChild.textContent = [...name][0].toUpperCase();
        tile.firstElementChild.style.background = colorOf(name);
        tile.lastElementChild.textContent = name;
        return tile;
      }), more);
    };
    $('.first').onclick = () => edit();
    draw();
    return { options: () => [['Add a website or app…', () => edit()], ...links.map(({ name }, i) => [`Edit “${name}”…`, () => edit(i)])] };
  },
};
