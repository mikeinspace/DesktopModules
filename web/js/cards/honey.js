import { fitCanvas, fitText, stillness, store } from '../ui.js';
import { playTune, runSoundButton, soundButton } from '../gamekit.js';

const choice = (title, result, { days = 0, ...goods } = {}) => ({ title, result, days, goods });
/** The two places where goods can be traded are on every trip. */
export const events = [
  { mile: 14, text: 'A cart pin snaps on the climb.', choices: [choice('Whittle a new one', 'A day of whittling. The cart rolls again.', { days: 1 }), choice('Trade a honey', 'A cooper takes the honey and fits a pin.', { honey: -1 })] },
  { mile: 25, always: true, text: 'Kettle Creek. The miller likes honey.', choices: [choice('2 honey for 8 oats', 'Eight measures of oats, still warm.', { oats: 8, honey: -2 }), choice('Move along', 'You wave to the miller and go on.')] },
  { mile: 38, text: 'Sleet. The hives are getting cold.', choices: [choice('Wrap the hives', 'Snug. You can hear them humming.', { blankets: -1 }), choice('Keep going', 'One hive goes quiet in the cold.', { hives: -1 })] },
  { mile: 50, always: true, text: 'Juniper Rest. A weaver is packing up.', choices: [choice('1 honey for a blanket', 'A striped one. The mule approves.', { honey: -1, blankets: 1 }), choice('Move along', 'The road tips up toward the saddle.')] },
  { mile: 63, text: 'A bear sits down behind the cart.', choices: [choice('Leave it a honey', 'The bear stops to eat. You do not.', { honey: -1 }), choice('Bang the pots', 'It runs off, and so does a hive.', { hives: -1 })] },
  { mile: 75, text: 'Fog on Windy Saddle. No road in sight.', choices: [choice('Wait for morning', 'Morning. The valley is right there.', { days: 1, oats: -1 }), choice('Trust the mule', 'A long way round, but the mule knew.', { oats: -3 })] },
  { mile: 88, text: 'Clover by the road, all in flower.', choices: [choice('Let them feed', 'Two jars fuller, and in no hurry.', { days: 1, honey: 2 }), choice('Nearly there', 'You can see the valley gate.')] },
];
const length = 100;
const lastDay = 14;
const places = [[50, 'Juniper Rest'], [75, 'Windy Saddle'], [length, 'Clover Valley']];
const count = (number, name) => `${number} ${name}${number === 1 ? '' : 's'}`;

/** One trip with the hives. Every rule is here, so a trip can be played without its card. */
export class Trail {
  day = 1; mile = 0; event = null; outcome = 'traveling';
  goods = { oats: 24, honey: 3, blankets: 2, hives: 5 };
  line = 'Clover Valley, 100 miles. Beat the frost.';
  constructor(met = events.filter(event => event.always || Math.random() < 0.5)) { this.met = met; }

  get #ahead() {
    const [mile, name] = places.find(([at]) => at > this.mile) ?? places.at(-1);
    return `${name} is ${count(mile - this.mile, 'mile')} on.`;
  }
  /** A day on the road, which something may cut short. */
  travel(hurry) {
    if (this.outcome !== 'traveling' || this.event) return;
    const target = Math.min(length, this.mile + (hurry ? 18 : 12));
    this.event = this.met.find(({ mile }) => mile > this.mile && mile <= target) ?? null;
    this.mile = this.event?.mile ?? target;
    this.day += 1;
    this.goods.oats -= hurry ? 4 : 2;
    this.line = this.event?.text ?? ['Good road today. ', 'Dry and bright. ', 'A long day. '][this.day % 3] + this.#ahead;
    this.#settle();
  }
  feedBees() {
    if (this.outcome !== 'traveling' || this.event) return;
    this.day += 1;
    this.goods.oats -= 1;
    this.goods.honey += 2;
    this.line = 'The bees work the thyme. Two more honey.';
    this.#settle();
  }
  /** Returns false when there isn't enough to pay with. */
  choose({ days, goods, result }) {
    if (this.outcome !== 'traveling' || !this.event) return false;
    if (this.goods.honey + (goods.honey ?? 0) < 0) { this.line = 'Not enough honey for that.'; return false; }
    if (this.goods.blankets + (goods.blankets ?? 0) < 0) { this.line = 'No blankets left to wrap them in.'; return false; }
    this.day += days;
    for (const name in goods) this.goods[name] += goods[name];
    this.event = null;
    this.line = result;
    this.#settle();
    return true;
  }
  #settle() {
    this.goods.oats = Math.max(0, this.goods.oats);
    if (this.goods.hives < 1) this.#stop('The last hive is gone. Turn back for home.');
    else if (this.mile >= length) {
      this.outcome = 'arrived';
      this.line = `Clover Valley, day ${this.day}, with ${count(this.goods.hives, 'hive')}.`;
    } else if (this.day > lastDay) this.#stop('First frost. The road is shut till spring.');
    else if (this.goods.oats < 1) this.#stop('No oats left. The mule sits down.');
  }
  #stop(reason) { this.event = null; this.outcome = 'stopped'; this.line = reason; }
}

/** Morning, noon, sleet on the climb, then the valley. */
const lights = [
  { sky: '#f7b98a', sun: '#fff1c9', peaks: '#c9788a', hills: '#8f4f74', trees: '#6b3560', road: '#4c2748', tufts: '#3a1c39' },
  { sky: '#9fd0d6', sun: '#fff6d8', peaks: '#6d95ab', hills: '#4a7a78', trees: '#2f5c58', road: '#7a5a3c', tufts: '#4f3a2a' },
  { sky: '#8e99b5', sun: '#dfe6f2', peaks: '#66718f', hills: '#4c5674', trees: '#363f5a', road: '#4d4a58', tufts: '#33313f' },
  { sky: '#f9d67a', sun: '#fffbe6', peaks: '#e79a5c', hills: '#8aa04a', trees: '#58752f', road: '#a8803f', tufts: '#6f8a33' },
];

/** Built when first drawn, because only a browser has Path2D. */
let art;
const paths = () => art ??= Object.fromEntries(Object.entries({
  peaks: 'M-40 104V66L10 34l26 18 34-30 44 38 30-16 40 26 36-40 48 44 28-18 40 24 40-42 50 46 30-20 40 22 34-36 50 40 30-16 40 26 40-38 60 40v36z',
  snow: 'M70 22l-13 12 9-2 6 5 7-6 8 4zM220 30l-13 13 9-2 5 5 7-5 9 4zM376 26l-13 13 9-2 5 5 7-5 9 5z',
  hive: 'M0 0v-9Q0-20 9-20T18-9V0z', bands: 'M.6-5h16.8M.6-10h16.8M3-15h12', pole: 'M112 3l32-9', spokes: 'M-9 0H9M0-9V9M-6-6L6 6M6-6L-6 6',
  mule: 'M236 62q2-8 14-8h26q8 0 13-7l9-14q3-4 8-3l10 5q5 3 3 7l-2 3-12-1-8 17q-4 10-14 11h-34q-12 0-13-10z', ears: 'M300 33l-3-15 7 13zM306 31l1-15 4 15z',
  tail: 'M237 60q-8 4-7 16', mane: 'M298 34l-14 20', straps: 'M250 57h22M250 62h22', lead: 'M320 42q14 6 26 4',
  coat: 'M344 46q8-5 16 0l5 31h-25z', arm: 'M352 50l14 12', veil: 'M343 33h20l-2 13q-8 4-16 0z', hat: 'M338 33q15-5 30 0l-7-2q-2-9-8-9t-8 9z', staff: 'M367 38v48',
}).map(([name, drawing]) => [name, new Path2D(drawing)]));

/** The road, the cart and the walker, drawn 104 units high at any width. `top` is how far the sky reaches above that. */
function paint(c, across, top, { mile, stride, hives }) {
  const p = paths(), light = lights[Math.min(3, Math.floor(mile / 25))];
  const disc = (x, y, r, fill) => { c.beginPath(); c.arc(x, y, r, 0, 7); c.fillStyle = fill; c.fill(); };
  const block = (x, y, w, h, fill) => { c.fillStyle = fill; c.fillRect(x, y, w, h); };
  const shape = (path, fill) => { c.fillStyle = fill; c.fill(path); };
  const line = (path, color, wide) => { c.strokeStyle = color; c.lineWidth = wide; c.stroke(path); };
  const at = (x, y, run) => { c.save(); c.translate(x, y); run(); c.restore(); };
  const legs = (steps, color) => {
    c.beginPath();
    for (const [x, y, toX, toY] of steps) { c.moveTo(x, y); c.lineTo(toX, toY); }
    c.lineCap = 'round'; c.strokeStyle = color; c.lineWidth = 5; c.stroke(); c.lineCap = 'butt';
  };
  c.translate(0, top);
  block(0, -top, across, 104 + top, light.sky);
  disc(60 + mile * 1.6 * across / 412, 42 - Math.sin(mile / 100 * 3.1) * 8, 15, light.sun);
  // The range repeats, because a wide card sees past its end.
  for (let turn = 0; turn < 3; turn++) at(turn * 700 - mile * 1.6, 0, () => { shape(p.peaks, light.peaks); shape(p.snow, '#ffffffbf'); });
  const shift = mile * 5;
  c.beginPath();
  c.moveTo(0, 104);
  for (let x = 0; x <= across + 8; x += 8) c.lineTo(x, 74 + 5 * Math.sin((x + shift) / 38) + 2 * Math.sin((x + shift) / 17));
  c.lineTo(across + 8, 104);
  c.fillStyle = light.hills; c.fill();
  c.beginPath();
  for (let i = Math.floor(shift / 47) - 1, last = i + Math.floor(across / 47) + 3; i <= last; i++) {
    const wood = Math.abs(i), x = i * 47 + wood * wood * 13 % 29 - shift, tall = 20 + wood * 7 % 17;
    c.moveTo(x, 82); c.lineTo(x + tall * 0.32, 82 - tall); c.lineTo(x + tall * 0.64, 82); c.closePath();
  }
  c.fillStyle = light.trees; c.fill();
  block(0, 86, across, 18, light.road);
  c.beginPath();
  const near = mile * 26;
  for (let i = Math.floor(near / 48) - 1, last = i + Math.floor(across / 48) + 3; i <= last; i++) {
    const x = i * 48 + Math.abs(i) % 5 * 6 - near;
    c.moveTo(x, 103); c.lineTo(x + 3, 95); c.lineTo(x + 6, 100); c.lineTo(x + 9, 91); c.lineTo(x + 12, 103); c.closePath();
  }
  c.fillStyle = light.tufts; c.fill();

  // The cart, mule and walker run from 94 to 370 in the drawing.
  at((across - 276) / 2 - 94, 4, () => {
    const swing = Math.sin(stride) * 6;
    at(96, 74, () => {
      block(0, 0, 112, 7, '#8a4a1f');
      line(p.pole, '#8a4a1f', 3);
      for (let i = 0; i < hives; i++) at(3 + i * 21.5, 0, () => { shape(p.hive, '#f3b640'); line(p.bands, '#b8741f', 1.6); line(p.hive, '#7a4413', 1.5); disc(9, -3.5, 2.3, '#4a240c'); });
      for (const x of [22, 90]) at(x, 9, () => {
        c.rotate(mile * 70 * Math.PI / 180);
        c.beginPath(); c.arc(0, 0, 10, 0, 7); c.strokeStyle = '#4a240c'; c.lineWidth = 3; c.stroke();
        line(p.spokes, '#4a240c', 1.6);
      });
    });
    legs([[247, 70, 245 + swing, 86], [282, 68, 284 - swing, 86], [254, 71, 256 - swing, 86], [275, 70, 273 + swing, 86]], '#4b3a3c');
    line(p.tail, '#33262a', 3);
    shape(p.mule, '#6d5557');
    shape(p.ears, '#6d5557');
    line(p.mane, '#33262a', 4);
    disc(309, 36, 1.8, '#1d1316');
    block(250, 53, 22, 13, '#d6503c');
    line(p.straps, '#ffe0a3', 1.5);
    line(p.lead, '#4a240c', 1.5);
    at(0, -Math.abs(Math.sin(stride)) * 1.5, () => {
      legs([[347, 74, 346 - swing, 85], [357, 74, 359 + swing, 85]], '#3a2530');
      shape(p.coat, '#2f7f86');
      c.lineCap = 'round'; line(p.arm, '#246269', 5); c.lineCap = 'butt';
      disc(353, 37, 6, '#d99a6c');
      shape(p.veil, '#ffffff73');
      shape(p.hat, '#f6dc9a');
      line(p.hat, '#a9762c', 1);
      line(p.staff, '#5a3018', 2.5);
    });
  });

  // The whole road along the top, with a stop at each quarter.
  const y = 11 - top, road = across - 40;
  const way = (miles, color) => { c.beginPath(); c.moveTo(20, y); c.lineTo(20 + road * miles / 100, y); c.lineCap = 'round'; c.strokeStyle = color; c.lineWidth = 3; c.stroke(); };
  const dot = (miles, r, fill) => { disc(20 + road * miles / 100, y, r, fill); c.strokeStyle = '#2a1430'; c.lineWidth = 2; c.stroke(); };
  way(100, '#2a14308c');
  if (mile) way(mile, '#fff');
  for (let stop = 0; stop <= 4; stop++) dot(stop * 25, 4, '#fff');
  dot(mile, 6, '#f3b640');
}

const stores = ['Oats', 'Honey', 'Blankets', 'Hives'];

export default {
  id: 'honey', name: 'The Honey Road',
  html: `<div class="body"><div class="scene"><canvas role="img"></canvas><b class="day"></b></div><div class="row">${stores.map(name => `<span>${name} <b></b></span>`).join('')}${soundButton}</div><p class="line" role="status"></p><div class="two"></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    const canvas = $('canvas');
    let trail = new Trail(), shown = 0, stride = 0, frame = 0, best = store.get('honey.best', 0);

    const scene = () => {
      const { width: w, height: h } = canvas.getBoundingClientRect();
      if (!w || !h) return;
      // A narrow card shrinks the travelers, and a wide one shows more of the country.
      const scale = Math.min(h / 104, w / 300);
      paint(fitCanvas(canvas, w / scale, h / scale), w / scale, h / scale - 104, { mile: shown, stride, hives: trail.goods.hives });
    };
    const draw = () => {
      scene();
      canvas.setAttribute('aria-label', `Mile ${trail.mile} of ${length}, day ${trail.day}`);
      $('.day').textContent = `Day ${Math.min(trail.day, lastDay)} of ${lastDay}`;
      card.querySelectorAll('.row span b').forEach((node, i) => { node.textContent = trail.goods[stores[i].toLowerCase()]; });
      $('.line').textContent = frame ? 'On the road…' : trail.line;
      const options = trail.outcome !== 'traveling' ? [[best ? `Set out again · Best ${best}` : 'Set out again', restart]]
        : trail.event && !frame ? trail.event.choices.map(option => [option.title, () => choose(option)])
        : [['Walk', () => travel(false)], ['Hurry', () => travel(true)], ['Feed bees', feed]];
      $('.two').replaceChildren(...options.map(([title, run]) => {
        const button = document.createElement('button');
        Object.assign(button, { type: 'button', className: 'key', textContent: title, onclick: run, disabled: !!frame });
        return button;
      }));
      for (const node of [$('.line'), ...$('.two').children]) fitText(node);
    };
    const settle = () => {
      frame = 0;
      stride = 0;
      shown = trail.mile;
      if (trail.outcome === 'arrived') store.set('honey.best', best = Math.max(best, trail.goods.hives));
      draw();
    };
    const arrive = () => {
      settle();
      if (trail.outcome === 'arrived') playTune({ notes: [294, 370, 440, 587, 740] });
      else if (trail.event) playTune({ notes: [330, 262] });
    };
    function travel(hurry) {
      const from = trail.mile;
      const before = { ...trail.goods };
      trail.travel(hurry);
      playTune({ notes: [196, 247, 294] });
      if (stillness()) return arrive();
      const after = trail.goods, day = trail.day, outcome = trail.outcome;
      const began = performance.now();
      const roll = now => {
        const progress = Math.min(1, Math.max(0, now - began) / 1500);
        shown = from + (trail.mile - from) * progress;
        stride = progress * 15.7;
        if (progress === 1) return arrive();
        scene();
        frame = requestAnimationFrame(roll);
      };
      frame = requestAnimationFrame(roll);
      // The stores and the day change once the cart gets there.
      Object.assign(trail, { goods: before, day: day - 1, outcome: 'traveling' });
      draw();
      Object.assign(trail, { goods: after, day, outcome });
    }
    function feed() { trail.feedBees(); playTune({ notes: [392, 440, 392, 494] }); settle(); }
    function choose(option) { playTune({ notes: trail.choose(option) ? [330, 392] : [165] }); settle(); }
    function restart() { trail = new Trail(); settle(); }
    // Leaving mid-stride finishes the day's journey.
    const halt = () => { if (frame) { cancelAnimationFrame(frame); settle(); } };
    const hush = runSoundButton($('.hush'));
    return { show: draw, resize: draw, hide: halt, remove() { halt(); hush(); } };
  },
};
