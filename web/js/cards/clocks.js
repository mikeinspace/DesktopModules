import { el, icon, store } from '../ui.js';

export function localClock(date, zone) {
  const parts = Object.fromEntries(new Intl.DateTimeFormat('en-US', { timeZone: zone, hour: 'numeric', minute: 'numeric', second: 'numeric', hourCycle: 'h23' })
    .formatToParts(date).map(part => [part.type, Number(part.value)]));
  return [parts.hour, parts.minute, parts.second];
}
export const cityName = zone => zone.split('/').at(-1).replaceAll('_', ' ');
const zones = () => Intl.supportedValuesOf?.('timeZone') ?? ['America/Toronto', 'America/Vancouver', 'America/New_York', 'America/Los_Angeles', 'Europe/London', 'Europe/Paris', 'Asia/Dubai', 'Asia/Kolkata', 'Asia/Singapore', 'Asia/Tokyo', 'Australia/Sydney', 'Pacific/Auckland'];
const valid = zone => { try { localClock(new Date(), zone); return true; } catch { return false; } };

const ticks = Array.from({ length: 12 }, (_, i) => `<path d="M0 ${i % 3 ? -21 : -19}V-23" transform="rotate(${i * 30})" opacity="${i % 3 ? 0.4 : 0.8}" stroke-width="${i % 3 ? 1 : 1.3}"/>`).join('');
const dial = `<svg viewBox="-27.500 -27.500 55 55" aria-hidden="true"><circle r="27" class="paper"/><g class="hands" stroke-linecap="round">${ticks}<path class="h" d="M0 0V-13" stroke-width="2.500"/><path class="m" d="M0 0V-18.400" stroke-width="1.700"/></g><path class="s" d="M0 4.600V-20.500" stroke-width=".9"/><circle r="1.550" class="pin"/></svg>`;
// The same scatter of stars as the Mac card.
const stars = Array.from({ length: 56 }, (_, i) => `<circle cx="${i * 97 % 224}" cy="${(i * i * 11 + 7 * i + 3) % 89}" r="${i % 6 ? 0.5 : 0.9}" opacity="${i % 3 ? 0.28 : 0.54}"/>`).join('');

export default {
  id: 'clocks', name: 'World Clock',
  html: `<svg class="stars" viewBox="0 0 224 140" fill="#fff" aria-hidden="true">${stars}</svg><div class="body">${`<button type="button" class="place">${dial}<b class="r"></b><span></span></button>`.repeat(3)}</div>`,
  run(card, app) {
    const places = [...card.querySelectorAll('.place')];
    const starters = ['America/Toronto', 'Europe/London', 'Asia/Tokyo'];
    const cities = store.get('clocks', starters).map((zone, i) => valid(zone) ? zone : starters[i]);
    const draw = () => {
      const now = new Date();
      places.forEach((place, i) => {
        const [hour, minute, second] = localClock(now, cities[i]);
        const day = hour >= 6 && hour < 18;
        const turn = (name, degrees) => place.querySelector(name).setAttribute('transform', `rotate(${degrees})`);
        turn('.h', (hour % 12 + minute / 60) * 30);
        turn('.m', (minute + second / 60) * 6);
        turn('.s', second * 6);
        const time = now.toLocaleTimeString(undefined, { timeZone: cities[i], hour: 'numeric', minute: '2-digit' });
        const key = cities[i] + time + day;
        if (place.dataset.key === key) return;
        place.dataset.key = key;
        place.classList.toggle('day', day);
        place.querySelector('b').textContent = time;
        const name = place.querySelector('span');
        name.innerHTML = day ? icon.sun : icon.moon;
        name.append(cityName(cities[i]));
        place.setAttribute('aria-label', `${cityName(cities[i])}, ${time}, ${day ? 'daytime' : 'nighttime'}. Change city`);
      });
    };
    const choose = index => {
      const field = el('<input type="search" autocomplete="off" aria-label="Search cities" placeholder="Search cities">');
      const list = el('<div></div>');
      const all = zones().filter(zone => zone.includes('/') && !zone.startsWith('Etc/'));
      const fill = () => {
        const words = field.value.trim().toLowerCase();
        const found = all.filter(zone => zone.replaceAll('_', ' ').toLowerCase().includes(words));
        list.replaceChildren(...found.slice(0, 40).map(zone => {
          const option = el('<button type="button" class="opt"><span></span><small></small></button>');
          option.firstElementChild.textContent = cityName(zone);
          option.lastElementChild.textContent = zone.split('/')[0].replaceAll('_', ' ');
          option.onclick = () => { cities[index] = zone; store.set('clocks', cities); draw(); app.close(); };
          return option;
        }));
        if (!found.length) list.textContent = 'No city by that name. Try the largest city in its time zone.';
      };
      field.oninput = fill;
      fill();
      app.sheet('Choose a city', 'Cities are listed by time zone.', [field, list]);
    };
    places.forEach((place, i) => { place.onclick = () => choose(i); });
    draw();
    const ticking = setInterval(draw, 1000);
    return { remove: () => clearInterval(ticking) };
  },
};
