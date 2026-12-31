import { clamp, drag, stillness, store } from '../ui.js';

// Original answers, cut into lines that fit the triangle.
export const answers = [['Oh,', 'absolutely'], ['Yes, and', 'soon'], ['Looks', 'good', 'from here'], ['Count', 'on it'], ['All signs', 'nod'], ['Go for it'], ['Better than', 'you think'], ['Yes, but', 'pack', 'a snack'],
  ['Too foggy', 'to say'], ['Sleep', 'on it'], ['Ask after', 'coffee'], ['Shake', 'harder'], ['Could go', 'either way'], ['Who’s', 'asking?'],
  ['Not this', 'time'], ['I would', 'not'], ['Nope'], ['Doubtful', 'at best'], ['Only in', 'dreams'], ['The stars', 'said no']];

/** Counts sharp changes of speed, and reports a shake after three close together. */
export function shakes() {
  let hits = [];
  return (force, now) => {
    // Some phones report no force at all, which must not count as one.
    if (!(force >= 14) || now - hits.at(-1) < 90) return false;
    hits = [...hits.filter(at => now - at < 900), now];
    if (hits.length < 3) return false;
    hits = [];
    return true;
  };
}
const movable = () => 'DeviceMotionEvent' in window && matchMedia('(pointer: coarse)').matches;

const part = (name, file) => `<img class="${name}" src="extras/scenes/Eight${file}.webp" alt="" draggable="false">`;
const bubbles = [[30, 0.35], [44, 0.2], [58, 0.45], [66, 0.25], [38, 0.25]];

export default {
  id: 'eight', name: 'Lucky 8 Ball',
  html: `<div class="body">${part('cast', 'Shadow')}<div class="ball" role="button" tabindex="0" aria-label="Shake the ball">${part('number', 'Front')}<span class="rolling"></span>${part('port', 'Window')}<div class="liquid"><div class="answer">${part('', 'Die')}<svg viewBox="28 25 144 144" aria-hidden="true"><text text-anchor="middle" fill="#f4f6ff" font-weight="700"></text></svg></div>${bubbles.map(([x, size]) => `<i style="left:${x}%;width:${size}rem;height:${size}rem"></i>`).join('')}<b></b></div>${part('shine', 'Glass')}</div><p role="status"></p><button type="button" class="key">Shake</button></div>`,
  run(card, app) {
    const $ = query => card.querySelector(query);
    const ball = $('.ball'), cast = $('.cast'), rolling = $('.rolling'), answer = $('.answer'), words = $('text'), said = $('p');
    // Where the ball is, in points of the Mac's card, and how far it has turned over: 0 shows the 8, and `over` the window.
    const over = 13, at = { x: 0, y: 0, lift: 0, tilt: 0, turned: 0 };
    let last = -1, from = null, travel = 0, prior, held = false, turn = 0;
    const write = lines => { const size = lines.length > 2 ? 14.5 : Math.min(19, Math.max(14.5, 142 / Math.max(...lines.map(line => line.length)))); words.setAttribute('font-size', size); words.innerHTML = lines.map((line, i) => `<tspan x="100" y="${[92, 83, 77][lines.length - 1] + i * size * 1.12}">${line}</tspan>`).join(''); };
    const place = () => {
      const rise = at.lift - at.y;
      ball.style.transform = `translate(${at.x / 10}rem,${-rise / 10}rem) rotate(${at.tilt}deg)`;
      cast.style.transform = `translateX(${at.x / 10}rem)`;
      cast.style.opacity = 1 - clamp(rise / 13, 0, 0.55);
    };
    const show = frame => {
      at.turned = frame;
      ball.dataset.side = frame === 0 ? 'number' : frame === over ? 'window' : 'turning';
      if (frame > 0 && frame < over) rolling.style.backgroundPosition = `${(frame - 1) % 4 / 3 * 100}% ${Math.floor((frame - 1) / 4) * 50}%`;
    };
    /** Calls back on every frame with 0 to 1, and never finishes once something newer has started. */
    const glide = (length, step) => new Promise(done => {
      const mine = turn, start = performance.now();
      const next = () => {
        if (mine !== turn) return;
        const share = Math.min(1, (performance.now() - start) / length);
        step(share);
        if (share < 1) requestAnimationFrame(next); else done();
      };
      next();
    });
    const roll = (to, length) => {
      const start = at.turned, distance = to - start;
      return glide(Math.max(1, length * Math.abs(distance) / over), share => {
        show(Math.round(start + distance * (share < 0.5 ? 2 * share * share : 1 - 2 * (1 - share) ** 2)));
        at.lift = Math.sin(share * Math.PI) * 4.5 * Math.min(1, Math.abs(distance));
        place();
      });
    };
    const settle = () => { const { x, y, tilt } = at; return glide(160, share => { at.x = x * (1 - share); at.y = y * (1 - share); at.tilt = tilt * (1 - share); place(); }); };
    const sink = () => { for (const node of [answer, ...card.querySelectorAll('.liquid i')]) node.getAnimations().forEach(motion => motion.cancel()); };
    const surface = () => {
      const lean = `rotateZ(${(Math.random() * 9 - 4.5).toFixed(1)}deg)`, way = Math.random() < 0.5 ? 1 : -1;
      answer.style.transform = lean;
      if (stillness()) return;
      answer.animate([
        { transform: `scale(.42) rotateX(58deg) rotateY(${-44 * way}deg) rotateZ(${95 * way}deg)`, opacity: 0, filter: 'blur(0.35rem) brightness(.35)' },
        { opacity: 0.55, filter: 'blur(0.15rem) brightness(.6)', offset: 0.4 },
        { transform: `scale(1.03) rotateX(-7deg) rotateY(${8 * way}deg) rotateZ(${-9 * way}deg)`, opacity: 1, filter: 'blur(0) brightness(1)', offset: 0.72 },
        { transform: `scale(.985) rotateX(3deg) rotateY(${-3 * way}deg) rotateZ(${5 * way}deg)`, offset: 0.87 },
        { transform: `scale(1) rotateX(0deg) rotateY(0deg) ${lean}`, opacity: 1, filter: 'blur(0) brightness(1)' }], { duration: 1500, easing: 'ease-in-out' });
      card.querySelectorAll('.liquid i').forEach((bubble, i) => bubble.animate([
        { transform: 'none', opacity: 0 }, { opacity: 0.8, offset: 0.2 }, { transform: `translate(${i % 2 ? 0.3 : -0.25}rem,-3rem)`, opacity: 0.7, offset: 0.6 },
        { transform: `translate(${i % 2 ? -0.15 : 0.2}rem,-6.4rem)`, opacity: 0 }], { duration: 1000 + i * 170, delay: i * 90, easing: 'ease-out' }));
    };
    /** Turns the ball over, and the answer floats up. */
    const reveal = async () => {
      let pick; do pick = Math.floor(Math.random() * answers.length); while (pick === last); last = pick;
      sink();
      answer.style.transform = 'scale(0)';
      if (stillness()) { Object.assign(at, { x: 0, y: 0, lift: 0, tilt: 0 }); place(); show(over); } else { settle(); await roll(over, 560); }
      write(answers[pick]);
      surface();
      await glide(stillness() ? 1 : 850, () => {});
      said.textContent = answers[pick].join(' ') + (/[?]$/.test(answers[pick].at(-1)) ? '' : '.');
    };
    const ask = async () => {
      turn++; held = false;
      said.textContent = 'Hmm…';
      if (!stillness()) {
        settle();
        await roll(0, 380);
        await glide(720, share => {
          const swing = Math.sin(share * Math.PI * 7) * (1 - share * 0.45) * Math.min(1, share * 8);
          Object.assign(at, { x: swing * 6.5, y: Math.cos(share * Math.PI * 6) * 2.5 * (1 - share) * Math.min(1, share * 8), lift: 3.5 * Math.sin(share * Math.PI), tilt: swing * 6 });
          place();
        });
      }
      reveal();
    };
    // Dragging the ball about shakes it. A tap does too.
    drag(ball, event => { from = prior = [event.clientX, event.clientY]; travel = 0; }, event => {
      const now = [event.clientX, event.clientY], point = card.offsetWidth / 224;
      travel += Math.hypot(now[0] - prior[0], now[1] - prior[1]) / point; prior = now;
      if (travel < 4) return;
      if (!held) {
        held = true; turn++;
        said.textContent = 'Keep shaking…';
        if (stillness()) show(0); else roll(0, 300);
      }
      at.x = clamp((now[0] - from[0]) / point * 0.7, -22, 22); at.y = clamp((now[1] - from[1]) / point * 0.7, -10, 10); at.tilt = at.x * 0.7;
      place();
    }, (_, cancelled) => { if (held) { held = false; turn++; said.textContent = 'Hmm…'; reveal(); } else if (!cancelled) ask(); });
    ball.onkeydown = event => { if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); ask(); } };
    $('.key').onclick = ask;
    // Shaking the phone is a choice in the card's menu, because iPhones ask before an app may feel movement.
    const shaken = shakes();
    let shown = false, listening = false;
    const feel = event => {
      const { x, y, z } = event.acceleration ?? {};
      if (shown && shaken(Math.hypot(x, y, z), performance.now())) ask();
    };
    const listen = async () => {
      if (listening || !movable()) return listening;
      try {
        if (DeviceMotionEvent.requestPermission && await DeviceMotionEvent.requestPermission() !== 'granted') return false;
      } catch { return false; }
      if (!listening) { listening = true; addEventListener('devicemotion', feel); }
      return true;
    };
    const deafen = () => { listening = false; removeEventListener('devicemotion', feel); };
    // An iPhone gives its answer only after a touch, and only until the app is closed.
    card.addEventListener('click', () => { if (store.get('eight.motion', false)) listen(); });
    const choose = async () => {
      if (store.get('eight.motion', false)) { store.set('eight.motion', false); deafen(); app.close(); app.toast('Shaking the phone is off'); return; }
      const on = await listen();
      store.set('eight.motion', on);
      app.close();
      app.toast(on ? 'Shake your phone to ask' : 'Your phone didn’t allow this. Close and reopen the app to be asked again.');
    };
    show(0);
    said.textContent = 'Think of a yes or no question.';
    return {
      show() { shown = true; },
      hide() { shown = false; },
      options: () => movable() ? [[store.get('eight.motion', false) ? 'Stop shaking the phone to ask' : 'Shake the phone to ask', choose]] : [],
      remove() { turn++; deafen(); },
    };
  },
};
