import { clamp, drag, el, icon, store } from '../ui.js';
import { finish, solo } from '../sound.js';

/** The stream addresses each broadcaster publishes for players. SomaFM's terms refuse other apps, so leave it out. */
export const starters = [
  ['KEXP', 'https://kexp.streamguys1.com/kexp160.aac'],
  ['WFMU', 'https://stream0.wfmu.org/freeform-128k'],
  ['Swiss Jazz', 'https://stream.srg-ssr.ch/srgssr/rsj/mp3/128'],
  ['Swiss Classic', 'https://stream.srg-ssr.ch/srgssr/rsc_de/mp3/128'],
  ['Swiss Pop', 'https://stream.srg-ssr.ch/srgssr/rsp/mp3/128'],
];
const limit = 8;

export function station(name, address) {
  let url;
  try { url = new URL(address.trim()); } catch { return null; }
  if (url.protocol !== 'https:' || !url.hostname.includes('.') || url.username || url.password) return null;
  return [name.trim() || url.hostname, url.href];
}

let ticks = '';
for (let i = 0; i <= 25; i++) {
  const x = 11 + i * 4.6;
  ticks += `<rect x="${x - 0.5}" y="2" width="1" height="${i % 5 ? 4 : 7}" fill="#3b3321"/>`;
  if (i % 10 === 0) ticks += `<text x="${x}" y="21" text-anchor="middle" font-size="11" font-weight="600" fill="#3b3321">${88 + i * 0.8}</text>`;
}

// The Mac card's holes: 7 across and 15 down, 6 points apart, centered.
const grille = `<svg viewBox="0 0 55 101" aria-hidden="true"><path stroke="#3a240e" stroke-width="3.4" stroke-linecap="round" d="${
  Array.from({ length: 105 }, (_, i) => `M${9.5 + i % 7 * 6} ${8.5 + Math.floor(i / 7) * 6}h0`).join('')}"/></svg>`;

export default {
  id: 'radio', name: 'Pocket Radio',
  html: `<div class="body"><div class="grille">${grille}</div><div class="r2"><div class="disp"><div class="row"><b></b><button type="button" class="more" aria-label="Stations">${icon.dots}</button></div><span class="d" role="status"></span><div class="scale" tabindex="0" role="slider" aria-label="Tuning dial" aria-valuemin="1"><svg viewBox="0 0 137 26" aria-hidden="true">${ticks}<rect class="needle" x="10" width="2" height="12" fill="#d1301c"/></svg></div></div>
    <div class="keys">${'<button type="button" class="key"></button>'.repeat(3)}<button type="button" class="key">Off</button></div></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const keys = [...card.querySelectorAll('.keys button')];
    const scale = $('.scale');
    let stations = store.get('radio.stations', starters);
    let current = null;
    let signal = 'off';
    let sliding = null;
    let place = 0;
    let slow;
    const audio = new Audio();
    audio.preload = 'none';

    const position = index => stations.length ? (index + 0.5) / stations.length : 0.5;
    const draw = () => {
      const index = sliding ?? current;
      const [title, detail] = !stations.length ? ['No stations yet', 'Tap + to add one']
        : sliding !== null ? [stations[sliding][0], 'Let go to tune in']
        : current === null ? ['Off', 'Press a key to tune in']
        : [stations[current][0], { tuning: 'Tuning…', playing: 'Tuned in', lost: 'No signal' }[signal]];
      $('.disp b').textContent = title;
      if ($('.d').textContent !== detail) $('.d').textContent = detail;
      $('.disp').classList.toggle('on', index !== null);
      $('.needle').style.transform = `translateX(${place * 115}px)`;
      keys.slice(0, 3).forEach((key, i) => {
        key.textContent = stations[i] ? i + 1 : '+';
        key.setAttribute('aria-label', stations[i]?.[0] ?? 'Add a station');
        key.setAttribute('aria-pressed', stations[i] ? current === i : false);
        key.classList.toggle('lit', Boolean(stations[i]) && current === i);
      });
      keys[3].setAttribute('aria-pressed', current === null);
      keys[3].setAttribute('aria-label', 'Turn the radio off');
      scale.setAttribute('aria-valuemax', Math.max(1, stations.length));
      scale.setAttribute('aria-valuenow', (index ?? 0) + 1);
      scale.setAttribute('aria-valuetext', title);
    };
    const lose = () => {
      if (current === null) return;
      clearTimeout(slow);
      audio.removeAttribute('src');
      audio.load();
      signal = 'lost';
      draw();
    };
    const wait = () => { clearTimeout(slow); slow = setTimeout(lose, 25_000); };
    const off = () => {
      finish(off);
      current = null;
      signal = 'off';
      clearTimeout(slow);
      audio.pause();
      // Dropping the address stops the download as well as the sound.
      audio.removeAttribute('src');
      audio.load();
      if (navigator.mediaSession) navigator.mediaSession.playbackState = 'none';
      draw();
    };
    const tune = index => {
      if (!stations[index]) return;
      place = position(index);
      if (index === current && signal !== 'lost') return draw();
      solo(off);
      current = index;
      signal = 'tuning';
      draw();
      const [name, address] = stations[index];
      audio.src = address;
      wait();
      audio.play().catch(error => { if (error.name !== 'AbortError' && current === index) lose(); });
      if (navigator.mediaSession && window.MediaMetadata) {
        navigator.mediaSession.metadata = new MediaMetadata({ title: name, artist: 'Pocket Radio', artwork: [{ src: new URL('img/icon-512.png', document.baseURI).href, sizes: '512x512', type: 'image/png' }] });
      }
    };
    const step = by => { if (stations.length) tune(((current ?? (by > 0 ? -1 : stations.length)) + by + stations.length) % stations.length); };
    audio.addEventListener('playing', () => { if (current !== null) { clearTimeout(slow); signal = 'playing'; if (navigator.mediaSession) navigator.mediaSession.playbackState = 'playing'; draw(); } });
    audio.addEventListener('waiting', () => { if (current !== null) { signal = 'tuning'; wait(); draw(); } });
    audio.addEventListener('error', () => { if (audio.hasAttribute('src')) lose(); });
    audio.addEventListener('ended', lose);
    // A call or another app can pause the stream. Live radio can't resume where it stopped, so it turns off.
    audio.addEventListener('pause', () => { if (current !== null && signal === 'playing') off(); });
    for (const [name, action] of [['pause', off], ['stop', off], ['nexttrack', () => step(1)], ['previoustrack', () => step(-1)]]) {
      try { navigator.mediaSession?.setActionHandler(name, action); } catch { /* Older systems lack some buttons. */ }
    }

    const save = () => { store.set('radio.stations', stations); draw(); };
    const add = () => app.ask({
      title: 'Add a station', confirm: 'Add',
      note: 'Paste the station’s direct stream address. It must start with https. Stations can see your IP address while you listen.',
      fields: [{ label: 'Name' }, { label: 'Stream address', type: 'url', placeholder: 'https://' }],
      done([name, address]) {
        const made = station(name, address);
        if (!made) return 'That isn’t a complete https address. Look for a link to the stream itself, often ending in .mp3, .aac or .m3u8.';
        stations = [...stations, made];
        place = position(current ?? stations.length - 1);
        save();
      },
    });
    const remove = index => {
      if (current === index) off();
      stations = stations.filter((_, i) => i !== index);
      if (current !== null && current > index) current -= 1;
      place = position(current ?? 0);
      save();
      list();
    };
    const list = () => {
      const rows = stations.map(([name], i) => {
        const row = el(`<div class="opt split"><button type="button" class="pick"></button><button type="button" class="cut">${icon.trash}</button></div>`);
        row.firstElementChild.textContent = name;
        row.firstElementChild.onclick = () => { tune(i); app.close(); };
        row.lastElementChild.setAttribute('aria-label', 'Remove ' + name);
        row.lastElementChild.onclick = () => remove(i);
        return row;
      });
      const more = el('<button type="button" class="opt accent">Add a station…</button>');
      more.onclick = add;
      more.disabled = stations.length >= limit;
      app.sheet('Stations', stations.length >= limit ? 'The dial holds eight. Remove one to add another.' : 'The first three are on the keys.', [...rows, more]);
    };
    $('.more').onclick = list;
    keys.forEach((key, i) => { key.onclick = () => i === 3 ? off() : stations[i] ? tune(i) : add(); });
    const near = event => {
      if (!stations.length) return;
      const box = scale.getBoundingClientRect();
      place = clamp(((event.clientX - box.left) / box.width * 137 - 11) / 115, 0, 1);
      sliding = Math.min(stations.length - 1, Math.floor(place * stations.length));
      draw();
    };
    drag(scale, event => { card.classList.add('drag'); near(event); }, near, (_, cancelled) => {
      card.classList.remove('drag');
      const chosen = sliding;
      sliding = null;
      if (chosen === null) return;
      if (cancelled) { place = position(current ?? 0); draw(); } else tune(chosen);
    });
    scale.onkeydown = event => {
      const by = { ArrowRight: 1, ArrowUp: 1, ArrowLeft: -1, ArrowDown: -1 }[event.key];
      if (!by) return;
      event.preventDefault();
      event.stopPropagation();
      step(by);
    };
    place = position(0);
    draw();
    return { running: () => current !== null && signal !== 'lost' && { text: stations[current][0], stop: off }, remove: off, options: () => [['Stations…', list]] };
  },
};
