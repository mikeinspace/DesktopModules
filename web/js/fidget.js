// What the eight fidget cards share: their sounds, which the retro cards use too, their pictures and a loop that runs only while something moves.
// The Mac app's FidgetKit.swift has the same sounds.
import { fitCanvas, stillness, store } from './ui.js';
import { audio, bufferOf } from './sound.js';

/** Every toy works in these units, two to a point of the Mac's card. */
export const W = 448, H = 280;
const rate = 22_050;
/** A falling tone: pitch, pitch at the end, seconds, loudness, delay and shape. */
const tone = (from, to, length, loud, wait = 0, shape = 'sine') => ({ from, to, length, loud, wait, shape });
/** Noise through a filter: pitch, narrowness, seconds, loudness and delay. */
const hiss = (from, narrow, length, loud, wait = 0) => ({ from, narrow, length, loud, wait });
/** Many short ticks, like pins or filings. */
const ticks = (count, low, high, narrow, spread, loud) => Array.from({ length: count }, (_, i) => hiss(low + (high - low) * (i * 0.618 % 1), narrow, 0.02, loud, spread * i / count));

/** Each sound's loudest point, how many versions of it there are and how far they differ in pitch, and what it is made of. */
export const sounds = {
  pop: [0.34, 5, 0.25, [hiss(2600, 0.9, 0.035, 0.9), tone(620, 150, 0.05, 0.35)]],
  sheet: [0.09, 1, 0, [hiss(900, 0.5, 0.5, 1)]],
  clack: [0.26, 3, 0.02, [tone(3900, 3900, 0.07, 0.16), tone(6350, 6350, 0.045, 0.1), hiss(5200, 2, 0.012, 0.4)]],
  flick: [0.2, 3, 0.08, [hiss(1800, 1, 0.05, 1)]],
  toggleOn: [0.3, 1, 0, [hiss(3200, 1.4, 0.02, 0.8), tone(310, 90, 0.04, 0.3, 0, 'triangle')]],
  toggleOff: [0.3, 1, 0, [hiss(2500, 1.4, 0.02, 0.8), tone(240, 90, 0.04, 0.3, 0, 'triangle')]],
  keyOn: [0.24, 1, 0, [hiss(4200, 2, 0.012, 0.5), tone(900, 300, 0.025, 0.12, 0, 'square'), hiss(2600, 2, 0.012, 0.3, 0.05)]],
  keyOff: [0.24, 1, 0, [hiss(4200, 2, 0.012, 0.5), tone(700, 300, 0.025, 0.12, 0, 'square'), hiss(2600, 2, 0.012, 0.3, 0.05)]],
  rockerOn: [0.34, 1, 0, [hiss(1600, 1, 0.03, 0.9), tone(190, 60, 0.07, 0.5, 0, 'triangle')]],
  rockerOff: [0.34, 1, 0, [hiss(1600, 1, 0.03, 0.9), tone(150, 60, 0.07, 0.5, 0, 'triangle')]],
  detent: [0.2, 3, 0.04, [hiss(3600, 3, 0.01, 0.7), tone(1200, 500, 0.015, 0.12, 0, 'square')]],
  buttonDown: [0.4, 1, 0, [tone(120, 45, 0.14, 0.7), hiss(700, 1, 0.05, 0.8)]],
  buttonUp: [0.22, 1, 0, [tone(200, 90, 0.06, 0.3), hiss(1500, 1, 0.03, 0.4)]],
  pins: [0.12, 4, 0.1, ticks(5, 5000, 8500, 5, 0.05, 0.5)],
  bed: [0.16, 1, 0, ticks(30, 4200, 8700, 5, 0.26, 0.5)],
  bead: [0.3, 4, 0.06, [tone(1750, 1300, 0.05, 0.42), tone(3100, 3100, 0.025, 0.22), hiss(2800, 1.5, 0.012, 0.65)]],
  sand: [0.09, 5, 0.2, [hiss(6200, 1.2, 0.05, 1)]],
  scatter: [0.14, 1, 0, [hiss(4200, 0.6, 0.25, 1)]],
  turn: [0.2, 1, 0, [tone(300, 120, 0.05, 1, 0, 'triangle')]],
  squish: [0.34, 4, 0.18, [tone(170, 70, 0.16, 0.4), hiss(620, 3, 0.12, 0.7), hiss(1300, 4, 0.05, 0.35, 0.05)]],
  settle: [0.28, 1, 0, [tone(110, 200, 0.18, 0.35), hiss(900, 3, 0.07, 0.3)]],
  snap: [0.28, 1, 0, [tone(110, 320, 0.18, 0.35), hiss(900, 3, 0.07, 0.3)]],
  // The retro cards'.
  beeps: [0.2, 1, 0, [0, 0.11, 0.22, 0.33].map(wait => tone(2730, 2730, 0.09, 1, wait, 'square'))],
  tick: [0.07, 1, 0, [tone(700, 700, 0.05, 1, 0, 'square')]],
  caught: [0.12, 1, 0, [tone(1320, 1320, 0.08, 1, 0, 'square')]],
  missed: [0.14, 1, 0, [tone(180, 180, 0.2, 1, 0, 'square')]],
  peg: [0.12, 5, 0.12, [tone(1900, 1900, 0.1, 1), tone(4300, 4300, 0.05, 0.3)]],
  spring: [0.3, 1, 0, [tone(160, 90, 0.14, 1, 0, 'triangle'), hiss(900, 1, 0.05, 0.4)]],
  page: [0.14, 3, 0.15, [hiss(2400, 0.7, 0.07, 1), hiss(1100, 1, 0.03, 0.6, 0.05)]],
  punch: [0.2, 3, 0.04, [hiss(1500, 1, 0.03, 0.9), tone(260, 120, 0.05, 0.5, 0, 'triangle')]],
};
/** The spinner's bearing. Its seven versions rise in pitch, and each swells and fades so that they overlap into a whir. */
export const whirs = 7, whirLength = 0.5;

const shapes = {
  sine: turn => Math.sin(2 * Math.PI * turn),
  triangle: turn => 1 - 4 * Math.abs((turn + 0.25) % 1 - 0.5),
  square: turn => turn % 1 < 0.5 ? 1 : -1,
};

/** Adds noise near one pitch to a sound. `fade` gives its loudness over time. */
function addNoise(mix, { from, narrow, length, loud, wait }, fade, seed) {
  const start = Math.floor(wait * rate), turn = 2 * Math.PI * Math.min(from, rate * 0.45) / rate;
  const width = Math.sin(turn) / (2 * narrow), whole = 1 + width, bend = -2 * Math.cos(turn) / whole, tail = (1 - width) / whole;
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  for (let i = 0; i < Math.floor(length * rate) && start + i < mix.length; i++) {
    seed = Math.imul(seed, 1664525) + 1013904223 >>> 0;
    const x = seed / 2147483648 - 1, y = (x - x2) * width / whole - bend * y1 - tail * y2;
    x2 = x1; x1 = x; y2 = y1; y1 = y;
    mix[start + i] += y * loud * fade(i / rate, length);
  }
  return seed;
}

const drop = (time, length) => Math.exp(-7 * time / length);

function level(mix, peak) {
  const most = mix.reduce((best, value) => Math.max(best, Math.abs(value)), 0) || 1;
  return mix.map(value => value / most * peak);
}

/** One version of a sound, counted from 0. */
export function soundSamples(name, version = 0) {
  if (name === 'whir') {
    const mix = new Float32Array(Math.floor(whirLength * rate));
    addNoise(mix, hiss(260 + 250 * version, 2.5, whirLength, 1), time => Math.sin(Math.PI * time / whirLength) ** 2, 7 + version);
    return level(mix, 0.12);
  }
  const [peak, versions, spread, parts] = sounds[name];
  const pitch = versions > 1 ? 1 + spread * (2 * version / (versions - 1) - 1) : 1;
  const mix = new Float32Array(Math.ceil((Math.max(...parts.map(part => part.wait + part.length)) + 0.01) * rate));
  let seed = 7 + version;
  for (const part of parts) {
    if (part.narrow) { seed = addNoise(mix, { ...part, from: part.from * pitch }, drop, seed); continue; }
    const start = Math.floor(part.wait * rate);
    let turn = 0;
    for (let i = 0; i < Math.floor(part.length * rate); i++) {
      const time = i / rate;
      turn += part.from * pitch * (part.to / part.from) ** (time / part.length) / rate;
      mix[start + i] += shapes[part.shape](turn) * part.loud * Math.min(1, time * 500) * drop(time, part.length);
    }
  }
  return level(mix, peak);
}

const made = new Map();
/** Plays a sound at up to its full loudness, in a version picked by chance unless one is given. */
export function play(name, loud, version) { if (store.get('games.sound', true)) ring(name, loud, version); }
/** Plays a sound even while the small games' sounds are off, for a reminder. */
export function ring(name, loud = 1, version = Math.floor(Math.random() * (sounds[name]?.[1] ?? 1))) {
  const context = audio();
  if (!context) return;
  try {
    const key = name + version;
    if (!made.has(key)) made.set(key, bufferOf(soundSamples(name, version), rate));
    const source = context.createBufferSource(), volume = context.createGain();
    source.buffer = made.get(key);
    volume.gain.value = Math.min(1, loud);
    source.connect(volume).connect(context.destination);
    source.start();
  } catch { /* The toy works without it. */ }
}

/** For a card's options. The small games share this switch. */
export const soundOption = app => {
  const on = store.get('games.sound', true);
  return [on ? 'Turn sounds off' : 'Turn sounds on', () => { store.set('games.sound', !on); app.close(); }];
};

/**
 * Runs a toy on its canvas. `step` moves it and says whether it is still moving, and `rest` puts it where it would come to a stop.
 * With Reduce Motion a toy moves while it is held and for a moment after, then goes straight to rest.
 */
export function toy(canvas, names, { step, draw, rest = () => {} }) {
  const pictures = {};
  let id = 0, last = 0, until = 0, held = false, shown = false, moving = false;
  const ready = () => names.every(name => pictures[name]?.naturalWidth > 0);
  const paint = () => {
    if (!shown || !ready()) return;
    const c = fitCanvas(canvas, W, H);
    c.save(); draw(c, pictures); c.restore();
  };
  const run = now => {
    const time = Math.min(0.04, Math.max(0.001, (now - last) / 1000));
    last = now;
    moving = step(time) || held;
    if (moving && stillness() && !held && now > until) { rest(); moving = false; }
    id = moving && shown ? requestAnimationFrame(run) : 0;
    paint();
  };
  const start = () => { if (!id && shown) { last = performance.now(); id = requestAnimationFrame(run); } };
  const wake = () => { until = performance.now() + 2500; moving = true; start(); };
  return {
    wake,
    hold(on) { held = on; wake(); },
    paint,
    /** The pictures download the first time the card shows. Any that failed get another try the next time. */
    show() {
      shown = true;
      for (const name of names) {
        if (!pictures[name] || (pictures[name].complete && !pictures[name].naturalWidth)) pictures[name] = Object.assign(new Image(), { onload: paint, src: `extras/scenes/${name}.webp` });
      }
      paint();
      if (moving) start();
    },
    hide() { shown = false; cancelAnimationFrame(id); id = 0; },
  };
}
export const canvasOf = label => `<canvas class="full" role="img" aria-label="${label}"></canvas>`;
