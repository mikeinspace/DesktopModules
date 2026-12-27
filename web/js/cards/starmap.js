import { evening, flat, middle, startingHour, starMap, stars, whereabouts } from '../sky.js';
import { choosePlace, skyPlace, timeIn, watchPlace } from '../place.js';
import { fitText } from '../ui.js';
import { spot } from '../calm.js';

export default {
  id: 'starmap', name: 'Star Map',
  html: `<div class="body"><svg class="disk" viewBox="-106 -106 212 212" role="img"><circle r="105" fill="#c9a24e"/><circle r="103" fill="#1c2850"/><circle r="80" fill="#050a1e" stroke="#c9a24e" stroke-width="2"/><g font-size="19" font-weight="700" text-anchor="middle" fill="#f4e7c4"><text y="-85">N</text><text y="98">S</text><text x="-91" y="7">E</text><text x="91.500" y="7">W</text></g><path class="lines" stroke="#7f93cf" stroke-width="1.500" fill="none"/><path class="chosen" stroke="#ffd65a" stroke-width="3" stroke-linecap="round" fill="none"/><g class="dots-of-light"></g></svg>
    <div class="side"><b class="name" aria-live="polite"></b><span class="where"></span><button type="button" class="town"></button><button type="button" class="moment" aria-label="Back to tonight"></button><input type="range" min="0" max="12" step=".25" aria-label="Hours after 6 pm"><button type="button" class="key">Next</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const slider = $('input'), disk = $('.disk');
    let live = true, chosen = null, map;
    const draw = () => {
      const now = new Date(), place = skyPlace(now);
      const hours = live ? startingHour(now, place.zone) : +slider.value;
      if (live) slider.value = hours;
      const date = new Date(evening(now, place.zone).getTime() + hours * 3_600_000);
      map = starMap(date, place.spot);
      const { seen, up } = map;
      const spots = seen.map(star => flat(star).map(value => value * 79));
      const path = ({ lines }) => lines.map(([a, b]) => `M${spots[a].map(v => v.toFixed(1))}L${spots[b].map(v => v.toFixed(1))}`).join('');
      // The patterns are listed with the best known first.
      if (!up.some(({ name }) => name === chosen)) chosen = up[0]?.name ?? null;
      const current = up.find(({ name }) => name === chosen), corners = new Set(current?.lines.flat());
      $('.lines').setAttribute('d', up.map(path).join(''));
      $('.chosen').setAttribute('d', current ? path(current) : '');
      $('.dots-of-light').innerHTML = stars.map(([, , size], i) => seen[i].height > 0 ? `<circle cx="${spots[i][0].toFixed(1)}" cy="${spots[i][1].toFixed(1)}" r="${Math.max(0.7, 2.9 - size * 0.6).toFixed(1)}" fill="${corners.has(i) ? '#fff4c8' : '#dfe7ff'}"/>` : '').join('');
      const where = current ? whereabouts(middle(current, seen)) : '', time = timeIn(date, place.zone);
      $('.name').textContent = chosen ?? 'Quiet sky';
      fitText($('.name'), 1.4);
      $('.where').textContent = where;
      $('.town').textContent = place.name;
      $('.town').setAttribute('aria-label', place.name + ', change city');
      $('.moment').textContent = time;
      slider.setAttribute('aria-valuetext', time);
      $('.key').disabled = up.length < 2;
      disk.setAttribute('aria-label', `The sky over ${place.name} at ${time}. ${chosen ? `${chosen}: ${where.toLowerCase()}` : ''}`);
    };
    slider.oninput = () => { live = false; draw(); };
    $('.moment').onclick = () => { live = true; draw(); };
    $('.key').onclick = () => { chosen = map.up[(map.up.findIndex(({ name }) => name === chosen) + 1) % map.up.length].name; draw(); };
    disk.onclick = event => {
      const [x, y] = spot(event, disk, 212, 212).map(value => (value - 106) / 79);
      if (Math.hypot(x, y) > 1 || !map.up.length) return;
      const far = pattern => Math.min(...pattern.lines.flat().map(star => { const [a, b] = flat(map.seen[star]); return Math.hypot(a - x, b - y); }));
      chosen = map.up.reduce((best, one) => far(one) < far(best) ? one : best).name;
      draw();
    };
    const choose = () => choosePlace(app);
    $('.town').onclick = choose;
    draw();
    const unwatch = watchPlace(draw);
    const ticking = setInterval(() => { if (live) draw(); }, 60_000);
    return { show() { live = true; draw(); }, resize: draw, remove() { unwatch(); clearInterval(ticking); }, options: () => [['Change city…', choose]] };
  },
};
