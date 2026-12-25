import { clamp, drag, store } from '../ui.js';
import { getJSON, Refresher } from '../net.js';

/** Kraken's candle length in minutes, and how many make up each span. */
export const spans = { '1D': [5, 288], '1W': [60, 168], '1M': [60, 720], '1Y': [1440, 365] };

export function readCandles(answer, count) {
  if (answer.error?.length) throw new Error(answer.error[0]);
  const rows = Object.entries(answer.result ?? {}).find(([key]) => key !== 'last')?.[1];
  const points = (rows ?? []).slice(-count).map(row => [row[0] * 1000, Number(row[4])]).filter(([time, price]) => Number.isFinite(time) && price > 0);
  if (points.length < 2) throw new Error('No prices');
  // The line is under 400 pixels wide, so more points than this can't be seen.
  const step = Math.max(1, Math.ceil(points.length / 180));
  const kept = points.filter((_, i) => (points.length - 1 - i) % step === 0);
  if (kept[0] !== points[0]) kept.unshift(points[0]);
  return kept;
}

export const money = value => 'C$' + Math.round(value).toLocaleString('en-CA');
export const percent = value => (value > 0 ? '+' : value < 0 ? '−' : '') + Math.abs(value).toFixed(2) + '%';

export default {
  id: 'btc', name: 'BTC Price',
  html: `<div class="body"><div class="row top"><span class="q">BTC/CAD</span><span class="spans">${Object.keys(spans).map(name => `<button type="button">${name}</button>`).join('')}</span></div>
    <div class="row"><span class="p r"></span><span class="g"></span></div>
    <div class="chart"><svg preserveAspectRatio="none" viewBox="0 0 100 100" aria-hidden="true"><path fill="none" stroke-width="2.4" vector-effect="non-scaling-stroke" stroke-linejoin="round"/><line y1="-5" y2="105" stroke="#fff" stroke-opacity=".65" vector-effect="non-scaling-stroke" visibility="hidden"/></svg></div>
    <div class="row q"><span class="hint"></span><a href="https://www.kraken.com/prices/bitcoin" target="_blank" rel="noopener">Kraken</a></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    const buttons = [...card.querySelectorAll('.spans button')];
    const line = $('.chart line');
    let span = store.get('btc.span', '1D');
    if (!spans[span]) span = '1D';
    const saved = store.get('btc.last', {});
    const failed = {};
    let point = null;

    const draw = () => {
      buttons.forEach(button => button.setAttribute('aria-pressed', button.textContent === span));
      const reading = saved[span];
      const old = reading && Date.now() - reading.date > 1_800_000;
      $('.hint').textContent = !reading ? '' : failed[span] || old ? 'Last available price' : 'Slide to read';
      line.setAttribute('visibility', point === null ? 'hidden' : 'visible');
      if (!reading) {
        $('.p').textContent = failed[span] ? 'Price unavailable' : 'Loading…';
        $('.p').classList.add('wait');
        $('.g').textContent = '';
        $('.chart path').removeAttribute('d');
        return;
      }
      $('.p').classList.remove('wait');
      const points = reading.points;
      const prices = points.map(p => p[1]);
      const low = Math.min(...prices), range = Math.max(...prices) - low || 1;
      const change = (prices.at(-1) / prices[0] - 1) * 100;
      const chosen = point === null ? points.at(-1) : points[Math.round(point * (points.length - 1))];
      $('.p').textContent = money(chosen[1]);
      $('.g').textContent = point === null ? percent(change) : new Date(chosen[0]).toLocaleString(undefined,
        span === '1Y' ? { month: 'short', day: 'numeric', year: 'numeric' } : { month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' });
      $('.g').className = 'g' + (point !== null ? ' when' : change < 0 ? ' down' : '');
      const path = $('.chart path');
      path.setAttribute('d', 'M' + prices.map((price, i) => `${(i / (prices.length - 1) * 100).toFixed(2)} ${(95 - (price - low) / range * 90).toFixed(2)}`).join('L'));
      path.setAttribute('stroke', change < 0 ? '#ff5959' : '#40e869');
      if (point !== null) { line.setAttribute('x1', point * 100); line.setAttribute('x2', point * 100); }
    };

    const refreshers = Object.fromEntries(Object.entries(spans).map(([name, [interval, count]]) => [name, new Refresher(async () => {
      try {
        const points = readCandles(await getJSON(`https://api.kraken.com/0/public/OHLC?pair=XBTCAD&interval=${interval}`), count);
        saved[name] = { date: Date.now(), points };
        store.set('btc.last', saved);
        failed[name] = false;
      } catch { failed[name] = true; }
      if (name === span) draw();
      return !failed[name];
    }, 300_000, 90_000)]));

    buttons.forEach(button => {
      button.onclick = () => {
        span = button.textContent;
        store.set('btc.span', span);
        draw();
        refreshers[span].refresh();
      };
    });
    const slide = event => {
      if (!saved[span]) return;
      const box = $('.chart').getBoundingClientRect();
      point = clamp((event.clientX - box.left) / box.width, 0, 1);
      draw();
    };
    drag($('.chart'), slide, slide, () => { point = null; draw(); });
    draw();
    return { show: () => refreshers[span].refresh() };
  },
};
