import { clamp, drag, icon, stillness, store } from '../ui.js';
import { asMusic, audio, awake, finish, solo } from '../sound.js';

/** Original tunes, kept as stems that loop together. The loop starts half a second into each file. */
export const tunes = {
  Dusk: [75, ['Drums', 'Bass', 'Keys', 'Vibes']],
  Strut: [100, ['Drums', 'Bass', 'Guitar', 'Horns']],
  Drift: [80, ['Drums', 'Bass', 'Piano', 'Strings']],
};
const margin = 0.5;
export const loopLength = tune => 32 * 60 / tunes[tune][0];
/** Faders feel even when gain follows the square of their travel. */
const gain = level => level * level;
/** Where the needle points, 0 to 1, for a loudness from 0 to 1. */
export const needleAt = loudness => clamp((20 * Math.log10(Math.max(loudness, 0.00001)) + 36) / 33, 0, 1);

const at = (degrees, far) => { const a = degrees * Math.PI / 180; return `${(23 + Math.sin(a) * far).toFixed(2)} ${(31 - Math.cos(a) * far).toFixed(2)}`; };
const arc = (from, to) => `M${at(from, 18)}A18 18 0 0 1 ${at(to, 18)}`;
const scale = Array.from({ length: 7 }, (_, i) => `M${at(i * 16 - 48, 18)}L${at(i * 16 - 48, 21)}`).join('');

export default {
  id: 'mixer', name: 'Sound Mixer',
  html: `<div class="body"><div class="faders">${'<div class="fader" tabindex="0" role="slider" aria-valuemin="0" aria-valuemax="100"><div class="slot"><i></i></div><span></span></div>'.repeat(4)}</div>
    <div class="side"><svg class="meter" viewBox="0 0 46 36" aria-hidden="true"><path d="${arc(-48, 48)}${scale}" fill="none" stroke="#3a2c10"/><path d="${arc(26, 48)}" fill="none" stroke="#c8321e" stroke-width="2.500"/><path class="hand" d="M23 31V14" stroke="#1d1608" stroke-width="1.400" stroke-linecap="round"/><circle cx="23" cy="31" r="3.500" fill="#26282b"/></svg>
      <label class="pick"><select aria-label="Tune">${Object.keys(tunes).map(name => `<option>${name}</option>`).join('')}</select></label><button type="button" class="key go"></button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const faders = [...card.querySelectorAll('.fader')];
    let tune = store.get('mixer.tune', 'Dusk');
    if (!tunes[tune]) tune = 'Dusk';
    let levels = store.get('mixer.levels', null);
    if (levels?.length !== 4) levels = [0.75, 0.75, 0.75, 0.75];
    let state = 'off', run = 0, shown = false, voices = [], meter, loops, metering, loudness = 0;

    const drawFader = i => {
      const name = tunes[tune][1][i];
      faders[i].style.setProperty('--level', levels[i]);
      faders[i].querySelector('span').textContent = name;
      faders[i].setAttribute('aria-label', name + ' level');
      faders[i].setAttribute('aria-valuenow', Math.round(levels[i] * 100));
    };
    const draw = () => {
      faders.forEach((_, i) => drawFader(i));
      $('select').value = tune;
      $('.go').innerHTML = state === 'loading' ? 'Loading' : state === 'playing' ? icon.stop + 'Stop' : icon.play + 'Play';
      $('.go').setAttribute('aria-label', state === 'loading' ? 'Loading, press to cancel' : state === 'playing' ? 'Stop' : 'Play');
      $('.go').classList.toggle('on', state !== 'off');
    };
    const point = value => { $('.hand').style.transform = `rotate(${-48 + 96 * value}deg)`; };
    const watch = () => {
      clearInterval(metering);
      if (state !== 'playing' || !shown || stillness()) return point(0);
      const wave = new Float32Array(meter.fftSize);
      metering = setInterval(() => {
        meter.getFloatTimeDomainData(wave);
        loudness = Math.max(Math.sqrt(wave.reduce((sum, value) => sum + value * value, 0) / wave.length), loudness * 0.82);
        point(needleAt(loudness));
      }, 66);
    };
    const stop = () => {
      finish(stop);
      run += 1;
      for (const { source, volume } of voices) { try { source.stop(); } catch { /* It never started. */ } volume.disconnect(); }
      voices = [];
      meter?.disconnect();
      if (state !== 'off') asMusic(false);
      state = 'off';
      loudness = 0;
      watch();
      draw();
    };
    const load = async (context, name) => {
      if (loops?.name === name) return loops.buffers;
      loops = undefined;
      const buffers = await Promise.all(tunes[name][1].map(async stem => {
        const answer = await fetch(`stems/${name}-${stem}.m4a`);
        if (!answer.ok) throw new Error('HTTP ' + answer.status);
        const buffer = await context.decodeAudioData(await answer.arrayBuffer());
        if (buffer.duration < margin + loopLength(name)) throw new Error('Too short');
        return buffer;
      }));
      loops = { name, buffers };
      return buffers;
    };
    const play = async () => {
      stop();
      solo(stop);
      asMusic(true);
      const context = audio();
      const mine = run;
      state = 'loading';
      draw();
      try {
        const [buffers, ready] = await Promise.all([load(context, tune), awake()]);
        if (mine !== run) return;
        if (!ready) throw new Error('No sound');
        meter = context.createAnalyser();
        meter.connect(context.destination);
        // One start time and equal loops keep the stems together for as long as they play.
        const begin = context.currentTime + 0.12;
        voices = buffers.map((buffer, i) => {
          const source = context.createBufferSource(), volume = context.createGain();
          Object.assign(source, { buffer, loop: true, loopStart: margin, loopEnd: margin + loopLength(tune) });
          volume.gain.value = gain(levels[i]);
          source.connect(volume).connect(meter);
          source.start(begin, margin);
          return { source, volume };
        });
        state = 'playing';
        watch();
        draw();
      } catch {
        if (mine !== run) return;
        stop();
        app.toast(navigator.onLine ? 'The tune couldn’t be played' : 'Each tune needs the internet the first time');
      }
    };
    const set = (i, level) => {
      levels[i] = clamp(level, 0, 1);
      const volume = voices[i]?.volume;
      if (volume) volume.gain.setTargetAtTime(gain(levels[i]), volume.context.currentTime, 0.01);
      drawFader(i);
    };
    const save = () => store.set('mixer.levels', levels);
    faders.forEach((fader, i) => {
      const follow = event => {
        const box = fader.querySelector('.slot').getBoundingClientRect(), cap = fader.querySelector('i').offsetHeight;
        set(i, 1 - (event.clientY - box.top - cap / 2) / (box.height - cap));
      };
      drag(fader, follow, follow, save);
      fader.onkeydown = event => {
        const by = { ArrowUp: 0.1, ArrowRight: 0.1, ArrowDown: -0.1, ArrowLeft: -0.1 }[event.key];
        if (!by) return;
        event.preventDefault();
        event.stopPropagation();
        set(i, levels[i] + by);
        save();
      };
    });
    $('select').onchange = event => {
      tune = event.target.value;
      store.set('mixer.tune', tune);
      if (state === 'off') draw(); else play();
    };
    $('.go').onclick = () => state === 'off' ? play() : stop();
    // Another app can take the sound away. Pick it up again, or show that it stopped.
    const back = async () => {
      if (document.hidden || state !== 'playing') return;
      const mine = run;
      if (!await awake() && mine === run) stop();
    };
    document.addEventListener('visibilitychange', back);
    draw();
    point(0);
    return {
      show() { shown = true; watch(); },
      hide() { shown = false; watch(); },
      running: () => state !== 'off' && { text: tune, stop },
      remove() { stop(); document.removeEventListener('visibilitychange', back); },
    };
  },
};
