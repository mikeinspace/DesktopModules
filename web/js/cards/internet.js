import { fitCanvas, icon } from '../ui.js';

const longest = 60;
const own = 'manifest.webmanifest';
/** About 1 MB, already on the app's own site. */
const sample = 'materials/crushed-velvet.webp';

/** Bytes each second, in the Mac card's words. */
export function speedText(value) {
  let unit = 'B/s';
  for (const next of ['KB/s', 'MB/s', 'GB/s']) if (value >= 999.5) { value /= 1000; unit = next; }
  return [value.toLocaleString(undefined, unit === 'B/s' || value >= 100 ? { maximumFractionDigits: 0 } : { minimumFractionDigits: 1, maximumFractionDigits: 1 }), unit];
}
/** The middle of the last few answers, so one slow reply doesn't jump the number about. */
export const typical = values => {
  const recent = values.filter(value => value !== null).slice(-5).sort((a, b) => a - b);
  return recent.length ? recent[Math.floor(recent.length / 2)] : null;
};

const lane = (name, title, mark) => `<div class="gauge ${name}"><span>${mark}${title}</span><p><b class="r">—</b> <small></small></p><canvas aria-hidden="true"></canvas></div>`;

export default {
  id: 'internet', name: 'Internet Monitor',
  html: `<div class="body"><div class="row"><span class="state" role="status"></span><button type="button" class="speed-test">${icon.watch}<span></span></button></div><div class="row lanes">${lane('reply', 'Response', icon.reply)}${lane('load', 'Download', icon.load)}</div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    let replies = [], speeds = [], result = null, state = 'Checking…', testing = null, timer, seen = false, misses = 0;

    const plot = (canvas, values, tint) => {
      if (!canvas.clientWidth) return;
      const width = canvas.clientWidth, height = canvas.clientHeight, context = fitCanvas(canvas, width, height), unit = height / 40;
      context.fillStyle = tint + '1c';
      for (let i = 1; i < 4; i++) context.fillRect(width * i / 4, 0, 1, height);
      const known = values.map((value, i) => [i, value]).filter(([, value]) => value !== null);
      if (!known.length) return;
      const peak = Math.max(1, ...known.map(([, value]) => value)), base = height - 4 * unit;
      const points = known.map(([i, value]) => [4 + (width - 8) * (values.length === 1 ? 1 : i / (values.length - 1)), base - (base - 4 * unit) * value / peak]);
      const last = points.at(-1);
      const shade = context.createLinearGradient(0, 0, 0, height);
      shade.addColorStop(0, tint + '7a');
      shade.addColorStop(1, tint + '00');
      context.beginPath();
      points.forEach(([x, y]) => context.lineTo(x, y));
      context.strokeStyle = tint;
      context.lineWidth = 2;
      context.lineJoin = 'round';
      context.stroke();
      context.lineTo(last[0], height);
      context.lineTo(points[0][0], height);
      context.fillStyle = shade;
      context.fill();
      context.beginPath();
      context.arc(...last, 3, 0, Math.PI * 2);
      context.fillStyle = tint;
      context.fill();
    };
    const draw = () => {
      const offline = state === 'Offline' || state === 'No answer';
      $('.state').innerHTML = offline ? icon.offline : icon.wifi;
      $('.state').append(state);
      $('.state').classList.toggle('off', offline);
      $('.speed-test span').textContent = testing ? 'Testing…' : result === null ? 'Test speed' : 'Test again';
      $('.speed-test').disabled = !!testing || offline;
      const reply = typical(replies);
      $('.reply b').textContent = reply === null || offline ? '—' : Math.round(reply).toLocaleString();
      $('.reply small').textContent = reply === null || offline ? '' : 'ms';
      const [amount, unit] = result === null ? ['—', testing ? '' : 'Uses 1 MB'] : speedText(result);
      $('.load b').textContent = amount;
      $('.load small').textContent = unit;
      plot($('.reply canvas'), replies, '#63ecff');
      plot($('.load canvas'), speeds, '#ffb181');
    };
    const ping = async () => {
      let time = null;
      if (navigator.onLine) {
        const start = performance.now();
        try {
          const answer = await fetch(`${own}?fresh=${Date.now()}`, { method: 'HEAD', cache: 'no-store', signal: AbortSignal.timeout(6000) });
          if (answer.ok) time = performance.now() - start;
        } catch { /* It counts as a miss. */ }
      }
      if (!seen) return;
      misses = time === null ? misses + 1 : 0;
      state = !navigator.onLine ? 'Offline' : !misses ? 'Online' : misses > 1 ? 'No answer' : state;
      replies = [...replies, time].slice(-longest);
      draw();
      clearTimeout(timer);
      // The first few come quickly, so there is a line to see.
      timer = setTimeout(ping, replies.length < 8 ? 350 : 4000);
    };
    const test = async () => {
      const mine = testing = new AbortController(), stop = setTimeout(() => mine.abort(), 20_000);
      result = null;
      speeds = [];
      draw();
      try {
        // The app keeps its own copy of this file, so the address asks for a new one.
        const answer = await fetch(`${sample}?fresh=${Date.now()}`, { cache: 'no-store', signal: mine.signal });
        if (!answer.ok) throw new Error('HTTP ' + answer.status);
        const reader = answer.body.getReader(), start = performance.now();
        let bytes = 0, elapsed = 0;
        for (;;) {
          const { done, value } = await reader.read();
          if (done) break;
          bytes += value.length;
          elapsed = Math.max(1, performance.now() - start);
          speeds.push(bytes / elapsed * 1000);
        }
        if (testing !== mine) return;
        result = bytes / Math.max(1, elapsed) * 1000;
        const every = Math.ceil(speeds.length / longest);
        speeds = speeds.filter((_, i) => i % every === 0 || i === speeds.length - 1);
      } catch {
        if (testing !== mine) return;
        speeds = [];
        app.toast('The speed test didn’t finish');
      } finally { clearTimeout(stop); }
      testing = null;
      draw();
    };
    const quit = () => { seen = false; clearTimeout(timer); testing?.abort(); testing = null; };
    const change = () => { if (seen) { clearTimeout(timer); misses = 0; ping(); } };
    addEventListener('online', change);
    addEventListener('offline', change);
    $('.speed-test').onclick = test;
    draw();
    return {
      show() { if (seen) return; seen = true; draw(); clearTimeout(timer); ping(); },
      hide() { quit(); draw(); },
      resize: draw,
      remove() { quit(); removeEventListener('online', change); removeEventListener('offline', change); },
    };
  },
};
