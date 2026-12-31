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

// Where things are in the picture, in points of the 224 by 140 card. The arm is drawn in its own units, up from its
// pivot, and `plane` turns and tilts them to match the case.
const plane = 'matrix(45.58 1.89 -2.44 46.92 43.09 102.8)';
const lamps = [[27.12, 110.01], [36.99, 110.47], [47, 110.93], [57.13, 111.41]];
/** How far up the arm the weight's top edge is, so that it meets the scale's mark for the speed. */
export const weightHeight = tempo => 1.4637 - (tempo - slowest) / (fastest - slowest) * 0.9332;
const shadow = [0.03, 0.018, 0.006].map(soft => `<path d="M${-0.017 - soft} 0V-1.72H${0.017 + soft}V0z"/><path class="slide" d="M${-0.165 - soft} ${-soft}H${0.165 + soft}L${0.115 + soft} ${0.26 + soft}H${-0.115 - soft}z"/>`).join('');

export default {
  id: 'metronome', name: 'Metronome',
  html: `<div class="body"><img class="stand" src="extras/scenes/Metronome.webp" alt="Wooden metronome" draggable="false"><svg class="works" viewBox="0 0 224 140" aria-hidden="true"><defs><linearGradient id="metronome-rod"><stop stop-color="#8f979d"/><stop offset=".35" stop-color="#fbfdff"/><stop offset="1" stop-color="#777f86"/></linearGradient><radialGradient id="metronome-first" cx=".4" cy=".38" r=".65"><stop stop-color="#fffbe6"/><stop offset=".4" stop-color="#ffd34d"/><stop offset="1" stop-color="#e07a00"/></radialGradient><radialGradient id="metronome-beat" cx=".4" cy=".38" r=".65"><stop stop-color="#fffbe6"/><stop offset=".4" stop-color="#ffb35c"/><stop offset="1" stop-color="#c8500a"/></radialGradient><radialGradient id="metronome-glow"><stop stop-color="#ffaa28" stop-opacity=".75"/><stop offset=".35" stop-color="#ff8214" stop-opacity=".3"/><stop offset="1" stop-color="#ff5a00" stop-opacity="0"/></radialGradient><clipPath id="metronome-face"><path d="M25.200 95.700L40.600 28.300 57.500 28.200 66.300 97.200z"/></clipPath><clipPath id="metronome-front"><path d="M0 0H224V103.800L0 95.360z"/></clipPath></defs>
    <g clip-path="url(#metronome-face)"><g transform="translate(3.500 2.200) ${plane}" fill="#301a08" fill-opacity=".2"><g class="arm">${shadow}</g></g></g>
    <g clip-path="url(#metronome-front)"><g transform="${plane}"><g class="arm"><path d="M-.017 0V-1.720H.017V0z" fill="url(#metronome-rod)"/><circle cy="-1.720" r=".024" fill="#e9eef1"/><image class="slide" href="extras/scenes/MetronomeWeight.webp" x="-.1797" y="-.016" width=".3594" height=".2917"/></g></g></g>
    ${lamps.map(([x, y], i) => `<g class="lamp" visibility="hidden"><circle cx="${x}" cy="${y}" r="9" fill="url(#metronome-glow)" opacity="${i ? 0.65 : 1}"/><circle cx="${x}" cy="${y}" r="2.500" fill="url(#metronome-${i ? 'beat' : 'first'})"/></g>`).join('')}</svg>
    <div class="side"><div class="bpm"><b></b> bpm</div><div class="word"></div><div class="speeds"><button type="button" class="key" aria-label="Slower">−</button><button type="button" class="key" aria-label="Faster">+</button><button type="button" class="key">Tap</button></div><button type="button" class="key go"></button></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    const [less, more, tap] = card.querySelectorAll('.speeds .key');
    const lamps = [...card.querySelectorAll('.lamp')], arms = [...card.querySelectorAll('.arm')], taps = new Taps();
    const swing = degrees => { for (const arm of arms) arm.setAttribute('transform', `rotate(${stillness() ? 0 : degrees.toFixed(2)})`); };
    let tempo = clamp(store.get('metronome', 96), slowest, fastest);
    const beat = stepper({
      play: (context, step, when, output) => pling(context, output, step % 4 ? 1100 : 1650, when, 0.05, 0.5, 'triangle'),
      gap: () => 60 / tempo,
      changed: () => {
        $('.go').textContent = beat?.failed ? 'No sound' : beat?.playing ? 'Stop' : 'Start';
        swing(14);
      },
      mark: (step, part) => {
        lamps.forEach((lamp, i) => lamp.setAttribute('visibility', step >= 0 && i === step % 4 ? 'visible' : 'hidden'));
        if (step >= 0) swing(lean(step, part));
      },
    });
    const set = to => {
      tempo = clamp(to, slowest, fastest);
      store.set('metronome', tempo);
      $('.bpm b').textContent = tempo;
      $('.word').textContent = tempoWord(tempo);
      for (const part of card.querySelectorAll('.slide')) part.setAttribute('transform', `translate(0 ${-weightHeight(tempo)})`);
    };
    less.onclick = () => set(tempo - 2);
    more.onclick = () => set(tempo + 2);
    // A finger landing is on the beat, and lifting it is late.
    tap.onpointerdown = event => { const found = taps.tap(event.timeStamp); if (found) set(found); };
    tap.onclick = event => { if (!event.detail) { const found = taps.tap(event.timeStamp); if (found) set(found); } };
    $('.go').onclick = beat.toggle;
    set(tempo);
    $('.go').textContent = 'Start';
    swing(14);
    return { show: beat.show, hide: beat.hide, running: () => beat.playing && { text: 'Metronome', stop: beat.stop }, remove: beat.remove };
  },
};
