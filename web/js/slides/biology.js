// The Biology card's talks, and a moving picture for each slide.
import { PI, abs, box, chance, cos, ease, exp, floor, hypot, max, min, oval, plot, range, sin, sqrt, turn } from './tools.js';

/** The four letters of DNA, with the color each has here. */
const letters = { A: 'a', T: 'b', C: 'c', G: 'ink' }, partner = { A: 'T', T: 'A', C: 'G', G: 'C' }, strand = [...'GATTACAGCCTAGTC'];

/** A bumpy ball with spikes. */
const virus = ({ line, t }, x, y, r, color, spin = 0) => {
  for (let i = 0; i < 10; i++) { const angle = i * turn / 10 + spin + t * 0.3, u = cos(angle), v = sin(angle); line([[x + r * u, y + r * v], [x + r * 1.45 * u, y + r * 1.45 * v]], color, 2); line(oval(x + r * 1.5 * u, y + r * 1.5 * v, r * 0.13), color, 2, { plain: true }); }
  line(oval(x, y, r), color, 2.4, { fill: color + '44' });
};
const antibody = ({ q, line }, x, y, angle, color, size = 1) => {
  q.save(); q.translate(x, y); q.rotate(angle); q.scale(size, size);
  line([[0, 13], [0, 0], [-8, -10]], color, 3); line([[0, 0], [8, -10]], color, 3);
  q.restore();
};
const moth = ({ q, line, t }, x, y, size, color, alpha = 1) => {
  q.save(); q.globalAlpha *= alpha; q.translate(x, y); q.scale(size * (1 + 0.08 * sin(t * 5 + x)), size);
  for (const side of [-1, 1]) line([[0, -3], [side * 17, -11], [side * 14, 2], [side * 9, 10], [0, 4]], color, 1.8, { shut: true, fill: color + '88' });
  line([[0, -7], [0, 8]], color, 3.4); line([[-5, -14], [0, -7], [5, -14]], color, 1.4);
  q.restore();
};
/** A fish that has grown legs by the time `u` is 1. */
const swimmer = ({ line, dot, t, ink }, x, y, u, color) => {
  const sway = sin(t * 4) * 4 * (1 - u * 0.6);
  line([[-52, sway], [-34, 0], [-14, -13 - u * 2], [14, -13], [34, -9 - u * 5], [46, -1 - u * 4], [36, 7], [12, 11], [-14, 9], [-34, 2]].map(([v, w]) => [x + v, y + w]), color, 2.6, { shut: true, fill: color + '33' });
  line([[-52, sway], [-64, -11 + sway + u * 8], [-60, sway], [-64, 11 + sway - u * 8]].map(([v, w]) => [x + v, y + w]), color, 2.4, { shut: true, fill: color + '33' });
  line([[-8, -14], [2, -26 + u * 13], [14, -13]].map(([v, w]) => [x + v, y + w]), color, 2, { alpha: 1 - u });
  for (const [v, phase] of [[-18, 0], [20, 2]]) { const step = sin(t * 4 + phase) * 5 * u; line([[x + v, y + 9], [x + v - 5 + step * 0.5, y + 13 + u * 5], [x + v + step, y + 15 + u * 13]], color, 3); line([[x + v + step, y + 15 + u * 13], [x + v + step + 3 + u * 5, y + 15 + u * 14]], color, 3); }
  dot(x + 34, y - 4 - u * 4, 2.4, ink);
};

export const pictures = {
  // Cells
  cell({ X, t, a, b, c, ink, blob, ball, line, dot }) {
    const wide = min(X * 0.55, 74);
    blob(0, 0, wide, 46, b, { wobble: 0.03 });
    blob(-wide * 0.2, 2, 19, 18, c, { seed: 2, wobble: 0.02, fill: c + '55' });
    ball(-wide * 0.2 + 2, 3, 6, c);
    range(5, i => { const angle = i * 1.32 + t * 0.12, x = wide * 0.66 * cos(angle), y = 31 * sin(angle); if (hypot(x + wide * 0.2, y) > 27) { line(oval(x, y, 9, 5), a, 2, { fill: a + '55' }); line(plot(u => y + 2.4 * sin((u - x) * 1.1), x - 6, x + 6, 16), a, 1.2, { plain: true }); } });
    range(16, i => dot(wide * 0.8 * sqrt(chance(i)) * cos(i * 2.4 + t * 0.2), 38 * sqrt(chance(i)) * sin(i * 2.4 + t * 0.2), 1.6, ink, 0.6));
  },
  membrane({ X, t, a, b, c, line, dot, ball }) {
    const wave = x => 4 * sin(x * 0.03 + t), count = floor(X / 8);
    for (let i = -count; i <= count; i++) {
      const x = i * 8.4, y = wave(x);
      if (abs(x) < 24) continue;
      for (const side of [-1, 1]) { line([[x - 1.6, y + side * 13], [x - 1.6 + sin(t * 3 + i), y + side * 2]], b, 1.2, { plain: true }); line([[x + 1.6, y + side * 13], [x + 1.6 + sin(t * 3 + i + 1), y + side * 2]], b, 1.2, { plain: true }); dot(x, y + side * 15, 3.2, b); }
    }
    const open = 6 + 4 * sin(t * 1.6);
    for (const side of [-1, 1]) line([[side * open, -20], [side * (open + 9), -23], [side * (open + 11), 0], [side * (open + 9), 23], [side * open, 20], [side * (open - 2), 0]], c, 2.4, { shut: true, fill: c + '55' });
    for (let i = 0; i < 3; i++) { const u = (t * 0.3 + i / 3) % 1; ball(sin(u * 9 + i) * (abs(u - 0.5) * 40), -52 + u * 104, 4.6, a); }
    for (let i = 0; i < 7; i++) { const x = (chance(i) * 2 - 1) * X * 0.9; if (abs(x) > 40) ball(x + sin(t + i) * 8, -34 - 7 * abs(sin(t * 1.7 + i * 2)), 4.6, a); }
  },
  power({ X, t, a, b, c, ink, line, dot, ball, word }) {
    line(oval(0, 0, 74, 34), a, 3, { fill: a + '26' });
    line(range(120, i => { const x = -60 + i, high = 25 * sqrt(max(0, 1 - (x / 68) ** 2)); return [x, high * Math.tanh(3 * sin(x * 0.24 + 0.4))]; }), a, 2.4);
    for (let i = 0; i < 5; i++) { const u = (t * 0.28 + i / 5) % 1; ball(-X + u * (X - 70), (i % 2 ? 1 : -1) * 13 * (1 - u), 5, i % 2 ? b : c); }
    for (let i = 0; i < 6; i++) { const u = (t * 0.4 + i / 6) % 1, angle = (chance(i) - 0.5) * 0.8; dot(78 + u * (X - 82), angle * u * 60, 3.2, '#fff2a8', 1 - u * 0.7); }
    word('food', -X * 0.94, -32, c, 'left'); word('oxygen', -X * 0.94, 34, b, 'left'); word('fuel', X * 0.94, -34, ink, 'right');
  },
  ribosome({ X, t, a, b, c, ink, line, blob, ball }) {
    const slide = t * 13 % 13;
    for (let i = -Math.ceil(X / 13) - 1; i <= X / 13 + 1; i++) { const x = i * 13 - slide, key = Math.round(i + floor(t)); line([[x, 26], [x, 16]], [a, b, c, ink][floor(chance(key) * 4)], 3.4, { plain: true }); }
    line([[-X * 1.1, 27], [X * 1.1, 27]], b, 3);
    blob(0, 32, 34, 13, c, { wobble: 0.01, fill: c + '66' });
    blob(0, 4, 40, 20, c, { wobble: 0.015, seed: 1, fill: c + '66' });
    const chain = range(12, i => { const u = i + t % 1; return [8 + u * 11, -14 - 22 * (1 - exp(-u * 0.4)) + 7 * sin(u * 1.1 + t * 0.6)]; });
    line(chain, ink, 1.8, { alpha: 0.7 });
    chain.forEach(([x, y], i) => ball(x, y, 6, [a, b, c, ink][floor(chance(i - floor(t) + 500) * 4)]));
  },
  divide({ t, b, c, ink, blob, line, ball }) {
    const u = ease((t % 6 - 0.8) / 3.6), gap = u * 47;
    if (u < 0.86) {
      const waist = 1 - ease(u * 1.15), outline = range(81, i => { const angle = i / 80 * turn, x = (40 + gap * 0.95) * cos(angle), near = exp(-((x / (13 + gap * 0.4)) ** 2)); return [x, 38 * (1 - 0.12 * u) * sin(angle) * (1 - near * (1 - waist) * 0.93)]; });
      line(outline, b, 2.6, { shut: true, fill: b + '22' });
    } else for (const side of [-1, 1]) blob(side * (gap + 1), 0, 36, 33, b, { wobble: 0.02, seed: side });
    for (const side of [-1, 1]) for (let i = 0; i < 4; i++) { const y = (i - 1.5) * 12 * (1 - 0.2 * u), x = side * (3 + gap); line([[x - side * -5, y - 4], [x, y], [x - side * -5, y + 4]], i % 2 ? c : ink, 3); }
    if (u < 0.25) ball(0, 0, 2, ink);
  },
  kinds({ X, t, a, b, c, ink, line, blob, ball, dot }) {
    const x = -X * 0.55, reach = X * 0.62;
    for (let i = 0; i < 7; i++) { const angle = PI * 0.45 + i * 0.36, mid = [x + 22 * cos(angle), 22 * sin(angle)]; line([[x, 0], mid, [x + 38 * cos(angle + 0.18), 38 * sin(angle + 0.18)]], a, 2.4); line([mid, [x + 36 * cos(angle - 0.22), 36 * sin(angle - 0.22)]], a, 1.8); }
    const nerve = plot(u => 5 * sin((u - x) * 0.07), x, x + reach, 40);
    line(nerve, a, 3.4);
    for (const spread of [-13, 0, 13]) line([nerve.at(-1), [x + reach + 13, nerve.at(-1)[1] + spread]], a, 2);
    blob(x, 0, 13, 12, a, { wobble: 0.02, fill: a + '66' }); dot(x, 0, 4, c);
    const spark = nerve[floor(t * 0.7 % 1 * 40)]; dot(spark[0], spark[1], 4.4, ink);
    for (let i = 0; i < 3; i++) { const u = X * (0.36 + i * 0.22), v = (i - 1) * -13 - 22 + sin(t + i) * 3; line(oval(u, v, 13, 10), c, 2.4, { fill: c + '55' }); line(oval(u, v, 6, 4), c, 1.6, { plain: true }); }
    for (let i = 0; i < 3; i++) { line([[-14, -9], [0, -14], [14, -9], [14, 9], [0, 14], [-14, 9]].map(([u, v]) => [X * 0.4 + i * 28 + u, 30 + v]), b, 2.2, { shut: true, fill: b + '33' }); ball(X * 0.4 + i * 28, 30, 3.6, b); }
  },

  // DNA
  helix(pen) {
    const { X, t, line, dot, a, b } = pen, small = X < 120, tall = small ? 22 : 33, count = small ? 13 : 38, gap = X * (small ? 1.5 : 2.1) / count, turnOf = i => i * gap * (small ? 0.062 : 0.045) + t * 1.1;
    const rungs = range(count + 1, i => [(i - count / 2) * gap, turnOf(i), strand[i % strand.length]]);
    for (const [x, angle, name] of rungs) { const y = tall * sin(angle), near = 0.45 + 0.3 * (1 + cos(angle)) / 2; line([[x, y], [x, 0]], pen[letters[name]], 2.4, { alpha: near + 0.2, plain: true }); line([[x, 0], [x, -y]], pen[letters[partner[name]]], 2.4, { alpha: near + 0.2, plain: true }); }
    for (const way of [1, -1]) { line(rungs.map(([x, angle]) => [x, way * tall * sin(angle)]), way > 0 ? a : b, 3.2); rungs.forEach(([x, angle]) => dot(x, way * tall * sin(angle), 2.4 + way * cos(angle), '#ffffff', 0.9)); }
  },
  pairs(pen) {
    const { X, t, line, word, dim } = pen, count = X < 120 ? 2 : 6, gap = X * 1.8 / count;
    for (const side of [-1, 1]) line([[-X, side * 45], [X, side * 45]], dim, 5);
    range(count, i => {
      const x = (i - (count - 1) / 2) * gap, name = strand[i + 1], other = partner[name], apart = 3 + 11 * max(0, sin(t * 1.1 - i * 0.7)), notch = 'AT'.includes(name) ? 6 : -6;
      for (const [side, letter] of [[-1, name], [1, other]]) { const color = pen[letters[letter]], y = side * apart; line([[x - 14, side * 42], [x - 14, y], [x, y + 6 * Math.sign(notch)], [x + 14, y], [x + 14, side * 42]], color, 2.2, { shut: true, fill: color + '44' }); word(letter, x, side * 27 + side * 1.5, '#ffffff'); }
    });
  },
  copying(pen) {
    const { X, t, line, dot, a, b, ink } = pen, gap = 12, fork = -X * 0.1 + (t * 14 % gap), count = Math.ceil(X / gap);
    for (let i = -count; i <= count + 1; i++) {
      const x = i * gap + (t * 14 % gap), key = ((i - floor(t * 14 / gap)) % 15 + 15) % 15, name = strand[key], open = max(0, x - fork), y = min(24, open * 0.42);
      if (abs(x) > X * 1.05) continue;
      const one = pen[letters[name]], two = pen[letters[partner[name]]];
      line([[x, -11 - y], [x, -y]], one, 3, { plain: true }); line([[x, y], [x, 11 + y]], two, 3, { plain: true });
      if (open > 46) { const come = max(0, 1 - (open - 46) / 30) * 15; line([[x, -y + 1 + come], [x, -y + 11 + come]], two, 3, { plain: true, alpha: 1 - come / 20 }); line([[x, y - 1 - come], [x, y - 11 - come]], one, 3, { plain: true, alpha: 1 - come / 20 }); }
    }
    for (const side of [-1, 1]) { line(plot(x => side * (12 + min(24, max(0, x - fork) * 0.42)), -X, X, 80), side < 0 ? a : b, 3.2); line(plot(x => side * 12 , fork + 76, X, 30).map(([x]) => [x, side * (min(24, (x - fork) * 0.42) - 12)]), ink, 2.4); }
    dot(fork, 0, 6, ink);
  },
  triplets(pen) {
    const { X, t, line, word, ball, pointer, ink } = pen, at = floor(t * 0.7) % 4, wide = X * 1.8 / 12;
    range(12, i => {
      const x = (i - 5.5) * wide, name = strand[i], color = pen[letters[name]], on = floor(i / 3) === at;
      line([[x - wide * 0.42, -40], [x + wide * 0.42, -40], [x + wide * 0.42, -15], [x - wide * 0.42, -15]], color, 2, { shut: true, fill: color + (on ? '88' : '22'), plain: !on });
      word(name, x, -27, '#ffffff');
    });
    range(4, i => {
      const x = (i * 3 + 1 - 5.5) * wide;
      if (i === at) pointer([x, -8], [x, 9], ink);
      if (i) line([[x - wide * 3, 29], [x, 29]], ink, 2, { alpha: i <= at ? 0.8 : 0.15 });
    });
    range(4, i => { if (i <= at) ball((i * 3 + 1 - 5.5) * wide, 29, 12, [pen.a, pen.c, pen.b, ink][i]); });
  },
  unwound({ X, t, a, b, c, line, word, blob, person, ink }) {
    const x = -X * 0.76, out = ease((t % 8) / 4);
    blob(x, -6, 26, 26, c, { wobble: 0.03 });
    line(range(150, i => [x + (15 - 6 * out) * cos(i * 0.71) * chance(i + 3) ** 0.4, -6 + (15 - 6 * out) * sin(i * 0.93) * chance(i + 7) ** 0.4]), a, 1.6, { plain: true });
    const end = x + 16 + out * X * 1.32;
    for (const phase of [0, PI]) line(plot(u => -6 + 5 * sin(u * 0.22 + phase + t), x + 14, end, 120), phase ? b : a, 2.2);
    line([[x + 16, 26], [X * 0.72, 26]], ink, 1.8); for (const u of [x + 16, X * 0.72]) line([[u, 20], [u, 32]], ink, 1.8);
    word('about 2 meters', (x + 16 + X * 0.72) / 2, 41);
    person(X * 0.88, 6, 1.35, 0, ink);
  },
  typo(pen) {
    const { X, t, line, word, glow, ink } = pen, wide = X * 1.8 / 9, changed = t % 5 > 1.8, flash = exp(-max(0, t % 5 - 1.8) * 2.6);
    for (const row of [0, 1]) range(9, i => {
      const x = (i - 4) * wide, name = row && i === 5 && changed ? 'A' : strand[i + 2], color = pen[letters[name]], y = row ? 26 : -26, odd = row && i === 5 && changed;
      if (odd) glow(x, y, 0, 42, '#ffffff', floor(60 + flash * 190).toString(16).padStart(2, '0'));
      line(box(x, y, wide * 0.42, 15), odd ? ink : color, odd ? 3 : 2, { shut: true, fill: color + (odd ? 'aa' : '33') });
      word(name, x, y + 1, odd ? pen.bg : '#ffffff');
      if (!row) line([[x, -7], [x, 7]], pen.dim, 1.8, { dash: [2, 4] });
    });
  },

  // Evolution
  varied(pen) {
    const { X, a, b, c, ink } = pen, across = X < 120 ? 2 : 7, down = X < 120 ? 2 : 2;
    range(across * down, i => moth(pen, (i % across - (across - 1) / 2) * X * 1.86 / across, (floor(i / across) - (down - 1) / 2) * 50, 0.85 + chance(i + 4) * 0.55, [a, b, c, ink][floor(chance(i + 21) * 4)]));
  },
  chosen(pen) {
    const { X, Y, t, a, b, dim, line } = pen, u = t % 8;
    for (let i = 0; i < 26; i++) { const x = (i / 25 * 2 - 1) * X * 1.05; line(plot(y => 0, -Y, Y, 10).map(([y]) => [x + 3 * sin(y * 0.09 + i * 2), y]), dim, 1.6 + chance(i) * 2, { plain: true, alpha: 0.7 }); }
    range(14, i => {
      const x = (i % 7 - 3) * X * 0.28 + (chance(i) - 0.5) * 12, y = (i < 7 ? -24 : 22) + (chance(i + 30) - 0.5) * 8, pale = chance(i + 77) > 0.5, leaves = 1.2 + chance(i + 12) * 2.4, gone = pale ? ease((u - leaves) / 0.7) : 0, back = pale ? ease((u - 5.2 - chance(i)) / 0.8) : 0;
      if (gone < 1) moth(pen, x, y - gone * 40, 0.95, a, 1 - gone);
      if (!pale) moth(pen, x, y, 0.95, b, 0.85); else if (back > 0) moth(pen, x, y, 0.95 * back, b, 0.85 * back);
    });
  },
  gradual(pen) {
    const { X, Y, t, b, dim, line, a } = pen, u = ease(((t % 9) - 1) / 6);
    line(plot(x => 34 - 4 * sin(x * 0.02), -X, X), dim, 2.4, { alpha: 0.4 + 0.6 * u });
    for (let i = 0; i < 3; i++) line(plot(x => -Y * 0.7 + i * 9 + 3 * sin(x * 0.06 + t * 2 + i), -X, X), b, 1.6, { alpha: (1 - u) * 0.7, plain: true });
    swimmer(pen, sin(t * 0.5) * X * 0.25, 2, u, a);
  },
  apart(pen) {
    const { X, Y, t, a, b, c, line } = pen, u = ease(((t % 8) - 1.2) / 4.4);
    for (const side of [-5, 5]) line(range(50, i => { const y = -Y * 1.05 + i / 49 * Y * 2.1 * ease(u * 3); return [side + 7 * sin(y * 0.09 + t * 0.8), y]; }), pen.ink, 2.4, { alpha: min(1, u * 4) });
    range(12, i => {
      const side = i % 2 ? 1 : -1, x = side * X * (0.22 + chance(i) * 0.68) + sin(t + i) * 3, y = (chance(i + 40) * 2 - 1) * Y * 0.68;
      moth(pen, x, y, 0.85, a, 1 - u);
      moth(pen, x, y, side > 0 ? 0.85 + 0.55 * u : 0.85 - 0.3 * u, side > 0 ? b : c, u);
    });
  },
  family({ X, Y, t, a, b, c, ink, line, dot, word }) {
    const grown = X < 120 ? 1 : ease((t % 10) / 3.4), wide = X < 120 ? X * 0.75 : X * 0.8;
    const grow = (x, y, spread, depth, color) => {
      if (depth > 4) { if (grown > 0.95) dot(x, y, 3.2, color, 0.7 + 0.3 * sin(t * 3 + x)); return; }
      const share = min(1, max(0, grown * 5 - depth));
      if (!share) return;
      for (const side of [-1, 1]) { const to = [x + side * spread, y - Y * 0.3], hue = depth === 1 ? [a, b, c, ink][(x > 0 ? 2 : 0) + (side > 0 ? 1 : 0)] : color; line([[x, y], [x + side * spread * share, y + (to[1] - y) * share]], hue, 5 - depth * 0.8); if (share === 1) grow(...to, spread * 0.5, depth + 1, hue); }
    };
    line([[0, Y * 0.98], [0, Y * 0.68]], ink, 5);
    grow(0, Y * 0.68, wide * 0.5, 0, ink);
    if (X >= 120) word('one ancestor', 14, Y * 0.84, ink, 'left');
  },
  whale({ X, t, a, b, ink, line, dot, glow, dim }) {
    const y = sin(t * 0.9) * 3, body = [[-100, -4], [-76, 0], [-40, -16], [10, -26], [62, -22], [92, -4], [84, 14], [40, 24], [-20, 17], [-74, 6]].map(([u, v]) => [u, v + y]);
    line(body, b, 2.8, { shut: true, fill: b + '2c' });
    line([[-98, -3 + y], [-122, -19 + y + sin(t * 1.8) * 5], [-112, 0 + y], [-122, 15 + y + sin(t * 1.8) * 5]], b, 2.6, { shut: true, fill: b + '2c' });
    line([[34, 22], [22, 42], [46, 24]].map(([u, v]) => [u, v + y]), b, 2.4, { fill: b + '2c' });
    line(plot(u => y - 9 + 5 * sin(u * 0.02), -86, 58, 40), dim, 3, { dash: [4, 5] });
    line([[92, 1 + y], [66, 7 + y]], b, 2); dot(68, -6 + y, 2.6, ink);
    const bright = 0.6 + 0.4 * sin(t * 3);
    glow(-44, 5 + y, 0, 26, a, '88');
    line([[-52, 2 + y], [-44, 6 + y], [-36, 3 + y]], a, 4, { alpha: bright }); line([[-44, 6 + y], [-42, 12 + y]], a, 3, { alpha: bright });
    for (let i = 0; i < 9; i++) { const u = (t * 0.25 + chance(i)) % 1; line(oval((chance(i + 9) * 2 - 1) * X, 50 - u * 100, 2.5 + chance(i) * 2), b, 1.2, { alpha: 0.6 * (1 - u), plain: true }); }
  },
  level({ X, t, a, b, c, ink, line, dot, ball, blob }) {
    const r = 47, tips = 24;
    range(tips, i => {
      const angle = i / tips * turn + t * 0.08, color = [a, b, c, ink][floor(i / 6)], fork = floor(i / 3) * 3 + 1, half = (fork / tips) * turn + t * 0.08, quarter = ((floor(i / 6) * 6 + 2.5) / tips) * turn + t * 0.08;
      const at = (far, way) => [far * 1.5 * cos(way), far * sin(way)];
      line([[0, 0], at(r * 0.3, quarter), at(r * 0.64, half), at(r, angle)], color, 2, { plain: true });
      dot(...at(r, angle), 3 + sin(t * 2 + i) * 0.5, color);
    });
    ball(0, 0, 6, ink);
  },

  // Immunity
  barrier(pen) {
    const { X, t, a, b, c, line, dim } = pen;
    for (let row = 0; row < 3; row++) for (let i = -9; i <= 9; i++) { const x = i * 24 + (row % 2) * 12, y = 14 + row * 15; line([[x - 11, y], [x - 6, y - 6], [x + 6, y - 6], [x + 11, y], [x + 6, y + 6], [x - 6, y + 6]], row ? dim : a, 1.8, { shut: true, fill: a + (row ? '18' : '44'), plain: row > 0 }); }
    range(7, i => { const x = (i - 3) * X * 0.29 + sin(t * 0.8 + i * 2) * 10, y = -9 - 38 * abs(sin(t * (0.9 + chance(i) * 0.5) + i * 1.7)); virus(pen, x, y, 6.5, i % 2 ? c : b, i); });
  },
  virus(pen) {
    const { X, t, a, b, c, blob, line } = pen;
    if (X < 120) { virus(pen, 0, 0, 25, c); return; }
    const u = t % 7, x = X * 0.22, wide = 62;
    blob(x, 0, wide, 46, b, { wobble: 0.02 }); blob(x + 12, 0, 15, 14, b, { wobble: 0.02, fill: b + '55' });
    const come = min(1, u / 1.6), edge = x - wide - 15, at = -X * 0.95 + (edge + X * 0.95) * ease(come);
    virus(pen, at, 0, 11, c);
    if (u > 1.6 && u < 3.2) { const go = (u - 1.6) / 1.6; line(plot(v => 4 * sin(v * 0.35 + t * 3), edge + 8 + go * 34, edge + 32 + go * 50, 30), a, 2.6); }
    range(6, i => { const made = ease((u - 3.1 - i * 0.28) / 0.5), angle = i * turn / 6 + 0.3, out = max(0, u - 5.5) * 60; if (made) virus(pen, x + (34 + out) * cos(angle), (28 + out * 0.7) * sin(angle), 6.5 * made, c, i); });
  },
  eater(pen) {
    const { X, t, a, b, c, ink, blob, dot } = pen, u = t % 5, x = -X * 0.62 + ease(u / 3.4) * X * 0.92, prey = X * 0.4 + sin(t * 2) * 6, reach = ease((u - 2) / 1.2), held = u > 3.3;
    if (!held) virus(pen, prey, 0, 9, c);
    blob(x, 0, 40 + reach * 8, 36, b, { wobble: 0.06, fill: b + '33' });
    for (const side of [-1, 1]) if (!held) blob(x + 34 + reach * 14, side * (24 - reach * 6), 14 + reach * 12, 9, b, { wobble: 0.05, fill: b + '33' });
    range(3, i => blob(x - 14 + i * 12, -4 + (i % 2) * 9, 8, 9, a, { wobble: 0.02, fill: a + '77', seed: i }));
    if (held) virus(pen, x + 22, 13, 9 * max(0.05, 1 - (u - 3.3) / 1.7), c);
    range(10, i => dot(x + 30 * cos(i * 2.2 + t * 0.4), 27 * sin(i * 2.2 + t * 0.4), 1.4, ink, 0.6));
  },
  antibodies(pen) {
    const { X, t, a, b, c, dim } = pen, u = t % 6;
    for (const [side, color] of [[-1, c], [1, b]]) virus(pen, side * X * 0.46, 0, 17, color, 0);
    range(10, i => {
      const angle = i * turn / 10 + t * 0.3 + PI / 2, near = ease((u - 0.6 - i * 0.16) / 1.4), far = 120 - near * 79, x = -X * 0.46 + far * cos(angle), y = far * sin(angle);
      antibody(pen, x, y, angle - PI / 2, a, 0.8);
    });
    range(3, i => antibody(pen, X * 0.46 + 52 * cos(i * 2.1 + t * 0.7), 36 * sin(i * 2.1 + t * 0.7), t + i * 2, dim, 0.8));
  },
  memory({ X, Y, t, a, b, c, ink, dim, line, dot, word }) {
    const low = Y * 0.44, left = -X * 0.88, hill = (x, at, wide, tall) => tall * 0.9 * exp(-(((x - at) / (x < at ? wide * 0.6 : wide)) ** 2)), rule = x => low - hill(x, -X * 0.32, 32, 27) - hill(x, X * 0.38, 36, 82) - 4 * ease((x + X * 0.3) / (X * 0.3)), to = left + min(1, (t % 7) / 4.6) * X * 1.78;
    line([[left, -Y * 0.85], [left, low], [X * 0.92, low]], dim, 2, { plain: true });
    for (const x of [-X * 0.66, X * 0.14]) { line([[x, low], [x, -Y * 0.35]], c, 2, { dash: [3, 5] }); if (to > x) dot(x, low, 4.6, c); }
    line([...plot(rule, left, to, 120), [to, low]], a, 0.6, { fill: a + '33', plain: true });
    line(plot(rule, left, to, 120), a, 3); dot(to, rule(to), 4.6, ink);
    word('first time', -X * 0.42, low + 15, ink); word('next time', X * 0.42, low + 15, ink); word('defense', left + 9, -Y * 0.66, a, 'left');
  },
  vaccine(pen) {
    const { X, t, a, b, c, ink, panel, line, blob, dot } = pen, u = t % 5, push = ease((u - 0.8) / 1.6), x = -X * 0.5;
    line(box(x, 0, 36, 13), ink, 2.6, { shut: true, fill: panel }); line([[x + 36, 0], [x + 66, 0]], ink, 2.2);
    line([[x - 34 + push * 38, -11], [x + 34, -11], [x + 34, 11], [x - 34 + push * 38, 11]], a, 1.4, { shut: true, fill: a + '77', plain: true });
    line([[x - 34 + push * 38, -11], [x - 34 + push * 38, 11]], ink, 3.4); line([[x - 34 + push * 38, 0], [x - 62 + push * 38, 0]], ink, 2.8); line([[x - 62 + push * 38, -12], [x - 62 + push * 38, 12]], ink, 3);
    for (const v of [-18, 0, 18]) line([[x + v, -13], [x + v, -6]], ink, 1.4, { plain: true });
    if (push) range(5, i => { const go = min(1, push * 1.6 - i * 0.14); if (go > 0) dot(x + 68 + go * 34, (i - 2) * 10 * go, 3.2, a); });
    blob(X * 0.52, 0, 36, 34, b, { wobble: 0.04, fill: b + '33' });
    range(6, i => { const angle = i * turn / 6 + t * 0.4, out = 34 + ease((u - 2.2) / 1.2) * 12; if (u > 2.2) antibody(pen, X * 0.52 + out * cos(angle), out * sin(angle), angle + PI / 2, a, 0.62); });
    dot(X * 0.52, 0, 9, c, 0.9);
  },
};

export const talks = [
  {
    id: 'cells', name: 'Cells', emblem: 'cell', back: 'radial-gradient(130% 110% at 50% 30%,#0f5a55,#051a1c 75%)',
    colors: { a: '#ffb36b', b: '#6fe3c4', c: '#c79bff', ink: '#ffffff', dim: '#4b8f8a', bg: '#061f21', panel: '#0f3a3b' },
    slides: [
      ['cell', 'You’re built from about 30 trillion cells. Each is a tiny living thing, busy right now.'],
      ['membrane', 'A skin two molecules thick holds a cell together. Gates in it choose what goes in and out.'],
      ['power', 'Mitochondria turn food and oxygen into fuel. They were once bacteria, and still carry their own DNA.'],
      ['ribosome', 'Ribosomes read instructions and build proteins, the tiny machines that do most of the work.'],
      ['divide', 'A cell copies its DNA, then splits in two. You make about 330 billion new cells every day.'],
      ['kinds', 'Nerve and skin cells hold the same DNA but use different parts. Red blood cells throw theirs away.'],
    ],
  },
  {
    id: 'dna', name: 'DNA', emblem: 'helix', back: 'radial-gradient(130% 110% at 50% 30%,#46307e,#120a2a 75%)',
    colors: { a: '#ff9d7a', b: '#74cdff', c: '#a9e77d', ink: '#ffe27a', dim: '#7d68b8', bg: '#150c30', panel: '#2a1d56' },
    slides: [
      ['helix', 'DNA is a twisted ladder that holds the recipe for you: about three billion letters from each parent.'],
      ['pairs', 'There are only four letters. A pairs with T, and C with G, so each side spells out the other.'],
      ['copying', 'To copy it, the cell unzips the ladder and builds a new side for each half.'],
      ['triplets', 'Genes are read three letters at a time. Each three adds one building block to a protein.'],
      ['unwound', 'Stretched out, the DNA in one cell would be taller than most people. It’s coiled up in a speck.'],
      ['typo', 'Copying is nearly perfect, but not quite. The rare slips, called mutations, can start new traits.'],
    ],
  },
  {
    id: 'evolution', name: 'Evolution', emblem: 'family', back: 'radial-gradient(130% 110% at 50% 30%,#3d5a1c,#10190a 75%)',
    colors: { a: '#f3dfa6', b: '#8fd0a0', c: '#ff9f6e', ink: '#ffffff', dim: '#6f8a4c', bg: '#131d0b', panel: '#26371a' },
    slides: [
      ['varied', 'No two are quite alike. Living things differ a little, and pass many of those differences on.'],
      ['chosen', 'If birds spot the pale moths first, more dark ones live to have young. That’s natural selection.'],
      ['gradual', 'Small changes add up. Over millions of years, some fish gave rise to animals that walk on land.'],
      ['apart', 'Split a group in two and each half changes in its own way. In time, they can become two species.'],
      ['family', 'Go back far enough and everything alive shares an ancestor: you, mushrooms and oak trees.'],
      ['whale', 'Whales still have hip bones, from ancestors that walked on land more than 40 million years ago.'],
      ['level', 'Evolution isn’t a ladder with us at the top. Everything alive today has been evolving just as long.'],
    ],
  },
  {
    id: 'immunity', name: 'Immunity', emblem: 'virus', back: 'radial-gradient(130% 110% at 50% 30%,#7a2447,#240815 75%)',
    colors: { a: '#ffd27a', b: '#8fc7ff', c: '#ff7f9f', ink: '#ffffff', dim: '#a8607d', bg: '#2a0a18', panel: '#4d1730' },
    slides: [
      ['barrier', 'Most germs never get in. Skin, mucus and stomach acid stop them at the door.'],
      ['virus', 'A virus can’t copy itself. It slips into a cell and makes the cell build more viruses.'],
      ['eater', 'White blood cells patrol for intruders. Some swallow germs whole and digest them.'],
      ['antibodies', 'Others make antibodies, each shaped to grip one kind of germ and help the body clear it.'],
      ['memory', 'Some cells remember. If the same germ comes back, the defense is faster and stronger.'],
      ['vaccine', 'A vaccine shows your body a harmless piece of a germ, or a weak one, so it’s ready for the real one.'],
    ],
  },
];
