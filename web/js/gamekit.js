// Short plucked and bell notes for the small games, and the switch they share.
import { icon, store } from './ui.js';
import { audio, bufferOf } from './sound.js';

const rate = 22_050;
const made = new Map();
const switches = new Set();

export function tuneSamples({ notes, voice = 'pluck', gap = 0.13, length = 0.4 }) {
  const mix = new Float32Array(Math.floor((Math.max(0, notes.length - 1) * gap + length) * rate));
  notes.forEach((note, index) => {
    const start = Math.floor(index * gap * rate);
    for (let frame = 0; frame < Math.floor(length * rate) && start + frame < mix.length; frame++) {
      const time = frame / rate, turn = 2 * Math.PI * note * time;
      const fade = Math.min(1, time * 200) * Math.exp(-time * 5 / length) * Math.min(1, (length - time) * 60);
      const tone = voice === 'pluck' ? Math.sin(turn) + Math.sin(turn * 3) / 9 + Math.sin(turn * 5) / 25
        : Math.sin(turn) + 0.3 * Math.sin(turn * 2.76) * Math.exp(-time * 9);
      mix[start + frame] += tone * fade * 0.12;
    }
  });
  return mix;
}

export function playTune(tune) {
  if (!store.get('games.sound', true)) return;
  const context = audio();
  if (!context) return;
  try {
    const name = JSON.stringify(tune);
    if (!made.has(name)) made.set(name, bufferOf(tuneSamples(tune), rate));
    const source = context.createBufferSource();
    source.buffer = made.get(name);
    source.connect(context.destination);
    source.start();
  } catch { /* The game goes on without it. */ }
}

export const soundButton = '<button type="button" class="hush" aria-label="Game sounds"></button>';

/** Turns the shared sounds on or off, and shows it on every card's sound button. */
export function setSounds(on) { store.set('games.sound', on); switches.forEach(draw => draw()); }

/** Runs a card's sound button. Returns a function that lets go of it. */
export function runSoundButton(button) {
  const draw = () => {
    const on = store.get('games.sound', true);
    button.innerHTML = on ? icon.sound : icon.mute;
    button.setAttribute('aria-pressed', on);
  };
  button.onclick = () => setSounds(!store.get('games.sound', true));
  switches.add(draw);
  draw();
  return () => switches.delete(draw);
}
