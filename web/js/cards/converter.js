import { icon, store } from '../ui.js';
import { getJSON } from '../net.js';

export const groups = {
  Distance: ['km', 'mi', 'm', 'ft', 'in', 'cm'], Weight: ['kg', 'lb', 'g', 'oz'], Temperature: ['°C', '°F', 'K'],
  Currency: ['CAD', 'USD', 'EUR', 'GBP', 'JPY', 'AUD', 'CHF', 'INR', 'MXN', 'CNY'],
};
const factors = { km: 1000, mi: 1609.344, m: 1, ft: 0.3048, in: 0.0254, cm: 0.01, kg: 1000, lb: 453.59237, g: 1, oz: 28.349523125 };

export function convert(value, from, to) {
  if (from === to) return value;
  if (factors[from] && factors[to]) return value * factors[from] / factors[to];
  if (groups.Temperature.includes(from)) {
    const celsius = from === 'K' ? value - 273.15 : from === '°F' ? (value - 32) * 5 / 9 : value;
    return to === 'K' ? celsius + 273.15 : to === '°F' ? celsius * 9 / 5 + 32 : celsius;
  }
  return null;
}
export function amount(text) {
  const value = text.trim() ? Number(text.trim().replace(',', '.')) : NaN;
  return Number.isFinite(value) ? value : null;
}

const options = list => list.map(name => `<option>${name}</option>`).join('');

export default {
  id: 'convert', name: 'Unit Converter',
  html: `<div class="body"><label class="pick kind"><select aria-label="Conversion">${options(Object.keys(groups))}</select></label>
    <div class="row"><input inputmode="decimal" autocomplete="off" aria-label="Amount" value="1"><label class="pick"><select aria-label="From"></select></label></div>
    <div class="row"><button type="button" aria-label="Swap units">${icon.swap}</button><output></output><label class="pick"><select aria-label="To"></select></label></div>
    <div class="q note" role="status"></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    const [kind, from, to] = card.querySelectorAll('select');
    const field = $('input');
    const rates = new Map();
    let asked = 0;

    const draw = async () => {
      store.set('convert', [kind.value, from.value, to.value]);
      const value = amount(field.value);
      const show = result => { $('output').textContent = result === null ? '–' : result.toLocaleString('en-CA', { maximumFractionDigits: Math.abs(result) >= 1000 ? 2 : 5 }); };
      const mine = asked += 1;
      $('.note').textContent = '';
      if (kind.value !== 'Currency' || from.value === to.value) return show(value === null ? null : convert(value, from.value, to.value));
      const pair = from.value + '/' + to.value;
      let rate = rates.get(pair);
      if (!rate) {
        show(null);
        $('.note').textContent = 'Loading reference rate…';
        try {
          rate = await getJSON('https://api.frankfurter.dev/v2/rate/' + pair);
          if (!(rate.rate > 0)) throw new Error('No rate');
          rates.set(pair, rate);
        } catch { if (mine === asked) $('.note').textContent = 'Reference rate unavailable'; return; }
        if (mine !== asked) return;
      }
      $('.note').textContent = 'Frankfurter • ' + rate.date;
      show(value === null ? null : value * rate.rate);
    };
    const units = (first, second) => {
      const list = groups[kind.value];
      from.innerHTML = to.innerHTML = options(list);
      from.value = list.includes(first) ? first : list[0];
      to.value = list.includes(second) ? second : list[1];
    };
    const [group, first, second] = store.get('convert', ['Distance', 'km', 'mi']);
    kind.value = groups[group] ? group : 'Distance';
    units(first, second);
    kind.onchange = () => { units(); draw(); };
    from.onchange = to.onchange = field.oninput = draw;
    field.onfocus = () => field.select();
    field.onkeydown = event => { if (event.key === 'Enter') field.blur(); };
    $('.row button').onclick = () => { [from.value, to.value] = [to.value, from.value]; draw(); };
    // The first drawing waits for the card to show, so a saved currency pair isn't looked up out of sight.
    return { show: () => draw() };
  },
};
