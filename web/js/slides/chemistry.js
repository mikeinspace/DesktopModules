// The Chemistry card's talks, and a moving picture for each slide.
import { PI, abs, box, chance, cos, ease, exp, floor, max, min, oval, plot, range, sin, sqrt, turn } from './tools.js';

/** Joined atoms: each has a place, a size and a color, and each bond names two of them. */
const molecule = ({ q, line, ball, ink }, x, y, size, angle, atoms, bonds) => {
  q.save(); q.translate(x, y); q.rotate(angle); q.scale(size, size);
  for (const [from, to] of bonds) line([atoms[from].slice(0, 2), atoms[to].slice(0, 2)], ink, 4, { plain: true, alpha: 0.6 });
  for (const [u, v, r, color] of atoms) ball(u, v, r, color);
  q.restore();
};
/** One oxygen and two hydrogens, held at the angle water has. */
const water = (pen, x, y, size, angle) => molecule(pen, x, y, size, angle, [[0, 0, 11, pen.a], [-15, 12, 7, pen.b], [15, 12, 7, pen.b]], [[0, 1], [0, 2]]);
const shell = ({ line, dot, dim, b, t }, x, y, r, count, speed = 1, color = b) => {
  line(oval(x, y, r), dim, 1.6, { plain: true });
  range(count, i => dot(x + r * cos(i * turn / count + t * speed), y + r * sin(i * turn / count + t * speed), 3.4, color));
};

export const pictures = {
  // Atoms
  shells(pen) {
    const { a, c, ball, t } = pen;
    range(12, i => { const angle = i * 2.4, r = 3 * sqrt(i); ball(r * cos(angle) + 0.4 * sin(t * 6 + i), r * sin(angle), 4.4, i % 2 ? a : c); });
    shell(pen, 0, 0, 24, 2, 1.3); shell(pen, 0, 0, 43, 4, -0.8);
  },
  empty({ X, Y, t, a, b, c, ink, dim, line, dot, word, pointer }) {
    dot(0, 0, 2, a); word('nucleus', 0, 17, a);
    range(110, i => { const angle = chance(i) * turn + t * 0.05, far = 0.62 + 0.36 * chance(i + 200); dot(X * far * cos(angle), Y * 0.95 * far * sin(angle), 1.3, b, 0.25 + 0.75 * abs(sin(t * 1.4 + i * 2))); });
    pointer([12, -9], [X * 0.52, -9], dim); pointer([-12, -9], [-X * 0.52, -9], dim); word('nothing', 0, -27, ink);
  },
  protons({ X, t, a, b, c, ink, ball, word }) {
    [[1, 'Hydrogen', b, 0], [6, 'Carbon', c, 0], [79, 'Gold', a, 0]].forEach(([count, name, color], k) => {
      const x = (k - 1) * X * 0.63, small = count > 9 ? 3.4 : 6;
      range(count, i => { const angle = i * 2.4 + t * 0.2, r = small * (count === 1 ? 0 : count > 9 ? 0.92 * sqrt(i) : i ? 1.75 : 0), way = count > 9 ? angle : (i - 1) * turn / 5 + t * 0.2; ball(x + r * cos(way), -12 + r * sin(way), small, color); });
      word(`${count} ${name}`, x, 34, ink);
    });
  },
  table({ X, t, a, b, c, ink, line, disc }) {
    const wide = min(9.6, X * 2 / 19), tall = 8.2, rows = [[0, 17], [0, 1, 12, 13, 14, 15, 16, 17], [0, 1, 12, 13, 14, 15, 16, 17], range(18, i => i), range(18, i => i), range(18, i => i), range(18, i => i)], lit = floor(t * 1.1) % 18;
    rows.forEach((row, y) => row.forEach(column => {
      const x = (column - 8.5) * wide * 1.12, on = column === lit, color = column < 2 ? a : column > 11 ? c : b;
      line(box(x, (y - 4.4) * tall * 1.12, wide * 0.46, tall * 0.46), on ? ink : color, on ? 1.8 : 0.9, { shut: true, fill: color + (on ? 'ff' : '4a'), plain: !on });
    }));
    for (const y of [7.7, 8.8]) range(14, i => line(box((i - 5.5) * wide * 1.12, (y - 4.4) * tall * 1.12, wide * 0.46, tall * 0.46), b, 0.9, { shut: true, fill: b + '2a', plain: true }));
  },
  stars({ X, Y, t, a, b, c, ink, glow, dot, ball, word, person }) {
    range(30, i => dot((chance(i) * 2 - 1) * X, (chance(i + 60) * 2 - 1) * Y, 0.9, ink, 0.3 + 0.5 * abs(sin(t + i))));
    const x = -X * 0.55, beat = 1 + 0.05 * sin(t * 3);
    glow(x, 0, 6, 58 * beat, a, 'aa'); ball(x, 0, 25 * beat, a);
    ['C', 'O', 'Fe', 'Ca'].forEach((name, i) => { const u = (t * 0.16 + i / 4) % 1, u2 = x + 26 + u * (X * 1.2 - 34), y = (i - 1.5) * 21 * sin(u * PI); ball(u2, y, 9, [b, c, a, ink][i]); word(name, u2, y, '#10131c', 'center', 17); });
    person(X * 0.74, 0, 1.8, 0, ink);
  },
  isotopes(pen) {
    const { X, t, a, b, c, ink, ball, dot, word, line } = pen;
    [[6, 'carbon-12', -1], [8, 'carbon-14', 1]].forEach(([neutrons, name, side]) => {
      const x = side * X * 0.46, u = side > 0 ? t % 5 : 0, shake = u > 2.4 && u < 3 ? 1.6 * sin(t * 60) : 0;
      range(6 + neutrons, i => { const angle = i * 2.4 + 0.5, r = 6.4 * sqrt(i + 0.3); ball(x + r * cos(angle) + shake, -11 + r * sin(angle), 6.6, i % 2 && i < 12 ? a : b); });
      if (u > 3) { const far = (u - 3) * 70; dot(x + 20 + far, -11 - far * 0.42, 3.4, c, 1 - (u - 3) / 2.2); }
      word(name, x, 36, ink);
    });
  },

  // Bonds
  share(pen) {
    const { X, t, b } = pen;
    if (X < 120) { water(pen, 0, -8, 2, sin(t * 0.8) * 0.15); return; }
    const u = ease((t % 7 - 0.6) / 2), gap = (1 - u) * 50, y = -14, places = [[-30 - gap, 9 + gap * 0.3], [30 + gap, 9 + gap * 0.3]];
    shell(pen, 0, y, 24, 6, 0.3, pen.c);
    pen.ball(0, y, 12, pen.a); pen.word('O', 0, y, '#10131c');
    places.forEach(([x, v], i) => { pen.line(oval(x, v, 14), pen.dim, 1.6, { plain: true }); pen.ball(x, v, 8, b); pen.word('H', x, v, '#10131c', 'center', 18); const angle = t * 2 * (1 - u) + (i ? PI * 1.18 : -PI * 0.18); pen.dot(x + 14 * cos(angle), v + 14 * sin(angle), 3.6, b); });
  },
  salt({ X, t, a, b, ink, ball, word, dot, line }) {
    const u = t % 8, x = X * 0.34, give = ease((u - 0.6) / 1.2), near = ease((u - 2) / 0.8), spread = ease((u - 3.2) / 1.4);
    if (spread < 1) {
      const left = -x + near * (x - 13), right = x - near * (x - 13);
      ball(left, 0, 11 + 2 * (1 - give), a); word('Na', left, 0, '#10131c', 'center', 20); ball(right, 0, 16, b); word('Cl', right, 0, '#10131c', 'center', 20);
      if (give < 1) dot(left + 20 + give * (2 * x - 56), -24 * sin(give * PI), 3.6, ink);
      else { word('+', left, -26, a); word('−', right, -26, b); }
    }
    if (spread) range(27, i => { const c = i % 9 - 4, r = floor(i / 9) - 1, odd = (c + r + 8) % 2, show = ease(spread * 5 - max(abs(c), abs(r))); if (show) ball(c * 25, r * 25, (odd ? 9 : 14) * show, odd ? a : b); });
  },
  metal({ X, t, a, b, ball, dot, pointer, ink }) {
    for (let row = -1; row <= 1; row++) for (let i = -8; i <= 8; i++) { const x = i * 27 + (row % 2) * 13; if (abs(x) < X) ball(x + 0.8 * sin(t * 7 + i * 3 + row), row * 25 + 0.8 * cos(t * 8 + i), 9, a); }
    range(34, i => { const x = ((chance(i) * 2 * X + t * (22 + chance(i + 5) * 14)) % (2 * X)) - X; dot(x, (chance(i + 90) * 2 - 1) * 36 + 5 * sin(t * 3 + i), 2.4, b); });
  },
  ice(pen) {
    const { X, Y, t, b, ink, line } = pen, top = -8, bob = 2.4 * sin(t * 1.4);
    line([[-X * 1.1, Y], ...plot(x => top + 2 * sin(x * 0.05 + t * 1.8), -X * 1.1, X * 1.1), [X * 1.1, Y]], b, 1.8, { fill: b + '26' });
    line(box(0, -4 + bob, 50, 30), ink, 2.4, { shut: true, fill: b + '44' });
    for (const cx of [-24, 24]) range(6, i => { const angle = i * turn / 6 + PI / 6; water(pen, cx + 15 * cos(angle), -4 + bob + 15 * sin(angle), 0.32, angle); });
    range(26, i => { const side = i % 2 ? 1 : -1; water(pen, side * (62 + chance(i) * (X - 66)) + 3 * sin(t * 1.4 + i), 7 + chance(i + 40) * 40 + 2 * cos(t * 2 + i), 0.32, t * (0.4 + chance(i)) * side + i); });
  },
  carbon({ X, t, a, b, c, ink, line, ball, word }) {
    const x = X * 0.48;
    for (let layer = -1; layer <= 1; layer++) { const slide = 7 * sin(t * 0.9 + layer), at = (u, v) => [-x + slide + u * 13 + v * 5, layer * 21 - 9 + v * 5]; for (let v = -1; v <= 1; v++) { line(range(8, i => at(i - 3.5, v + (i % 2 ? 0.25 : -0.25))), b, 1.8, { plain: true }); range(8, i => ball(...at(i - 3.5, v + (i % 2 ? 0.25 : -0.25)), 2.8, b)); } for (let v = -1; v < 1; v++) range(4, i => line([at(i * 2 - 2.5, v + 0.25), at(i * 2 - 2.5, v + 0.75)], b, 1.8, { plain: true })); }
    const spin = t * 0.5, points = [[0, 0, 0], [1, 1, 1], [1, -1, -1], [-1, 1, -1], [-1, -1, 1]], spots = [...points.map(p => p.map(v => v)), [2, 2, 0], [2, 0, 2], [0, 2, 2], [-2, -2, 0], [-2, 0, -2], [0, -2, -2], [2, -2, 0], [-2, 2, 0], [0, 2, -2], [0, -2, 2], [2, 0, -2], [-2, 0, 2]], seen = spots.map(([u, v, w]) => [x + 14.5 * (u * cos(spin) + w * sin(spin)), -9 + 14 * v + 3 * (w * cos(spin) - u * sin(spin)), w * cos(spin) - u * sin(spin)]);
    spots.forEach((one, i) => spots.forEach((two, j) => { if (j > i && abs((one[0] - two[0]) ** 2 + (one[1] - two[1]) ** 2 + (one[2] - two[2]) ** 2 - 3) < 0.1) line([seen[i].slice(0, 2), seen[j].slice(0, 2)], c, 2, { plain: true }); }));
    [...seen].sort((one, two) => one[2] - two[2]).forEach(([u, v, w]) => ball(u, v, 4.4 + w * 0.5, c));
    word('pencil', -x, 41, ink); word('diamond', x, 41, ink);
  },
  chain(pen) {
    const { X, t, a, b, c, line, ball } = pen, gap = 23, place = i => [i * gap - (t * 9 % (gap * 2)), (i % 2 ? 9 : -9) + 4 * sin(i * 0.6 + t)], from = -Math.ceil(X / gap) - 1, count = -2 * from + 3, spots = range(count, i => place(i + from));
    line(spots, pen.ink, 3, { plain: true, alpha: 0.6 });
    spots.forEach(([x, y], i) => { const way = abs(i + from) % 2 ? 1 : -1; for (const side of [-7, 7]) { line([[x, y], [x + side, y + way * 20]], pen.ink, 2, { plain: true, alpha: 0.6 }); ball(x + side, y + way * 21, 5, b); } ball(x, y, 9, c); });
  },

  // Reactions
  swap(pen) {
    const { t, a, b, X, ball, line, ink } = pen, u = ease((t % 7 - 1) / 3), mix = (from, to) => from + (to - from) * u;
    // Two hydrogen pairs and an oxygen pair become two waters.
    const wide = min(1, X / 187), hydrogens = [[-118, -24, -90], [-94, -24, -54], [-118, 24, 54], [-94, 24, 90]], oxygens = [[48, -72], [80, 72]];
    const h = hydrogens.map(([x, y, v]) => [mix(x, v) * wide, mix(y, 9) - 22 * sin(u * PI) * (y < 0 ? 1 : -1)]), o = oxygens.map(([x, v]) => [mix(x, v) * wide, mix(0, -8)]);
    if (u < 0.12) { line([h[0], h[1]], ink, 4, { plain: true }); line([h[2], h[3]], ink, 4, { plain: true }); line([o[0], o[1]], ink, 4, { plain: true }); }
    if (u > 0.95) { line([h[0], o[0], h[1]], ink, 4, { plain: true }); line([h[2], o[1], h[3]], ink, 4, { plain: true }); }
    for (const [x, y] of o) ball(x, y, 14, a);
    for (const [x, y] of h) ball(x, y, 9, b);
  },
  flame({ X, Y, t, a, b, c, ink, line, glow, dot, dim }) {
    const small = X < 120, size = small ? 1.25 : 1, y = small ? 32 : 26, lick = (wide, tall, seed) => [...plot(u => 0, 0, 1, 20).map(([u]) => [-wide * sin(u * PI * 0.86 + 0.4) * (1 - u * 0.55) + 5 * u * u * sin(t * 5 + seed), y - tall * u]), ...plot(u => 0, 0, 1, 20).map(([u]) => [wide * sin((1 - u) * PI * 0.86 + 0.4) * (1 - (1 - u) * 0.55) + 5 * (1 - u) ** 2 * sin(t * 5 + seed), y - tall * (1 - u)])];
    glow(0, y - 26, 4, 78, a, '66');
    line(lick(22 * size, (66 + 4 * sin(t * 7)) * size, 0), a, 2, { shut: true, fill: a + '99' });
    line(lick(14 * size, (42 + 3 * sin(t * 9)) * size, 1), '#ffe27a', 1.4, { shut: true, fill: '#ffe27acc', plain: true });
    line(lick(7 * size, 19 * size, 2), b, 1.4, { shut: true, fill: b + 'aa', plain: true });
    line([[0, y + 2], [0, Y]], ink, 3.4);
    if (!small) { range(10, i => { const u = (t * 0.3 + i / 10) % 1, side = i % 2 ? 1 : -1; for (const v of [-4, 4]) dot(side * (X * 0.95 * (1 - u) + 22) + v, 22 - 34 * u * chance(i), 3.6, b, min(1, (1 - u) * 5)); }); range(8, i => { const u = (t * 0.4 + i / 8) % 1; dot((chance(i) - 0.5) * 60 * u, y - 60 - u * 40, 2, '#ffe27a', 1 - u); }); }
  },
  hill({ X, Y, t, a, b, c, ink, dim, line, ball, word }) {
    const high = 62, low = 28, shape = tall => x => 12 + 11 * Math.tanh(x / 40) - tall * exp(-((x / (X * 0.26)) ** 2)), u = t % 6, over = u > 3, rule = over ? shape(low) : shape(high), go = over ? ease((u - 3) / 2.4) : 0.29 * sin(min(1, u / 2.6) * PI), x = -X * 0.72 + go * X * 1.44;
    line([[-X, Y], ...plot(shape(high), -X, X), [X, Y]], over ? dim : a, 2.6, { fill: a + '18', alpha: over ? 0.55 : 1 });
    line(plot(shape(low), -X * 0.62, X * 0.62), b, 2.6, over ? {} : { dash: [3, 6] });
    ball(x, rule(x) - 10, 9, c);
    word('catalyst', 0, 10, b);
  },
  scale({ X, t, a, b, c, ink, line, word, dot }) {
    const colors = ['#ff4d4d', '#ff6a3d', '#ff8a3a', '#ffa93a', '#ffc93f', '#f3df55', '#c9e35c', '#7fd36b', '#53c79a', '#42b7c4', '#4a9be0', '#5a7fe6', '#6d68e0', '#7d55d2', '#8a45c0'], wide = X * 1.84 / 15, at = i => (i - 7) * wide;
    colors.forEach((color, i) => line(box(at(i), 5, wide * 0.43, 11), color, 1.2, { shut: true, fill: color, plain: true }));
    for (const [i, name, up] of [[2, 'lemon', 1], [7, 'water', 1], [10, 'soap', 1], [0, '0', 0], [7, '7', 0], [14, '14', 0]]) { word(name, at(i), up ? -30 : 31, ink); if (up) line([[at(i), -20], [at(i), -11]], ink, 2); }
    const u = at(7 + 7 * sin(t * 0.6)); line([[u, -8], [u, 18]], '#ffffff', 3);
  },
  rust({ X, t, a, b, c, ink, dim, line, dot, ball }) {
    const u = ease((t % 9) / 6);
    line(box(0, 16, X * 0.62, 17), dim, 2.6, { shut: true, fill: '#8e9bb0' });
    range(90, i => { const x = (chance(i) * 2 - 1) * X * 0.59, y = 2 + chance(i + 300) * 28, show = ease(u * 3 - chance(i + 7) * 1.6 - (y - 2) / 30); if (show) { line(oval(x, y, show * (5 + chance(i + 2) * 6), show * (3 + chance(i + 3) * 3), 0, turn, 12), a, 0.6, { shut: true, fill: ['#b5532a', '#d97a3a', '#8f3d20'][i % 3], plain: true }); } });
    range(5, i => { const x = (i - 2) * X * 0.27, down = (t * 0.45 + i * 0.37) % 1, y = -52 + down * 46; line([[x, y - 8], [x + 4.6, y], [x + 3, y + 4], [x, y + 5.6], [x - 3, y + 4], [x - 4.6, y]], b, 1.8, { shut: true, fill: b + '66' }); });
    range(6, i => { const x = (chance(i + 20) * 2 - 1) * X * 0.9 + 9 * sin(t + i), y = -22 - 18 * chance(i + 44) + 5 * cos(t * 1.3 + i); for (const v of [-4, 4]) ball(x + v, y, 4.6, c); });
  },
  fertilizer({ X, t, a, b, c, ink, ball, line, pointer, dot }) {
    const ground = 34;
    line([[-X, ground], [X, ground]], a, 3);
    range(4, i => { const u = (t * 0.2 + i / 4) % 1, x = -X * 0.92 + u * X * 0.66, y = -26 + 9 * sin(i * 2 + t); for (const v of [-6, 6]) ball(x + v, y, 7, b); });
    line(box(-X * 0.12, 6, 19, 28), ink, 2.4, { shut: true, fill: '#1d2a22' }); line([[-X * 0.12 - 8, -22], [-X * 0.12 - 8, -36], [-X * 0.12 + 4, -36], [-X * 0.12 + 4, -22]], ink, 2.2);
    range(3, i => { const u = (t * 0.3 + i / 3) % 1, x = -X * 0.12 + 22 + u * 34, y = 6 + u * 20; ball(x, y, 5, b); for (const angle of [0.3, 2.4, 4.5]) ball(x + 7 * cos(angle), y + 7 * sin(angle), 2.6, ink); });
    range(6, i => {
      const x = X * (0.34 + i * 0.115), tall = (34 + chance(i) * 16) * ease((t % 8 - i * 0.3) / 3), sway = 2.4 * sin(t * 1.6 + i);
      if (tall < 1) return;
      line([[x, ground], [x + sway * 0.4, ground - tall / 2], [x + sway, ground - tall]], c, 2.4);
      range(4, k => { const y = ground - tall + k * 5; for (const side of [-1, 1]) line(oval(x + sway * (1 - k * 0.12) + side * 3, y, 2.6, 3.8, 0, turn, 14), a, 1, { shut: true, fill: a, plain: true }); });
    });
  },
};

export const talks = [
  {
    id: 'atoms', name: 'Atoms', emblem: 'shells', back: 'radial-gradient(130% 110% at 50% 30%,#1f4f86,#08162a 75%)',
    colors: { a: '#ffc45e', b: '#74d3ff', c: '#ff8f8f', ink: '#ffffff', dim: '#4f7bb0', bg: '#0a1a30', panel: '#15325a' },
    slides: [
      ['shells', 'Everything you can touch is made of atoms: a tiny, heavy nucleus with electrons around it.'],
      ['empty', 'If the nucleus were a pea, its electrons would be hundreds of meters away. The rest is empty.'],
      ['protons', 'Count an atom’s protons and you know its element. One is hydrogen, six is carbon and 79 is gold.'],
      ['table', 'The periodic table lines elements up by that number. Those in the same column tend to act alike.'],
      ['stars', 'Hydrogen dates from the Big Bang. The carbon, oxygen and iron in you were made by stars.'],
      ['isotopes', 'Add neutrons and an atom is the same element, only heavier. Some fall apart, which dates old bones.'],
    ],
  },
  {
    id: 'bonds', name: 'Bonds', emblem: 'share', back: 'radial-gradient(130% 110% at 50% 30%,#7c3a1d,#210d07 75%)',
    colors: { a: '#ff7d6b', b: '#9fdcff', c: '#ffd27a', ink: '#ffffff', dim: '#a9694c', bg: '#260f08', panel: '#4b2212' },
    slides: [
      ['share', 'Atoms can join by sharing electrons. Two hydrogens and an oxygen make water.'],
      ['salt', 'Or one gives an electron away. Sodium hands one to chlorine, the two attract, and you get table salt.'],
      ['metal', 'In metals, some electrons belong to no one atom. They drift freely, so metals carry electricity.'],
      ['ice', 'Water molecules cling to each other. As ice, they hold each other farther apart, so it floats.'],
      ['carbon', 'Arrangement matters. The same carbon atoms make soft pencil lead and hard diamond.'],
      ['chain', 'Carbon can make four bonds, so it builds long chains: sugar, wood, plastic and much of you.'],
    ],
  },
  {
    id: 'reactions', name: 'Reactions', emblem: 'flame', back: 'radial-gradient(130% 110% at 50% 30%,#14614a,#061a15 75%)',
    colors: { a: '#ff9b4f', b: '#7cc8ff', c: '#9be37a', ink: '#ffffff', dim: '#4c9079', bg: '#081f19', panel: '#103d31' },
    slides: [
      ['swap', 'A reaction breaks bonds and makes new ones. The atoms only change partners. None are lost.'],
      ['flame', 'Burning joins a fuel with oxygen. The new bonds release more energy than breaking the old ones took.'],
      ['hill', 'Most reactions need a push to get going. A catalyst lowers the hill, and isn’t used up.'],
      ['scale', 'The pH scale runs from acid to base. Each step means ten times more, or less, acid.'],
      ['rust', 'Not all reactions are fast. Iron, water and oxygen slowly turn into rust.'],
      ['fertilizer', 'Chemists learned to make fertilizer from nitrogen in the air. It now helps feed about half of us.'],
    ],
  },
];
