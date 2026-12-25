import { drag, store } from '../ui.js';
import { ring, silence, unlockSound } from '../sound.js';

const longest = 59 * 60;
export const clock = seconds => {
  const whole = Math.ceil(seconds);
  return Math.floor(whole / 60) + ':' + String(whole % 60).padStart(2, '0');
};
/** The next or previous multiple of five minutes, never less than one minute. */
export function nudge(seconds, minutes) {
  const shown = seconds / 60;
  const whole = minutes > 0 ? Math.floor(shown / 5 + 0.001) * 5 : Math.ceil(shown / 5 - 0.001) * 5;
  return Math.min(longest, Math.max(1, whole + minutes) * 60);
}

const marks = Array.from({ length: 60 }, (_, i) => {
  const major = i % 5 === 0;
  return `<g transform="rotate(${-i * 6})"><rect x="${major ? -1.75 : -1}" y="-91" width="${major ? 3.5 : 2}" height="${major ? 14 : 8}" fill="#5b1a12"/>${i % 10 ? '' : `<text y="-55" text-anchor="middle" font-size="23" font-weight="700" fill="#5b1a12">${i}</text>`}</g>`;
}).join('');

export default {
  id: 'timer', name: 'Kitchen Timer',
  html: `<div class="body"><div class="dial" tabindex="0" role="slider" aria-label="Timer dial" aria-valuemin="0" aria-valuemax="59"><svg viewBox="-108 -108 216 216" aria-hidden="true"><defs><linearGradient id="steel" x2="0" y2="1"><stop stop-color="#fff"/><stop offset=".5" stop-color="#9aa1a6"/><stop offset="1" stop-color="#e8ebed"/></linearGradient></defs><circle cy="4" r="102" opacity=".25"/><circle r="102" fill="url(#steel)"/><circle r="95" fill="#fff3e2"/><g class="face">${marks}<circle r="41" fill="#eadfc9" stroke="#c4b293" stroke-width="2"/><rect x="-10" y="-38" width="20" height="76" rx="10" fill="#fffdf8" stroke="#c4b293" stroke-width="2"/><rect x="-2.500" y="-33" width="5" height="20" rx="2.500" fill="#d9432f"/></g><path d="M-10-106h20L0-86z" fill="#22201e" stroke="#fff3e2" stroke-width="2"/></svg></div>
    <div class="side"><div class="time r"></div><div class="st" role="status"></div><div class="two"><button type="button" class="key" aria-label="Five minutes less">−5</button><button type="button" class="key" aria-label="Five minutes more">+5</button></div><button type="button" class="key go"></button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    let last = store.get('timer.last', 600);
    let set = last;
    let end = store.get('timer.end', 0);
    let done = false;
    let lock = null;
    let wanted = false;

    const left = () => end ? Math.max(0, Math.min(longest, (end - Date.now()) / 1000)) : set;

    // A web page can't ring while the phone sleeps, so the screen stays on until the timer ends.
    const stayAwake = async on => {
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
    const halt = () => {
      end = 0;
      store.remove('timer.end');
      stayAwake(false);
      if (done) { done = false; silence(); }
    };
    const start = () => {
      if (set <= 0) return;
      halt();
      unlockSound();
      last = set;
      store.set('timer.last', last);
      end = Date.now() + set * 1000;
      store.set('timer.end', end);
      stayAwake(true);
    };
    const draw = () => {
      if (end && Date.now() >= end) {
        halt();
        set = 0;
        done = true;
        ring();
        app.reveal('timer');
      }
      const now = left();
      $('.time').textContent = clock(now);
      const status = done ? 'Time’s up' : end ? 'Winding down' : 'Turn the dial';
      if ($('.st').textContent !== status) $('.st').textContent = status;
      $('.go').textContent = end ? 'Stop' : set > 0 ? 'Start' : 'Reset';
      $('.face').setAttribute('transform', `rotate(${now / 10})`);
      $('.dial').setAttribute('aria-valuenow', Math.round(now / 60));
      $('.dial').setAttribute('aria-valuetext', clock(now));
    };
    const step = minutes => {
      const running = end;
      const next = nudge(left(), minutes);
      halt();
      set = next;
      if (running) start();
      draw();
    };
    const [less, more] = card.querySelectorAll('.two button');
    less.onclick = () => step(-5);
    more.onclick = () => step(5);
    $('.go').onclick = () => {
      if (end) { const rest = left(); halt(); set = rest; } else if (set > 0) start(); else { halt(); set = last; }
      draw();
    };
    $('.dial').onkeydown = event => {
      const change = { ArrowUp: 5, ArrowRight: 5, ArrowDown: -5, ArrowLeft: -5 }[event.key];
      if (!change) return;
      event.preventDefault();
      event.stopPropagation();
      step(change);
    };

    let previous, wound, turned;
    const angle = event => {
      const box = $('.dial').getBoundingClientRect();
      return Math.atan2(event.clientY - box.top - box.height / 2, event.clientX - box.left - box.width / 2) * 180 / Math.PI;
    };
    drag($('.dial'), event => { previous = angle(event); wound = left(); turned = false; }, event => {
      const next = angle(event);
      const turn = ((next - previous + 540) % 360 + 360) % 360 - 180;
      if (!turned && Math.abs(turn) < 1) return;
      previous = next;
      if (!turned) { turned = true; halt(); }
      wound = Math.min(longest, Math.max(0, wound + turn * 10));
      set = Math.round(wound / 60) * 60;
      draw();
    }, () => { if (turned) start(); draw(); });

    // A timer from before the app was closed carries on, or shows that it ended.
    if (end && Date.now() >= end) { halt(); set = 0; done = true; } else if (end) stayAwake(true);
    draw();
    const ticking = setInterval(draw, 250);
    const awake = () => { if (!document.hidden) { if (end) stayAwake(true); draw(); } };
    document.addEventListener('visibilitychange', awake);
    return { remove() { clearInterval(ticking); document.removeEventListener('visibilitychange', awake); halt(); } };
  },
};
