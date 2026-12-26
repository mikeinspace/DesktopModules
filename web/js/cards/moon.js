import { fitText } from '../ui.js';

const month = 29.530588853 * 86_400_000;
const day = 86_400_000;
const names = ['New moon', 'Waxing crescent', 'First quarter', 'Waxing gibbous', 'Full moon', 'Waning gibbous', 'Last quarter', 'Waning crescent'];

/** Mean months since the new moon of January 6, 2000, 18:14 UTC. */
export function reading(date) {
  const months = (date.getTime() - 947_182_440_000) / month;
  const cycle = months - Math.floor(months);
  return { cycle, fraction: (1 - Math.cos(cycle * 2 * Math.PI)) / 2, name: names[Math.round(cycle * 8) % 8] };
}
export const nextFull = date => {
  const { cycle } = reading(date);
  return new Date(date.getTime() + (cycle <= 0.5 ? 0.5 - cycle : 1.5 - cycle) * month);
};
const short = date => date.toLocaleDateString(undefined, { month: 'short', day: 'numeric' });

/** Mean months drift from the real moon by up to about half a day, so the date is approximate. */
export function fullMoon(date) {
  const { name, cycle } = reading(date), full = nextFull(date);
  const lead = name !== 'Full moon' ? 'Full about ' : cycle <= 0.5 ? 'Peaks about ' : 'Next about ';
  return lead + (full.toDateString() === date.toDateString() ? 'today' : short(full));
}

/** The lit part of the disc, waxing from the right as seen north of the equator. */
export function light({ cycle, fraction }, radius) {
  const side = cycle < 0.5 ? 1 : -1, bulge = radius * Math.abs(1 - 2 * fraction);
  const inner = (fraction < 0.5) === (side > 0) ? 0 : 1;
  return `M0 ${-radius}A${radius} ${radius} 0 0 ${side > 0 ? 1 : 0} 0 ${radius}A${bulge.toFixed(3)} ${radius} 0 0 ${inner} 0 ${-radius}z`;
}

const discs = (list, fill) => list.map(([x, y, r]) => `<circle cx="${x}" cy="${y}" r="${r}" fill="${fill}"/>`).join('');
const seas = [[-26, -28, 20], [18, -34, 14], [30, 6, 17], [-34, 22, 11], [4, 44, 9]];
const ticks = Array.from({ length: 8 }, (_, i) => `<rect x="-1.500" y="-96" width="3" height="7" fill="#3d2b0b" transform="rotate(${i * 45})"/>`).join('');

export default {
  id: 'moon', name: 'Moon Dial',
  html: `<div class="body"><svg class="face" viewBox="-100 -100 200 200" role="img"><circle r="98" fill="#b98f45" stroke="#f0d08a" stroke-width="2"/><circle r="86" fill="#0a0e1f"/>${ticks}<circle r="76" fill="#2b3150"/>${discs(seas, '#232843')}<clipPath id="moonlit"><path/></clipPath><g clip-path="url(#moonlit)"><circle r="77" fill="#f3eedb"/>${discs(seas, '#cfc8b0')}${discs([[-8, 12, 5], [38, 42, 6], [-52, -4, 4]], '#fffdf4')}</g></svg>
    <div class="side"><span class="date"></span><b></b><span class="lit"></span><span class="full"></span><input type="range" min="-15" max="15" step="1" value="0" aria-label="Days from today"><button type="button" class="key">Today</button></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    const slider = $('input');
    const draw = () => {
      const date = new Date(Date.now() + slider.value * day), moon = reading(date);
      const lit = Math.round(moon.fraction * 100) + '% lit';
      $('.date').textContent = date.toLocaleDateString(undefined, { weekday: 'short', month: 'short', day: 'numeric' });
      $('.side b').textContent = moon.name;
      fitText($('.side b'), 1.3);
      $('.lit').textContent = lit;
      $('.full').textContent = fullMoon(date);
      fitText($('.full'));
      // At new moon the lit path is a hairline along one edge.
      $('#moonlit path').setAttribute('d', moon.fraction > 0.005 ? light(moon, 76) : '');
      $('.face').setAttribute('aria-label', moon.name + ', ' + lit);
    };
    slider.oninput = draw;
    $('.key').onclick = () => { slider.value = 0; draw(); };
    draw();
    return { show: draw, resize: draw };
  },
};
