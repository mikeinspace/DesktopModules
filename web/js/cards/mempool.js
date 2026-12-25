import { getJSON, Refresher } from '../net.js';
import { fitText, store } from '../ui.js';

const site = 'https://mempool.space';
const rateOf = value => Number.isFinite(value) && value >= 0;

/** Keeps what the card shows, or throws when an answer isn't what it should be. */
export function readMempool(projected, blocks, fees) {
  const { id, height, timestamp } = blocks[0];
  const chosen = [fees.hourFee, fees.halfHourFee, fees.fastestFee];
  const rates = projected.slice(0, 2).map(block => block.medianFee);
  if (!/^[0-9a-f]{64}$/i.test(id) || !(height > 0) || !(timestamp > 0) || ![...chosen, ...rates].every(rateOf)) throw new Error('Unexpected answer');
  return { id, height, timestamp, fees: chosen, rates };
}
export const rate = value => value > 0 && value < 0.01 ? '<0.01' : value.toLocaleString(undefined, { maximumFractionDigits: 2 });
export const age = seconds => seconds < 60 ? '<1m ago' : seconds < 3600 ? Math.floor(seconds / 60) + 'm ago' : Math.floor(seconds / 3600) + 'h ago';

const tile = (name, color) => `<a class="${name}" style="--tint:${color}" target="_blank" rel="noopener"><i></i><span></span><b class="r"></b></a>`;
const fee = (name, color) => `<div><span>${name}</span><span><b class="r" style="color:${color}"></b> sat/vB</span></div>`;

export default {
  id: 'mempool', name: 'mempool.space',
  html: `<div class="body"><div class="chain">${tile('later', '#20855e')}${tile('soon', '#1ca36b')}<i></i>${tile('mined', '#6957c6')}</div><div class="old"></div><div class="fees">${fee('Low', '#69e5b1')}${fee('Medium', '#ffda72')}${fee('High', '#ff9776')}</div><button type="button" class="wait"></button></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    let last = store.get('mempool.last', null);
    let failed = false;
    const fill = (name, title, value, path) => {
      const link = $('.' + name);
      link.querySelector('span').textContent = title;
      link.lastElementChild.textContent = value;
      link.href = site + path;
    };
    const draw = () => {
      for (const name of ['chain', 'fees']) $('.' + name).hidden = !last;
      $('.wait').hidden = !!last;
      $('.wait').textContent = failed ? 'mempool.space is unavailable. Tap to try again.' : 'Loading…';
      const old = last && (failed || Date.now() - last.date > 120_000);
      const sameDay = last && new Date(last.date).toDateString() === new Date().toDateString();
      $('.old').textContent = old ? 'Last updated ' + new Date(last.date).toLocaleString(undefined, sameDay ? { timeStyle: 'short' } : { dateStyle: 'medium', timeStyle: 'short' }) : '';
      if (!last) return;
      const projected = i => last.rates[i] === undefined ? '—' : rate(last.rates[i]) + ' sat/vB';
      fill('later', '~20 min', projected(1), '/mempool-block/1');
      fill('soon', 'Next', projected(0), '/mempool-block/0');
      fill('mined', age(Math.max(0, Date.now() / 1000 - last.timestamp)), '#' + last.height, '/block/' + last.id);
      card.querySelectorAll('.fees b').forEach((node, i) => { node.textContent = rate(last.fees[i]); });
      for (const node of card.querySelectorAll('.chain b, .fees span:last-child')) fitText(node);
    };
    const refresher = new Refresher(async () => {
      try {
        const answers = await Promise.all(['/api/v1/fees/mempool-blocks', '/api/blocks', '/api/v1/fees/recommended'].map(path => getJSON(site + path)));
        last = { date: Date.now(), ...readMempool(...answers) };
        store.set('mempool.last', last);
        failed = false;
      } catch { failed = true; }
      draw();
      return !failed;
    }, 55_000, 55_000);
    $('.wait').onclick = () => { failed = false; refresher.reset(); draw(); refresher.refresh(); };
    draw();
    return { resize: draw, show() { draw(); refresher.refresh(); } };
  },
};
