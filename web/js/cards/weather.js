import { el, icon, store, svg } from '../ui.js';
import { getJSON, Refresher } from '../net.js';

const cloud = 'M7 18h10a4 4 0 0 0 .6-7.95A6 6 0 0 0 6.1 11.2 3.5 3.5 0 0 0 7 18z';
const high = 'M7 14.500h10a3.700 3.700 0 0 0 .5-7.350A5.700 5.700 0 0 0 6.300 8 3.300 3.300 0 0 0 7 14.500z';
const art = {
  sun: svg('<circle cx="12" cy="12" r="4"/><path d="M12 2.500v2M12 19.500v2M2.500 12h2M19.500 12h2M5.300 5.300l1.400 1.400M17.300 17.300l1.400 1.400M5.300 18.700l1.400-1.400M17.300 6.700l1.400-1.400"/>'),
  moon: icon.moon,
  cloud: svg(`<path d="${cloud}"/>`),
  part: svg('<path d="M13.500 6.200a3.600 3.600 0 0 1 5.900 3.600M16.500 1.800v1.600M21.200 4.200l-1.100 1.100M23 8.800h-1.600M11.800 4.200l1 1.100"/><path d="M6 20h9a3.600 3.600 0 0 0 .5-7.150A5.300 5.300 0 0 0 5.300 14 3 3 0 0 0 6 20z"/>'),
  fog: svg(`<path d="${high}"/><path d="M6 18h12M8 21.500h8"/>`),
  rain: svg(`<path d="${high}"/><path d="M8.500 18l-1 3M12.500 18l-1 3M16.500 18l-1 3"/>`),
  snow: svg(`<path d="${high}"/><path d="M8 18.500v.01M12 18.500v.01M16 18.500v.01M10 21.500v.01M14 21.500v.01" stroke-width="2.400"/>`),
  storm: svg(`<path d="${high}"/><path d="M13 16l-3 3.500h4L11 23"/>`),
};

/** Names for the World Meteorological Organization codes that Open-Meteo reports. */
export function condition(code) {
  if (code === 0) return ['Clear', 'sun'];
  if (code === 1) return ['Mostly sunny', 'sun'];
  if (code === 2) return ['Partly cloudy', 'part'];
  if (code === 3) return ['Cloudy', 'cloud'];
  if (code === 45 || code === 48) return ['Fog', 'fog'];
  if (code >= 51 && code <= 57) return ['Drizzle', 'rain'];
  if (code >= 61 && code <= 67) return ['Rain', 'rain'];
  if (code >= 71 && code <= 77 || code === 85 || code === 86) return ['Snow', 'snow'];
  if (code >= 80 && code <= 82) return ['Showers', 'rain'];
  if (code >= 95) return ['Storms', 'storm'];
  return ['Mixed', 'cloud'];
}

export function sky(code, day) {
  if (!day) return '#141f42';
  if (code <= 1) return '#2961b0';
  if (code <= 3) return '#30598c';
  if (code === 45 || code === 48) return '#526178';
  return '#263852';
}

export const degrees = value => Number.isFinite(value) ? Math.round(value).toFixed(0).replace(/^-0$/, '0') + '°' : '–';
export const weekday = date => new Date(date + 'T00:00:00Z').toLocaleDateString(undefined, { weekday: 'short', timeZone: 'UTC' });

export function forecastAddress(place) {
  return 'https://api.open-meteo.com/v1/forecast?' + new URLSearchParams({
    latitude: place.latitude, longitude: place.longitude, current: 'temperature_2m,weather_code,is_day',
    daily: 'temperature_2m_max,temperature_2m_min,weather_code', forecast_days: 7, timezone: 'auto',
  });
}

export default {
  id: 'weather', name: 'Weather',
  html: `<img class="cloud" alt="" src="img/cloud.webp" hidden><div class="body">
    <div class="row"><button type="button" class="city"></button><a class="q source" href="https://open-meteo.com/" target="_blank" rel="noopener"></a></div>
    <div class="report" hidden><div class="row"><span class="t r"></span><span class="now"><i></i><span class="words"></span></span></div><div class="days"></div></div>
    <button type="button" class="empty"></button></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    let place = store.get('weather.place', null);
    let last = store.get('weather.last', null);
    let failed = false;
    if (!last?.forecast || last.place !== place?.id || Date.now() - last.date > 86_400_000) last = null;

    const draw = () => {
      $('.city').textContent = place?.name ?? '';
      $('.city').setAttribute('aria-label', place ? place.name + ', change city' : 'Choose a city');
      const forecast = last?.forecast;
      $('.report').hidden = !forecast;
      $('.empty').hidden = !!forecast;
      $('.empty').textContent = !place ? 'Choose a city for local weather' : failed ? 'Weather unavailable. Tap to try again.' : 'Loading…';
      $('.source').textContent = !forecast ? '' : failed ? 'Last forecast' : 'Open-Meteo';
      const { current, daily } = forecast ?? {};
      card.style.setProperty('--sky', forecast ? sky(current.weather_code, current.is_day) : '#30598c');
      $('.cloud').hidden = ![2, 3].includes(current?.weather_code);
      if (!forecast) return;
      const [name, kind] = condition(current.weather_code);
      $('.t').textContent = degrees(current.temperature_2m);
      $('.now i').innerHTML = art[kind === 'sun' && !current.is_day ? 'moon' : kind];
      $('.words').textContent = `${!current.is_day && current.weather_code === 1 ? 'Mostly clear' : name}\nH: ${degrees(daily.temperature_2m_max[0])}  L: ${degrees(daily.temperature_2m_min[0])}`;
      $('.days').replaceChildren(...daily.time.slice(0, 7).map((date, i) => {
        const [title, symbol] = condition(daily.weather_code[i]);
        const day = el(`<div role="img"><span></span>${art[symbol]}<span></span></div>`);
        day.firstElementChild.textContent = weekday(date);
        day.lastElementChild.textContent = degrees(daily.temperature_2m_max[i]);
        day.setAttribute('aria-label', `${weekday(date)}, ${title}, high ${degrees(daily.temperature_2m_max[i])}, low ${degrees(daily.temperature_2m_min[i])}`);
        return day;
      }));
    };

    const refresher = new Refresher(async current => {
      if (!place) return false;
      const id = place.id;
      try {
        const forecast = await getJSON(forecastAddress(place));
        if (!current()) return false;
        if (!Number.isFinite(forecast.current?.temperature_2m) || !Array.isArray(forecast.daily?.time)) throw new Error('No forecast');
        last = { place: id, date: Date.now(), forecast };
        store.set('weather.last', last);
        failed = false;
      } catch {
        if (!current()) return false;
        failed = true;
      }
      draw();
      return !failed;
    }, 900_000, 60_000);

    const choose = () => {
      const form = el('<form class="find"><input type="search" enterkeyhint="search" autocomplete="off" aria-label="City" placeholder="City"><button type="submit" class="main">Search</button></form>');
      const found = el('<div aria-live="polite"></div>');
      const field = form.firstElementChild;
      let latest = 0;
      form.onsubmit = async event => {
        event.preventDefault();
        const name = field.value.trim();
        if (name.length < 2) return;
        const mine = latest += 1;
        found.textContent = 'Searching…';
        try {
          const answer = await getJSON('https://geocoding-api.open-meteo.com/v1/search?' + new URLSearchParams({ name, count: 6, language: (navigator.language || 'en').split('-')[0] }));
          if (mine !== latest) return;
          found.textContent = answer.results?.length ? '' : 'No city by that name.';
          for (const match of answer.results ?? []) {
            const option = el('<button type="button" class="opt"></button>');
            option.textContent = [match.name, match.admin1, match.country].filter(Boolean).join(', ');
            option.onclick = () => {
              place = { id: match.id, name: match.name, latitude: match.latitude, longitude: match.longitude };
              store.set('weather.place', place);
              store.remove('weather.last');
              last = null;
              failed = false;
              refresher.reset();
              draw();
              refresher.refresh();
              app.close();
            };
            found.append(option);
          }
        } catch { if (mine === latest) found.textContent = 'The search isn’t available right now.'; }
      };
      app.sheet('Choose a city', 'The city is sent to Open-Meteo to get its forecast.', [form, found]);
      field.focus({ preventScroll: true });
    };
    $('.city').onclick = choose;
    $('.empty').onclick = () => {
      if (!place) return choose();
      failed = false;
      refresher.reset();
      draw();
      refresher.refresh();
    };
    draw();
    return { show: () => refresher.refresh(), options: () => [['Change city…', choose]] };
  },
};
