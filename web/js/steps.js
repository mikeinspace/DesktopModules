// Plays notes in step for the metronome and music box. The audio clock gets each step a little early, so a busy screen
// can't upset the beat.
import { asMusic, audio, awake, finish, solo } from './sound.js';

/** `play(context, step, when, output)` sounds a step, `gap()` is the seconds between steps, and `changed` and `mark(step, part)` draw. */
export function stepper({ play, gap, changed, mark }) {
  let playing = false, failed = false, shown = false;
  let next = 0, step = 0, ticking, frame, queue = [], output;
  const tick = context => {
    // After a long stall, carry on from now instead of rushing through the missed steps.
    if (next < context.currentTime - 0.05) next = context.currentTime + 0.03;
    while (next < context.currentTime + 0.15) {
      play(context, step, Math.max(next, context.currentTime), output);
      queue.push([next, step]);
      while (queue.length > 1 && queue[1][0] <= context.currentTime) queue.shift();
      next += gap();
      step += 1;
    }
  };
  const follow = () => {
    cancelAnimationFrame(frame);
    if (!playing || !shown) return;
    const now = audio()?.currentTime ?? 0;
    while (queue.length > 1 && queue[1][0] <= now) queue.shift();
    if (queue[0]?.[0] <= now) mark(queue[0][1], (now - queue[0][0]) / gap());
    frame = requestAnimationFrame(follow);
  };
  const stop = () => {
    finish(stop);
    clearInterval(ticking);
    cancelAnimationFrame(frame);
    queue = [];
    // Notes still ringing fade instead of clicking.
    if (output) { const old = output; output = undefined; old.gain.setTargetAtTime(0, old.context.currentTime, 0.03); setTimeout(() => old.disconnect(), 400); }
    if (playing) asMusic(false);
    playing = false;
    changed();
    mark(-1, 0);
  };
  const start = async () => {
    solo(stop);
    asMusic(true);
    const context = audio();
    playing = true;
    failed = false;
    changed();
    const ready = await awake();
    if (!playing) return;
    if (!ready) { stop(); failed = true; return changed(); }
    output = context.createGain();
    output.connect(context.destination);
    next = context.currentTime + 0.06;
    step = 0;
    clearInterval(ticking);
    ticking = setInterval(tick, 25, context);
    tick(context);
    follow();
  };
  // The phone slows the app down out of sight, which would break up the beat.
  const away = () => { if (document.hidden && playing) stop(); };
  document.addEventListener('visibilitychange', away);
  return {
    get playing() { return playing; },
    get failed() { return failed; },
    stop,
    toggle: () => playing ? stop() : start(),
    show() { shown = true; follow(); },
    hide() { shown = false; cancelAnimationFrame(frame); },
    remove() { stop(); document.removeEventListener('visibilitychange', away); },
  };
}

/** One fading note. */
export function pling(context, output, note, when, length, loud, shape = 'sine') {
  const voice = context.createOscillator(), level = context.createGain();
  voice.type = shape;
  voice.frequency.value = note;
  level.gain.setValueAtTime(0, when);
  level.gain.linearRampToValueAtTime(loud, when + 0.002);
  level.gain.exponentialRampToValueAtTime(0.0001, when + length);
  voice.connect(level).connect(output);
  voice.start(when);
  voice.stop(when + length + 0.02);
}
