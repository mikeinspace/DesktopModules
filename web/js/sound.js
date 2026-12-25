// One audio context for the app's own sounds. iPhones allow it only after a touch.
let context;
let bell;
let ringing;

export function unlockSound() {
  try {
    context ??= new (window.AudioContext || window.webkitAudioContext)();
    if (context.state !== 'running') context.resume().catch(() => {});
    bell ??= fetch('sound/bell.wav').then(r => { if (!r.ok) throw new Error(); return r.arrayBuffer(); })
      .then(data => context.decodeAudioData(data)).catch(() => { bell = undefined; });
  } catch { /* The timer still shows that time is up. */ }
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
