import { store } from '../ui.js';
import { play, ring } from '../fidget.js';
import { audio, screenLock } from '../sound.js';

export const waits = [5, 15, 60];
/** How long the beeper goes on by itself, in seconds. */
export const longestRing = 60;
/** Where a nudge stands: 'idle', 'waiting' or 'ringing', and the seconds left. */
export function nudge(end, now) {
  if (!end) return ['idle', 0];
  const left = Math.ceil((end - now) / 1000);
  return left > 0 ? ['waiting', left] : ['ringing', 0];
}
export const countdown = seconds => Math.floor(seconds / 60) + ':' + String(seconds % 60).padStart(2, '0');

export default {
  id: 'beeper', name: 'Beeper',
  html: `<div class="body"><div class="lcd-face"><input aria-label="Message" maxlength="22" autocomplete="off" autocorrect="off" spellcheck="false" enterkeyhint="done" placeholder="Message"><div><span role="status"></span><span class="left-time"></span></div></div>
    <div class="buttons">${waits.map(wait => `<button type="button">${wait === 60 ? '1<small>hour</small>' : `${wait}<small>min</small>`}</button>`).join('')}<button type="button" class="stop"></button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), face = $('.lcd-face'), field = $('input'), stop = $('.stop');
    const stayAwake = screenLock();
    let end = store.get('beeper.end', 0), beat = 0;
    field.value = store.get('beeper.text', 'Move the car');
    const draw = () => {
      const [state, left] = nudge(end, Date.now()), ringing = state === 'ringing';
      if (ringing) {
        if (!beat) { app.reveal('beeper'); stayAwake(false); }
        // It gives up after a while, but the message stays until it is read.
        if (beat < longestRing * 4 && beat % 4 === 0) ring('beeps');
        beat += 1;
      }
      face.classList.toggle('lit', ringing && beat % 4 < 3);
      card.classList.toggle('ringing', ringing);
      const say = { idle: 'When?', waiting: 'Buzzes in', ringing: '** Now **' }[state];
      if ($('[role=status]').textContent !== say) $('[role=status]').textContent = say;
      $('.left-time').textContent = left ? countdown(left) : '';
      stop.textContent = ringing ? 'Got it' : 'Cancel';
      stop.disabled = state === 'idle';
    };
    const set = to => { end = to; beat = 0; if (end) store.set('beeper.end', end); else store.remove('beeper.end'); stayAwake(!!end); draw(); };
    field.oninput = () => store.set('beeper.text', field.value);
    field.onkeydown = event => { if (event.key === 'Enter' && !event.isComposing) field.blur(); };
    [...card.querySelectorAll('.buttons button:not(.stop)')].forEach((button, i) => {
      button.setAttribute('aria-label', `Buzz in ${waits[i] === 60 ? 'one hour' : waits[i] + ' minutes'}`);
      button.onclick = () => { audio(); play('keyOn'); set(Date.now() + waits[i] * 60_000); };
    });
    stop.onclick = () => set(0);
    if (end) stayAwake(end > Date.now());
    draw();
    const ticking = setInterval(draw, 250);
    const awake = () => { if (!document.hidden) { if (end > Date.now()) stayAwake(true); draw(); } };
    document.addEventListener('visibilitychange', awake);
    return { running: () => end > Date.now() && { text: countdown(nudge(end, Date.now())[1]), counts: true, stop: () => set(0) }, remove() { clearInterval(ticking); document.removeEventListener('visibilitychange', awake); set(0); } };
  },
};
