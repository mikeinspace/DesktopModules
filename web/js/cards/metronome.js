import { clamp, stillness, store } from '../ui.js';
import { pling, stepper } from '../steps.js';

const slowest = 40, fastest = 208;
const words = [[60, 'Largo'], [76, 'Adagio'], [108, 'Andante'], [120, 'Moderato'], [168, 'Allegro'], [Infinity, 'Presto']];
export const tempoWord = tempo => words.find(([below]) => tempo < below)[1];

/** The speed of the last few taps. A pause of two seconds starts over. */
export class Taps {
  times = [];
  tap(time) {
    if (time - this.times.at(-1) > 2000) this.times = [];
    this.times = [...this.times, time].slice(-6);
    const count = this.times.length - 1;
    return count ? clamp(Math.round(60_000 * count / (time - this.times[0])), slowest, fastest) : null;
  }
}
/** How far the arm leans at a part of a beat. It reaches one side on each click. */
export const lean = (beat, part) => 24 * Math.cos(Math.PI * part) * (beat % 2 ? -1 : 1);

export default {
  id: 'metronome', name: 'Metronome',
  html: `<div class="body"><svg class="stand" viewBox="0 0 196 216" role="img" aria-label="Wooden metronome"><path d="M74 8h48l44 196H30z" fill="#6b3518"/><path d="M80 14h36l30 142H50z" fill="#f6e3bd"/><path d="M98 30V150M88 48h20M86 66h24M88 84h20M86 102h24M88 120h20" stroke="#b58a52" stroke-width="3"/><g class="arm"><path d="M98 168V12" stroke="#30383d" stroke-width="5" stroke-linecap="round"/><path class="weight" fill="#d9a62e" stroke="#7c5a10" stroke-width="2"/></g><path d="M45 156h106l11 48H34z" fill="#8a4a24"/><path d="M24 200h148v12a4 4 0 0 1-4 4H28a4 4 0 0 1-4-4z" fill="#4f2510"/>${[0, 1, 2, 3].map(i => `<circle class="light" cx="${62 + i * 24}" cy="180" r="8" fill="#5b2c12"/>`).join('')}</svg>
    <div class="side"><div class="bpm"><b></b> bpm</div><div class="word"></div><div class="speeds"><button type="button" class="key" aria-label="Slower">−</button><button type="button" class="key" aria-label="Faster">+</button><button type="button" class="key">Tap</button></div><button type="button" class="key go"></button></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    const [less, more, tap] = card.querySelectorAll('.speeds .key');
    const lights = [...card.querySelectorAll('.light')], taps = new Taps();
    let tempo = clamp(store.get('metronome', 96), slowest, fastest);
    const beat = stepper({
      play: (context, step, when, output) => pling(context, output, step % 4 ? 1100 : 1650, when, 0.05, 0.5, 'triangle'),
      gap: () => 60 / tempo,
      changed: () => {
        $('.go').textContent = beat?.failed ? 'No sound' : beat?.playing ? 'Stop' : 'Start';
        $('.arm').setAttribute('transform', `rotate(${stillness() ? 0 : 14} 98 168)`);
      },
      mark: (step, part) => {
        lights.forEach((light, i) => light.setAttribute('fill', step >= 0 && i === step % 4 ? i ? '#fff' : '#ffd23f' : '#5b2c12'));
        if (step >= 0) $('.arm').setAttribute('transform', `rotate(${stillness() ? 0 : lean(step, part).toFixed(2)} 98 168)`);
      },
    });
    const set = to => {
      tempo = clamp(to, slowest, fastest);
      store.set('metronome', tempo);
      $('.bpm b').textContent = tempo;
      $('.word').textContent = tempoWord(tempo);
      $('.weight').setAttribute('d', `M80 ${34 + (tempo - slowest) / (fastest - slowest) * 76}h36l-6 24h-24z`);
    };
    less.onclick = () => set(tempo - 2);
    more.onclick = () => set(tempo + 2);
    // A finger landing is on the beat, and lifting it is late.
    tap.onpointerdown = event => { const found = taps.tap(event.timeStamp); if (found) set(found); };
    tap.onclick = event => { if (!event.detail) { const found = taps.tap(event.timeStamp); if (found) set(found); } };
    $('.go').onclick = beat.toggle;
    set(tempo);
    $('.go').textContent = 'Start';
    $('.arm').setAttribute('transform', `rotate(${stillness() ? 0 : 14} 98 168)`);
    return { show: beat.show, hide: beat.hide, remove: beat.remove };
  },
};
