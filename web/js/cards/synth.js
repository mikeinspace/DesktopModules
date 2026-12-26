import { fitCanvas, icon, store } from '../ui.js';
import { asMusic, audio, finish, solo } from '../sound.js';
import { calm } from '../calm.js';

const whites = [0, 2, 4, 5, 7, 9, 11, 12], blacks = [[1, 1], [3, 2], [6, 4], [8, 5], [10, 6]];
const letters = ['C', 'C♯', 'D', 'D♯', 'E', 'F', 'F♯', 'G', 'G♯', 'A', 'A♯', 'B'];
const voices = ['Chip', 'Bells', 'Organ', 'Bass'];
const hertz = (key, octave) => 261.63 * 2 ** (key / 12 + octave);

export default {
  id: 'synth', name: 'Pocket Synth',
  html: `<div class="body"><div class="screen"><div class="glass"><canvas aria-hidden="true"></canvas><b role="status"></b></div><div class="oct"><button type="button" class="key" aria-label="Octave down">${icon.minus}</button><span></span><button type="button" class="key" aria-label="Octave up">${icon.plus}</button></div></div><div class="voices">${voices.map(name => `<button type="button">${name}</button>`).join('')}</div><div class="piano" role="group" aria-label="Keyboard">${whites.map(key => `<button type="button" data-key="${key}" aria-label="${letters[key % 12]}"></button>`).join('')}${blacks.map(([key, at]) => `<button type="button" class="sharp" data-key="${key}" aria-label="${letters[key]}" style="left:${at * 12.5}%"></button>`).join('')}</div></div>`,
  run(card) {
    const piano = card.querySelector('.piano'), canvas = card.querySelector('canvas'), name = card.querySelector('.glass b'), span = card.querySelector('.oct span');
    const [lower, higher] = card.querySelectorAll('.oct button'), picks = [...card.querySelectorAll('.voices button')], keys = [...card.querySelectorAll('.piano button')];
    let voice = voices.includes(store.get('synth.voice', '')) ? store.get('synth.voice', '') : 'Chip', octave = Math.max(-2, Math.min(2, store.get('synth.octave', 0)));
    let out, meter, held = new Map(), quiet = 9, playing = false;
    const wave = new Float32Array(1024);
    const draw = time => {
      quiet = held.size ? 0 : quiet + time;
      const c = fitCanvas(canvas, 120, 34);
      c.strokeStyle = '#1f2b12'; c.lineWidth = 1.5; c.lineJoin = 'round';
      if (meter) meter.getFloatTimeDomainData(wave);
      // Starting where the wave crosses zero keeps the picture still.
      let from = 0;
      while (from < 500 && !(wave[from] <= 0 && wave[from + 1] > 0)) from++;
      if (from === 500) from = 0;
      c.beginPath();
      for (let i = 0; i <= 120; i++) c.lineTo(i, 17 - Math.max(-15, Math.min(15, wave[from + i * 4] * 62)));
      c.stroke();
      if (quiet > 1.6) motion.hide();
    };
    const motion = calm(draw);
    const stopAll = () => {
      for (const pointer of [...held.keys()]) release(pointer);
      // Something else may be playing, and its sound settings aren't this card's to change.
      if (!playing) return;
      playing = false;
      asMusic(false);
      finish(stopAll);
    };
    const strike = key => {
      const context = audio();
      if (!context) return null;
      if (!out) { out = context.createDynamicsCompressor(); meter = context.createAnalyser(); meter.fftSize = 1024; out.connect(meter).connect(context.destination); }
      if (!playing) { solo(stopAll); asMusic(true); playing = true; }
      const now = context.currentTime, pitch = hertz(key, octave), volume = context.createGain(), filter = context.createBiquadFilter(), parts = [];
      filter.type = 'lowpass'; filter.frequency.value = 9000;
      const tone = (type, ratio, level) => { const osc = context.createOscillator(), gain = context.createGain(); osc.type = type; osc.frequency.value = pitch * ratio; gain.gain.value = level; osc.connect(gain).connect(filter); osc.start(now); parts.push(osc); return osc; };
      let fade = 0.08;
      volume.gain.setValueAtTime(0, now);
      if (voice === 'Chip') {
        const osc = tone('square', 1, 0.16), sway = context.createOscillator(), depth = context.createGain();
        filter.frequency.value = 3800; sway.frequency.value = 6; depth.gain.setValueAtTime(0, now + 0.25); depth.gain.linearRampToValueAtTime(pitch * 0.012, now + 0.6);
        sway.connect(depth).connect(osc.frequency); sway.start(now); parts.push(sway);
        volume.gain.linearRampToValueAtTime(1, now + 0.005); volume.gain.setTargetAtTime(0.7, now + 0.01, 0.1);
      } else if (voice === 'Bells') {
        const osc = tone('sine', 1, 0.34), mod = context.createOscillator(), depth = context.createGain();
        mod.frequency.value = pitch * 3.5; depth.gain.setValueAtTime(pitch * 3, now); depth.gain.exponentialRampToValueAtTime(pitch * 0.02, now + 1.2);
        mod.connect(depth).connect(osc.frequency); mod.start(now); parts.push(mod);
        volume.gain.linearRampToValueAtTime(1, now + 0.004); volume.gain.setTargetAtTime(0, now + 0.02, 0.7); fade = 0.4;
      } else if (voice === 'Organ') {
        for (const [ratio, level] of [[0.5, 0.1], [1, 0.16], [2, 0.09], [3, 0.06], [4, 0.04]]) tone('sine', ratio, level);
        volume.gain.linearRampToValueAtTime(1, now + 0.02);
      } else {
        tone('sawtooth', 0.5, 0.22); tone('square', 0.25, 0.12);
        filter.Q.value = 7; filter.frequency.setValueAtTime(2200, now); filter.frequency.exponentialRampToValueAtTime(260, now + 0.35);
        volume.gain.linearRampToValueAtTime(1, now + 0.006);
      }
      filter.connect(volume).connect(out);
      return () => { const end = context.currentTime; volume.gain.cancelScheduledValues(end); volume.gain.setTargetAtTime(0, end, fade); for (const part of parts) part.stop(end + fade * 6); };
    };
    const show = () => {
      const down = [...held.values()].map(note => note.key);
      for (const node of keys) node.classList.toggle('down', down.includes(+node.dataset.key));
      name.textContent = down.length ? down.map(key => letters[key % 12]).join(' ') : voice;
    };
    const press = (pointer, key) => { const old = held.get(pointer); if (old?.key === key) return; old?.stop?.(); held.set(pointer, { key, stop: strike(key) }); show(); motion.poke(); motion.show(); };
    function release(pointer) { const note = held.get(pointer); if (!note) return; note.stop?.(); held.delete(pointer); show(); }
    const under = event => {
      const box = piano.getBoundingClientRect(), x = (event.clientX - box.left) / box.width, y = (event.clientY - box.top) / box.height;
      const sharp = y < 0.6 && blacks.find(([, at]) => Math.abs(x - at / 8) < 0.04);
      return sharp ? sharp[0] : whites[Math.min(7, Math.max(0, Math.floor(x * 8)))];
    };
    // Every finger plays its own note, and sliding goes from one key to the next.
    piano.addEventListener('pointerdown', event => { if (event.button) return; try { piano.setPointerCapture(event.pointerId); } catch { /* A made-up pointer. */ } press(event.pointerId, under(event)); });
    piano.addEventListener('pointermove', event => { if (held.has(event.pointerId)) press(event.pointerId, under(event)); });
    for (const end of ['pointerup', 'pointercancel']) piano.addEventListener(end, event => release(event.pointerId));
    // A keyboard or VoiceOver presses a key without a pointer.
    for (const node of keys) node.onclick = event => { if (event.detail) return; press('button', +node.dataset.key); setTimeout(release, 300, 'button'); };
    const label = () => { picks.forEach((button, i) => button.setAttribute('aria-pressed', voices[i] === voice)); span.textContent = 'Octave ' + (octave + 4); lower.disabled = octave < -1; higher.disabled = octave > 1; show(); };
    picks.forEach((button, i) => { button.onclick = () => { voice = voices[i]; store.set('synth.voice', voice); label(); }; });
    lower.onclick = () => { octave--; store.set('synth.octave', octave); label(); };
    higher.onclick = () => { octave++; store.set('synth.octave', octave); label(); };
    for (let i = 0; i < 1024; i++) wave[i] = Math.sign(Math.sin(i / 19)) * 0.16;
    label();
    return { show: () => draw(0), resize: () => draw(0), cover: stopAll, hide() { stopAll(); motion.hide(); }, remove() { stopAll(); motion.hide(); } };
  },
};
