import { spot } from '../calm.js';

/** Each is a name, where it was on January 1, 2000, degrees a day, the length of its year, and its size and color here. */
export const planets = [
  ['Mercury', 252.25, 4.092339, '88 days', 5, '#b9aca0'], ['Venus', 181.98, 1.602131, '225 days', 7, '#ecc67c'], ['Earth', 100.46, 0.985609, '365 days', 7.5, '#3f8fe0'], ['Mars', 355.45, 0.524033, '687 days', 6, '#d9582f'],
  ['Jupiter', 34.4, 0.083086, '12 years', 12, '#d9a877'], ['Saturn', 49.94, 0.03346, '29 years', 10, '#e6cd92'], ['Uranus', 313.23, 0.01173, '84 years', 8.5, '#8fd8dc'], ['Neptune', 304.88, 0.005981, '165 years', 8.5, '#4a6ce8'],
];
const rings = [42, 62, 84, 106, 133, 160, 184, 205], flat = 0.37, day = 86_400_000;
/** A planet's average direction from the sun, in degrees. The real ones run a little ahead or behind. */
export const heading = (planet, date) => ((planets[planet][1] + planets[planet][2] * (date / day - 10_957.5)) % 360 + 360) % 360;
export function spotOf(planet, date) {
  const angle = heading(planet, date) * Math.PI / 180, back = Math.sin(angle);
  return { x: 218 + rings[planet] * Math.cos(angle), y: 88 - rings[planet] * flat * back, back, size: 1 - 0.12 * back };
}
export const nearest = ([x, y], date) => planets.map((_, i) => { const at = spotOf(i, date); return [Math.hypot(at.x - x, at.y - y), i]; }).sort((a, b) => a[0] - b[0])[0][1];

const ball = ([name, , , , r, color], i) => `<g data-planet="${i}"><circle r="${r}" fill="${color}"/><circle r="${r}" fill="url(#orrery-shade)"/>${name === 'Saturn' ? '<ellipse rx="17" ry="5" fill="none" stroke="#e9d3a0" stroke-width="3"/>' : ''}<circle class="halo" r="${r + (name === 'Saturn' ? 9 : 5)}" fill="none" stroke="#fff" stroke-width="2.5"/></g>`;

export default {
  id: 'orrery', name: 'Orrery',
  html: `<div class="body"><div class="today"></div><button type="button" class="model" aria-label="Choose a planet"><svg viewBox="0 0 436 172" aria-hidden="true"><defs>
    <linearGradient id="orrery-brass"><stop offset="0" stop-color="#8a611a"/><stop offset=".35" stop-color="#f6dd94"/><stop offset=".65" stop-color="#cfa140"/><stop offset="1" stop-color="#7a5414"/></linearGradient>
    <radialGradient id="orrery-sun" cx=".4" cy=".35" r=".8"><stop offset="0" stop-color="#fff6cf"/><stop offset=".5" stop-color="#ffc83d"/><stop offset="1" stop-color="#e07a10"/></radialGradient>
    <radialGradient id="orrery-shade" cx=".34" cy=".28" r=".85"><stop offset="0" stop-color="#fff" stop-opacity=".75"/><stop offset=".35" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".6"/></radialGradient></defs>
    ${rings.map(r => `<ellipse class="orbit" cx="218" cy="88" rx="${r}" ry="${(r * flat).toFixed(1)}" fill="none" stroke="url(#orrery-brass)"/>`).join('')}<g class="far"></g>
    <path d="M214 88h8l3 40h-14z" fill="url(#orrery-brass)"/><circle cx="218" cy="82" r="30" fill="#ffb52e" opacity=".16"/><circle cx="218" cy="82" r="19" fill="url(#orrery-sun)"/><g class="near">${planets.map(ball).join('')}</g></svg></button>
    <div class="two low"><div class="about" aria-live="polite"><b></b><span></span></div><button type="button" class="key go">Run</button><button type="button" class="key to-today">Today</button></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q), balls = [...card.querySelectorAll('[data-planet]')], orbits = [...card.querySelectorAll('.orbit')];
    let ahead = 0, chosen = 2, running = false, written = '';
    const date = () => Date.now() + ahead;
    const draw = () => {
      const now = date(), text = new Date(now).toLocaleDateString(undefined, { month: 'short', day: 'numeric', year: 'numeric' });
      if (text !== written) $('.today').textContent = written = text;
      const places = planets.map((_, i) => spotOf(i, now));
      // Planets behind the sun are drawn first, farthest away first.
      for (const [group, side] of [[$('.far'), places.map((at, i) => [at.back, i]).filter(([back]) => back > 0)], [$('.near'), places.map((at, i) => [at.back, i]).filter(([back]) => back <= 0)]]) {
        const order = side.sort((a, b) => b[0] - a[0]).map(([, i]) => balls[i]);
        if (order.some((ball, i) => group.children[i] !== ball) || group.childElementCount !== order.length) group.append(...order);
      }
      places.forEach(({ x, y, size }, i) => balls[i].setAttribute('transform', `translate(${x.toFixed(1)} ${y.toFixed(1)}) scale(${size.toFixed(3)})`));
    };
    const choose = planet => {
      chosen = planet;
      $('.about b').textContent = planets[planet][0];
      $('.about span').textContent = `Its year: ${planets[planet][3]}`;
      balls.forEach((ball, i) => ball.classList.toggle('on', i === planet));
      orbits.forEach((orbit, i) => orbit.classList.toggle('on', i === planet));
    };
    // Running is asked for, so it moves with Reduce Motion too, at a gentler pace.
    let frame = 0, last = 0;
    const step = time => {
      ahead += Math.min(60, time - last) * day * (matchMedia('(prefers-reduced-motion: reduce)').matches ? 0.01 : 0.045);
      last = time;
      draw();
      frame = requestAnimationFrame(step);
    };
    const run = on => {
      running = on;
      $('.go').textContent = on ? 'Stop' : 'Run';
      cancelAnimationFrame(frame);
      if (on) { last = performance.now(); frame = requestAnimationFrame(step); }
    };
    $('.model').onclick = event => choose(event.detail ? nearest(spot(event, $('.model'), 436, 172), date()) : (chosen + 1) % 8);
    $('.go').onclick = () => run(!running);
    $('.to-today').onclick = () => { run(false); ahead = 0; draw(); };
    choose(2);
    draw();
    return { show: draw, hide: () => run(false), remove: () => run(false) };
  },
};
