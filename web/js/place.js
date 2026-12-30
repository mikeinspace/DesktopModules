// The city whose sky the Sun Clock and Star Map show, and where Pocket Globe calls home. It comes from the time zone, so nothing is sent anywhere.
import { el, store } from './ui.js';
import { cityName } from './cards/clocks.js';
import { ahead, zones } from './sky.js';

const known = zone => Object.hasOwn(zones, zone ?? '');
const here = () => Intl.DateTimeFormat().resolvedOptions().timeZone;

/** The Weather card's city is nearer than the zone's own, as long as its clocks agree with this phone's. */
export function automatic(home, city, forecast, date) {
  const zone = known(home) ? home : 'Europe/London';
  try {
    if (city && forecast?.place === city.id && ahead(date, forecast.forecast.timezone) === ahead(date, zone)) {
      return { name: city.name, zone, spot: [city.latitude, city.longitude] };
    }
  } catch { /* That zone isn't known here. */ }
  return { name: cityName(zone), zone, spot: zones[zone] };
}

export function skyPlace(date = new Date()) {
  const zone = store.get('sky.city', null);
  return known(zone) ? { name: cityName(zone), zone, spot: zones[zone] } : automatic(here(), store.get('weather.place', null), store.get('weather.last', null), date);
}

const watchers = new Set();
/** Calls back when the city changes on another card. Returns a function that stops. */
export function watchPlace(run) { watchers.add(run); return () => watchers.delete(run); }

export const timeIn = (date, zone) => date.toLocaleTimeString(undefined, { timeZone: zone, hour: 'numeric', minute: '2-digit' });

export function choosePlace(app) {
  const field = el('<input type="search" autocomplete="off" aria-label="Search cities" placeholder="Search cities">');
  const list = el('<div></div>');
  const all = (Intl.supportedValuesOf?.('timeZone') ?? Object.keys(zones)).filter(known);
  const pick = zone => () => { if (zone) store.set('sky.city', zone); else store.remove('sky.city'); watchers.forEach(run => run()); app.close(); };
  const option = (name, note, zone) => {
    const button = el('<button type="button" class="opt"><span></span><small></small></button>');
    button.firstElementChild.textContent = name;
    button.lastElementChild.textContent = note;
    button.onclick = pick(zone);
    return button;
  };
  const fill = () => {
    const words = field.value.trim().toLowerCase();
    const found = all.filter(zone => zone.replaceAll('_', ' ').toLowerCase().includes(words));
    list.replaceChildren(...(words ? [] : [option('Automatic', 'Follows this phone', null)]), ...found.slice(0, 40).map(zone => option(cityName(zone), zone.split('/')[0], zone)));
    if (!list.childElementCount) list.textContent = 'No city by that name. Try the largest city in its time zone.';
  };
  field.oninput = fill;
  fill();
  app.sheet('Choose a city', 'Used by Sun Clock, Star Map and Pocket Globe. Cities are listed by time zone, and nothing is sent anywhere.', [field, list]);
}
