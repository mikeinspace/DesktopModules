// ASMR's sounds. Each is made on the phone from soft noise and small ringing taps, then placed around the listener's head.
import { audio } from './sound.js';

const rate = 32_000;
const chanceFrom = seed => () => { seed = Math.imul(seed, 1664525) + 1013904223 >>> 0; return seed / 4294967296; };
/** How much a filter follows its input at each step. */
const follow = pitch => 1 - Math.exp(-2 * Math.PI * pitch / rate);

/** Soft noise between two pitches. It goes round twice, so the loop has no seam. */
function band(mix, low, high, loud, chance, sway = 0) {
  const { length } = mix, raw = Float32Array.from({ length }, () => chance() * 2 - 1), a = follow(high), b = follow(low);
  let first = 0, second = 0, slow = 0;
  for (let i = 0; i < 2 * length; i++) {
    const at = i % length;
    first += (raw[at] - first) * a; second += (first - second) * a; slow += (second - slow) * b;
    if (i >= length) mix[at] += (second - slow) * loud * (1 - sway / 2 + sway / 2 * Math.sin(6 * Math.PI * at / length));
  }
}

/** One tiny ring. A rough one is closer to a tick. */
function grain(mix, at, pitch, seconds, loud, rough, chance) {
  const turn = chance() * 6.283, step = 2 * Math.PI * pitch / rate;
  for (let i = 0; i < Math.floor(seconds * 5 * rate); i++) {
    const wave = Math.sin(step * i + turn) * loud * Math.exp(-i / (seconds * rate)) * Math.min(1, i / 10);
    mix[(at + i) % mix.length] += wave * (1 - rough + rough * (chance() * 2 - 1) * 1.6);
  }
}

/** Many grains a second, most of them quiet and a few loud. */
function crackle(mix, each, low, high, seconds, loud, rare, rough, chance) {
  for (let i = 0; i < Math.round(each * mix.length / rate); i++) {
    grain(mix, Math.floor(chance() * mix.length), low * (high / low) ** chance(), seconds * (0.6 + 0.8 * chance()), loud * chance() ** rare, rough, chance);
  }
}

/** What a hand moving over each texture sounds like: its loudness, the rumble to take out, and what it is made of. */
const strokes = {
  velvet: [0.06, 0, (mix, chance) => { band(mix, 260, 1500, 1, chance, 0.3); crackle(mix, 240, 900, 2600, 0.0016, 0.05, 3, 0.9, chance); }],
  foil: [0.084, 900, (mix, chance) => { crackle(mix, 420, 2200, 9000, 0.0013, 1, 9, 0.7, chance); crackle(mix, 34, 1500, 5200, 0.004, 0.7, 3, 0.6, chance); band(mix, 2500, 7000, 0.12, chance); }],
  sequins: [0.06, 1500, (mix, chance) => { crackle(mix, 190, 4200, 9500, 0.0022, 0.8, 4, 0.35, chance); band(mix, 2800, 8000, 0.18, chance, 0.4); }],
  wood: [0.032, 0, (mix, chance) => { band(mix, 700, 2600, 1, chance); crackle(mix, 90, 1500, 4200, 0.001, 0.3, 3, 0.8, chance); }],
  beads: [0.06, 1200, (mix, chance) => { crackle(mix, 46, 2300, 6200, 0.005, 0.9, 3, 0.12, chance); crackle(mix, 46, 5200, 9000, 0.0025, 0.4, 3, 0.1, chance); }],
  bristles: [0.06, 700, (mix, chance) => { crackle(mix, 1500, 2400, 9000, 0.0009, 0.5, 3, 0.8, chance); band(mix, 1300, 5200, 0.55, chance, 0.3); }],
};
/** Each tap: its loudest point, and its rings as when, pitch, seconds, loudness and roughness. */
const taps = {
  velvet: [0.34, () => [[0, 120, 0.022, 1, 0], [0, 420, 0.01, 0.4, 0.9]]],
  foil: [0.34, chance => Array.from({ length: 46 }, () => [chance() ** 2 * 0.2, 2200 + chance() * 6500, 0.0016, 0.2 + 0.8 * chance() ** 4, 0.6])],
  sequins: [0.24, chance => Array.from({ length: 9 }, (_, i) => [i * 0.009 + chance() * 0.006, 4800 + chance() * 3800, 0.005, 0.3 + 0.7 * chance(), 0.2])],
  wood: [0.42, () => [[0, 540, 0.022, 1, 0], [0, 1420, 0.011, 0.55, 0], [0, 2950, 0.006, 0.3, 0], [0, 2200, 0.0012, 0.6, 0.9]]],
  beads: [0.26, () => [[0, 3150, 0.026, 1, 0], [0, 5480, 0.014, 0.45, 0], [0.028, 2870, 0.02, 0.45, 0], [0.061, 3420, 0.016, 0.28, 0]]],
  bristles: [0.2, chance => Array.from({ length: 60 }, () => [chance() * 0.05, 2600 + chance() * 5200, 0.0012, chance() ** 2, 0.8])],
};
/** In the tray's order, left to right and top to bottom. */
export const textures = Object.keys(strokes);
export const versions = 4;

/** A loop of one texture, 1.6 seconds long. */
export function strokeSamples(name) {
  const [loud, rumble, make] = strokes[name], mix = new Float32Array(rate * 1.6);
  make(mix, chanceFrom(name.length * 977 + 11));
  if (rumble) {
    const raw = mix.slice(), a = follow(rumble);
    let slow = 0;
    for (let i = 0; i < 2 * raw.length; i++) { const at = i % raw.length; slow += (raw[at] - slow) * a; if (i >= raw.length) mix[at] = raw[at] - slow; }
  }
  let sum = 0, most = 0;
  for (const value of mix) { sum += value * value; most = Math.max(most, Math.abs(value)); }
  // Every texture ends up about as loud as the others, short of clipping.
  const gain = Math.min(loud / Math.sqrt(sum / mix.length), 0.75 / most);
  return mix.map(value => value * gain);
}

/** One tap on a texture, in a version counted from 0. */
export function tapSamples(name, version = 0) {
  const [peak, rings] = taps[name], chance = chanceFrom(version * 7919 + name.length * 31 + 3), mix = new Float32Array(rate * 0.55);
  for (const [at, pitch, seconds, loud, rough] of rings(chance)) grain(mix, Math.floor(at * rate), pitch * (1 + (version - 1.5) * 0.05), seconds, loud * (0.9 + 0.2 * chance()), rough, chance);
  const most = mix.reduce((best, value) => Math.max(best, Math.abs(value)), 0);
  return mix.map(value => value / most * peak);
}

const samples = new Map(), buffers = new Map();
const keyOf = (name, version) => version === undefined ? name : name + version;
const samplesFor = (name, version) => {
  const key = keyOf(name, version);
  if (!samples.has(key)) samples.set(key, version === undefined ? strokeSamples(name) : tapSamples(name, version));
  return samples.get(key);
};
/** Makes one sound that isn't ready yet, so the first touch needn't wait. Reports whether any are left. */
export function prepare() {
  for (const name of textures) for (const version of [undefined, ...Array(versions).keys()]) {
    if (!samples.has(keyOf(name, version))) { samplesFor(name, version); return true; }
  }
  return false;
}

let context, out;
const usual = 2.4;
function bufferFor(name, version) {
  const key = keyOf(name, version);
  if (!buffers.has(key)) {
    const made = samplesFor(name, version), buffer = context.createBuffer(1, made.length, rate);
    buffer.getChannelData(0).set(made);
    buffers.set(key, buffer);
  }
  return buffers.get(key);
}

/** Loudness of everything here, from 0 to 1, for a slow fade. */
export function setLoudness(share) { out?.gain.setTargetAtTime(usual * share, context.currentTime, 0.3); }

/** One hand: a place near the head that strokes and taps come from. Null if the phone won't play sound. */
export function hand() {
  context = audio();
  if (!context) return null;
  if (!out) {
    out = context.createGain();
    out.gain.value = usual;
    const calm = context.createDynamicsCompressor();
    calm.threshold.value = -14; calm.ratio.value = 5;
    out.connect(calm).connect(context.destination);
  }
  const panner = context.createPanner(), volume = context.createGain();
  // This model hears direction as two ears do. Loudness comes from the hand's speed, so distance is left out.
  panner.panningModel = 'HRTF'; panner.rolloffFactor = 0;
  volume.connect(panner).connect(out);
  let source = null, rub = null;
  const lift = () => {
    if (!source) return;
    const old = source, now = context.currentTime;
    rub.gain.setTargetAtTime(0, now, 0.04);
    old.stop(now + 0.4);
    source = rub = null;
  };
  return {
    /** Right is x, up is y and behind is z. */
    place(x, y, z) {
      if (!panner.positionX) return panner.setPosition(x, y, z);
      for (const [axis, value] of [['X', x], ['Y', y], ['Z', z]]) panner['position' + axis].setTargetAtTime(value, context.currentTime, 0.02);
    },
    /** Rests the hand on a texture. It makes no sound until it moves. */
    on(name) {
      lift();
      source = context.createBufferSource(); rub = context.createGain();
      source.buffer = bufferFor(name); source.loop = true; rub.gain.value = 0;
      source.connect(rub).connect(volume);
      source.start(0, Math.random() * 1.5);
    },
    lift,
    /** How fast it moves, from 0 to 1. Faster is louder and a little brighter. */
    speed(pace) {
      if (!source) return;
      rub.gain.setTargetAtTime(pace < 0.015 ? 0 : 0.1 + 0.9 * pace ** 0.8, context.currentTime, 0.035);
      source.playbackRate.setTargetAtTime(0.82 + 0.4 * pace, context.currentTime, 0.05);
    },
    tap(name, loud = 1, wait = 0) {
      const strike = context.createBufferSource(), force = context.createGain();
      strike.buffer = bufferFor(name, Math.floor(Math.random() * versions));
      strike.playbackRate.value = 0.97 + 0.06 * Math.random();
      force.gain.value = loud;
      strike.connect(force).connect(volume);
      strike.start(context.currentTime + wait);
    },
    /** Lets the last sound ring out. */
    end() { lift(); setTimeout(() => panner.disconnect(), 800); },
  };
}
