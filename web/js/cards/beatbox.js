import { clamp, icon, store } from '../ui.js';
import { asMusic, audio, awake, bufferOf, finish, solo } from '../sound.js';

const rate = 44_100;
export const steps = 8;
const slowest = 70, fastest = 160;
const drums = [['Kick', '#ff5a36', 0.34], ['Snare', '#ff9d2e', 0.2], ['Hat', '#ffd84a', 0.07], ['Clap', '#f4efe6', 0.2]];

const bit = (drum, step) => 2 ** (drum * steps + step);
export const isOn = (pattern, drum, step) => (pattern & bit(drum, step)) !== 0;
export const pattern = rows => rows.reduce((bits, row, drum) => [...row].reduce((sum, mark, step) => mark === 'x' ? sum + bit(drum, step) : sum, bits), 0);
const firstBeat = pattern(['x..x.x..', '....x...', 'x.xxx.xx', '......x.']);

/** One hit made from sine waves and noise, starting at once and fading to silence. */
export function drumSound(drum) {
  const frames = Math.floor(drums[drum][2] * rate);
  const sound = new Float32Array(frames);
  let seed = 0x9e3779b9, phase = 0, low = 0, body = 0;
  for (let frame = 0; frame < frames; frame++) {
    const time = frame / rate;
    seed ^= seed << 13;
    seed ^= seed >>> 17;
    seed ^= seed << 5;
    const noise = (seed >>> 0) / 0xffffffff * 2 - 1;
    let value;
    if (drum === 0) {
      phase += 2 * Math.PI * (44 + 120 * Math.exp(-time * 28)) / rate;
      value = Math.sin(phase) * Math.exp(-time * 9) * 0.72;
    } else if (drum === 1) {
      low += 0.55 * (noise - low);
      phase += 2 * Math.PI * 185 / rate;
      value = low * Math.exp(-time * 22) * 0.42 + Math.sin(phase) * Math.exp(-time * 30) * 0.28;
    } else if (drum === 2) {
      low += 0.62 * (noise - low);
      value = (noise - low) * Math.exp(-time * 70) * 0.42;
    } else {
      // Three quick slaps, then the room.
      low += 0.32 * (noise - low);
      body += 0.05 * (low - body);
      value = (low - body) * (time < 0.024 ? Math.exp(-(time % 0.012) * 260) : Math.exp(-(time - 0.024) * 26)) * 0.85;
    }
    // The last few milliseconds close the tail without a click.
    sound[frame] = value * Math.min(1, (frames - frame) / 220);
  }
  return sound;
}

const pads = drums.map(([name, color], drum) => `<span>${name}</span><div class="pads" style="--on:${color}">${Array.from({ length: steps }, (_, step) => `<button type="button" aria-label="${name}, step ${step + 1}"></button>`).join('')}</div>`).join('');

export default {
  id: 'beatbox', name: 'Beat Box',
  html: `<div class="body"><div class="grid">${pads}<div class="pads heads" aria-hidden="true">${'<i></i>'.repeat(steps)}</div></div>
    <div class="deck"><button type="button" class="go"></button><input type="range" min="${slowest}" max="${fastest}" aria-label="Tempo"><b aria-hidden="true"></b><button type="button" class="wipe" aria-label="Clear every pad">${icon.trash}</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const keys = [...card.querySelectorAll('.pads button')];
    const heads = [...card.querySelectorAll('.heads i')];
    const slider = $('input');
    let beat = store.get('beat.pattern', firstBeat);
    let tempo = clamp(store.get('beat.tempo', 104), slowest, fastest);
    let playing = false, failed = false, shown = false;
    let sounds, voices = [], next = 0, step = 0, ticking, frame, queue = [];

    const draw = () => {
      keys.forEach((key, i) => key.setAttribute('aria-pressed', isOn(beat, Math.floor(i / steps), i % steps)));
      $('.go').textContent = failed ? 'No sound' : playing ? 'Stop' : 'Play';
      $('.go').classList.toggle('on', playing);
      slider.value = tempo;
      slider.setAttribute('aria-valuetext', tempo + ' beats per minute');
      $('.deck b').textContent = tempo;
      $('.wipe').disabled = !beat;
    };
    const hit = (context, drum, when) => {
      sounds ??= drums.map((_, i) => bufferOf(drumSound(i), rate));
      // A drum struck again cuts off its last hit.
      try { voices[drum]?.stop(when); } catch { /* It had already ended. */ }
      const source = voices[drum] = context.createBufferSource();
      source.buffer = sounds[drum];
      source.connect(context.destination);
      source.start(when);
    };
    /** Hands the audio clock each step a little early, so a busy screen can't upset the beat. */
    const tick = context => {
      // After a long stall, carry on from now instead of rushing through the missed steps.
      if (next < context.currentTime - 0.05) next = context.currentTime + 0.03;
      while (next < context.currentTime + 0.15) {
        drums.forEach((_, drum) => { if (isOn(beat, drum, step)) hit(context, drum, Math.max(next, context.currentTime)); });
        queue.push([next, step]);
        // Out of view, nothing else clears the steps already heard.
        while (queue.length > 1 && queue[1][0] <= context.currentTime) queue.shift();
        next += 30 / tempo;
        step = (step + 1) % steps;
      }
    };
    const mark = now => heads.forEach((head, i) => head.classList.toggle('now', i === now));
    const follow = () => {
      cancelAnimationFrame(frame);
      if (!playing || !shown) return;
      const now = audio()?.currentTime ?? 0;
      while (queue.length > 1 && queue[1][0] <= now) queue.shift();
      if (queue[0]?.[0] <= now) mark(queue[0][1]);
      frame = requestAnimationFrame(follow);
    };
    const stop = () => {
      finish(stop);
      clearInterval(ticking);
      cancelAnimationFrame(frame);
      voices.forEach(voice => { try { voice.stop(); } catch { /* It had already ended. */ } });
      voices = [];
      queue = [];
      if (playing) asMusic(false);
      playing = false;
      mark(-1);
      draw();
    };
    const play = async () => {
      solo(stop);
      asMusic(true);
      const context = audio();
      playing = true;
      failed = false;
      draw();
      const ready = await awake();
      if (!playing) return;
      if (!ready) { stop(); failed = true; return draw(); }
      next = context.currentTime + 0.06;
      step = 0;
      clearInterval(ticking);
      ticking = setInterval(tick, 25, context);
      tick(context);
      follow();
    };
    const change = to => { beat = to; store.set('beat.pattern', beat); draw(); };
    keys.forEach((key, i) => {
      const drum = Math.floor(i / steps);
      key.onclick = () => {
        change((beat ^ bit(drum, i % steps)) >>> 0);
        // A pad sounds as it goes in, unless the beat is about to play it anyway.
        const context = !playing && isOn(beat, drum, i % steps) && audio();
        if (context) hit(context, drum, 0);
      };
    });
    $('.go').onclick = () => playing ? stop() : play();
    slider.oninput = () => { tempo = Number(slider.value); draw(); };
    slider.onchange = () => store.set('beat.tempo', tempo);
    $('.wipe').onclick = () => {
      const before = beat;
      change(0);
      app.toast('Pads cleared', 'Undo', () => change(before));
    };
    // The phone slows the app down out of sight, which would break up the beat.
    const away = () => { if (document.hidden && playing) stop(); };
    document.addEventListener('visibilitychange', away);
    draw();
    return {
      show() { shown = true; follow(); },
      hide() { shown = false; cancelAnimationFrame(frame); },
      running: () => playing && { text: 'Beat Box', stop },
      remove() { stop(); document.removeEventListener('visibilitychange', away); },
    };
  },
};
