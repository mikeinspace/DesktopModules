import { stillness, store } from '../ui.js';
import { calm } from '../calm.js';
import { getJSON, Refresher } from '../net.js';
import { money, percent, readCandles } from './bitcoin.js';
import { age, rate, readMempool } from './mempool.js';
import { condition, degrees, forecastAddress, weekday } from './weather.js';

export const kinds = ['Prices', 'Blocks', 'Weather'];
/** What each strip says: a name and a reading. The readings are the ones the other cards keep. */
export const strips = {
  Prices(reading) {
    const prices = (reading?.points ?? []).map(point => point[1]);
    if (prices.length < 2) return [];
    return [['Bitcoin', money(prices.at(-1))], ['24 hours', percent((prices.at(-1) / prices[0] - 1) * 100)], ['High', money(Math.max(...prices))], ['Low', money(Math.min(...prices))]];
  },
  Blocks(reading, now = Date.now()) {
    if (!reading?.fees) return [];
    return [['Block', '#' + reading.height], ['Mined', age(Math.max(0, now / 1000 - reading.timestamp))], ['Low fee', rate(reading.fees[0]) + ' sat/vB'], ['High fee', rate(reading.fees[2]) + ' sat/vB']];
  },
  Weather(reading, place) {
    const { current, daily } = reading ?? {};
    if (!current || !daily || !place) return [];
    return [[place, `${degrees(current.temperature_2m)} ${condition(current.weather_code)[0]}`],
      ...daily.time.slice(1, 4).map((day, i) => [weekday(day), `${degrees(daily.temperature_2m_max[i + 1])} ${condition(daily.weather_code[i + 1])[0]}`])];
  },
};
const teeth = Array.from({ length: 12 }, (_, i) => `<rect x="-3" y="-27" width="6" height="8" fill="#8a611a" transform="rotate(${i * 30})"/>`).join('');
const brass = 'fill="url(#tk-brass)" stroke="#8a611a" stroke-width="2"';

export default {
  id: 'ticker', name: 'Ticker Tape',
  html: `<div class="reading"><span></span><b></b></div><svg class="works" viewBox="0 0 176 162" aria-hidden="true"><defs><linearGradient id="tk-brass" x2="0" y2="1"><stop stop-color="#f6dd94"/><stop offset=".5" stop-color="#cfa140"/><stop offset="1" stop-color="#8a611a"/></linearGradient></defs><rect x="8" y="142" width="160" height="18" rx="5" fill="#4a2411"/><rect x="18" y="131" width="140" height="13" rx="4" fill="#703a1c"/><path d="M50 131V84h76v47z" fill="url(#tk-brass)"/><path d="M56 90h64M56 96h64" stroke="#8a611a" stroke-width="2"/>
    <g transform="translate(76 58)"><g class="wheel">${teeth}<circle r="22" ${brass}/><path d="M0-17V17M-17 0H17M-12-12L12 12M-12 12L12-12" stroke="#8a611a" stroke-width="3"/><circle r="6" fill="#f6dd94"/></g></g><g transform="translate(116 66)"><g class="wheel back"><circle r="16" ${brass}/><path d="M0-12V12M-12 0H12" stroke="#8a611a" stroke-width="3"/></g></g></svg>
    <div class="paper"><div class="tapeline" aria-hidden="true"></div></div><svg class="works" viewBox="0 0 176 162" aria-hidden="true"><path d="M72 100h34v52H72z" ${brass}/><circle cx="89" cy="113" r="4" fill="#6b4710"/><circle cx="89" cy="140" r="4" fill="#6b4710"/><path d="M16 141V74C16 26 48 6 88 6s72 20 72 68v67z" fill="#dff0ff" fill-opacity=".13" stroke="#eaf6ff" stroke-opacity=".75" stroke-width="2.500"/><path d="M30 118V74c0-28 12-44 30-52" fill="none" stroke="#fff" stroke-width="6" stroke-linecap="round" opacity=".5"/><circle cx="88" cy="5" r="5" fill="#eaf6ff"/></svg>
    <div class="body"><div class="low">${kinds.map(kind => `<button type="button" class="key">${kind}</button>`).join('')}<button type="button" class="key run"></button></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q), strip = $('.tapeline'), keys = [...card.querySelectorAll('.key:not(.run)')], wheels = card.querySelectorAll('.wheel');
    let kind = store.get('ticker.kind', 'Prices'), going = !stillness(), rows = [], ends = [], length = 0, along = 0, turned = 0, at = -1, failed = false;
    if (!kinds.includes(kind)) kind = 'Prices';
    const place = () => store.get('weather.place', null);
    const read = () => {
      if (kind === 'Prices') return strips.Prices(store.get('btc.last', {})['1D']);
      if (kind === 'Blocks') return strips.Blocks(store.get('mempool.last', null));
      const last = store.get('weather.last', null);
      return last?.place === place()?.id ? strips.Weather(last?.forecast, place()?.name) : [];
    };
    const say = row => { $('.reading span').textContent = row[0]; $('.reading b').textContent = row[1]; $('.reading b').classList.toggle('long', row[1].length > 10); };
    /** The reading shown is the one that has just left the machine. */
    const slide = () => {
      if (!rows.length || !length) return;
      const size = parseFloat(getComputedStyle(document.documentElement).fontSize), head = (along + 15) % length;
      const now = ends.findIndex(end => head < end);
      strip.style.transform = `translateX(${-(along % length)}rem)`;
      wheels[0].style.transform = `rotate(${-turned * 32 % 360}deg)`;
      wheels[1].style.transform = `rotate(${turned * 44 % 360}deg)`;
      if (now !== at && now >= 0 && size) { at = now; say(rows[now]); }
    };
    const lay = () => {
      const next = read(), same = JSON.stringify(next) === JSON.stringify(rows);
      keys.forEach((key, i) => key.setAttribute('aria-pressed', kinds[i] === kind));
      $('.run').textContent = stillness() ? 'Next' : going ? 'Stop' : 'Run';
      $('.run').disabled = !next.length;
      if (!next.length) {
        rows = []; at = -1; length = 0;
        strip.replaceChildren();
        say(kind === 'Weather' && !place() ? ['No city yet', 'Set in Weather'] : [kind, failed ? 'No reading' : 'Loading…']);
        return;
      }
      if (same && length) return;
      rows = next;
      const words = rows.map(row => `${row[0]} ${row[1]}`.toUpperCase());
      const set = () => words.map(text => Object.assign(document.createElement('span'), { textContent: `${text}  *  ` }));
      const first = set();
      strip.replaceChildren(...first);
      const size = parseFloat(getComputedStyle(document.documentElement).fontSize) || 10;
      ends = first.map(node => (node.offsetLeft + node.offsetWidth) / size);
      length = ends.at(-1);
      // Enough copies to reach past the machine from anywhere on the strip.
      for (let i = 0; i < Math.ceil(17 / Math.max(1, length)); i++) strip.append(...set());
      at = -1;
      strip.parentNode.setAttribute('aria-label', words.join(', '));
      slide();
    };
    const motion = calm(time => { if (going && rows.length) { along = (along + time * 2.7) % length; turned += time * 2.7; slide(); } });
    const refreshers = {
      Prices: new Refresher(async () => {
        const last = store.get('btc.last', {});
        if (!(Date.now() - last['1D']?.date < 300_000)) {
          const points = readCandles(await getJSON('https://api.kraken.com/0/public/OHLC?pair=XBTCAD&interval=5'), 288);
          store.set('btc.last', { ...store.get('btc.last', {}), '1D': { date: Date.now(), points } });
        }
        return true;
      }, 300_000, 90_000),
      Blocks: new Refresher(async () => {
        if (!(Date.now() - store.get('mempool.last', null)?.date < 120_000)) {
          const answers = await Promise.all(['/api/v1/fees/mempool-blocks', '/api/blocks', '/api/v1/fees/recommended'].map(path => getJSON('https://mempool.space' + path)));
          store.set('mempool.last', { date: Date.now(), ...readMempool(...answers) });
        }
        return true;
      }, 120_000, 90_000),
      Weather: new Refresher(async () => {
        const town = place(), last = store.get('weather.last', null);
        if (!town || last?.place === town.id && Date.now() - last.date < 900_000) return !!town;
        const forecast = await getJSON(forecastAddress(town));
        if (!Number.isFinite(forecast.current?.temperature_2m) || !Array.isArray(forecast.daily?.time)) throw new Error('No forecast');
        store.set('weather.last', { place: town.id, date: Date.now(), forecast });
        return true;
      }, 60_000, 60_000),
    };
    for (const refresher of Object.values(refreshers)) {
      const load = refresher.load;
      refresher.load = async current => { try { failed = false; return await load(current); } catch { failed = true; return false; } finally { lay(); } };
    }
    keys.forEach((key, i) => { key.onclick = () => { kind = kinds[i]; along = 0; failed = false; rows = []; store.set('ticker.kind', kind); lay(); refreshers[kind].refresh(); }; });
    $('.run').onclick = () => {
      if (stillness()) { along = (ends[(at + 1) % rows.length] - 0.1 - 15 + length * 9) % length; slide(); return; }
      going = !going;
      $('.run').textContent = going ? 'Stop' : 'Run';
      if (going) motion.show(); else motion.hide();
    };
    let watch;
    const rest = () => { motion.hide(); clearInterval(watch); };
    lay();
    return {
      show() { rest(); lay(); refreshers[kind].refresh(); watch = setInterval(() => { lay(); refreshers[kind].refresh(); }, 30_000); if (going) motion.show(); },
      resize() { rows = []; lay(); }, hide: rest, remove: rest,
    };
  },
};

