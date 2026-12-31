import { drag, fitCanvas, icon, store } from '../ui.js';
import { asMusic, audio, awake, bufferOf, finish, solo } from '../sound.js';
import { between, calm, layer, spot } from '../calm.js';

const W = 224, H = 140, fine = 3;

function street() {
  const canvas = layer(W * fine, H * fine), c = canvas.getContext('2d');
  c.scale(fine, fine);
  const sky = c.createLinearGradient(0, 0, 0, H);
  sky.addColorStop(0, '#16213f'); sky.addColorStop(0.55, '#4b4a78'); sky.addColorStop(0.8, '#b0677a'); sky.addColorStop(1, '#3a2b46');
  c.fillStyle = sky; c.fillRect(0, 0, W, H);
  const row = (shade, top, seed, lit) => {
    let x = -6;
    for (let i = 0; x < W; i++) {
      const pick = n => ((Math.sin((i + 1) * n * seed) * 43758.5) % 1 + 1) % 1;
      const wide = 18 + pick(3.1) * 20, high = top + pick(7.7) * 34;
      c.fillStyle = shade; c.fillRect(x, high, wide, H - high);
      if (pick(5.3) > 0.6) c.fillRect(x + wide / 2, high - 9, 1.2, 9);
      for (let wy = high + 5; wy < H - 22; wy += 7) for (let wx = x + 3.5; wx < x + wide - 5; wx += 6) {
        const on = ((Math.sin(wx * 12.9 + wy * 78.2) * 43758.5) % 1 + 1) % 1;
        if (on < lit) { c.fillStyle = on < lit / 4 ? '#bfe3ff' : on < lit / 1.6 ? '#ffd27a' : '#ffb259'; c.fillRect(wx, wy, 3, 4); }
      }
      x += wide + 1;
    }
  };
  row('#3b3a62', 34, 1.7, 0.25); row('#1c1c38', 62, 2.9, 0.42);
  c.fillStyle = '#12122a'; c.fillRect(0, H - 16, W, 16);
  for (const [x, y, r, color] of [[24, 104, 6, '255,190,90'], [66, 110, 5, '255,90,80'], [79, 111, 5, '255,90,80'], [118, 98, 7, '255,205,120'], [152, 110, 5, '235,240,255'], [166, 111, 5, '235,240,255'], [204, 101, 7, '110,235,190']]) {
    const glow = c.createRadialGradient(x, y, 0, x, y, r * 3);
    glow.addColorStop(0, `rgba(${color},1)`); glow.addColorStop(0.25, `rgba(${color},.75)`); glow.addColorStop(1, `rgba(${color},0)`);
    c.fillStyle = glow; c.fillRect(x - r * 3, y - r * 3, r * 6, r * 6);
    c.fillStyle = `rgba(${color},.28)`; c.fillRect(x - 1.5, H - 15, 3, 15);
  }
  return canvas;
}
/** Blurs by shrinking and growing, which every browser can do. */
function mist(picture) {
  const canvas = layer(picture.width, picture.height), c = canvas.getContext('2d');
  let small = picture;
  for (const width of [168, 56, 28]) { const next = layer(width, Math.round(width * H / W)); next.getContext('2d').drawImage(small, 0, 0, next.width, next.height); small = next; }
  for (const width of [56, 168]) { const next = layer(width, Math.round(width * H / W)); const n = next.getContext('2d'); n.imageSmoothingQuality = 'high'; n.drawImage(small, 0, 0, next.width, next.height); small = next; }
  c.imageSmoothingQuality = 'high';
  c.drawImage(small, 0, 0, canvas.width, canvas.height);
  c.fillStyle = 'rgba(196,208,226,.4)'; c.fillRect(0, 0, canvas.width, canvas.height);
  return canvas;
}

export default {
  id: 'rain', name: 'Rain Window',
  html: `<canvas class="full" role="img" aria-label="Fogged window in the rain. Drag to wipe it"></canvas><div class="sill"><button type="button" class="pill listen"></button><button type="button" class="pill hard"></button></div>`,
  run(card) {
    const canvas = card.querySelector('canvas'), listen = card.querySelector('.listen'), hard = card.querySelector('.hard');
    const scene = street(), steam = mist(scene), fog = layer(scene.width, scene.height), f = fog.getContext('2d');
    f.drawImage(steam, 0, 0);
    f.scale(fine, fine);
    f.lineCap = f.lineJoin = 'round';
    let heavy = store.get('rain.heavy', false), last = null, back = 0, sound = null;
    const fresh = (y = between(0, H)) => ({ x: between(2, W - 2), y, r: between(0.7, 2), v: 0, rest: between(0, 9) });
    let drops = Array.from({ length: 110 }, () => fresh());
    let streaks = Array.from({ length: 46 }, () => [between(0, W), between(0, H), between(150, 240)]);
    const erase = (ax, ay, bx, by, width, strength = 1) => {
      f.globalCompositeOperation = 'destination-out';
      for (const [k, alpha] of [[1.25, 0.35], [1, 1]]) {
        f.strokeStyle = `rgba(0,0,0,${alpha * strength})`; f.lineWidth = width * k;
        f.beginPath(); f.moveTo(ax, ay); f.lineTo(bx, by); f.stroke();
      }
      f.globalCompositeOperation = 'source-over';
    };
    // A first wipe shows what the finger does.
    const curve = Array.from({ length: 30 }, (_, i) => [34 + i * 5.2, 82 + Math.sin(i / 4.6) * 17]);
    curve.forEach((p, i) => { if (i) erase(...curve[i - 1], ...p, 21); });

    const step = time => {
      back += time;
      if (back > (heavy ? 0.25 : 0.5)) { back = 0; f.globalAlpha = 0.02; f.drawImage(steam, 0, 0, W, H); f.globalAlpha = 1; }
      const pace = heavy ? 2.6 : 1;
      for (const drop of drops) {
        drop.rest -= time * pace;
        if (drop.rest < 0 && drop.r < 1.5) { drop.r += 0.5; drop.rest = between(1, 8); }
        if (drop.rest < 0) {
          drop.v += (between(10, 55) - drop.v) * time * 3;
          const y = drop.y, x = drop.x;
          drop.y += drop.v * time * (drop.r / 2);
          drop.x += Math.sin(drop.y / 6) * 0.05;
          erase(x, y, drop.x, drop.y, drop.r * 1.2, 0.45);
          for (const other of drops) if (other !== drop && other.rest > 0 && Math.abs(other.x - drop.x) < drop.r + 0.6 && Math.abs(other.y - drop.y) < 3) { drop.r = Math.min(3.4, drop.r + 0.25); Object.assign(other, fresh(), { r: 0.7 }); }
          if (Math.random() < time * 0.35) { drop.rest = between(0.4, 3); drop.v = 0; }
          if (drop.y > H + 5) Object.assign(drop, fresh(between(0, H * 0.7)));
        }
      }
      const c = fitCanvas(canvas, W, H);
      c.drawImage(scene, 0, 0, W, H);
      c.strokeStyle = heavy ? '#dfe9ff66' : '#dfe9ff3d'; c.lineWidth = 0.5;
      c.beginPath();
      streaks.forEach((s, i) => {
        if (!heavy && i % 2) return;
        s[1] += s[2] * time; if (s[1] > H) { s[1] = -14; s[0] = between(0, W + 20); }
        c.moveTo(s[0], s[1]); c.lineTo(s[0] - 2, s[1] + 13);
      });
      c.stroke();
      c.drawImage(fog, 0, 0, W, H);
      for (const { x, y, r, v } of drops) {
        const tall = r * (1.1 + Math.min(0.7, v / 60));
        c.fillStyle = '#10142c66'; c.beginPath(); c.ellipse(x, y, r, tall, 0, 0, 7); c.fill();
        c.fillStyle = '#ffe9cf8c'; c.beginPath(); c.ellipse(x, y + tall * 0.35, r * 0.68, tall * 0.5, 0, 0, 7); c.fill();
        c.fillStyle = '#ffffffe0'; c.beginPath(); c.arc(x - r * 0.3, y - tall * 0.45, r * 0.24, 0, 7); c.fill();
      }
    };
    const motion = calm(step);
    drag(canvas, event => { last = spot(event, canvas, W, H); erase(...last, last[0] + 0.1, last[1], 19); motion.poke(); }, event => {
      const now = spot(event, canvas, W, H);
      erase(...last, ...now, 19);
      last = now; motion.poke();
    }, () => {
      // Water gathers at the end of a wipe and runs down.
      const [x, y] = last;
      for (const by of [-5, 4]) { const drop = drops[Math.floor(Math.random() * drops.length)]; Object.assign(drop, { x: x + by, y: y + 8, r: 2.4, v: 6, rest: -0.1 }); }
    });

    const label = () => {
      listen.innerHTML = (sound ? icon.sound : icon.mute) + 'Sound';
      listen.setAttribute('aria-pressed', !!sound);
      hard.textContent = heavy ? 'Downpour' : 'Drizzle';
      hard.setAttribute('aria-label', heavy ? 'Downpour, change to drizzle' : 'Drizzle, change to downpour');
    };
    const loud = () => { if (sound) { sound.wash.gain.setTargetAtTime(heavy ? 0.5 : 0.2, sound.context.currentTime, 0.4); sound.tap.gain.setTargetAtTime(heavy ? 0.5 : 0.32, sound.context.currentTime, 0.4); } };
    const quiet = () => {
      if (!sound) return;
      finish(quiet);
      for (const source of sound.sources) source.stop();
      sound = null; asMusic(false); label();
    };
    listen.onclick = () => {
      if (sound) return quiet();
      const context = audio();
      if (!context) return;
      solo(quiet); asMusic(true);
      const rate = 22050, long = rate * 6, hiss = new Float32Array(long), patter = new Float32Array(long);
      let low = 0;
      for (let i = 0; i < long; i++) { low = low * 0.93 + (Math.random() * 2 - 1) * 0.07; hiss[i] = low * 2.2; }
      // The end fades into the start, so the loop has no click.
      for (let i = 0; i < 4000; i++) hiss[i] = hiss[i] * (i / 4000) + hiss[long - 4000 + i] * (1 - i / 4000);
      for (let n = 0; n < 420; n++) {
        const at = Math.floor(Math.random() * (long - 900)), pitch = between(900, 3200), strength = Math.random() ** 3 * 0.5;
        for (let i = 0; i < 800; i++) patter[at + i] += Math.sin(i / rate * 6.283 * pitch) * Math.exp(-i / 90) * strength;
      }
      const wash = context.createGain(), tap = context.createGain();
      wash.gain.value = tap.gain.value = 0;
      const sources = [[hiss.slice(0, long - 4000), wash], [patter, tap]].map(([samples, volume]) => {
        const source = context.createBufferSource();
        source.buffer = bufferOf(samples, rate); source.loop = true;
        source.connect(volume).connect(context.destination); source.start();
        return source;
      });
      sound = { context, wash, tap, sources };
      loud(); label();
    };
    // Another app can take the sound away. Pick it up again, or show that it stopped.
    const wake = async () => {
      const mine = sound;
      if (!document.hidden && mine && !await awake() && sound === mine) quiet();
    };
    document.addEventListener('visibilitychange', wake);
    hard.onclick = () => { heavy = !heavy; store.set('rain.heavy', heavy); loud(); label(); motion.poke(); };
    label();
    return { show: motion.show, hide: motion.hide, running: () => sound && { text: 'Rain', stop: quiet }, remove() { quiet(); motion.hide(); document.removeEventListener('visibilitychange', wake); } };
  },
};
