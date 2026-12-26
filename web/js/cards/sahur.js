import { el, icon, stillness, store } from '../ui.js';
import { asMusic, audio, awake, finish, solo } from '../sound.js';

const profile = 'https://www.tiktok.com/@creativestorydiy';
/** The same videos as the Mac card. */
export const videos = ['7706022875345603853', '7705492301996379406', '7704542329033592077', '7704428887551315213', '7704370179089632525', '7704164886883912974', '7704163561395735822', '7703812177404202254', '7703446572603837709', '7703407321136876814', '7702191946877455629', '7700784712284917006', '7700783347257134349', '7699305029714382093', '7698246550564228366', '7698217359525367054', '7696735475758877966', '7695037134163414286', '7694449866197519629', '7693763755955506446', '7691418363083427085', '7690042043011288334', '7689148497324428557', '7688535486717086990', '7688139385459445005'];
export const another = (last, random = Math.random) => { const others = videos.filter(id => id !== last); return others[Math.floor(random() * others.length)]; };
export const beside = (id, by) => videos[(videos.indexOf(id) + by + videos.length) % videos.length];

const sounds = new Map();
/** A sound file, ready to play. A failed download is tried again next time. */
const load = (context, path) => {
  if (!sounds.has(path)) sounds.set(path, fetch(path).then(answer => { if (!answer.ok) throw new Error(); return answer.arrayBuffer(); }).then(data => context.decodeAudioData(data)).catch(error => { sounds.delete(path); throw error; }));
  return sounds.get(path);
};

export default {
  id: 'sahur', name: 'Tung Tung Tung Sahur',
  html: `<div class="body"><button type="button" class="village"><img alt="" src="img/sahur.webp"><span class="pip taps">${icon.tap}<b class="n"></b></span></button>
    <button type="button" class="corner watch" aria-label="Watch a random @creativestorydiy video"><span class="pip">${icon.play}</span></button><button type="button" class="corner night"><span class="pip"></span></button><button type="button" class="corner quiet"><span class="pip"></span></button></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    let taps = store.get('sahur.taps', 0), muted = store.get('sahur.muted', false), music = null, knock = null;

    const draw = () => {
      $('.taps b').textContent = taps.toLocaleString();
      $('.village').setAttribute('aria-label', `Tap Tung Tung Tung Sahur, ${taps} taps`);
      $('.night span').innerHTML = music ? icon.pause : icon.note;
      $('.night').setAttribute('aria-label', music ? 'Stop background music' : 'Play background music');
      $('.quiet span').innerHTML = muted ? icon.mute : icon.sound;
      $('.quiet').setAttribute('aria-label', muted ? 'Unmute Sahur' : 'Mute Sahur');
    };
    const quiet = () => {
      if (!music) return;
      try { music.source?.stop(); } catch { /* It hadn't started. */ }
      music = null;
      finish(quiet);
      asMusic(false);
      draw();
    };
    const play = async () => {
      const context = audio(), mine = { source: null };
      if (!context) return;
      solo(quiet);
      asMusic(true);
      music = mine;
      muted = false;
      store.set('sahur.muted', false);
      draw();
      try {
        const buffer = await load(context, 'extras/night/SahurNight.wav');
        if (music !== mine) return;
        if (!await awake()) throw new Error('refused');
        if (music !== mine) return;
        const level = context.createGain();
        level.gain.value = 0.32;
        mine.source = context.createBufferSource();
        mine.source.buffer = buffer;
        mine.source.loop = true;
        mine.source.connect(level).connect(context.destination);
        mine.source.start();
      } catch { if (music === mine) { quiet(); app.toast('The music couldn’t play'); } }
    };
    const tap = async () => {
      taps++;
      store.set('sahur.taps', taps);
      draw();
      if (!stillness()) $('.village img').animate([{ transform: 'scale(1.03)' }, { transform: 'none' }], 140);
      const context = muted ? null : audio();
      if (!context) return;
      try {
        const buffer = await load(context, 'sound/knock.wav');
        if (!await awake() || muted) return;
        try { knock?.stop(); } catch { /* It had already ended. */ }
        knock = context.createBufferSource();
        knock.buffer = buffer;
        knock.connect(context.destination);
        knock.start();
      } catch { /* The tap still counts. */ }
    };
    const watch = id => {
      quiet();
      store.set('sahur.last', id);
      const stage = el('<div class="theater"><iframe title="TikTok video" allow="autoplay; encrypted-media; fullscreen" allowfullscreen referrerpolicy="strict-origin-when-cross-origin"></iframe></div>');
      stage.firstElementChild.src = `https://www.tiktok.com/player/v1/${id}?autoplay=1&controls=1&rel=0&music_info=0&description=0`;
      const row = el(`<div class="row theater-keys"><button type="button" aria-label="Previous video">${icon.back}</button><button type="button" aria-label="Random video">${icon.shuffle}</button><button type="button" aria-label="Next video">${icon.forward}</button><a target="_blank" rel="noopener">Open on TikTok${icon.out}</a></div>`);
      const [back, random, next, link] = row.children;
      back.onclick = () => watch(beside(id, -1));
      random.onclick = () => watch(another(id));
      next.onclick = () => watch(beside(id, 1));
      link.href = `${profile}/video/${id}`;
      app.sheet('@creativestorydiy', 'TikTok plays this video and can keep its own cookies.', [stage, row]);
    };
    $('.village').onclick = tap;
    $('.watch').onclick = () => watch(another(store.get('sahur.last', '')));
    $('.night').onclick = () => { if (music) quiet(); else play(); };
    $('.quiet').onclick = () => {
      muted = !muted;
      store.set('sahur.muted', muted);
      if (muted) { quiet(); try { knock?.stop(); } catch { /* It had already ended. */ } }
      draw();
    };
    draw();
    return { hide: quiet, remove: quiet };
  },
};
