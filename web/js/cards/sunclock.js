import { horizon, noon, shade, sunHeight, sunTimes } from '../sky.js';
import { choosePlace, skyPlace, timeIn, watchPlace } from '../place.js';

const minute = 60_000;
/** The day curves toward the top of the card, so even an overhead sun fits. The night is drawn flatter. */
export const level = height => 130 - (height > 0 ? 60 * (1 - Math.exp(-height / 30)) : height * 0.42);
const across = part => part / 1440 * 448;

export default {
  id: 'sunclock', name: 'Sun Clock',
  html: `<svg class="arc" viewBox="0 0 448 280" role="img"><path class="below" fill="#fff" opacity=".14"/><path class="line" fill="none" stroke="#fff" stroke-width="3" opacity=".7"/><path d="M0 130H448" stroke="#fff" stroke-width="2" stroke-dasharray="3 7" stroke-linecap="round"/><g class="disc"><circle class="glow" r="26" fill="#ffd65a" opacity=".35"/><circle class="orb" r="16" stroke="#ffd65a" stroke-width="3"/></g></svg>
    <div class="body"><button type="button" class="town"></button><div class="facts">${['Sunrise', 'Golden hour', 'Sunset'].map(name => `<div>${name}<b></b></div>`).join('')}</div>
    <div class="slide"><input type="range" min="0" max="1439" step="5" aria-label="Time of day"><button type="button" class="moment" aria-label="Back to now"></button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const slider = $('input');
    let live = true, drawn = '';
    let place, start;
    const draw = () => {
      const now = new Date();
      place = skyPlace(now);
      start = noon(now, place.zone).getTime() - 720 * minute;
      const day = JSON.stringify([start, place]);
      if (day !== drawn) {
        drawn = day;
        const points = Array.from({ length: 97 }, (_, i) => `${across(i * 15).toFixed(1)} ${(level(sunHeight(new Date(start + i * 15 * minute), place.spot))).toFixed(1)}`).join('L');
        $('.line').setAttribute('d', 'M' + points);
        $('.below').setAttribute('d', `M${points}L448 280L0 280Z`);
        const { rise, golden, set } = sunTimes(now, place);
        [rise, golden, set].forEach((time, i) => { card.querySelectorAll('.facts b')[i].textContent = time ? timeIn(time, place.zone) : 'None'; });
        $('.town').textContent = place.name;
        $('.town').setAttribute('aria-label', place.name + ', change city');
      }
      const at = live ? (now.getTime() - start) / minute : +slider.value;
      if (live) slider.value = at;
      const date = new Date(start + at * minute), height = sunHeight(date, place.spot), up = height > horizon, time = timeIn(date, place.zone);
      const [top, bottom] = shade(height).map(color => `rgb(${color})`);
      card.style.setProperty('--card', `linear-gradient(${top} 20%,${bottom})`);
      $('.disc').setAttribute('transform', `translate(${across(at).toFixed(1)} ${(level(height)).toFixed(1)})`);
      $('.glow').setAttribute('visibility', up ? 'visible' : 'hidden');
      $('.orb').setAttribute('fill', up ? '#ffd65a' : 'transparent');
      $('.moment').textContent = time;
      slider.setAttribute('aria-valuetext', time);
      $('.arc').setAttribute('aria-label', `In ${place.name} the sun is ${up ? 'up' : 'down'} at ${time}`);
    };
    slider.oninput = () => { live = false; draw(); };
    $('.moment').onclick = () => { live = true; draw(); };
    const choose = () => choosePlace(app);
    $('.town').onclick = choose;
    draw();
    const unwatch = watchPlace(draw);
    const ticking = setInterval(() => { if (live) draw(); }, 20_000);
    return { show() { live = true; draw(); }, remove() { unwatch(); clearInterval(ticking); }, options: () => [['Change city…', choose]] };
  },
};
