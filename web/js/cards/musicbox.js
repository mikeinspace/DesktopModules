import { clamp, icon, store } from '../ui.js';
import { audio, awake } from '../sound.js';
import { pling, stepper } from '../steps.js';

export const beats = 12;
/** From the top line of the paper down. */
export const notes = [['High E', 1318.5], ['High D', 1174.7], ['High C', 1046.5], ['G', 784], ['E', 659.3], ['C', 523.3]];
const slowest = 70, fastest = 200;
/** Six bits to a beat, with the top line first. */
export const isPunched = (paper, beat, line) => (paper[beat] >> line & 1) === 1;
export const punch = (paper, beat, line) => paper.map((bits, i) => i === beat ? bits ^ 1 << line : bits);
export const firstTune = [32, 8, 12, 16, 4, 2, 36, 2, 1, 8, 4, 16];
export const readPaper = saved => Array.isArray(saved) && saved.length === beats && saved.every(bits => Number.isInteger(bits) && bits >= 0 && bits < 64) ? saved : firstTune;

const strike = (context, output, line, when) => {
  const note = notes[line][1];
  pling(context, output, note, when, 1.3, 0.16);
  pling(context, output, note * 3.01, when, 0.35, 0.05);
  pling(context, output, note * 5.4, when, 0.1, 0.03);
};
const lines = notes.map((_, i) => `M0 ${13.7 + i * 25}H448`).join('');

export default {
  id: 'musicbox', name: 'Music Box',
  html: `<div class="body"><div class="roll"><svg viewBox="0 0 448 152" aria-hidden="true"><rect class="beam" width="37.300" height="152" fill="#f2b8a0" x="-40"/><path d="${lines}" stroke="#d9bf8a" stroke-width="2"/><path d="M112 0V152M224 0V152M336 0V152" stroke="#c79f5c" stroke-width="3"/></svg>${notes.map(([name], line) => Array.from({ length: beats }, (_, beat) => `<button type="button" aria-label="${name}, beat ${beat + 1}" style="left:${(beat * 22.4 / beats).toFixed(3)}rem;top:${(0.06 + line * 1.25).toFixed(2)}rem"><i></i></button>`).join('')).join('')}</div>
    <div class="low"><button type="button" class="key turn"><svg viewBox="0 0 28 28" aria-hidden="true"><g class="crank"><path d="M14 14V5" stroke="currentColor" stroke-width="4" stroke-linecap="round"/><circle cx="17" cy="5" r="4" fill="currentColor"/></g><circle cx="14" cy="14" r="3" fill="currentColor"/></svg><span></span></button><input type="range" min="${slowest}" max="${fastest}" aria-label="Speed"><button type="button" class="wipe" aria-label="Clear the paper">${icon.trash}</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const holes = [...card.querySelectorAll('.roll button')], slider = $('input');
    let paper = readPaper(store.get('musicbox.paper', null));
    let speed = clamp(store.get('musicbox.speed', 132), slowest, fastest);
    const box = stepper({
      play: (context, step, when, output) => notes.forEach((_, line) => { if (isPunched(paper, step % beats, line)) strike(context, output, line, when); }),
      gap: () => 60 / speed,
      changed: () => { $('.turn span').textContent = box?.failed ? 'No sound' : box?.playing ? 'Stop' : 'Play'; },
      mark: (step, part) => {
        $('.beam').setAttribute('x', step < 0 ? -40 : step % beats * 448 / beats);
        $('.crank').setAttribute('transform', `rotate(${step < 0 ? 0 : (step + Math.min(1, part)) % beats * 30} 14 14)`);
      },
    });
    const draw = () => {
      holes.forEach((hole, i) => hole.setAttribute('aria-pressed', isPunched(paper, i % beats, Math.floor(i / beats))));
      slider.value = speed;
      slider.setAttribute('aria-valuetext', speed + ' beats per minute');
      $('.wipe').disabled = !paper.some(Boolean);
    };
    const change = to => { paper = to; store.set('musicbox.paper', paper); draw(); };
    holes.forEach((hole, i) => {
      const beat = i % beats, line = Math.floor(i / beats);
      hole.onclick = async () => {
        change(punch(paper, beat, line));
        // A new hole sounds as it is punched, unless the tune is about to play it anyway.
        if (box.playing || !isPunched(paper, beat, line)) return;
        const context = audio();
        if (context && await awake()) strike(context, context.destination, line, context.currentTime + 0.01);
      };
    });
    $('.turn').onclick = box.toggle;
    slider.oninput = () => { speed = Number(slider.value); draw(); };
    slider.onchange = () => store.set('musicbox.speed', speed);
    $('.wipe').onclick = () => { const before = paper; change(Array(beats).fill(0)); app.toast('Paper cleared', 'Undo', () => change(before)); };
    draw();
    $('.turn span').textContent = 'Play';
    return { show: box.show, hide: box.hide, running: () => box.playing && { text: 'Music Box', stop: box.stop }, remove: box.remove };
  },
};
