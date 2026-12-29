// One audio context for the app's own sounds. iPhones allow it only after a touch.
let context;
let bell;
let ringing;

/** The shared context, woken if it can be. Call it from a touch. */
export function audio() {
  try {
    context ??= new (window.AudioContext || window.webkitAudioContext)();
    if (context.state !== 'running') context.resume().catch(() => {});
    return context;
  } catch { return null; }
}

/** Waits a moment for sound to be allowed, and reports whether it was. */
export async function awake() {
  if (!context) return false;
  if (context.state !== 'running') {
    await Promise.race([context.resume().catch(() => {}), new Promise(done => setTimeout(done, 1500))]);
  }
  return context.state === 'running';
}

let soloist;
/** The radio, mixer and beat box play one at a time. Each hands over the function that stops it. */
export function solo(stop) {
  if (soloist !== stop) soloist?.();
  soloist = stop;
}
export function finish(stop) { if (soloist === stop) soloist = undefined; }

/** Music should play even when an iPhone is switched to silent, as the radio does. */
export function asMusic(on) {
  try { if (navigator.audioSession) navigator.audioSession.type = on ? 'playback' : 'auto'; } catch { /* Not on this system. */ }
}

export function unlockSound() {
  if (!audio()) return;
  bell ??= fetch('sound/bell.wav').then(r => { if (!r.ok) throw new Error(); return r.arrayBuffer(); })
    .then(data => context.decodeAudioData(data)).catch(() => { bell = undefined; });
}

export async function ring() {
  silence();
  const mine = ringing = {};
  if (!context) return;
  try {
    const buffer = await bell;
    if (context.state !== 'running') await context.resume();
    if (!buffer || ringing !== mine) return;
    mine.source = context.createBufferSource();
    mine.source.buffer = buffer;
    mine.source.connect(context.destination);
    mine.source.start();
  } catch { /* Sound can be refused until the next touch. */ }
}

export function silence() {
  try { ringing?.source?.stop(); } catch { /* It had already ended. */ }
  ringing = undefined;
}

/** A buffer holding one channel of samples. */
export function bufferOf(samples, rate) {
  const buffer = context.createBuffer(1, samples.length, rate);
  buffer.getChannelData(0).set(samples);
  return buffer;
}

/** A web page can't ring while the phone sleeps, so a card can keep the screen on until it has rung. Returns the switch. */
export function screenLock() {
  let lock = null, wanted = false;
  return async on => {
    wanted = on;
    if (!on) { lock?.release().catch(() => {}); lock = null; return; }
    if (lock || !navigator.wakeLock || document.hidden) return;
    try {
      const got = await navigator.wakeLock.request('screen');
      // Two requests can overlap, and only one lock is kept to let go of later.
      if (!wanted || lock) return void got.release().catch(() => {});
      lock = got;
      got.addEventListener('release', () => { if (lock === got) lock = null; });
    } catch { /* Low Power Mode can refuse. */ }
  };
}
