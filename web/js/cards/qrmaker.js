import { el, icon, store, svg } from '../ui.js';
import { encodeQR, runs } from '../qr.js';

/** Longer text makes squares too small to scan from a screen. */
const limit = 500;

export function linkText(typed) {
  const text = typed.replace(/[\r\n]/g, '').trim();
  return !text || /^[a-z][a-z0-9+.-]*:\/\/|^(mailto|tel|sms|geo):/i.test(text) ? text : 'https://' + text;
}
/** An empty password means an open network. */
export function wifiText(name, password) {
  const escaped = text => text.replace(/[\\;,:"]/g, '\\$&');
  if (!name) return '';
  return password ? `WIFI:T:WPA;S:${escaped(name)};P:${escaped(password)};;` : `WIFI:T:nopass;S:${escaped(name)};;`;
}

export default {
  id: 'qr', name: 'QR Maker',
  html: `<div class="body"><button type="button" class="plate"></button><div class="side"><div class="seg">${['Link', 'Wi-Fi', 'Note'].map(k => `<button type="button" class="key">${k}</button>`).join('')}</div><button type="button" class="txt" aria-label="Edit the text"><span></span></button><button type="button" class="key share">${icon.share}<span>Share</span></button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const kinds = [...card.querySelectorAll('.seg button')];
    let kind = store.get('qr.kind', 'Link');
    let link = store.get('qr.link', 'github.com/mikeinspace/DesktopModules');
    let note = store.get('qr.note', '');
    // Wi-Fi details stay in memory, so a password is never saved.
    let network = '', password = '';
    let grid = null;

    const contents = () => kind === 'Link' ? linkText(link) : kind === 'Wi-Fi' ? wifiText(network, password) : note;
    const title = () => kind === 'Link' ? link : kind === 'Wi-Fi' ? network : note;
    const draw = () => {
      const text = contents();
      grid = new TextEncoder().encode(text).length > limit ? null : encodeQR(text);
      kinds.forEach(button => button.setAttribute('aria-pressed', button.textContent === kind));
      const plate = $('.plate');
      plate.classList.toggle('none', !grid);
      if (grid) {
        plate.innerHTML = `<svg viewBox="0 0 ${grid.length} ${grid.length}" shape-rendering="crispEdges" aria-hidden="true"><path d="${runs(grid).map(([x, y, w]) => `M${x} ${y}h${w}v1h-${w}z`).join('')}"/></svg>`;
        plate.setAttribute('aria-label', 'QR code for ' + title() + ', show it larger');
      } else {
        plate.innerHTML = svg('<path d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h2v2h-2zM19 19h1v1h-1zM19 14h1M14 19h1"/>') + `<span>${text ? 'Too long' : 'Add'}</span>`;
        plate.removeAttribute('aria-label');
      }
      $('.txt span').textContent = title() || { Link: 'Add a link', 'Wi-Fi': 'Add a network', Note: 'Add a note' }[kind];
      $('.share').disabled = !grid;
    };
    const edit = () => {
      const form = {
        Link: { title: 'Link', note: 'Scanning the code opens this address.', fields: [{ label: 'Address', type: 'url', value: link }] },
        'Wi-Fi': { title: 'Wi-Fi network', note: 'Scanning the code joins the network. The details are forgotten when the app closes.', fields: [{ label: 'Network name', value: network }, { label: 'Password', value: password, secret: true }] },
        Note: { title: 'Note', note: 'Scanning the code shows this text.', fields: [{ label: 'Text', value: note, long: true }] },
      }[kind];
      app.ask({ ...form, confirm: 'Make code', done([first, second]) {
        if (kind === 'Link') store.set('qr.link', link = first.trim());
        else if (kind === 'Note') store.set('qr.note', note = first);
        else { network = first; password = first ? second : ''; }
        draw();
      } });
    };
    /** A black and white picture about 1,000 pixels wide, with the full margin that scanners need. */
    const picture = () => {
      const across = grid.length + 8, unit = Math.max(4, Math.floor(1000 / across));
      const canvas = document.createElement('canvas');
      canvas.width = canvas.height = across * unit;
      const context = canvas.getContext('2d');
      context.fillStyle = '#fff';
      context.fillRect(0, 0, canvas.width, canvas.height);
      context.fillStyle = '#000';
      for (const [x, y, w] of runs(grid)) context.fillRect((x + 4) * unit, (y + 4) * unit, w * unit, unit);
      return canvas;
    };
    const share = async () => {
      if (!grid) return;
      const address = picture().toDataURL('image/png');
      const file = new File([Uint8Array.from(atob(address.split(',')[1]), c => c.charCodeAt(0))], 'QR code.png', { type: 'image/png' });
      if (navigator.canShare?.({ files: [file] })) {
        try { await navigator.share({ files: [file] }); return; } catch (error) { if (error.name === 'AbortError') return; }
      }
      enlarge('Press and hold the code to save or copy it.');
    };
    const enlarge = words => {
      const image = el('<img class="bigcode" alt="QR code">');
      image.src = picture().toDataURL('image/png');
      app.sheet('QR code', words, [image]);
    };
    kinds.forEach(button => { button.onclick = () => { kind = button.textContent; store.set('qr.kind', kind); draw(); }; });
    $('.plate').onclick = () => grid ? enlarge('Point another phone’s camera at it.') : edit();
    $('.txt').onclick = edit;
    $('.share').onclick = share;
    draw();
    return { options: () => [['Edit…', edit]] };
  },
};
