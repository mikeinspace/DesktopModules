import { clamp, drag, fitCanvas, store } from '../ui.js';
import { playTune, runSoundButton, soundButton } from '../gamekit.js';

const width = 412, height = 204;
const pace = 1 / 60;
const lamps = [38, 122, 206, 290, 374];
const least = 28, most = 384;
const flares = 4;
const sizes = [10, 12, 14];

/** The harbour at night, 412 by 204 units. Fixed steps make every game repeatable. */
export class Bay {
  wave = 1; score = 0; time = 0; boat = 176;
  shots = []; pops = [];
  /** Whether each lamp is on its buoy. */
  lit = lamps.map(() => true);
  #nextDive = 0;
  #lastShot = -1;

  constructor(random = Math.random) { this.random = random; this.#fill(); }
  get #shape() { return (this.wave - 1) % 3; }
  #fill() {
    this.glims = Array.from({ length: sizes[this.#shape] }, (_, slot) => ({ slot, kind: slot % 3, mood: 'drifting', lamp: null, x: 0, y: 0 }));
    this.#nextDive = this.time + 2.2;
    this.#drift();
  }
  /** Each wave follows its own ribbon: a long curl, a figure of eight, then two rings. */
  #path(slot) {
    const now = this.time * (1 + (this.wave - 1) * 0.08), turn = slot * 2 * Math.PI / sizes[this.#shape];
    if (this.#shape === 0) return [206 + 178 * Math.sin(now * 0.45 + slot * 0.31 - 1.4), 50 + 24 * Math.sin(now * 0.9 + slot * 0.75)];
    if (this.#shape === 1) return [206 + 165 * Math.sin(now * 0.6 + turn), 56 + 32 * Math.sin(2 * (now * 0.6 + turn))];
    const left = slot % 2 === 1, angle = (left ? now : -now) * 0.8 + turn;
    return [(left ? 115 : 297) + 68 * Math.cos(angle), 56 + 34 * Math.sin(angle)];
  }
  #drift() { for (const glim of this.glims) if (glim.mood === 'drifting') [glim.x, glim.y] = this.#path(glim.slot); }
  #any(list) { return list[Math.floor(this.random() * list.length)]; }

  /** Moves everything on by a sixtieth of a second and says what happened. */
  advance(target, firing) {
    const happenings = [];
    this.time += pace;
    this.boat += clamp(clamp(target, least, most) - this.boat, -7, 7);
    for (const shot of this.shots) shot.y -= 5;
    this.shots = this.shots.filter(shot => shot.y >= -10);
    for (const pop of this.pops) pop.age += pace;
    this.pops = this.pops.filter(pop => pop.age <= 0.4);
    if (firing && this.time - this.#lastShot > 0.26 && this.shots.length < flares) {
      this.#lastShot = this.time;
      this.shots.push({ x: this.boat + 11, y: 168 });
      happenings.push(['shot']);
    }
    this.#drift();
    if (this.time > this.#nextDive) {
      this.#nextDive = this.time + Math.max(1.1, 2.8 - (this.wave - 1) * 0.2);
      const wanted = this.glims.map(glim => glim.lamp);
      const glim = this.#any(this.glims.filter(({ mood }) => mood === 'drifting'));
      const lamp = this.#any(lamps.map((_, i) => i).filter(i => this.lit[i] && !wanted.includes(i)));
      if (glim && lamp !== undefined) { glim.mood = 'diving'; glim.lamp = lamp; happenings.push(['dive']); }
    }
    this.#swoop();
    this.#collide(happenings);
    if (!this.lit.includes(true) && !this.glims.some(({ mood }) => mood === 'carrying')) happenings.push(['dark']);
    else if (!this.glims.length) {
      this.wave += 1;
      // A cleared wave wins back one lost lamp.
      const lost = this.lit.indexOf(false);
      if (lost >= 0) this.lit[lost] = true;
      this.#fill();
      happenings.push(['wave']);
    }
    return happenings;
  }
  #swoop() {
    const speed = Math.min(2.6, 1.03 + (this.wave - 1) * 0.12);
    for (const glim of this.glims) {
      if (glim.mood === 'diving') {
        const dx = lamps[glim.lamp] - glim.x, dy = 128 - glim.y, distance = Math.hypot(dx, dy);
        if (distance < 4) { glim.mood = 'carrying'; this.lit[glim.lamp] = false; }
        else { glim.x += dx / distance * speed + Math.sin(this.time * 6) * 0.5; glim.y += dy / distance * speed; }
      } else if (glim.mood === 'carrying') { glim.x += Math.sin(this.time * 4) * 0.7; glim.y -= speed * 0.75; }
    }
    this.glims = this.glims.filter(glim => glim.y >= -26);
  }
  #collide(happenings) {
    this.shots = this.shots.filter(shot => {
      const struck = this.glims.findIndex(glim => (glim.x - shot.x) ** 2 + (glim.y - shot.y) ** 2 < 256);
      if (struck < 0) return true;
      const [glim] = this.glims.splice(struck, 1);
      this.pops.push({ x: glim.x, y: glim.y, age: 0 });
      if (glim.lamp !== null) this.lit[glim.lamp] = true;
      this.score += { drifting: 10, diving: 30, carrying: 50 }[glim.mood];
      happenings.push(['hit', glim.kind]);
      return false;
    });
  }
}

const tunes = {
  shot: () => ({ notes: [523], voice: 'bell', length: 0.12 }),
  dive: () => ({ notes: [233], voice: 'bell', length: 0.5 }),
  hit: kind => ({ notes: [[659, 784, 988][kind]], voice: 'bell', length: 0.35 }),
  wave: () => ({ notes: [523, 659, 784], voice: 'bell', gap: 0.11 }),
  dark: () => ({ notes: [147], voice: 'bell', length: 1.2 }),
};

const stars = [[30, 22, 1.5], [96, 58, 1], [150, 14, 1.3], [236, 30, 1], [300, 70, 1.3], [392, 88, 1], [60, 96, 1]];
const colors = ['#ff8f86', '#7fe3c4', '#c9a6ff'];

/** Built when first drawn, because only a browser has Path2D. */
let art;
const paths = () => art ??= Object.fromEntries(Object.entries({
  hills: 'M0 158l30-12 26 5 34-16 40 17 30-6 44 9 40-14 36 13 40-9 34 8 28-8 30 13v26H0z',
  bell0: 'M-12 4Q-12-13 0-13T12 4Q6 0 0 4T-12 4z', bell1: 'M-15 3Q-11-10 0-10T15 3L9 1 5 5 0 1-5 5-9 1z', bell2: 'M-9 6Q-13-15 0-15T9 6Q4 9 0 6T-9 6z',
  shine: 'M-7-4q1-5 5-6', buoy: 'M-9 14h18l-4 9H-5z', roof: 'M-7-6L0-12 7-6z', hull: 'M-25-2H25l-7 14h-37z', stripe: 'M-22 4h43l-2 4h-39z',
}).map(([name, drawing]) => [name, new Path2D(drawing)]));

function paint(c, bay, across) {
  const p = paths();
  const edge = (across - width) / 2 + 1;
  const disc = (x, y, r, fill) => { c.beginPath(); c.arc(x, y, r, 0, 7); c.fillStyle = fill; c.fill(); };
  const block = (x, y, w, h, fill) => { c.fillStyle = fill; c.fillRect(x, y, w, h); };
  const shape = (path, fill) => { c.fillStyle = fill; c.fill(path); };
  const at = (x, y, run) => { c.save(); c.translate(x, y); run(); c.restore(); };
  const water = (y, fill) => {
    c.beginPath();
    c.moveTo(-edge, 206);
    for (let x = -edge; x <= width + edge + 4; x += 4) c.lineTo(x, y - 1.5 * Math.sin(x / 8.3));
    c.lineTo(width + edge + 4, 206);
    c.closePath();
    c.fillStyle = fill;
    c.fill();
  };
  const lamp = () => {
    block(-5, -6, 10, 12, '#ffe08a');
    c.strokeStyle = '#0a2238'; c.lineWidth = 2; c.strokeRect(-5, -6, 10, 12);
    shape(p.roof, '#0a2238');
  };
  c.lineCap = 'round';
  const sky = c.createLinearGradient(0, 0, 0, height * 0.78);
  sky.addColorStop(0, '#0d2350');
  sky.addColorStop(1, '#1f5a7d');
  c.fillStyle = sky;
  c.fillRect(0, 0, across, height);
  // Any room beside the field belongs to the same night.
  c.translate(edge - 1, 0);
  for (const [x, y, r] of stars) disc(x, y, r, '#cfe6ffb3');
  c.save();
  c.beginPath(); c.rect(340, 0, 80, 60); c.arc(376, 20, 16, 0, 7); c.clip('evenodd');
  disc(368, 26, 16, '#ffeec2');
  c.restore();
  for (const turn of [-1, 0, 1]) at(turn * width, 0, () => shape(p.hills, '#123a5a'));
  water(162, '#0f3f63');
  lamps.forEach((x, i) => at(x, 150, () => {
    if (bay.lit[i]) disc(0, 0, 17, '#ffd36b52');
    shape(p.buoy, '#e8553f');
    block(-1.5, 6, 3, 8, '#0a2238');
    if (bay.lit[i]) lamp();
  }));
  for (const { x, y } of bay.shots) {
    c.beginPath(); c.moveTo(x, y); c.lineTo(x, y + 13); c.strokeStyle = '#ff9d4d99'; c.lineWidth = 3; c.stroke();
    disc(x, y, 4, '#fff3c4');
  }
  for (const glim of bay.glims) at(glim.x, glim.y, () => {
    const sway = Math.sin(bay.time * 5 + glim.slot) * 3;
    c.beginPath();
    for (const [x, length, bend] of [[-6, 10, sway], [0, 13, -sway], [6, 10, sway]]) { c.moveTo(x, 4); c.quadraticCurveTo(x + bend, 4 + length / 2, x, 4 + length); }
    c.strokeStyle = colors[glim.kind]; c.lineWidth = 2.5; c.stroke();
    if (glim.mood === 'carrying') at(0, 26, lamp);
    shape(p['bell' + glim.kind], colors[glim.kind]);
    c.strokeStyle = '#ffffffbf'; c.lineWidth = 2; c.stroke(p.shine);
    disc(0, -2, 3.5, '#0b2145');
    disc(1, -3, 1.2, '#fff');
  });
  for (const { x, y, age } of bay.pops) {
    c.beginPath(); c.arc(x, y, 6 + age * 50, 0, 7);
    c.globalAlpha = Math.max(0, 1 - age * 2.5); c.strokeStyle = '#ffe9a8'; c.lineWidth = 3; c.stroke(); c.globalAlpha = 1;
  }
  at(bay.boat, 184, () => {
    block(8, -20, 7, 18, '#26343f');
    block(-14, -13, 18, 11, '#f2b84b');
    block(-10, -10, 5, 5, '#143b5a');
    block(-3, -10, 4, 5, '#143b5a');
    shape(p.hull, '#f4f0e2');
    shape(p.stripe, '#e8553f');
  });
  water(197, '#0a2d4a');
}

export default {
  id: 'bay', name: 'Glimmer Bay',
  html: `<div class="body"><div class="scene"><canvas role="img"></canvas><div class="fin"><span></span><button type="button"></button></div></div><div class="row"><b class="wave"></b><span class="sc"></span><span class="best"></span>${soundButton}</div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const canvas = $('canvas');
    let bay = new Bay(), mode = 'ready', best = store.get('bay.best', 0), target = bay.boat, firing = false, tapped = false, frame;
    const across = () => { const { width: w, height: h } = canvas.getBoundingClientRect(); return h ? Math.max(width, height * w / h) : width; };
    const draw = () => {
      const wide = across();
      paint(fitCanvas(canvas, wide, height), bay, wide);
      $('.wave').textContent = 'Wave ' + bay.wave;
      $('.sc').textContent = bay.score;
      $('.best').textContent = 'Best ' + best;
      canvas.setAttribute('aria-label', `Glimmer Bay, wave ${bay.wave}, score ${bay.score}`);
    };
    const panel = () => {
      $('.fin').hidden = mode === 'playing';
      $('.fin span').textContent = mode === 'over' ? 'The bay went dark' : mode === 'ready' ? 'Hold to fire, slide to steer' : '';
      $('.fin button').textContent = { paused: 'Carry on', over: 'Play again' }[mode] ?? 'Start';
      draw();
    };
    const end = to => { cancelAnimationFrame(frame); firing = tapped = false; mode = to; panel(); };
    const pause = () => { if (mode === 'playing') end('paused'); };
    const step = () => {
      const happenings = bay.advance(target, firing || tapped);
      for (const [name, kind] of happenings) {
        if (name === 'shot') tapped = false;
        playTune(tunes[name](kind));
      }
      if (bay.score > best) store.set('bay.best', best = bay.score);
      return happenings.some(([name]) => name === 'dark');
    };
    const start = () => {
      if (mode !== 'paused') bay = new Bay();
      target = bay.boat;
      firing = tapped = false;
      mode = 'playing';
      panel();
      let last = performance.now(), owed = 0;
      const run = now => {
        owed = Math.min(4, owed + Math.max(0, now - last) / 1000 / pace);
        last = now;
        for (; owed >= 1; owed--) if (step()) return end('over');
        draw();
        frame = requestAnimationFrame(run);
      };
      frame = requestAnimationFrame(run);
    };
    const steer = event => {
      const box = canvas.getBoundingClientRect(), wide = across();
      target = clamp((event.clientX - box.left) / box.width * wide - (wide - width) / 2, least, most);
    };
    drag(canvas, event => { steer(event); firing = tapped = true; }, steer, () => { firing = false; });
    canvas.addEventListener('pointermove', event => { if (event.pointerType === 'mouse') steer(event); });
    $('.fin button').onclick = start;
    const type = event => {
      if (mode !== 'playing' || app.busy() || event.target.closest?.('input,textarea,select')) return;
      if (event.key === 'ArrowLeft') target = clamp(target - 26, least, most);
      else if (event.key === 'ArrowRight') target = clamp(target + 26, least, most);
      else if (event.key === ' ') tapped = true;
      else if (event.key === 'p') pause();
      else return;
      event.preventDefault();
      event.stopPropagation();
    };
    document.addEventListener('keydown', type, true);
    const hush = runSoundButton($('.hush'));
    panel();
    return { show: panel, resize: draw, hide: pause, cover: pause, remove() { pause(); hush(); document.removeEventListener('keydown', type, true); } };
  },
};
