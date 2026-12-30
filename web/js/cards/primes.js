import { clamp, fitCanvas, icon, stillness, store } from '../ui.js';
import { spot } from '../calm.js';

/** The spiral is 31 across, so it ends here. */
export const last = 961;
/** The prime factors of a number, smallest first. */
export function factors(number) {
  const found = [];
  for (let by = 2; by * by <= number; by++) while (number % by === 0) { found.push(by); number /= by; }
  return number > 1 ? [...found, number] : found;
}
export const isPrime = number => number > 1 && factors(number).length === 1;
export const primes = Array.from({ length: last }, (_, i) => i + 1).filter(isPrime);
const raised = '⁰¹²³⁴⁵⁶⁷⁸⁹';
const ordinal = place => place + (place % 100 > 10 && place % 100 < 14 ? 'th' : ['th', 'st', 'nd', 'rd'][place % 10] ?? 'th');
/** What the card says about a number, in two short lines. */
export function describe(number) {
  if (number === 1) return ['Not a prime', 'One divisor'];
  if (isPrime(number)) {
    const twins = [number - 2, number + 2].filter(isPrime);
    return [`${ordinal(primes.indexOf(number) + 1)} prime`, twins.length > 1 ? `Twins ${twins.join(', ')}` : twins.length ? `Its twin is ${twins[0]}` : 'No twin'];
  }
  const all = factors(number), each = [...new Set(all)].map(prime => [prime, all.filter(other => other === prime).length]);
  return [each.map(([prime, times]) => prime + (times > 1 ? raised[times] : '')).join(' × '), `${each.reduce((count, [, times]) => count * (times + 1), 1)} divisors`];
}

/** How a number splits into rings, largest prime outermost. Two twos make a square. */
export function rings(number) {
  const all = factors(number), twos = all.filter(prime => prime === 2).length;
  return [...all.filter(prime => prime > 2).reverse(), ...Array(twos >> 1).fill(4), ...(twos % 2 ? [2] : [])];
}
/** A place for each of a number's dots, in a circle of radius 1. */
export function dots(number) {
  const parts = rings(number);
  const build = level => {
    if (level === parts.length) return [[0, 0]];
    const count = parts[level], inner = build(level + 1), half = Math.sin(Math.PI / count), size = half / (1 + half), out = 1 - size;
    return Array.from({ length: count }, (_, i) => {
      const angle = i * 2 * Math.PI / count + (count === 4 ? Math.PI / 4 : count === 2 ? level % 2 * Math.PI / 2 : -Math.PI / 2);
      // Squares and pairs stay upright, and other groups face outward.
      const turn = count === 4 || count === 2 ? 0 : angle + Math.PI / 2, across = Math.cos(turn), down = Math.sin(turn);
      return inner.map(([x, y]) => [out * Math.cos(angle) + size * (x * across - y * down), out * Math.sin(angle) + size * (x * down + y * across)]);
    }).flat();
  };
  return build(0);
}
/** Where each number sits on the spiral, from 1 in the middle. */
export const spiral = [null];
for (let x = 0, y = 0, across = 1, down = 0, side = 1; spiral.length <= last; side++) {
  for (let turn = 0; turn < 2; turn++) {
    for (let i = 0; i < side && spiral.length <= last; i++) { spiral.push([x, y]); x += across; y += down; }
    [across, down] = [down, -across];
  }
}
const middle = 108, reach = 98, step = 6.8;
/** The number nearest a point on the spiral. Primes, the ones you can see, pull a little harder. */
export function numberAt([x, y]) {
  let best = 1, near = Infinity;
  for (let number = 1; number <= last; number++) {
    const [across, down] = spiral[number], away = Math.hypot(across * step + middle - x, down * step + middle - y) - (isPrime(number) ? 6 : 0);
    if (away < near) { near = away; best = number; }
  }
  return best;
}
/** Every ring turns alike, so the first dot's nearest neighbor is as close as any. */
function radius(places) {
  let near = 1;
  for (let i = 1; i < places.length; i++) near = Math.min(near, Math.hypot(places[i][0] - places[0][0], places[i][1] - places[0][1]));
  return clamp(near * reach * 0.43, 1.5, 46);
}
const tones = ['#ffd21f', '#ff7a59', '#5fe0c1', '#f49bd0', '#8fc1ff', '#c9e265', '#ffb04a'];

export default {
  id: 'primes', name: 'Primes',
  html: `<div class="body"><div class="modes"><button type="button"><span>Dots</span></button><button type="button"><span>Spiral</span></button></div><canvas role="img"></canvas>
    <div class="readout"><input aria-label="Number, 1 to ${last}" inputmode="numeric" enterkeyhint="done" autocomplete="off" maxlength="3"><div aria-live="polite"><b></b><span></span></div>
    <button type="button" class="key onward">Next prime</button><div class="two"><button type="button" class="key" aria-label="One less">${icon.minus}</button><button type="button" class="key"></button><button type="button" class="key" aria-label="One more">${icon.plus}</button></div></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q), [grouped, wound] = card.querySelectorAll('.modes button'), canvas = $('canvas'), field = $('input'), [less, count, more] = card.querySelectorAll('.two .key');
    let number = clamp(Math.round(store.get('primes', 60)) || 60, 1, last), winding = store.get('primes.spiral', false) === true, goal = dots(number), size = radius(goal), now = goal, nowSize = size, frame = 0, ticking = 0;
    const paint = () => {
      const context = fitCanvas(canvas, 216, 216), prime = isPrime(number);
      const dot = (x, y, r, color) => { context.fillStyle = color; context.beginPath(); context.arc(x, y, r, 0, 2 * Math.PI); context.fill(); };
      if (winding) {
        for (let other = 1; other <= last; other++) {
          const [x, y] = spiral[other];
          if (other !== number && isPrime(other)) dot(x * step + middle, y * step + middle, 2.7, prime ? '#201400' : '#ffd21f');
        }
        const [x, y] = spiral[number];
        dot(x * step + middle, y * step + middle, 7, '#ff5a36');
        context.strokeStyle = prime ? '#201400' : '#fff';
        context.lineWidth = 2.5;
        context.stroke();
        return;
      }
      const groups = rings(number)[0] ?? 1, each = now.length / groups;
      now.forEach(([x, y], i) => {
        const group = Math.floor(i / each);
        // The last group sits beside the first, so it can't share its color.
        dot(x * reach + middle, y * reach + middle, nowSize, prime ? '#201400' : number === 1 ? '#fff' : tones[groups % 7 === 1 && group === groups - 1 ? 3 : group % 7]);
      });
    };
    const write = () => {
      const prime = isPrime(number), [first, second] = describe(number), kinds = rings(number)[0];
      card.classList.toggle('prime', prime);
      if (document.activeElement !== field || +field.value !== number) field.value = number;
      $('.readout b').textContent = first;
      $('.readout span').textContent = second;
      grouped.setAttribute('aria-pressed', !winding);
      wound.setAttribute('aria-pressed', winding);
      canvas.setAttribute('aria-label', winding ? `The numbers 1 to ${last} in a spiral, with the primes marked` : prime ? `${number} dots in one ring` : number === 1 ? 'One dot' : `${number} dots in ${kinds} equal groups`);
      count.innerHTML = ticking ? icon.pause : icon.play;
      count.setAttribute('aria-label', ticking ? 'Stop counting' : 'Count up');
    };
    const go = to => {
      const from = now, fromSize = nowSize;
      number = clamp(to, 1, last);
      store.set('primes', number);
      goal = dots(number);
      size = radius(goal);
      cancelAnimationFrame(frame);
      write();
      const settle = part => {
        now = goal.map(([x, y], i) => { const [a, b] = from[Math.floor(i * from.length / goal.length)]; return [a + (x - a) * part, b + (y - b) * part]; });
        nowSize = fromSize + (size - fromSize) * part;
        paint();
      };
      if (winding || stillness()) { settle(1); return; }
      let start = null;
      const run = time => { start ??= time; const part = Math.min(1, (time - start) / 380); settle(1 - (1 - part) ** 3); if (part < 1) frame = requestAnimationFrame(run); };
      frame = requestAnimationFrame(run);
    };
    const stop = () => { clearInterval(ticking); ticking = 0; write(); };
    const jump = to => { stop(); go(to); };
    const view = to => { winding = to; store.set('primes.spiral', winding); cancelAnimationFrame(frame); now = goal; nowSize = size; write(); paint(); };
    grouped.onclick = () => view(false);
    wound.onclick = () => view(true);
    less.onclick = () => jump(number - 1);
    more.onclick = () => jump(number + 1);
    $('.onward').onclick = () => jump(primes.find(prime => prime > number) ?? 2);
    count.onclick = () => {
      if (ticking) { stop(); return; }
      ticking = setInterval(() => { if (number >= last) stop(); else go(number + 1); }, 900);
      go(number >= last ? 1 : number + 1);
    };
    canvas.onclick = event => { if (winding) jump(numberAt(spot(event, canvas, 216, 216))); };
    field.onfocus = () => { stop(); field.select(); };
    field.oninput = () => {
      field.value = field.value.replace(/\D/g, '').slice(0, 3);
      if (+field.value >= 1 && +field.value <= last) go(+field.value);
    };
    field.onblur = () => { field.value = number; };
    field.onkeydown = event => { if (event.key === 'Enter') field.blur(); };
    const rest = () => { cancelAnimationFrame(frame); now = goal; nowSize = size; if (ticking) stop(); };
    write();
    paint();
    return { show: paint, resize: paint, hide() { rest(); paint(); }, remove: rest };
  },
};
