import { fitCanvas, stillness, store } from '../ui.js';
import { calm } from '../calm.js';
import { play, soundOption } from '../fidget.js';
import { playTune } from '../gamekit.js';
import { audio } from '../sound.js';

export const board = [288, 198], cups = [20, 50, 100, 50, 20], cup = 52.4, ball = 7, pin = 3.2, balls = 5;
/** A dome of nine pins around the middle, then the rest. */
export const pins = [...Array.from({ length: 9 }, (_, i) => { const turn = (180 + i * 22.5) * Math.PI / 180; return [130 + Math.cos(turn) * 34, 74 + Math.sin(turn) * 26]; }),
  [24, 92], [52, 84], [208, 84], [236, 94], [38, 118], [72, 108], [130, 104], [188, 108], [222, 120], [56, 140], [100, 128], [160, 128], [204, 142], [24, 138], [84, 150], [130, 140], [176, 150]];
/** A ball's rolling is worked out this many times a second. */
export const pace = 300;

/** Five balls on one board. Distances are half points. */
export class Table {
  constructor() { this.fresh(); }
  fresh() { Object.assign(this, { score: 0, left: balls, rested: [], rolling: null, stuck: 0 }); }
  /** Lets go of the plunger, pulled from 0 to 1. */
  launch(pull) {
    if (this.rolling || !this.left) return false;
    this.rolling = { x: 277, y: 168, dx: 0, dy: -(2.15 + pull * 1.75) };
    this.stuck = 0;
    return true;
  }
  /** One tick. Says 'pin' for a knock, 'back' when the ball returns to the plunger, or the cup's number. */
  step(random = Math.random) {
    const b = this.rolling;
    if (!b) return null;
    let knock = null;
    b.dy += 0.018;
    this.stuck = Math.abs(b.dx) + Math.abs(b.dy) < 0.12 ? this.stuck + 1 : 0;
    if (this.stuck > 60) { b.dx = random() < 0.5 ? -0.5 : 0.5; b.dy = -0.45; this.stuck = 0; }
    b.x += b.dx;
    b.y += b.dy;
    const hit = (nx, ny, deep, bounce) => {
      b.x += nx * deep;
      b.y += ny * deep;
      const into = b.dx * nx + b.dy * ny;
      if (into < 0) { b.dx -= (1 + bounce) * into * nx; b.dy -= (1 + bounce) * into * ny; }
      return into;
    };
    // The rounded top corners.
    for (const middle of [56, 232]) {
      if (b.y >= 56 || (middle === 56 ? b.x >= 56 : b.x <= 232)) continue;
      const x = b.x - middle, y = b.y - 56, far = Math.hypot(x, y);
      if (far > 56 - ball) hit(-x / far, -y / far, far - 56 + ball, 0.05);
    }
    if (b.y < ball) hit(0, 1, ball - b.y, 0.2);
    if (b.x < ball) hit(1, 0, ball - b.x, 0.5);
    if (b.x > board[0] - ball) hit(-1, 0, b.x - board[0] + ball, 0.2);
    // The wall beside the plunger.
    if (b.y > 58) {
      if (b.x < 264 && b.x > 262 - ball) hit(-1, 0, b.x - 262 + ball, 0.5);
      else if (b.x >= 264 && b.x < 266 + ball) hit(1, 0, 266 + ball - b.x, 0.1);
    } else this.#post(264, 58, 2, 0.4, hit);
    for (const [x, y] of pins) {
      const into = this.#post(x, y, pin, 0.52, hit);
      if (into === null) continue;
      b.dx += (random() - 0.5) * 0.05;
      if (into < -0.35) knock = 'pin';
    }
    if (b.y > 150 && b.x < 262) for (let i = 1; i < cups.length; i++) {
      const x = i * cup;
      if (b.y <= 156) this.#post(x, 156, 2, 0.4, hit);
      else if (Math.abs(b.x - x) < ball + 2) hit(b.x < x ? -1 : 1, 0, ball + 2 - Math.abs(b.x - x), 0.3);
    }
    if (b.x > 266 && b.y > 169 && b.dy > 0) { this.rolling = null; return 'back'; }
    const slot = Math.max(0, Math.min(cups.length - 1, Math.floor(b.x / cup)));
    if (b.x < 262 && b.y >= 189 - this.rested.filter(([x]) => Math.floor(x / cup) === slot).length * 13) {
      this.rested.push([b.x, b.y]);
      this.rolling = null;
      this.left--;
      this.score += cups[slot];
      return cups[slot];
    }
    return knock;
  }
  /** Bounces off something round, and says how hard. */
  #post(x, y, size, bounce, hit) {
    const b = this.rolling, dx = b.x - x, dy = b.y - y, far = Math.hypot(dx, dy);
    return far && far < ball + size ? hit(dx / far, dy / far, ball + size - far, bounce) : null;
  }
}

const tints = ['#e9b949', '#e8e2cf', '#d8452f', '#e8e2cf', '#e9b949'];
function paint(c, table, pull) {
  const [w, h] = board, disc = (x, y, r, fill) => { c.fillStyle = fill; c.beginPath(); c.arc(x, y, r, 0, 7); c.fill(); };
  const outline = () => { c.beginPath(); c.moveTo(0, h); c.lineTo(0, 56); c.arc(56, 56, 56, Math.PI, 1.5 * Math.PI); c.lineTo(232, 0); c.arc(232, 56, 56, 1.5 * Math.PI, 2 * Math.PI); c.lineTo(w, h); c.closePath(); };
  outline();
  const felt = c.createLinearGradient(0, 0, 0, h);
  felt.addColorStop(0, '#2f7f74'); felt.addColorStop(1, '#1c5a55');
  c.fillStyle = felt; c.fill();
  c.save(); outline(); c.clip();
  c.beginPath(); c.rect(0, 0, 262, 156); c.clip();
  c.fillStyle = '#ffdc7833'; c.beginPath();
  for (let i = 0; i < 16; i++) { const a = i * Math.PI / 8; c.moveTo(130, 70); c.arc(130, 70, 118, a, a + Math.PI / 16); }
  c.fill(); c.restore();
  c.textAlign = 'center'; c.font = '700 22px -apple-system,BlinkMacSystemFont,sans-serif';
  cups.forEach((worth, i) => { c.fillStyle = tints[i]; c.fillRect(i * cup, 168, cup, 30); c.fillStyle = i === 2 ? '#fff' : '#2a1a05'; c.fillText(worth, (i + 0.5) * cup, 191); });
  c.fillStyle = '#f0d9a0';
  for (let i = 1; i < cups.length; i++) c.fillRect(i * cup - 2, 156, 4, 42);
  c.fillRect(262, 58, 4, 140);
  for (const [x, y] of pins) { disc(x + 2, y + 3, pin, '#00000059'); disc(x, y, pin, '#ffe9a8'); }
  const top = 176 + pull * 14;
  c.fillStyle = '#d9dde0'; c.fillRect(269, top, 16, 6);
  c.fillStyle = '#8c969c'; c.fillRect(274, top + 6, 6, 30);
  const steel = (x, y) => {
    disc(x + 2, y + 3, ball, '#00000059');
    const shine = c.createRadialGradient(x - 2, y - 3, 1, x, y, ball);
    shine.addColorStop(0, '#fff'); shine.addColorStop(0.5, '#c9d0d5'); shine.addColorStop(1, '#6e7a82');
    disc(x, y, ball, shine);
  };
  for (const [x, y] of table.rested) steel(x, y);
  if (table.rolling) steel(table.rolling.x, table.rolling.y); else if (table.left) steel(277, top - ball);
}

export default {
  id: 'bagatelle', name: 'Bagatelle',
  html: `<div class="body"><div class="rim"><canvas role="img" aria-label="Pin board"></canvas></div><div class="side"><span>Score</span><b role="status">0</b><div class="pips" role="img">${'<i></i>'.repeat(balls)}</div><button type="button" class="plunger"><span></span><i><i></i></i></button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), canvas = $('canvas'), plunger = $('.plunger'), table = new Table();
    let pull = 0, held = 0, owed = 0, best = store.get('bagatelle.best', 0);
    const draw = () => {
      paint(fitCanvas(canvas, ...board), table, pull);
      const pips = $('.pips');
      if ($('[role=status]').textContent !== String(table.score)) $('[role=status]').textContent = table.score;
      if (pips.dataset.left !== String(table.left)) {
        pips.dataset.left = table.left;
        pips.setAttribute('aria-label', `${table.left} ball${table.left === 1 ? '' : 's'} left`);
        [...pips.children].forEach((pip, i) => pip.classList.toggle('on', i < table.left));
      }
      plunger.firstElementChild.textContent = table.left ? 'Pull' : 'Again';
      $('.plunger i i').style.width = `${pull * 100}%`;
      $('.side > span').textContent = !table.left && table.score && table.score >= best ? 'Best!' : 'Score';
    };
    const act = happened => {
      if (happened === 'pin') play('peg');
      else if (Number.isFinite(happened)) {
        playTune({ notes: happened === 100 ? [784, 1047] : [660], voice: 'bell', length: 0.5 });
        if (!table.left && table.score > best) { best = table.score; store.set('bagatelle.best', best); }
      }
    };
    const motion = calm(time => {
      if (held) { held += time; pull = (1 - Math.cos((held - 1) * 2)) / 2; motion.poke(); }
      if (table.rolling) {
        if (stillness()) while (table.rolling) { const happened = table.step(); if (happened !== 'pin') act(happened); }
        else for (owed += time * pace; owed >= 1 && table.rolling; owed--) act(table.step());
      }
      draw();
      if (!held && !table.rolling) motion.hide();
    });
    const down = () => {
      if (table.rolling || held) return;
      audio();
      if (!table.left) { table.fresh(); draw(); return; }
      held = 1;
      motion.poke();
    };
    const up = () => {
      if (!held) return;
      held = 0;
      play('spring');
      table.launch(pull);
      pull = owed = 0;
      motion.poke();
    };
    const drop = () => { held = 0; pull = 0; };
    plunger.addEventListener('pointerdown', event => { if (event.button) return; try { plunger.setPointerCapture(event.pointerId); } catch { /* A made-up pointer can't be captured. */ } down(); });
    plunger.addEventListener('pointerup', up);
    plunger.addEventListener('pointercancel', () => { drop(); draw(); });
    plunger.onkeydown = event => { if (event.key !== ' ' && event.key !== 'Enter') return; event.preventDefault(); if (!event.repeat) down(); };
    plunger.onkeyup = event => { if (event.key === ' ' || event.key === 'Enter') { event.preventDefault(); up(); } };
    plunger.onblur = drop;
    return {
      show() { draw(); if (table.rolling) motion.poke(); }, resize: draw, hide() { drop(); motion.hide(); }, remove: motion.hide,
      options: () => [...best ? [[`Clear best score (${best})`, () => { best = 0; store.remove('bagatelle.best'); app.close(); draw(); }]] : [], soundOption(app)],
    };
  },
};
