import { drag, stillness, store } from '../ui.js';

// Original answers, cut into lines that fit the triangle.
export const answers = [['Oh,', 'absolutely'], ['Yes, and', 'soon'], ['Looks', 'good', 'from here'], ['Count', 'on it'], ['All signs', 'nod'], ['Go for it'], ['Better than', 'you think'], ['Yes, but', 'pack', 'a snack'],
  ['Too foggy', 'to say'], ['Sleep', 'on it'], ['Ask after', 'coffee'], ['Shake', 'harder'], ['Could go', 'either way'], ['Who’s', 'asking?'],
  ['Not this', 'time'], ['I would', 'not'], ['Nope'], ['Doubtful', 'at best'], ['Only in', 'dreams'], ['The stars', 'said no']];

/** Counts sharp changes of speed, and reports a shake after three close together. */
export function shakes() {
  let hits = [];
  return (force, now) => {
    if (force < 14 || now - hits.at(-1) < 90) return false;
    hits = [...hits.filter(at => now - at < 900), now];
    if (hits.length < 3) return false;
    hits = [];
    return true;
  };
}
const movable = () => 'DeviceMotionEvent' in window && matchMedia('(pointer: coarse)').matches;

export default {
  id: 'eight', name: 'Lucky 8 Ball',
  html: `<div class="body"><div class="ball" role="button" tabindex="0" aria-label="Shake the ball"><svg viewBox="0 0 200 200" aria-hidden="true"><defs><radialGradient id="eight-a" cx=".36" cy=".26" r=".85"><stop offset="0" stop-color="#5d6070"/><stop offset=".3" stop-color="#23242e"/><stop offset="1" stop-color="#050509"/></radialGradient><radialGradient id="eight-b" cx=".5" cy=".4" r=".62"><stop offset="0" stop-color="#2a35a8"/><stop offset="1" stop-color="#0a0d3d"/></radialGradient></defs><circle cx="100" cy="100" r="98" fill="url(#eight-a)"/><ellipse cx="66" cy="30" rx="34" ry="13" fill="#fff" opacity=".3" transform="rotate(-26 66 30)"/><circle cx="100" cy="108" r="76" fill="#0b0b10"/><circle cx="100" cy="108" r="72" fill="url(#eight-b)"/><g class="tri"><path d="M100 172L38 68q-4-8 6-8h112q10 0 6 8z" fill="#4a63ff" stroke="#8ea0ff" stroke-width="2" stroke-linejoin="round"/><text text-anchor="middle" fill="#fff" font-size="14.500" font-weight="700"></text></g></svg></div><div class="side"><p role="status"></p><button type="button" class="key">Shake</button></div></div>`,
  run(card, app) {
    const ball = card.querySelector('.ball'), words = card.querySelector('text'), said = card.querySelector('p'), shake = card.querySelector('.key');
    let last = -1, timer, from = null, travel = 0, prior;
    const write = lines => { const size = lines.length > 2 ? 14.5 : Math.min(19, Math.max(14.5, 142 / Math.max(...lines.map(line => line.length)))); words.setAttribute('font-size', size); words.innerHTML = lines.map((line, i) => `<tspan x="100" y="${(lines.length === 1 ? 92 : 82) + i * size * 1.12}">${line}</tspan>`).join(''); };
    const ask = () => {
      clearTimeout(timer);
      let pick; do pick = Math.floor(Math.random() * answers.length); while (pick === last); last = pick;
      card.classList.add('murky'); said.textContent = 'Hmm…';
      ball.style.translate = '';
      if (!stillness()) ball.animate([0, -9, 8, -7, 7, -4, 0].map((x, i) => ({ transform: `translate(${x}%,${i % 2 ? 4 : -3}%) rotate(${x}deg)` })), { duration: 620 });
      timer = setTimeout(() => { write(answers[pick]); card.classList.remove('murky'); said.textContent = answers[pick].join(' ') + (/[?]$/.test(answers[pick].at(-1)) ? '' : '.'); }, stillness() ? 60 : 950);
    };
    // Dragging the ball about shakes it. A tap does too.
    drag(ball, event => { from = prior = [event.clientX, event.clientY]; travel = 0; }, event => {
      const now = [event.clientX, event.clientY];
      travel += Math.hypot(now[0] - prior[0], now[1] - prior[1]); prior = now;
      ball.style.translate = `${Math.max(-26, Math.min(40, (now[0] - from[0]) * 0.6))}px ${Math.max(-16, Math.min(16, (now[1] - from[1]) * 0.6))}px`;
      if (travel > 40) { card.classList.add('murky'); said.textContent = 'Keep shaking…'; }
    }, (_, cancelled) => { if (!cancelled || travel > 40) ask(); else ball.style.translate = ''; });
    ball.onkeydown = event => { if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); ask(); } };
    shake.onclick = ask;
    // Shaking the phone is a choice in the card's menu, because iPhones ask before an app may feel movement.
    const shaken = shakes();
    let shown = false, listening = false;
    const feel = event => {
      const { x, y, z } = event.acceleration ?? {};
      if (shown && x !== null && shaken(Math.hypot(x, y, z), performance.now())) ask();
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
    write(['Ask me', 'anything']);
    said.textContent = 'Think of a yes or no question.';
    return {
      show() { shown = true; },
      hide() { shown = false; },
      options: () => movable() ? [[store.get('eight.motion', false) ? 'Stop shaking the phone to ask' : 'Shake the phone to ask', choose]] : [],
      remove() { clearTimeout(timer); deafen(); },
    };
  },
};
