// The Numbers & Codes card's talks, and a moving picture for each slide.
import { PI, abs, box, chance, cos, ease, floor, max, min, oval, plot, range, sin, turn } from './tools.js';

/** The real SHA-256 fingerprints of "hello" and "hellp". */
const prints = ['2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824', 'fdd7585e08c4e2afd71dcabdb4636c89d557a3f42db9e2040c8bbd1708aa4ce7'];
const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ', prime = n => { for (let i = 2; i * i <= n; i++) if (n % i === 0) return false; return n > 1; };
/** A square with something written in it. */
const tile = ({ line, word }, text, x, y, wide, color, { tall = wide, strong = false, size } = {}) => { line(box(x, y, wide, tall), color, 2, { shut: true, fill: color + (strong ? '88' : '26'), plain: !strong }); if (text !== '') word(text, x, y + 0.5, '#ffffff', 'center', size); };
const padlock = ({ line, dot, bg }, x, y, size, color, open = 0) => {
  const at = points => points.map(([u, v]) => [x + u * size, y + v * size]);
  line(at([[-9, -3 - open * 7], [-9, -10 - open * 7], ...oval(0, -10 - open * 7, 9, 9, PI, turn, 14), [9, open ? -9 - open * 5 : -3]]), color, 3.4);
  line(at(box(0, 7, 14, 10)), color, 2.6, { shut: true, fill: color + '66' }); dot(x, y + 5 * size, 2.6 * size, bg); line(at([[0, 6], [0, 11]]), bg, 2.4, { plain: true });
};
const key = ({ line, q }, x, y, size, color, angle = 0) => {
  q.save(); q.translate(x, y); q.rotate(angle); q.scale(size, size);
  line(oval(-12, 0, 7), color, 3); line([[-5, 0], [17, 0]], color, 3); line([[11, 0], [11, 6]], color, 3); line([[17, 0], [17, 7]], color, 3);
  q.restore();
};

export const pictures = {
  // Prime Numbers
  sieve(pen) {
    const { X, t, a, b, c, dim, word, line } = pen, small = X < 120, across = small ? 3 : 10, count = small ? 9 : 30, wide = small ? 41 : X * 1.86 / across, tall = small ? 41 : 32, u = small ? 20 : t % 12, turns = [2, 3, 5];
    range(count, i => {
      const n = i + 1, x = (i % across - (across - 1) / 2) * wide, y = (floor(i / across) - (count / across - 1) / 2) * tall, by = turns.findIndex(p => n % p === 0 && n > p), out = n === 1 ? u > 0.4 : by >= 0 && u > 1.2 + by * 2.6 + n / 30 * 1.6;
      line(box(x, y, wide * 0.43, tall * 0.42), out ? dim : a, out ? 1.2 : 2.2, { shut: true, fill: out ? dim + '18' : a + '55', plain: out });
      word(n, x, y + 0.5, out ? dim : '#ffffff', 'center', small ? 12 : 22);
    });
  },
  factors(pen) {
    const { t, X, a, b, line, ball, word, ink, bg } = pen, u = t % 7, nodes = [[60, 0, -40, 0], [6, -52, -4, 0.8], [10, 52, -4, 0.8], [2, -80, 33, 2], [3, -26, 33, 2], [2, 26, 33, 2], [5, 80, 33, 2]], parent = [0, 0, 0, 1, 1, 2, 2];
    nodes.forEach(([, x, y, from], i) => { if (i && u > from) { const go = ease((u - from) / 0.6), p = nodes[parent[i]]; line([[p[1], p[2]], [p[1] + (x - p[1]) * go, p[2] + (y - p[2]) * go]], ink, 2.4); } });
    nodes.forEach(([n, x, y, from], i) => { const show = i ? ease((u - from - 0.4) / 0.4) : 1; if (show) { ball(x, y, 15 * show, i > 2 ? a : b); if (show > 0.7) word(n, x, y + 0.5, bg); } });
  },
  endless(pen) {
    const { X, t, a, b, c, ink, word } = pen, u = t % 8, list = [2, 3, 5, 7];
    list.forEach((n, i) => { tile(pen, n, (i - 1.5) * 44, -32, 14, a, { strong: true }); if (i) word('×', (i - 2) * 44, -32, ink); });
    if (u > 1.2) word('+ 1  =  211', 0, 2, ink, 'center', 30);
    if (u > 3) { word('no 2, 3, 5 or 7 goes into it', 0, 32, b); }
  },
  thinning({ X, t, a, b, dim, line, word }) {
    const start = 2 + floor((t % 14) / 14 * 900), span = 90, low = 24;
    line([[-X * 0.95, low], [X * 0.95, low]], dim, 2);
    let found = 0;
    range(span, i => { if (prime(start + i)) { found++; const x = -X * 0.93 + i / (span - 1) * X * 1.86; line([[x, low], [x, -16]], a, 2.6); } });
    word(`${start} to ${start + span - 1}`, -X * 0.93, 39, b, 'left'); word(`${found} primes`, X * 0.93, 39, a, 'right');
  },
  goldbach(pen) {
    const { t, X, a, b, c, ink, word } = pen, n = 10 + 2 * (floor(t * 0.7) % 45), first = range(n, i => i).filter(i => prime(i) && prime(n - i) && i <= n / 2), one = first[floor(first.length / 2)], pop = 1 - 0.25 * Math.exp(-(t * 0.7 % 1) * 8);
    tile(pen, n, -X * 0.56, 0, 27 * pop, b, { strong: true, size: 38 }); word('=', -X * 0.28, 0, ink, 'center', 38);
    tile(pen, one, X * 0.03, 0, 27 * pop, a, { strong: true, size: 38 }); word('+', X * 0.31, 0, ink, 'center', 38); tile(pen, n - one, X * 0.6, 0, 27 * pop, a, { strong: true, size: 38 });
  },
  cicadas({ X, t, a, b, c, dim, line, dot, word, q, ink }) {
    const year = t * 26 % 260, at = v => -X * 0.72 + v / 235 * X * 1.6;
    [[13, a, -20], [17, b, 16]].forEach(([every, color, y]) => { line([[at(0), y], [at(235), y]], dim, 1.8, { plain: true }); word(every, -X * 0.88, y, color); for (let v = 0; v <= 235; v += every) if (v <= year) { const old = year - v, tall = 5 + 11 * Math.exp(-old * 0.16); line([[at(v), y], [at(v), y - tall]], color, 2.6); dot(at(v), y - tall, 2.4, color); } });
    if (year > 221) { line(oval(at(221), -2, 13, 33), ink, 2.4); word('221', at(221) - 18, 40, ink); }
    dot(at(min(year, 235)), -2, 2.4, ink);
  },
  largest({ X, Y, t, a, b, word, glow, q }) {
    // The digits going by are made up.
    for (let row = 0; row < 7; row++) { const y = Y * 0.95 - ((t * 11 + row * 17) % 119), step = floor((t * 11 + row * 17) / 119); q.save(); q.globalAlpha *= 0.4; range(26, i => word(floor(chance(i + row * 31 + step * 97) * 10), (i - 12.5) * X * 0.078, y, b, 'center', 17)); q.restore(); }
    glow(0, 0, 0, 96, '#0b1024', 'ee');
    word('2', -70, 5, '#ffffff', 'center', 64); word('136,279,841', -54, -13, a, 'left', 24); word('− 1', 58, 8, '#ffffff', 'left', 38);
  },

  // Infinity
  counting({ q, X, t, a, b, c, ink, word, line, dot }) {
    if (X < 120) { const at = angle => { const d = 1 + sin(angle) ** 2; return [78 * cos(angle) / d, 78 * sin(angle) * cos(angle) / d * 1.25]; }; line(range(81, i => at(i / 80 * turn)), a, 6, { shut: true }); dot(...at(t * 1.4), 7, ink); return; }
    const far = t * 0.9, whole = floor(far);
    for (let i = 7; i >= 0; i--) { const deep = i + 1 - (far - whole), size = 1.9 / (0.55 + deep * 0.62), x = X * 0.62 - X * 1.05 * size * 0.62, y = -30 + 24 * size; const n = whole + 8 - (7 - i); if (size > 0.5) { q.save(); q.globalAlpha *= min(1, (size - 0.5) * 6); line([[x - 30 * size, y + 19 * size], [x + 30 * size, y + 19 * size]], b, 2, { alpha: min(1, size), plain: true }); word(n, x, y, [a, ink, c][n % 3], 'center', 42 * size); q.restore(); } }
    word('…', X * 0.86, -34, ink, 'center', 38);
  },
  hotel(pen) {
    const { X, t, a, b, c, ink, dim, line, word, person, pointer } = pen, gap = 50, u = t % 6, go = ease((u - 1.2) / 1.6), left = -X * 0.62;
    for (let i = 0; i < 7; i++) { const x = left + i * gap; line(box(x, 2, 21, 25), dim, 2.2, { shut: true, fill: pen.panel, plain: true }); word(i + 1, x, 39, dim); }
    for (let i = 0; i < 7; i++) { const x = left + i * gap; person(x + go * gap, 4, 1.15, 0, i % 2 ? b : c); }
    const come = ease((u - 2.6) / 1.6); person(-X * 1.1 + come * (left + X * 1.1), 4, 1.15, 0, a);
    word('Full', left - 21, -36, a, 'left');
  },
  match(pen) {
    const { X, t, a, b, dim, line } = pen, gap = 44, slide = t * 16 % gap, first = floor(t * 16 / gap);
    range(11, i => { const x = (i - 5) * gap - slide, n = i + first + 1; line([[x, -14], [x, 14]], pen.ink, 2); tile(pen, n, x, -30, 17, a, { tall: 14 }); tile(pen, n * 2, x, 30, 17, b, { tall: 14 }); });
  },
  halves({ X, Y, t, a, b, c, ink, line, word }) {
    let [x, y, wide, tall] = [-78, -47, 156, 94]; const u = t % 9;
    line(box(0, 0, 78, 47), ink, 2.6, { shut: true });
    range(9, i => { const across = i % 2 === 0, w = across ? wide / 2 : wide, h = across ? tall : tall / 2, show = ease((u - 0.4 - i * 0.7) / 0.5), color = [a, b, c][i % 3]; if (show) { line([[x, y], [x + w, y], [x + w, y + h], [x, y + h]], color, 1.6, { shut: true, fill: color + '77', alpha: show, plain: true }); if (i < 4) { const text = ['1/2', '1/4', '1/8', '1/16'][i]; if (show > 0.6) word(text, x + w / 2, y + h / 2, ink, 'center', i > 2 ? 19 : 24); } } if (across) { x += w; wide -= w; } else { y += h; tall -= h; } });
  },
  diagonal({ X, Y, t, a, b, c, ink, dim, line, word, pointer }) {
    const rows = 4, wide = 21, tall = 19, left = -X * 0.52, top = -39, at = floor(t * 1.2) % 9;
    const digit = (r, i) => floor(chance(r * 13 + i * 7 + 3) * 10);
    for (let r = 0; r < rows; r++) { word('0.', left - 22, top + r * tall, dim); for (let i = 0; i < 9; i++) { const on = i === r && r <= at; if (on) line(oval(left + i * wide, top + r * tall, 9.5), a, 2.2); word(digit(r, i), left + i * wide, top + r * tall, on ? a : dim); } }
    const y = top + rows * tall + 2; word('0.', left - 22, y, ink);
    for (let i = 0; i < rows; i++) if (i <= at) word((digit(i, i) + 1) % 10, left + i * wide, y, b, 'center', 26); if (at >= rows) word('…  not listed', left + rows * wide - 6, y, b, 'left');
  },
  koch({ X, t, a, b, line }) {
    const corner = i => [50 * sin(i * turn / 3), -50 * cos(i * turn / 3)], u = t % 10, level = min(4, floor(u / 1.8)), grown = level > 3 ? 1 : ease((u % 1.8) / 0.8);
    let points = [corner(0), corner(1), corner(2), corner(0)];
    for (let k = 0; k < level; k++) points = points.flatMap(([x, y], i) => { if (i === points.length - 1) return [[x, y]]; const [v, w] = points[i + 1], dx = (v - x) / 3, dy = (w - y) / 3, high = k === level - 1 ? grown : 1; return [[x, y], [x + dx, y + dy], [x + dx * 1.5 + dy * 0.866 * high, y + dy * 1.5 - dx * 0.866 * high], [x + dx * 2, y + dy * 2]]; });
    line(points, a, level > 2 ? 1.6 : 2.4, { shut: true, fill: b + '44' });
  },

  // Secret Codes
  shift(pen) {
    const { X, t, a, b, ink, pointer } = pen, text = 'HELLO', gap = 48, u = t % 7;
    [...text].forEach((letter, i) => { const x = (i - 2) * gap, go = ease((u - 0.8 - i * 0.7) / 0.6), code = alphabet.indexOf(letter); tile(pen, letter, x, -29, 17, b, { size: 28 }); if (go) { pointer([x, -8], [x, -8 + 17 * go], ink); tile(pen, alphabet[(code + min(3, floor(go * 3.99))) % 26], x, 30, 17, a, { strong: go === 1, size: 28 }); } });
  },
  counts({ X, t, a, b, dim, line, word }) {
    // How often each letter turns up in ordinary English, in percent.
    const often = [8.2, 1.5, 2.8, 4.3, 12.7, 2.2, 2, 6.1, 7, 0.15, 0.8, 4, 2.4, 6.7, 7.5, 1.9, 0.1, 6, 6.3, 9.1, 2.8, 1, 2.4, 0.15, 2, 0.07], wide = X * 1.88 / 26, low = 25;
    often.forEach((value, i) => { const x = (i - 12.5) * wide, tall = value * 5.3 * ease((t % 9) / 1.6 - i * 0.03), top = i === 4; line([[x - wide * 0.34, low], [x - wide * 0.34, low - tall], [x + wide * 0.34, low - tall], [x + wide * 0.34, low]], top ? a : b, 1.4, { shut: true, fill: (top ? a : b) + '77', plain: !top }); word(alphabet[i], x, low + 13, top ? a : dim, 'center', 17); });
  },
  wheels({ X, t, a, b, c, ink, dim, line, word, dot, q, panel }) {
    const steps = [t * 1.4, t * 1.4 / 6, t * 1.4 / 36];
    range(3, i => {
      const x = (1 - i) * 60, step = floor(steps[i]) + ease((steps[i] % 1) * 2.4), at = floor(step), part = step - at;
      line(box(x, 0, 22, 45), [a, b, c][i], 2.6, { shut: true, fill: panel });
      q.save(); q.beginPath(); q.rect(x - 22, -44, 44, 88); q.clip();
      for (let k = -2; k <= 3; k++) { const y = (k - part) * 27; word(alphabet[(at + k + 26 * 40 + i * 7) % 26], x, y, abs(y) < 9 ? '#ffffff' : dim, 'center', (34 - abs(y) * 0.2) * (X < 120 ? 0.36 : 1)); }
      q.restore();
      line([[x - 22, -14], [x + 22, -14]], ink, 1.4, { plain: true }); line([[x - 22, 14], [x + 22, 14]], ink, 1.4, { plain: true });
    });
    if (X > 120) for (const side of [-1, 1]) { line(plot(u => 5 * sin(u * 0.13), side * 90, side * X, 30), side < 0 ? a : b, 2.4); const u = (t * 0.7) % 1; dot(side < 0 ? -X + u * (X - 90) : 90 + u * (X - 90), 5 * sin((side < 0 ? -X + u * (X - 90) : 90 + u * (X - 90)) * 0.13), 3.6, ink); }
  },
  pad(pen) {
    const { X, t, a, b, c, ink, word } = pen, text = 'MEETATNOON', gap = X * 1.84 / 10, round = floor(t / 6), u = t % 6;
    [...text].forEach((letter, i) => { const x = (i - 4.5) * gap, by = floor(chance(i + round * 31 + 5) * 26), out = u > 1 + i * 0.25; tile(pen, letter, x, -34, gap * 0.4, b, { tall: 12 }); tile(pen, alphabet[by], x, -2, gap * 0.4, c, { tall: 12 }); tile(pen, out ? alphabet[(alphabet.indexOf(letter) + by) % 26] : '', x, 30, gap * 0.4, a, { tall: 12, strong: out }); });
  },
  bits(pen) {
    const { X, t, a, b, ink, word } = pen, text = 'HI', bits = [...text].map(letter => letter.charCodeAt(0).toString(2).padStart(8, '0')).join(''), wide = X * 1.86 / 16, u = t % 7;
    [...text].forEach((letter, i) => word(letter, (i - 0.5) * X * 0.93, -38, ink, 'center', 34));
    [...bits].forEach((bit, i) => { const x = (i - 7.5) * wide, mixed = u > 1.6 + i * 0.12, busy = u > 1.4 && u < 1.6 + i * 0.12, other = chance(i + 71) > 0.5 ? 1 - bit : +bit; tile(pen, bit, x, -10, wide * 0.42, b, { tall: 11 }); tile(pen, busy ? floor(chance(i + floor(t * 12)) * 2) : mixed ? other : '', x, 28, wide * 0.42, a, { tall: 11, strong: mixed }); });
  },
  guess(pen) {
    const { X, t, a, b, c, dim, ink, word } = pen, spin = floor(t * 14);
    range(4, r => range(16, i => word('0123456789ABCDEF'[floor(chance(i * 3 + r * 57 + spin * (i > 3 || r ? 1 : 0)) * 16)], (i - 7.5) * X * 0.085 + (floor(i / 4) - 1.5) * 6 - X * 0.2, -36 + r * 22, r % 2 ? b : a)));
    padlock(pen, X * 0.77, -4 + sin(t * 30) * (t * 14 % 6 < 1 ? 1.5 : 0), 1.5, c);
  },

  // Public Keys
  open(pen) {
    const { X, t, a, b, c, ink, line, person } = pen;
    if (X < 120) { padlock(pen, 0, 2, 2.6, a); return; }
    const u = t % 9, out = ease((u - 0.5) / 1.8), shut = u > 3.2, back = ease((u - 4) / 1.8), done = u > 6.3, x = -X * 0.58 + (out - back) * X * 1.16;
    person(-X * 0.83, 8, 1.6, 0, b); person(X * 0.83, 8, 1.6, 0, c);
    if (shut) { line(box(x, 16, 26, 17), ink, 2.4, { shut: true, fill: pen.panel }); padlock(pen, x, 8, 0.8, a, done ? 1 : 0); if (done) line([[x - 26, -1], [x - 18, -18], [x + 34, -18], [x + 26, -1]], ink, 2.2, { shut: true, fill: pen.panel, alpha: 0.6 }); } else padlock(pen, x, 6, 1.1, a, 1);
    key(pen, -X * 0.56, -34, 1.1, b, done ? 0.7 + 0.2 * sin(t * 6) : 0);
  },
  oneway(pen) {
    const { X, t, a, b, c, ink, word, pointer } = pen, u = t % 9, tries = [3, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53], at = tries[min(13, floor(max(0, u - 1.4) * 2))];
    word('61 × 53', -X * 0.62, -26, a, 'center', 30); pointer([-X * 0.24, -26], [X * 0.2, -26], ink); word('3233', X * 0.58, -26, b, 'center', 30);
    word('3233', X * 0.58, 22, b, 'center', 30); pointer([X * 0.24, 22], [X * 0.2 - ease(u / 8) * X * 0.44, 22], c);
    word(at === 53 ? '53 × 61' : `÷ ${at}?`, -X * 0.62, 22, at === 53 ? a : c, 'center', 30);
  },
  secret(pen) {
    const { X, t, a, b, c, dim, line, dot, word } = pen, u = min(1, (t % 8) / 5), at = year => -X * 0.76 + (year - 1970) / 30 * X * 1.56, now = 1970 + u * 30;
    line([[at(1970), 0], [at(2000), 0]], dim, 3); line([[at(1970), 0], [at(now), 0]], pen.ink, 3);
    for (const [year, text, color, up] of [[1973, 'secret', c, -1], [1977, 'public', a, 1], [1997, 'known', b, -1]]) { const show = ease((now - year) * 1.4); if (!show) continue; const align = year > 1990 ? 'right' : 'left', x = at(year) + (year > 1990 ? 8 : -8); dot(at(year), 0, 6 * show, color); line([[at(year), up * 9], [at(year), up * 15]], color, 2); word(year, x, up * 38, color, align, 28); word(text, x + (year > 1990 ? -58 : 58), up * 37.5, '#ffffff', align); }
  },
  sign(pen) {
    const { X, t, a, b, c, ink, line, word } = pen, u = t % 7, go = min(1, u / 2.4);
    line(box(-X * 0.3, 0, 52, 46), ink, 2.4, { shut: true, fill: pen.panel });
    range(4, i => line([[-X * 0.3 - 40, -32 + i * 12], [-X * 0.3 + (i === 3 ? 4 : 40), -32 + i * 12]], pen.dim, 2.6, { plain: true }));
    line(plot(v => 25 + 9 * sin(v * 0.33) * cos(v * 0.09), -X * 0.3 - 38, -X * 0.3 - 38 + 76 * go, 60), a, 2.6);
    key(pen, X * 0.24, -26, 1.2, a, 0.1 * sin(t * 2));
    if (u > 3) { const show = ease((u - 3) / 0.5); line(oval(X * 0.6, 8, 24 * show), c, 3, { fill: c + '33' }); line([[X * 0.6 - 11, 9], [X * 0.6 - 3, 17], [X * 0.6 + 12, -1]].map(([x, y]) => [X * 0.6 + (x - X * 0.6) * show, 8 + (y - 8) * show]), c, 4); }
  },
  print(pen) {
    const { X, t, a, b, c, ink, line, word } = pen, other = t % 6 > 3, wide = 8.6;
    ['hello', 'hellp'].forEach((text, k) => {
      const x = (k ? 1 : -1) * X * 0.48;
      word(text.slice(0, 4), x + 6, -38, ink, 'right', 30); word(text[4], x + 7, -38, k ? c : ink, 'left', 30);
      [...prints[k]].forEach((digit, i) => { const v = parseInt(digit, 16), changed = k && prints[0][i] !== digit; line(box(x + (i % 16 - 7.5) * wide, -13 + floor(i / 16) * 14, wide * 0.42, 6), k ? c : b, 0.8, { shut: true, fill: (k ? c : b) + floor(30 + v / 15 * 225).toString(16).padStart(2, '0'), plain: true, alpha: changed ? 0.8 + 0.2 * sin(t * 4 + i) : 1 }); });
    });
  },
  mixing({ X, t, a, b, c, ink, dim, line, blob, dot, person, word }) {
    // Mixing paint: each side adds its own color to a shared one.
    const u = t % 9, side = [[-1, b], [1, c]];
    const cup = (x, y, colors, size = 1) => { line([[x - 15 * size, y - 15 * size], [x - 11 * size, y + 15 * size], [x + 11 * size, y + 15 * size], [x + 15 * size, y - 15 * size]], ink, 2.2); colors.forEach((color, i) => { const h = 24 / colors.length * size; line([[x - 13 * size, y + 14 * size - i * h], [x + 13 * size, y + 14 * size - i * h], [x + 13.4 * size, y + 14 * size - (i + 1) * h], [x - 13.4 * size, y + 14 * size - (i + 1) * h]], color, 0.6, { shut: true, fill: color, plain: true }); }); };
    const cross = ease((u - 2.4) / 2);
    for (const [way, own] of side) {
      person(way * X * 0.86, 4, 1.6, 0, own);
      if (u < 5) cup(way * X * (0.5 - cross), way * 17 * sin(cross * PI), u > 1.4 ? [a, own] : [a]);
      else cup(way * X * 0.5, 0, u > 6 ? [a, b, c] : [a, way < 0 ? c : b], 1 + 0.3 * ease((u - 6) / 0.5));
    }
    if (u > 6.6) word('the same', 0, 0, ink);
    else line([[-X * 0.3, 38], [X * 0.3, 38]], dim, 2, { dash: [3, 6] });
  },
  quantum(pen) {
    const { X, t, a, b, c, ink, line, dot, glow, q } = pen, u = t % 7, broken = u > 3;
    const x = -X * 0.5; glow(x, 0, 0, 60, b, '44');
    range(4, i => { const y = -34 + i * 15, w = 38 - i * 8; line(oval(x, y, w, 6), a, 2.4, { fill: a + '33' }); if (i) for (const side of [-1, 1]) line([[x + side * w, y], [x + side * w, y - 15]], a, 1.8, { plain: true }); });
    dot(x, 26, 6 + sin(t * 5), b); line([[x, 11], [x, 20]], a, 2.4);
    if (u > 1 && !broken) line(plot(v => 7 * sin(v * 0.24 - t * 12), x + 46, x + 46 + min(1, (u - 1) / 1.4) * X * 0.45), b, 2.6);
    padlock(pen, X * 0.24, 0, 1.35, broken ? pen.dim : a, broken ? 1 : 0);
    padlock(pen, X * 0.74, 0, 1.35, c); line(oval(X * 0.74, 0, 31 + 1.5 * sin(t * 3)), c, 2, { dash: [4, 6] });
  },
};

export const talks = [
  {
    id: 'primes', name: 'Prime Numbers', emblem: 'sieve', back: 'radial-gradient(130% 110% at 50% 30%,#2b3f8f,#0a0f26 75%)',
    colors: { a: '#ffc65c', b: '#86b8ff', c: '#ff8fb0', ink: '#ffffff', dim: '#6d80c4', bg: '#0b1024', panel: '#1a2557' },
    slides: [
      ['sieve', 'A prime divides only by one and itself. Cross out the multiples, and the primes are what’s left.'],
      ['factors', 'Every whole number above one is a prime, or primes multiplied together in just one way.'],
      ['endless', 'They never run out. Multiply any list of primes, add one, and it takes a new prime to divide it.'],
      ['thinning', 'They do thin out. One in four numbers up to 100 is prime, but only one in 13 up to a million.'],
      ['goldbach', 'Is every even number above two the sum of two primes? It always has been, but no one can prove it.'],
      ['cicadas', 'Some cicadas come up every 13 years, others every 17. Both are prime, so they meet every 221 years.'],
      ['largest', 'The largest known prime, found in 2024, has 41,024,320 digits. It would fill thousands of pages.'],
    ],
  },
  {
    id: 'infinity', name: 'Infinity', emblem: 'counting', back: 'radial-gradient(130% 110% at 50% 30%,#6a2b86,#1a0826 75%)',
    colors: { a: '#ffb37a', b: '#8fdcff', c: '#b8f08a', ink: '#ffffff', dim: '#a277bd', bg: '#1d0a2a', panel: '#3b1850' },
    slides: [
      ['counting', 'Name the biggest number you like, and I can add one. Counting never ends.'],
      ['hotel', 'A full hotel with endless rooms can still take you in. Everyone just moves up one.'],
      ['match', 'There are as many even numbers as whole numbers. Pair each with its double, and none is left over.'],
      ['halves', 'A half, a quarter, an eighth, and so on forever. Endless steps can add up to exactly one.'],
      ['diagonal', 'Some infinities are bigger. Any list of endless decimals misses one: change a digit in each line.'],
      ['koch', 'Keep adding points to this snowflake and its edge grows without end, but its area never does.'],
    ],
  },
  {
    id: 'secret', name: 'Secret Codes', emblem: 'wheels', back: 'radial-gradient(130% 110% at 50% 30%,#6b5317,#1c1405 75%)',
    colors: { a: '#ffd35e', b: '#8fd6c4', c: '#ff9a76', ink: '#ffffff', dim: '#a18a4e', bg: '#1f1606', panel: '#40310d' },
    slides: [
      ['shift', 'Julius Caesar is said to have moved each letter along by three. HELLO becomes KHOOR.'],
      ['counts', 'That’s easy to break. E is the most common letter in English, so look for the most common symbol.'],
      ['wheels', 'Germany’s Enigma had about 159 quintillion settings. Polish and British codebreakers beat it.'],
      ['pad', 'A random key as long as the message, used just once, can’t be broken. Sharing that key is the catch.'],
      ['bits', 'Computers turn words into ones and zeros, then scramble them. The same key puts them back.'],
      ['guess', 'At a trillion guesses a second, finding a 128-bit key would take far longer than the universe’s age.'],
    ],
  },
  {
    id: 'public', name: 'Public Keys', emblem: 'open', back: 'radial-gradient(130% 110% at 50% 30%,#125a6e,#05191f 75%)',
    colors: { a: '#ffcf6a', b: '#7fd0ff', c: '#8ee6a4', ink: '#ffffff', dim: '#4c8ea1', bg: '#071e25', panel: '#0f3d4a' },
    slides: [
      ['open', 'How can strangers share a secret? Hand out open padlocks. Anyone can lock one, but only you have the key.'],
      ['oneway', 'It takes one-way math. Multiplying two huge primes is quick, but splitting the answer is very hard.'],
      ['secret', 'A British government mathematician found it in secret in 1973. Three others published it in 1977.'],
      ['mixing', 'Two people can also agree on a key in the open, as if mixing paint. Listeners can’t unmix it.'],
      ['sign', 'Turn the idea around and you can sign things. Only your key could do it, and anyone can check.'],
      ['print', 'A hash is a fingerprint for data. Change one letter and it all changes. Bitcoin relies on these.'],
      ['quantum', 'A big enough quantum computer could break these keys. New ones built to resist it came in 2024.'],
    ],
  },
];
