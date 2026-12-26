import { drag, fitCanvas, icon, store } from '../ui.js';
import { between, calm, layer, spot } from '../calm.js';
import { finished, keep, saveArt } from '../keep.js';

const colors = ['#ff2f4e', '#ff9417', '#ffdf1b', '#19b565', '#1a86ff', '#8a3dff', '#ff66b8', '#15151b'];
const names = ['Red', 'Orange', 'Yellow', 'Green', 'Blue', 'Violet', 'Pink', 'Black'];
const S = 480, R = S / 2;

export default {
  id: 'spin', name: 'Spin Art',
  html: `<div class="body"><canvas class="disc" role="img" aria-label="Spinning paper. Touch it to drip paint"></canvas><div class="side"><div class="inks">${colors.map((color, i) => `<button type="button" aria-label="${names[i]}" style="background:${color}"></button>`).join('')}</div><label class="speed"><span>Speed</span><input type="range" min="3" max="16" step="0.5"></label><div class="do"><button type="button" class="key">New paper</button><button type="button" class="key" aria-label="Save or share">${icon.share}</button></div></div></div>`,
  run(card, app) {
    const disc = card.querySelector('.disc'), inks = [...card.querySelectorAll('.inks button')], speed = card.querySelector('input'), [fresh, save] = card.querySelectorAll('.do button');
    const paper = layer(S, S), c = paper.getContext('2d');
    c.lineCap = 'round';
    let color = colors[4], angle = 0, turn = 0, drips = [], finger = null, idle = 9, used = false, wet = false;
    speed.value = store.get('spin.speed', 9);
    const clean = () => { drips = []; c.save(); c.globalCompositeOperation = 'source-over'; c.fillStyle = '#fffdf7'; c.beginPath(); c.arc(R, R, R, 0, 7); c.fill(); c.restore(); c.globalCompositeOperation = 'source-atop'; };
    const drip = (x, y, n = 1, big = 1) => {
      const cos = Math.cos(-angle), sin = Math.sin(-angle);
      for (let i = 0; i < n; i++) {
        const px = x + between(-7, 7) * big, py = y + between(-7, 7) * big;
        drips.push({ x: px * cos - py * sin, y: px * sin + py * cos, vx: between(-14, 14), vy: between(-14, 14), r: between(3, 10) * big, color });
      }
      if (drips.length > 260) drips.splice(0, drips.length - 260);
    };
    /** Paint is thrown outward and falls behind the paper as it goes. */
    const flow = time => {
      const pull = turn * turn;
      drips = drips.filter(d => {
        const x = d.x, y = d.y;
        d.vx += (x * pull * 0.09 + y * turn * 0.5) * time * 4; d.vy += (y * pull * 0.09 - x * turn * 0.5) * time * 4;
        const slow = Math.exp(-2.4 * time); d.vx *= slow; d.vy *= slow;
        d.x += d.vx * time; d.y += d.vy * time;
        c.strokeStyle = d.color; c.lineWidth = d.r * 2;
        c.beginPath(); c.moveTo(R + x, R + y); c.lineTo(R + d.x, R + d.y); c.stroke();
        d.r *= Math.exp(-(0.25 + Math.hypot(d.vx, d.vy) / 480) * time);
        return d.r > 0.7 && Math.hypot(d.x, d.y) < R + 12;
      });
    };
    const draw = () => {
      const v = fitCanvas(disc, S + 24, S + 24);
      v.translate(R + 12, R + 12);
      v.fillStyle = '#0a0b10'; v.beginPath(); v.arc(0, 0, R + 11, 0, 7); v.fill();
      v.rotate(angle); v.drawImage(paper, -R, -R); v.rotate(-angle);
      v.strokeStyle = '#00000024'; v.lineWidth = 3; v.beginPath(); v.arc(0, 0, R - 1.5, 0, 7); v.stroke();
    };
    /** Stops the paper and saves it. A JPEG is a tenth of the size of a PNG here. */
    const rest = () => {
      motion.hide();
      turn = 0; drips = []; finger = null;
      if (wet) { wet = false; saveArt(app, 'spin.paper', finished(paper, '#ffffff').toDataURL('image/jpeg', 0.85)); }
    };
    const motion = calm(time => {
      idle += time;
      // With Reduce Motion, paint still drips for as long as the finger is down.
      if (finger) motion.poke();
      const goal = finger || idle < 1.6 ? +speed.value : 0;
      turn += (goal - turn) * Math.min(1, time * (goal ? 5 : 1.6));
      angle += turn * time;
      if (finger) drip(...finger, Math.random() < time * 45 ? 1 : 0);
      flow(time); draw();
      // Still paper needs no more drawing.
      if (!finger && turn < 0.15 && idle > 2) rest();
    });
    /** A finished sheet to start from. The first touch swaps it for a fresh one. */
    const sample = () => {
      turn = 9;
      for (const [i, far, at] of [[4, 150, 0.4], [2, 130, 2.2], [0, 165, 3.6], [6, 140, 5], [5, 110, 1.3], [1, 95, 4.3], [3, 100, 5.7], [2, 70, 3], [0, 60, 0.8], [4, 45, 2.4], [6, 40, 4.8], [2, 15, 0], [0, 8, 3]]) {
        color = colors[i]; drip(Math.cos(at) * far, Math.sin(at) * far, 16, 1.9);
        for (let k = 0; k < 14; k++) { angle += turn / 60; flow(1 / 60); }
      }
      for (let k = 0; k < 60; k++) flow(1 / 60);
      drips = []; turn = 0; color = colors[4];
    };
    clean();
    const saved = store.get('spin.paper', null);
    if (saved) {
      used = true;
      const image = new Image();
      image.onload = () => { c.save(); c.beginPath(); c.arc(R, R, R, 0, 7); c.clip(); c.drawImage(image, 0, 0); c.restore(); if (disc.isConnected) draw(); };
      image.src = saved;
    } else sample();
    const pick = () => inks.forEach((button, i) => button.setAttribute('aria-pressed', colors[i] === color));
    const place = event => { const [x, y] = spot(event, disc, S + 24, S + 24); finger = [x - R - 12, y - R - 12]; };
    drag(disc, event => {
      if (!used) { used = true; clean(); }
      wet = true;
      place(event); drip(...finger, 7); idle = 0; motion.poke();
    }, event => { place(event); motion.poke(); }, () => { finger = null; idle = 0; });
    inks.forEach((button, i) => { button.onclick = () => { color = colors[i]; pick(); }; });
    speed.oninput = () => store.set('spin.speed', +speed.value);
    fresh.onclick = () => { used = wet = true; clean(); rest(); draw(); };
    save.onclick = () => keep(app, finished(paper, '#ffffff', 2), 'Spin painting');
    pick();
    return { show: draw, resize: draw, hide: rest, remove: rest };
  },
};
