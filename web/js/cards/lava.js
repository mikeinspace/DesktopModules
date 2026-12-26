import { drag, store } from '../ui.js';
import { between, calm, spot } from '../calm.js';

// Liquid at the top and bottom, then the wax in shade and in the light of the bulb.
const waxes = {
  Tangerine: ['#3a0a2e', '#a3243b', [214, 44, 24], [255, 196, 74]],
  Raspberry: ['#1c0f4f', '#6a2a9c', [196, 20, 110], [255, 150, 190]],
  Lime: ['#04263f', '#0b6f86', [52, 150, 30], [214, 255, 96]],
  Lagoon: ['#0a1140', '#2b3fae', [14, 120, 190], [140, 246, 255]],
  Pearl: ['#2b1406', '#9a5a16', [214, 178, 140], [255, 250, 232]],
};
const W = 224, H = 113, grain = 1.5, across = W * grain, down = Math.round(H * grain);

export default {
  id: 'lava', name: 'Lava Lamp',
  html: `<canvas class="full" role="img" aria-label="Lava lamp. Drag the wax to move it"></canvas><div class="base"><span>Wax</span>${Object.entries(waxes).map(([name, [, , , [r, g, b]]]) => `<button type="button" aria-label="${name}"><i style="background:rgb(${r},${g},${b})"></i></button>`).join('')}</div>`,
  run(card) {
    const canvas = card.querySelector('canvas'), buttons = [...card.querySelectorAll('.base button')];
    canvas.width = across; canvas.height = down;
    const context = canvas.getContext('2d'), image = context.createImageData(across, down), field = new Float32Array(across * down);
    const blobs = [[38, 78, 17], [70, 40, 13], [97, 92, 20], [122, 56, 16], [150, 84, 14], [176, 45, 19], [202, 88, 13], [58, 98, 12], [140, 26, 9], [20, 48, 9]]
      .map(([x, y, r]) => ({ x, y, r, vx: 0, vy: between(-4, 4), heat: between(0.2, 0.8) }));
    let wax = waxes[store.get('lava.wax', '')] ? store.get('lava.wax', '') : 'Tangerine', held = null, finger = null;
    const paint = () => {
      card.style.setProperty('--top', waxes[wax][0]);
      card.style.setProperty('--glow', waxes[wax][1]);
      buttons.forEach((button, i) => button.setAttribute('aria-pressed', Object.keys(waxes)[i] === wax));
    };
    const move = time => {
      for (const blob of blobs) {
        const deep = blob.y / H;
        blob.heat += (deep > 0.75 ? 0.34 : deep < 0.3 ? -0.3 : -0.02) * time * (14 / blob.r);
        blob.heat = Math.min(1, Math.max(0, blob.heat));
        blob.vy += (0.5 - blob.heat) * 26 * time;
        blob.vx += Math.sin(blob.y / 19 + blob.r) * 1.6 * time;
        if (blob === held) { blob.vx += (finger[0] - blob.x) * 40 * time; blob.vy += (finger[1] - blob.y) * 40 * time; }
        for (const other of blobs) {
          if (other === blob) continue;
          const dx = blob.x - other.x, dy = blob.y - other.y, far = Math.hypot(dx, dy) || 1, near = (blob.r + other.r) * 0.8;
          if (far < near) { const push = (near - far) * 1.5 * time; blob.vx += dx / far * push; blob.vy += dy / far * push; }
        }
        const slow = Math.exp(-(blob === held ? 6 : 0.9) * time);
        blob.vx *= slow; blob.vy *= slow;
        blob.x += blob.vx * time; blob.y += blob.vy * time;
        const edge = blob.r * 0.8;
        if (blob.x < edge) { blob.x = edge; blob.vx = Math.abs(blob.vx) * 0.4; }
        if (blob.x > W - edge) { blob.x = W - edge; blob.vx = -Math.abs(blob.vx) * 0.4; }
        if (blob.y < edge) { blob.y = edge; blob.vy *= -0.2; }
        if (blob.y > H - 2) { blob.y = H - 2; blob.vy *= -0.2; }
      }
    };
    const draw = () => {
      field.fill(0);
      for (const { x, y, r, vy } of blobs) {
        // Rising wax stretches a little.
        const tall = 1 + Math.min(0.25, Math.abs(vy) / 60), wide = 1 / tall;
        const cx = x * grain, cy = y * grain, rx = r * grain / 0.54 * wide, ry = r * grain / 0.54 * tall;
        for (let j = Math.max(0, Math.ceil(cy - ry)); j < Math.min(down, cy + ry); j++) {
          const v = ((j - cy) / ry) ** 2;
          for (let i = Math.max(0, Math.ceil(cx - rx)); i < Math.min(across, cx + rx); i++) {
            const d = 1 - v - ((i - cx) / rx) ** 2;
            if (d > 0) field[j * across + i] += d * d;
          }
        }
      }
      const [, , dark, light] = waxes[wax], data = image.data;
      for (let j = 0; j < down; j++) {
        const lit = j / down, pool = Math.max(0, 1 - (down - j) / 15) ** 2;
        for (let i = 0; i < across; i++) {
          const at = j * across + i, f = field[at] + pool, k = at * 4;
          const cover = Math.min(1, Math.max(0, (f - 0.48) / 0.06));
          if (!cover) { data[k + 3] = Math.max(0, f - 0.2) * 150; data[k] = dark[0]; data[k + 1] = dark[1]; data[k + 2] = dark[2]; continue; }
          const mix = Math.min(1, 0.05 + lit * lit * 0.75 + Math.min(1, (f - 0.48) * 1.5) * 0.38);
          for (let c = 0; c < 3; c++) data[k + c] = dark[c] + (light[c] - dark[c]) * mix;
          data[k + 3] = 40 + 215 * cover;
        }
      }
      context.putImageData(image, 0, 0);
    };
    const motion = calm(time => { move(time); draw(); });
    drag(canvas, event => {
      finger = spot(event, canvas, W, H);
      held = blobs.reduce((best, blob) => Math.hypot(blob.x - finger[0], blob.y - finger[1]) < Math.hypot(best.x - finger[0], best.y - finger[1]) ? blob : best);
      motion.poke();
    }, event => { finger = spot(event, canvas, W, H); motion.poke(); }, () => { held = null; });
    buttons.forEach((button, i) => { button.onclick = () => { wax = Object.keys(waxes)[i]; store.set('lava.wax', wax); paint(); draw(); }; });
    paint();
    return { show: motion.show, hide: motion.hide, remove: motion.hide };
  },
};
