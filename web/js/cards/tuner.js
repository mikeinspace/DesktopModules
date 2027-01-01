import { clamp, stillness } from '../ui.js';
import { asMusic, audio, finish, solo } from '../sound.js';

const names = ['C', 'C♯', 'D', 'D♯', 'E', 'F', 'F♯', 'G', 'G♯', 'A', 'A♯', 'B'];
/** The nearest note to a pitch, with A at 440, and how many cents away it is. A cent is a hundredth of a semitone. */
export function noteFor(hertz) {
  const exact = 69 + 12 * Math.log2(hertz / 440), nearest = Math.round(exact);
  return { name: names[(nearest % 12 + 12) % 12], octave: Math.floor(nearest / 12) - 1, cents: (exact - nearest) * 100 };
}
export const inTune = cents => Math.abs(cents) <= 3;
export const centsWords = cents => {
  const count = Math.round(Math.abs(cents));
  return count ? `${count} ${count === 1 ? 'cent' : 'cents'} ${cents < 0 ? 'flat' : 'sharp'}` : 'Spot on';
};

const deepest = 28;
/**
 * The pitch of a sound in hertz, from about 28 up to 2,000, or null when it is too quiet or has none.
 * It finds how far the sound must be slid along to match itself best, which is the time of one wave (the YIN method).
 */
export function pitchOf(samples, rate) {
  const longest = Math.min(Math.floor(rate / deepest), samples.length >> 1), width = samples.length - longest - 1;
  let power = 0;
  for (const sample of samples) power += sample * sample;
  if (Math.sqrt(power / samples.length) < 0.002) return null;
  const unlike = new Float32Array(longest + 1);
  let total = 0;
  for (let lag = 1; lag <= longest; lag++) {
    let sum = 0;
    for (let i = 0; i < width; i++) { const gap = samples[i] - samples[i + lag]; sum += gap * gap; }
    total += sum;
    unlike[lag] = total ? sum * lag / total : 1;
  }
  const shortest = Math.max(2, Math.floor(rate / 2000));
  let lag = shortest;
  while (lag < longest && unlike[lag] > 0.15) lag++;
  const lowest = at => { while (at + 1 < longest && unlike[at + 1] < unlike[at]) at++; while (at > shortest && unlike[at - 1] < unlike[at]) at--; return at; };
  // Between two samples, along the curve through the lowest one and its neighbors.
  const between = at => {
    const before = unlike[at - 1], here = unlike[at], after = unlike[at + 1], bend = before - 2 * here + after;
    return bend > 0 ? at + clamp((before - after) / (2 * bend), -0.5, 0.5) : at;
  };
  if (lag >= longest) return null;
  let wave = between(lowest(lag));
  // A high note's wave is only a few samples long, so measure across many waves, doubling each time.
  for (let count = 2; wave * count < longest - 2; count *= 2) {
    const at = lowest(Math.round(wave * count));
    if (unlike[at] > 0.25 || Math.abs(at - wave * count) > wave * 0.2) break;
    wave = between(at) / count;
  }
  return rate / wave;
}

/** Steadies the readings: a stray one is ignored, and a note stays up for a moment after it fades. */
export class Ear {
  constructor() { this.forget(); }
  forget() { this.recent = []; this.stray = []; this.heard = -Infinity; }
  hear(hertz, now) {
    const middle = list => [...list].sort((a, b) => a - b)[list.length >> 1];
    const near = (a, b) => Math.abs(1200 * Math.log2(a / b)) < 80;
    if (hertz) {
      if (!this.recent.length || near(hertz, middle(this.recent))) {
        this.recent = [...this.recent, hertz].slice(-5);
        this.stray = [];
        this.heard = now;
      } else {
        // Three in a row that agree are a new note.
        this.stray = this.stray.length && !near(hertz, this.stray[0]) ? [hertz] : [...this.stray, hertz];
        if (this.stray.length >= 3) { [this.recent, this.stray] = [this.stray, []]; this.heard = now; }
      }
    }
    if (now - this.heard > 1200) this.recent = [];
    return this.recent.length ? middle(this.recent) : null;
  }
}

/** The needle has some weight, so it swings a little past. At rest it lies at the flat end. */
export const resting = -54;
export class Needle {
  constructor() { this.rest(resting); }
  rest(at) { this.at = at; this.speed = 0; }
  /** Moves toward a reading, and reports whether it is still moving. */
  step(goal, time) {
    for (let left = time; left > 0; left -= 0.004) {
      const slice = Math.min(left, 0.004);
      this.speed += (90 * (goal - this.at) - 13 * this.speed) * slice;
      this.at += this.speed * slice;
      if (Math.abs(this.at) > -resting) { this.at = Math.sign(this.at) * -resting; this.speed = 0; }
    }
    if (Math.abs(goal - this.at) > 0.05 || Math.abs(this.speed) > 0.3) return true;
    this.rest(goal);
    return false;
  }
}

const reasons = { NotAllowedError: 'Allow the mic for this app', NotFoundError: 'There’s no mic here', NotReadableError: 'Another app has the mic' };
// The scale is part of a circle around a point below the meter. Fifty cents turn the needle 38 degrees.
const turn = 0.76, spot = (radius, cents) => { const angle = cents * turn * Math.PI / 180; return `${(156 + radius * Math.sin(angle)).toFixed(1)} ${(232 - radius * Math.cos(angle)).toFixed(1)}`; };
const marks = Array.from({ length: 21 }, (_, i) => i * 5 - 50).map(cents => `<path d="M${spot(150, cents)}L${spot(cents % 25 ? 158 : 164, cents)}" stroke-width="${cents % 25 ? 1.5 : 2.6}"/>`).join('');
const figures = [-50, -25, 25, 50].map(cents => { const [x, y] = spot(128, cents).split(' '); return `<text x="${x}" y="${+y + 6}" text-anchor="middle">${Math.abs(cents)}</text>`; }).join('');

export default {
  id: 'tuner', name: 'Tuner',
  html: `<div class="body"><svg class="tuner-meter" viewBox="0 0 448 280" aria-hidden="true"><defs><clipPath id="tuner-window"><path d="M20 58h272v125H20z"/></clipPath></defs><g fill="none" stroke="#2b1a0c"><path d="M${spot(150, -50)}A150 150 0 0 1 ${spot(150, 50)}" stroke-width="2"/><path d="M${spot(145, -4)}A145 145 0 0 1 ${spot(145, 4)}" stroke="#2c8a3a" stroke-width="8"/>${marks}</g><g fill="#2b1a0c" font-family="Georgia,serif" font-weight="700" font-size="16">${figures}<text x="42" y="190" font-size="17">FLAT</text><text x="270" y="190" font-size="17" text-anchor="end">SHARP</text></g>
    <g clip-path="url(#tuner-window)"><path class="tuner-shadow" d="M156 232V86" stroke="#000" stroke-width="3" opacity=".3"/><path class="tuner-needle" d="M156 232V84" stroke="#b3201a" stroke-width="2.6"/></g><path d="M34 64h110L84 183H26V78q0-14 8-14z" fill="#fff" opacity=".13"/></svg>
    <div class="tuner-note"><b>–</b><sub></sub></div><div class="tuner-words" role="status"></div><div class="tuner-cents"></div><i class="tuner-lamp"></i><i class="tuner-lamp"></i><i class="tuner-lamp"></i><button type="button" class="key"></button><span class="tuner-hertz"></span></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const lamps = card.querySelectorAll('.tuner-lamp'), ear = new Ear(), needle = new Needle();
    // Off, starting while the phone asks, then on.
    let status = 'off', problem = '', pitch = null, stream = null, nodes = [], turns = 0, listening = 0, frame = 0, last = 0;
    const put = (node, words) => { if (node.textContent !== words) node.textContent = words; };
    const say = () => {
      const note = pitch && noteFor(pitch), good = note && inTune(note.cents);
      card.dataset.state = status;
      put($('.tuner-note b'), note ? note.name : '–');
      put($('.tuner-note sub'), note ? String(note.octave) : '');
      $('.tuner-note').classList.toggle('tuner-good', !!good);
      put($('.tuner-words'), problem || (status === 'off' ? 'Mic off' : status === 'starting' ? 'Starting…' : !note ? 'Play a note' : good ? 'In tune' : note.cents < 0 ? 'Tighten it' : 'Loosen it'));
      put($('.tuner-cents'), note ? centsWords(note.cents) : '');
      put($('.tuner-hertz'), note ? `${pitch.toFixed(1)} Hz` : '');
      put($('.key'), status === 'off' ? 'Turn on' : status === 'starting' ? 'Cancel' : 'Turn off');
      $('.key').setAttribute('aria-label', status === 'off' ? 'Turn on the microphone' : status === 'starting' ? 'Cancel' : 'Turn off the microphone');
      [note && !good && note.cents < 0, good, note && !good && note.cents > 0].forEach((lit, i) => lamps[i].classList.toggle('tuner-lit', !!lit));
    };
    const place = () => {
      $('.tuner-needle').setAttribute('transform', `rotate(${(needle.at * turn).toFixed(2)} 156 232)`);
      $('.tuner-shadow').setAttribute('transform', `translate(4 5) rotate(${(needle.at * turn).toFixed(2)} 156 232)`);
    };
    const goal = () => pitch ? noteFor(pitch).cents : resting;
    const swing = now => {
      const moving = needle.step(goal(), Math.min(0.05, Math.max(0, (now - last) / 1000)));
      last = now;
      place();
      frame = moving ? requestAnimationFrame(swing) : 0;
    };
    const show = () => {
      say();
      if (stillness()) { needle.rest(goal()); place(); } else if (!frame) { last = performance.now(); frame = requestAnimationFrame(swing); }
    };
    const release = found => found?.getTracks().forEach(track => { track.onended = null; track.stop(); });
    const off = (words = '') => {
      turns++;
      clearInterval(listening);
      for (const node of nodes) node.disconnect();
      nodes = [];
      release(stream);
      stream = null;
      // Another sound may have just asked for the speaker, so let go only if the microphone had it.
      if (status !== 'off') { finish(stop); asMusic(false); }
      [status, problem, pitch] = ['off', typeof words === 'string' ? words : '', null];
      ear.forget();
      show();
    };
    const stop = () => off();
    const on = async () => {
      const mine = ++turns, context = audio();
      [status, problem] = ['starting', ''];
      // Music would be heard too, and an iPhone gives no microphone while it plays.
      solo(stop);
      asMusic(false);
      say();
      let found;
      try {
        // The phone's tidying for speech would bend and fade a held note.
        found = await navigator.mediaDevices.getUserMedia({ video: false, audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false } });
        // It may have been cancelled, or left the page, while the phone was asking.
        if (mine !== turns) { release(found); return; }
        stream = found;
        if (context.state !== 'running') await context.resume();
        if (mine !== turns) return;
        found.getAudioTracks()[0].onended = () => off('The mic was interrupted');
        const source = context.createMediaStreamSource(found), ears = context.createAnalyser(), silent = context.createGain();
        ears.fftSize = 4096;
        silent.gain.value = 0;
        source.connect(ears).connect(silent).connect(context.destination);
        nodes = [source, ears, silent];
        const samples = new Float32Array(ears.fftSize);
        listening = setInterval(() => {
          ears.getFloatTimeDomainData(samples);
          const heard = ear.hear(pitchOf(samples, context.sampleRate), performance.now());
          if (heard !== pitch) { pitch = heard; show(); }
        }, 60);
      } catch (error) {
        if (mine === turns) off(reasons[error?.name] ?? 'The mic isn’t available');
        return;
      }
      status = 'on';
      say();
    };
    $('.key').onclick = () => { if (status === 'off') on(); else off(); };
    place();
    say();
    return {
      hide() { if (status !== 'off') off(); },
      remove() { if (status !== 'off') off(); cancelAnimationFrame(frame); },
    };
  },
};
