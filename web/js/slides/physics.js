// The Physics card's talks, and a moving picture for each slide.
import { PI, abs, bounce, box, chance, cos, ease, exp, floor, hypot, max, min, oval, plot, range, sin, sqrt, turn } from './tools.js';

/** Where electrons have landed on the screen behind two slits. More are added as they are needed. */
const landed = [];

export const pictures = {
  // Special Relativity
  chase({ X, t, a, b, rocket, streaks, packet, line }) {
    streaks(22, 60);
    rocket(-X * 0.22 + sin(t * 0.7) * 6, 16);
    for (const [row, color] of [[-34, a], [-14, b]]) {
      const x = ((t * 150 + (row === -14 ? X * 1.3 : 0)) % (X * 2.6)) - X * 1.3;
      line([[x - 70, row], [x - 16, row]], color, 1.6, { alpha: 0.5, dash: [3, 6] });
      packet(x, row, 17, color);
    }
  },
  lightclock({ X, t, a, b, c, ink, line, dot }) {
    const tall = 36, speed = 80, high = far => tall - bounce(far, tall * 2)[0];
    const plates = (x, color) => { for (const y of [-tall - 5, tall + 5]) line([[x - 17, y], [x + 17, y]], color, 4); };
    const still = -X * 0.76;
    plates(still, b);
    line([[still, tall], [still, -tall]], b, 1.4, { dash: [2, 6], plain: true });
    dot(still, high(t * speed), 4.4, ink);
    // The pulse goes at one speed in both, so what it spends going sideways it loses going up.
    const run = X * 1.3, gone = (t * speed * 0.7) % run, x = -X * 0.42 + gone, up = far => high(far / 0.7 * 0.714);
    line(plot(u => up(u + X * 0.42), -X * 0.42, x, 90), c, 1.6, { dash: [3, 5], alpha: 0.9 });
    plates(x, a);
    dot(x, up(gone), 4.4, ink);
  },
  muon({ X, Y, t, a, b, c, dim, line, dot, word }) {
    line(plot(x => 26 + x * x / 6000, -X * 1.1, X * 1.1), b, 2.6, { fill: undefined });
    for (let i = 0; i < 4; i++) line(plot(x => -Y + 12 + i * 15 + x * x / 6000, -X * 1.1, X * 1.1), dim, 1.2, { plain: true, alpha: 0.6 - i * 0.13 });
    for (const side of [-1, 1]) {
      for (let i = 0; i < 6; i++) {
        const u = (t * 0.55 + chance(i + side * 20 + 40)) % 1, x = side * X * 0.5 + (chance(i * 3 + side + 60) - 0.5) * X * 0.62, reach = side < 0 ? 0.42 : 1, y = -Y + u * (Y + 25);
        if (u > reach) { if (u < reach + 0.18) line(oval(x, -Y + reach * (Y + 25), (u - reach) * 60), c, 1.8, { alpha: 1 - (u - reach) / 0.18 }); continue; }
        line([[x - 5, max(-Y, y - 24)], [x, y]], side < 0 ? c : a, 1.6, { alpha: 0.6 });
        dot(x, y, 3.2, side < 0 ? c : a);
      }
    }
    word('slow', -X * 0.5, 41, c);
    word('fast', X * 0.5, 41, a);
  },
  squash({ t, X, dim, c, rocket, streaks, line }) {
    const u = 0.5 - 0.5 * cos(t * 0.9), wide = min(1.5, X / 66);
    streaks(X > 100 ? 20 : 6, 30 + 190 * u);
    if (X > 100) {
      for (const x of [-46, 40]) line([[x * wide, 30], [x * wide, 42]], dim, 2);
      line([[-46 * wide, 36], [40 * wide, 36]], dim, 1.8, { dash: [3, 5] });
      line([[-46 * wide * (1 - 0.5 * u), 36], [40 * wide * (1 - 0.5 * u), 36]], c, 3.4);
    }
    rocket(0, X > 100 ? -6 : 0, wide * (1 - 0.5 * u));
  },
  now({ X, t, a, b, ink, dim, line, person, glow, word }) {
    const u = t % 3.4;
    for (const side of [-1, 1]) {
      const x = side * X * 0.5, moving = side > 0 ? sin(t * 9) * 1.2 : 0;
      line([[x - X * 0.42, 28], [x + X * 0.42, 28]], dim, 2);
      person(x, 10 + moving, 0.95, 0, side < 0 ? a : b);
      for (const end of [-1, 1]) {
        const when = side < 0 ? 1.1 : 1.1 - end * 0.5, lit = u < when ? 0.25 : 0.25 + 0.75 * exp(-(u - when) * 2.6), at = x + end * X * 0.33;
        if (lit > 0.3) glow(at, -8, 0, 34, '#ffffff', floor(lit * 150).toString(16).padStart(2, '0'));
        line([[at + 5, -44], [at - 6, -14], [at + 5, -16], [at - 4, 22]], ink, 2.8, { alpha: lit });
      }
    }
    word('you', -X * 0.5, 40, a);
    word('passing by', X * 0.5, 40, b);
  },
  emc({ X, t, a, ink, line, ball, dot, word }) {
    const x = -X * 0.56;
    for (let i = 0; i < 14; i++) { const angle = i * turn / 14 + t * 0.12, from = 40 + 3 * sin(t * 2 + i); line([[x + from * cos(angle), from * sin(angle)], [x + (from + 9) * cos(angle), (from + 9) * sin(angle)]], a, 2.6); }
    ball(x, 0, 32, a);
    for (let i = 0; i < 9; i++) { const u = (t * 0.35 + i / 9) % 1, angle = (chance(i) - 0.5) * 0.9; dot(x + (44 + u * X * 1.5) * cos(angle), (44 + u * X * 1.5) * sin(angle), 2.4, a, (1 - u) * 0.8); }
    word('E = mc²', X * 0.36, 0, ink, 'center', 58);
  },
  limit({ X, Y, t, a, b, c, dim, ink, line, dot, word }) {
    const left = -X * 0.8, wall = X * 0.34, low = Y * 0.6, rise = u => low - 15 * (1 / sqrt(1 - u * u) - 1), across = u => left + u * (wall - left);
    line([[left, -Y * 0.9], [left, low], [X * 0.9, low]], dim, 2, { plain: true });
    line([[wall, -Y * 0.92], [wall, low]], c, 2.2, { dash: [4, 6] });
    line(range(80, i => { const u = i / 79 * 0.989; return [across(u), rise(u)]; }).filter(([, y]) => y > -Y), b, 3);
    const u = 0.985 * (1 - exp(-(t % 5) * 1.05));
    dot(across(u), rise(u), 5.4, a);
    word('light speed', wall + 9, -Y * 0.62, c, 'left');
    word('energy', left + 9, -Y * 0.62, ink, 'left');
    word('speed', X * 0.9, low - 11, ink, 'right');
  },

  // General Relativity
  fall({ q, X, Y, t, a, b, c, ink, dim, panel, line, person, ball }) {
    for (let i = 0; i < 26; i++) {
      const x = (chance(i) * 2 - 1) * X * 1.1, v = 70 + chance(i + 50) * 90, y = Y * 1.2 - ((t * v + chance(i + 9) * 400) % (Y * 2.9));
      if (abs(x) > 44) line([[x, y], [x, y + 16 + v * 0.12]], dim, 1.6, { plain: true });
    }
    line(box(0, sin(t * 0.9) * 1.5, 39, 48), ink, 2.4, { shut: true, fill: panel });
    person(-6 + cos(t * 0.5) * 4, 2 + sin(t * 0.7) * 5, 1.25, 0.35 + sin(t * 0.4) * 0.3, a);
    const x = 22 + sin(t * 0.6) * 3, y = -22 + cos(t * 0.8) * 4;
    ball(x, y, 6, b);
    line([[x, y - 6], [x + 2, y - 11]], ink, 1.6);
    q.save(); q.translate(-24, 28 + sin(t * 0.8 + 2) * 4); q.rotate(t * 0.35); line(box(0, 0, 5, 7), c, 2, { shut: true }); q.restore();
  },
  bend({ X, t, a, b, sheet, ball, dot }) {
    const deep = 45 + sin(t * 1.1) * 4.5, place = sheet((x, z) => deep / (1 + (x * x + z * z) / 700), -14), [x, y] = place(0, 0), s = (t * 0.23 % 1) * 2 - 1;
    ball(x, y - 17, 19, a);
    const path = v => place(v * X * 0.8, 29 - 19 * exp(-((v * X * 0.8 - 12) ** 2) / 1500));
    for (let i = 12; i > 0; i--) { const [px, py] = path(s - i * 0.02); dot(px, py - 5, 3.6 * (1 - i / 14), b, 0.3); }
    const [px, py] = path(s);
    ball(px, py - 6, 6, b);
  },
  orbit({ X, t, a, b, sheet, ball, dot, line }) {
    const place = sheet((x, z) => 44 / (1 + (x * x + z * z) / 650), -14), r = min(X * 0.62, 86), angle = t * 0.8;
    const at = h => place(r * cos(h), r * 0.32 * sin(h));
    line(range(61, i => at(i / 60 * turn)), b, 1.6, { dash: [4, 6], alpha: 0.7, plain: true });
    const planet = () => { for (let i = 16; i > 0; i--) { const [x, y] = at(angle - i * 0.045); dot(x, y - 4, 3.4 * (1 - i / 18), b, 0.35); } const [x, y] = at(angle); ball(x, y - 5, 7, b); };
    const behind = sin(angle) < 0;
    if (behind) planet();
    ball(0, place(0, 0)[1] - 19, 18, a);
    if (!behind) planet();
  },
  light({ X, t, a, b, c, ink, line, dot, ball, word }) {
    const end = X * 0.86, slope = 0.16, path = x => -16 + slope * (hypot(x, 16) - 16), seen = path(end) - slope * 2 * end * 0.98;
    ball(0, 27, 24, a);
    line(plot(path, -end, end), b, 2.6);
    for (let i = 0; i < 3; i++) { const x = ((t * 0.28 + i / 3) % 1 * 2 - 1) * end; dot(x, path(x), 3.4, ink); }
    line([[end, path(end)], [-end, seen]], c, 1.8, { dash: [3, 6] });
    const star = (x, y, color, fill) => line(range(10, i => [x + (i % 2 ? 3.8 : 9) * sin(i * turn / 10), y - (i % 2 ? 3.8 : 9) * cos(i * turn / 10)]), color, 1.6, { shut: true, fill });
    star(-end, path(-end), b, b);
    star(-end, seen, c);
    ball(end, path(end), 9, b);
    word('seen here', -end + 12, seen + 25, c, 'left');
    word('really here', -end - 8, path(-end) + 21, b, 'left');
  },
  clocks({ X, Y, t, a, b, dim, ink, line, face }) {
    const ground = Y * 0.98, side = X * 0.52, x = side + sin(t * 0.4) * 4, y = -Y * 0.48;
    line(oval(0, ground + 380, 400, 400, -turn / 4 - 0.55, -turn / 4 + 0.55), dim, 2, { plain: true });
    face(-side, ground - 33, 23, b, t * 0.9);
    for (const way of [-1, 1]) {
      line([[x + way * 23, y], [x + way * 29, y]], ink, 2);
      line(box(x + way * 38, y, 9, 9), a, 2, { shut: true });
      line([[x + way * 38, y - 9], [x + way * 38, y + 9]], a, 1.4);
    }
    face(x, y, 23, a, t * 1.35);
  },
  hole({ X, Y, t, a, b, ink, line, dot, disc, glow }) {
    const band = (from, to) => {
      for (let i = 0; i < 5; i++) { const r = 46 + i * 11; line(oval(0, 0, r, r * 0.2, from, to), i < 2 ? ink : i < 4 ? a : b, 3.4 - i * 0.35, { alpha: 0.92 - i * 0.13 }); }
      for (let i = 0; i < 46; i++) { const r = 44 + chance(i) * 50, angle = (t * 9 / sqrt(r) + chance(i + 70) * turn) % turn; if (angle >= from && angle <= to) dot(r * cos(angle), r * 0.2 * sin(angle), 1.5, ink, 0.9); }
    };
    for (let i = 0; i < 40; i++) { const x = (chance(i + 3) * 2 - 1) * X * 1.1, y = (chance(i + 33) * 2 - 1) * Y * 1.1; if (hypot(x, y * 1.6) > 66) dot(x, y, chance(i) + 0.5, ink, 0.4 + 0.3 * sin(t * 2 + i)); }
    glow(0, 0, 26, 72, a, '55');
    band(PI, turn);
    for (let i = 0; i < 3; i++) line(oval(0, 0, 33 + i * 4.5), i ? a : ink, 2.4 - i * 0.5, { alpha: 0.95 - i * 0.2 });
    disc(0, 0, 28, '#05050a');
    band(0, PI);
  },
  waves({ t, a, b, sheet, line, disc }) {
    const angle = t * 2.4;
    sheet((x, z) => { const r = hypot(x, z); return 9 * cos(2 * Math.atan2(z, x) + r * 0.13 - angle * 2) * exp(-r / 170) * min(1, r / 26); }, 2, 34, b);
    for (const half of [0, PI].sort((p, r) => sin(angle + p) - sin(angle + r))) {
      const x = 15 * cos(angle + half), y = 15 * sin(angle + half) * 0.42 - 11;
      disc(x, y, 9.5, '#05050a');
      line(oval(x, y, 9.5), a, 2.2);
    }
  },

  // Quantum Mechanics
  quanta({ q, X, t, a, b, c, ink, line, packet }) {
    const x = -X * 0.72;
    for (let i = 0; i < 5; i++) for (let j = 0; j < 3; j++) {
      const u = (t * 0.2 + j / 3 + chance(i) * 0.6) % 1;
      q.save();
      q.globalAlpha *= min(1, u * 7, (1 - u) * 5); q.translate(x, -4); q.rotate((i - 2) * 0.3);
      packet(34 + u * X * 1.75, 0, 15, [a, b, c][(i + j) % 3]);
      q.restore();
    }
    line(oval(x, -6, 19, 19, turn * 0.36, turn * 1.14), ink, 2.4, { fill: a });
    line([[x - 6, 10], [x - 7, 17], [x + 7, 17], [x + 6, 10]], ink, 2.2);
    line([[x - 5, 23], [x + 5, 23]], ink, 2.4);
    line([[x - 6, -2], [x - 3, -9], [x, -3], [x + 3, -9], [x + 6, -2]], ink, 1.8);
  },
  slits({ q, X, Y, t, a, b, ink, dim, panel, line, dot }) {
    const gun = -X * 0.9, wall = -X * 0.38, wide = min(X * 0.92, 116), left = X * 0.96 - wide, tall = min(Y * 0.82, 58), u = t * 1.7 % 1;
    const count = min(1600, floor(((t + 3) % 34) ** 1.8 * 7));
    for (const [from, to] of [[-tall, -15], [-7, 7], [15, tall]]) line([[wall, from], [wall, to]], ink, 5, { plain: true });
    line(box(gun + 1, 0, 7, 6), ink, 2, { shut: true });
    dot(gun + 14 + u * (wall - gun - 14), 0, 3.2, a);
    for (const y of [-11, 11]) for (let i = 0; i < 4; i++) { const r = ((t * 0.5 + i / 4) % 1) * (left - wall + 4); line(oval(wall, y, r, r, -0.85, 0.85, 16), b, 1.4, { alpha: 0.55 * (1 - r / (left - wall + 10)), plain: true }); }
    line(box(left + wide / 2, 0, wide / 2, tall), dim, 1.6, { shut: true, plain: true, fill: panel });
    while (landed.length < count) {
      let x = 0;
      for (let tries = 0; tries < 60; tries++) { x = Math.random() * 2 - 1; if (Math.random() < cos(x * 7.9) ** 2 * exp(-x * x * 2)) break; }
      landed.push([x, Math.random() * 2 - 1]);
    }
    for (let i = 0; i < count; i++) { q.fillStyle = i % 9 ? a : ink; q.fillRect(left + wide / 2 + landed[i][0] * wide * 0.47, landed[i][1] * tall * 0.93, 1.7, 1.7); }
  },
  odds({ X, Y, t, a, b, ink, line, dot }) {
    const side = X * 0.92, low = Y * 0.5, tall = Y * 1.3, odds = x => exp(-((x / side + 0.38) ** 2) * 22) * 0.62 + exp(-((x / side - 0.36) ** 2) * 34), count = floor((t * 9 + 40) % 260), piles = {};
    line([[-side, low], ...plot(x => low - odds(x) * tall, -side, side, 90), [side, low]], b, 2.8, { fill: b + '38' });
    line([[-side, low], [side, low]], ink, 2);
    for (let i = 0; i <= count; i++) {
      let x = 0;
      for (let tries = 0; tries < 40; tries++) { x = (chance(i * 5 + tries * 1.9) * 2 - 1) * side; if (chance(i * 3 + tries * 2.7 + 0.3) < odds(x)) break; }
      const pile = Math.round(x / 5.4), high = piles[pile] = (piles[pile] || 0) + 1;
      if (i === count) dot(pile * 5.4, -Y + (low + 8 + Y) * ((t * 9) % 1), 3, a);
      else if (high < 6) dot(pile * 5.4, low + 0.4 + high * 4.6, 1.9, a);
    }
  },
  fuzzy({ X, Y, t, a, b, ink, line, word }) {
    const s = 1.05 + 0.75 * sin(t * 0.8), half = X * 0.42, low = Y * 0.38;
    [[a, 'where', 7 * exp(s * 0.62)], [b, 'how fast', 7 * exp((2.1 - s) * 0.62)]].forEach(([color, name, wide], i) => {
      const x = (i ? 1 : -1) * X * 0.5, tall = min(Y * 1.2, 420 / wide + 14);
      line([[x - half, low], ...plot(u => low - tall * exp(-((u - x) ** 2) / (2 * wide * wide)), x - half, x + half, 70), [x + half, low]], color, 2.8, { fill: color + '38' });
      line([[x - half, low], [x + half, low]], ink, 1.8);
      word(name, x, low + 15);
    });
  },
  blend({ Y, t, a, b, c, ink, dim, line, arrow, dot }) {
    const u = t % 5.2, seen = u > 3.2, up = chance(floor(t / 5.2) + 2) > 0.5, r = min(Y * 0.86, 46), x = -44, eye = x + r + 42, open = seen ? 1 : 0.06;
    line(oval(x, 0, r), dim, 2, { plain: true });
    line(oval(x, 0, r, r * 0.28), dim, 1.4, { plain: true, dash: [3, 5] });
    if (seen) arrow(x, 0, up ? r * 0.72 : -r * 0.72, up ? a : b, 5.5);
    else {
      const share = 0.5 + 0.34 * sin(t * 3);
      arrow(x, 0, r * 0.72, a, 4, share);
      arrow(x, 0, -r * 0.72, b, 4, 1 - share);
      line(oval(x, 0, r * 0.98, r * 0.98, t * 3, t * 3 + 1.5, 20), ink, 2);
    }
    const lid = way => plot(v => way * 13 * open * (1 - ((v - eye) / 21) ** 2), eye - 21, eye + 21, 24);
    line([...lid(-1), ...lid(1).reverse()], ink, 2.6, { shut: true, fill: '#ffffff' });
    if (seen) { dot(eye, 0, 7, c); dot(eye, 0, 3, '#0a0a12'); } else for (const lash of [-11, 0, 11]) line([[eye + lash, 3], [eye + lash * 1.25, 9]], ink, 2.2);
  },
  pair({ X, t, a, b, c, ink, panel, line, arrow }) {
    const u = t % 5, seen = u > 2.7, up = chance(floor(t / 5) + 7) > 0.5, far = X * 0.66, r = 22;
    for (const way of [-1, 1]) line(plot(x => way * 9 * sin(x * 0.11 - t * 3) * (1 - (x / far) ** 2), -far + r, far - r, 90), c, 2.2, { alpha: seen ? 0.35 : way > 0 ? 1 : 0.6 });
    for (const side of [-1, 1]) {
      line(oval(side * far, 0, r), side < 0 ? a : b, 2.6, { fill: panel });
      if (seen) { arrow(side * far, 0, (up ? side : -side) * 13, ink, 3.6); continue; }
      const angle = t * 4 * side;
      for (const spin of [angle, angle + PI / 2]) line([[side * far + 13 * cos(spin), 13 * sin(spin)], [side * far - 13 * cos(spin), -13 * sin(spin)]], ink, 2.4, { alpha: 0.45 });
    }
  },
  chip({ X, Y, t, a, b, c, ink, dim, panel, line, dot }) {
    const r = 27;
    for (let i = 0; i < 4; i++) for (let side = 0; side < 4; side++) {
      const from = -19.5 + i * 13, along = side % 2 ? Y * 1.1 : X * 1.05, to = from * (side % 2 ? 2.6 : 1.15);
      const wire = [[r, from], [r + 12 + abs(from) * 0.4, from], [r + 20 + abs(from) * 0.7, to], [max(along, r + 30), to]].map(([x, y]) => [[x, y], [y, x], [-x, y], [y, -x]][side]);
      line(wire, dim, 2, { plain: true });
      const u = (t * 0.45 + chance(i * 4 + side)) % 1 * 3, part = floor(u), into = u - part, [p, next] = [wire[part], wire[part + 1]];
      dot(p[0] + (next[0] - p[0]) * into, p[1] + (next[1] - p[1]) * into, 2.8, [a, b, c][(i + side) % 3]);
    }
    line(box(0, 0, r, r), ink, 2.6, { shut: true, fill: panel });
    for (let i = 0; i < 9; i++) { const on = sin(t * 2 + i * 1.7) > 0; line(box((i % 3 - 1) * 14, (floor(i / 3) - 1) * 14, 4, 4), on ? a : b, 1.8, { shut: true, fill: on ? a + '99' : undefined }); }
  },
  atom({ t, c, atom, ball }) { atom(1); ball(0, 0, 8 + sin(t * 3) * 0.4, c); },

  // The Standard Model
  bricks({ q, X, t, a, b, c, ink, dim, line, atom, ball, letter }) {
    const x = -X * 0.62, there = X * 0.12;
    line([[x + 5, -4], [there - 24, -36]], dim, 1.6, { dash: [3, 5] });
    line([[x + 5, 4], [there - 24, 36]], dim, 1.6, { dash: [3, 5] });
    q.save(); q.translate(x, 0); atom(0.95); q.restore();
    ball(x, 0, 6, c);
    line(oval(there, 0, 44), c, 2.2);
    ['u', 'u', 'd'].map((name, i) => { const angle = i * turn / 3 + t * 0.5; return [name, there + 24 * cos(angle), 24 * sin(angle)]; })
      .forEach(([name, u, v], i, all) => { line([[u, v], [all[(i + 1) % 3][1], all[(i + 1) % 3][2]]], ink, 1.6, { alpha: 0.5 }); });
    ['u', 'u', 'd'].forEach((name, i) => { const angle = i * turn / 3 + t * 0.5; letter(name, there + 24 * cos(angle), 24 * sin(angle), 13, name === 'u' ? b : c); });
    letter('e', X * 0.72 + sin(t) * 4, cos(t * 1.3) * 5, 13, a);
  },
  families({ X, t, a, b, c, ink, dim, ball, dot, line }) {
    range(3, group => {
      const x = (group - 1) * X * 0.64, r = 7 + group * 4, shake = group * 0.7;
      line(box(x, 0, X * 0.29, 47), dim, 1.4, { shut: true, plain: true, alpha: 0.7 });
      [[-1, -1, b], [1, -1, c], [-1, 1, a], [1, 1, ink]].forEach(([u, v, color], i) => {
        const px = x + u * 24 + sin(t * 17 + i * 2) * shake, py = v * 23 + cos(t * 19 + i * 3) * shake;
        if (i === 3) dot(px, py, 2.6, ink); else ball(px, py, i === 2 ? r * 0.8 : r, color);
      });
    });
  },
  forces({ X, t, a, b, c, ink, line, packet, letter }) {
    const mid = -X * 0.5, beat = t * 0.6 % 1, apart = 46 + 7 * exp(-beat * 3), way = floor(t * 0.6) % 2 ? -1 : 1;
    letter('e', mid - apart, 0, 13, a);
    letter('e', mid + apart, 0, 13, a);
    if (beat < 0.8) packet(mid + way * (beat / 0.8 * 2 - 1) * 26, 0, 14, ink);
    const x = X * 0.55, places = range(3, i => { const angle = i * turn / 3 - PI / 2 + sin(t * 0.7) * 0.3, r = 31 + 4 * sin(t * 2 + i * 2); return [x + r * cos(angle), 5 + r * sin(angle)]; });
    places.forEach(([px, py], i) => {
      const [nx, ny] = places[(i + 1) % 3], long = hypot(nx - px, ny - py), across = [-(ny - py) / long, (nx - px) / long];
      line(range(50, k => { const u = k / 49, sway = 5 * sin(u * turn * 5 + t * 9) * sin(u * PI); return [px + (nx - px) * u + across[0] * sway, py + (ny - py) * u + across[1] * sway]; }), ink, 1.8, { alpha: 0.8 });
    });
    places.forEach(([px, py], i) => letter(i ? 'u' : 'd', px, py, 12, i ? b : c));
  },
  weak({ X, t, a, b, c, ink, line, letter, ball, dot }) {
    const u = t % 4.4, x = -X * 0.52, changed = u > 1.3, go = u - 1.3;
    line(oval(x, 0, 42), changed ? b : c, 2.4);
    [['u', b], ['d', c], changed ? ['u', b] : ['d', c]].forEach(([name, color], i) => { const angle = i * turn / 3 + 0.5; letter(name, x + 23 * cos(angle), 23 * sin(angle), i === 2 && abs(go) < 0.25 ? 16 : 12.5, color); });
    if (!changed) return;
    if (go < 0.9) letter('W', x + 48 + go * 90, 0, 14, a);
    else { const far = (go - 0.9) * 62; letter('e', x + 129 + far, -far * 0.32 - 6, 12, a); dot(x + 129 + far * 1.25, far * 0.36 + 6, 3.2, ink); }
    if (go < 0.4) line(oval(x + 23 * cos(turn * 2 / 3 + 0.5), 23 * sin(turn * 2 / 3 + 0.5), go * 60), ink, 2, { alpha: 1 - go / 0.4 });
  },
  higgs({ X, Y, t, a, c, dim, dot, ball, packet }) {
    const wide = X * 2.4, slow = (t * 24 + X * 0.9) % wide - X * 1.2, fast = (t * 170) % wide - X * 1.2, row = 17;
    for (let i = -14; i <= 14; i++) for (let j = -3; j <= 3; j++) {
      const x = i * X / 13 + (j % 2 ? 6 : 0), y = j * Y / 3.2, dx = slow - 6 - x, dy = row - y, pull = 0.62 * exp(-(dx * dx + dy * dy) / 1500);
      dot(x + dx * pull, y + dy * pull + sin(t * 1.4 + i + j) * 1.2, 1.7 + pull * 1.6, pull > 0.12 ? c : dim, 0.9);
    }
    ball(slow, row, 14, a);
    packet(fast, -29, 17, '#ffffff');
  },
  anti({ X, t, a, b, ink, line, letter, glow, packet, dot }) {
    const u = (t + 1) % 3.2, met = 1.9;
    if (u < met) {
      const near = 1 - u / met, r = X * 0.7 * near ** 0.7, angle = 2.6 * (1 - near) ** 3;
      for (const [side, name, color] of [[1, '+', b], [-1, '−', a]]) { for (let i = 1; i < 9; i++) dot(side * (r + i * 5) * cos(angle), side * (r + i * 5) * sin(angle) * 0.5, 2.6 - i * 0.25, color, 0.4); letter(name, side * r * cos(angle), side * r * sin(angle) * 0.5, 13, color); }
      return;
    }
    const go = u - met, fade = exp(-go * 2.4);
    glow(0, 0, 0, 50 + go * 30, '#ffffff', floor(fade * 255).toString(16).padStart(2, '0'));
    line(oval(0, 0, go * 120, go * 60), ink, 2.4, { alpha: fade });
    for (const side of [-1, 1]) packet(side * (14 + go * 115), 0, 20, side > 0 ? b : a);
  },
  gaps({ X, t, a, b, c, ink, dim, line, word }) {
    const names = ['u', 'c', 't', 'd', 's', 'b', '?', 'e', 'μ', 'τ', 'H', 'γ', 'W', '?'], wide = X / 7.6;
    names.forEach((name, i) => {
      const x = (i % 7 - 3) * wide * 2.08, y = i < 7 ? -21 : 21, hole = name === '?', color = hole ? ink : i < 6 ? (i < 3 ? b : c) : i < 10 ? a : ink;
      line(box(x, y, wide * 0.92, 18), color, 2, { shut: true, dash: hole ? [4, 5] : undefined, alpha: hole ? 0.55 + 0.45 * sin(t * 2.6 + i) : 1, fill: hole ? undefined : color + '30' });
      word(name, x, y + 1, ink);
    });
  },
  quarks({ t, a, b, c, ink, line, ball }) {
    const places = range(3, i => [24 * cos(i * turn / 3 + t * 0.7), 24 * sin(i * turn / 3 + t * 0.7)]);
    line(oval(0, 0, 45), ink, 2, { alpha: 0.7 });
    line(places, ink, 1.8, { shut: true, alpha: 0.6 });
    places.forEach(([x, y], i) => ball(x, y, 11, [a, b, c][i]));
  },

  // String Theory
  clash({ X, Y, t, a, b, ink, line }) {
    for (let row = 0; row < 7; row++) {
      const y = (row - 3) * Y * 1.5 / 7;
      line(plot(x => { const u = x / X, rough = min(1, max(0, u * 1.25) * 1.6); return y + 13 * exp(-((u + 0.5) ** 2) * 16) * (1 - abs(row - 3) * 0.12) + rough * 3.3 * (sin(x * 0.9 + t * 6 + row * 2) + sin(x * 1.73 - t * 9 + row * 5) + sin(x * 0.47 + t * 4 + row)); }, -X, X, 190), row % 2 ? a : b, 2);
    }
    line(range(15, i => [i % 2 ? 5 : -5, -Y + i * Y / 7]), ink, 2.4, { alpha: 0.9 });
  },
  zoom({ q, X, Y, t, a, b, c, ink, dim, line, dot, ball, word }) {
    const u = t * 0.42 % 4;
    const steps = [
      () => { for (let i = 0; i < 3; i++) { q.save(); q.rotate(i * turn / 6); line(oval(0, 0, 46, 16), b, 1.8); const angle = t * 2.4 + i * 2; dot(46 * cos(angle), 16 * sin(angle), 3.4, a); q.restore(); } dot(0, 0, 3.6, c); },
      () => range(9, i => { const angle = i * 2.4, r = 8.6 * sqrt(i); ball(r * cos(angle), r * sin(angle), 11, i % 2 ? a : c); }),
      () => { line(oval(0, 0, 42), dim, 2); const places = range(3, i => [23 * cos(i * turn / 3 + t * 0.7), 23 * sin(i * turn / 3 + t * 0.7)]); line(places, ink, 1.6, { shut: true, alpha: 0.6 }); places.forEach(([x, y], i) => ball(x, y, 8, [a, b, c][i])); },
      () => line(range(121, i => { const angle = i / 120 * turn, r = 30 + 6 * sin(angle * 5) * cos(t * 5) + 4 * cos(angle * 3 + t * 2); return [r * cos(angle) * 1.2, r * sin(angle) * 0.95]; }), a, 3.4),
    ];
    q.save();
    q.translate(-X * 0.12, 0);
    steps.forEach((step, i) => {
      const into = u - i, last = i === 3, alpha = into < -0.35 ? 0 : last ? min(1, (into + 0.35) * 3, (1 - into) / 0.15) : min(1, (into + 0.35) * 3, (0.8 - into) * 4);
      if (alpha <= 0) return;
      q.save();
      q.globalAlpha *= alpha;
      const size = exp((into - 0.2) * (into < 0.2 ? 1.9 : into > 0.5 && !last ? 2.6 : 0.35) - (into > 0.5 && !last ? 0.675 : 0));
      q.scale(size, size);
      step();
      q.restore();
    });
    q.restore();
    word(['atom', 'nucleus', 'quarks', 'string'][min(3, floor(u + 0.12))], X * 0.92, Y * 0.72, ink, 'right');
  },
  notes({ X, Y, t, a, b, c, ink, line, dot, ball }) {
    const half = X * 0.62, x = -X * 0.2;
    [[1, a, 13], [2, b, 9], [4, c, 6]].forEach(([loops, color, size], i) => {
      const y = (i - 1) * Y * 0.58, wave = way => plot(u => y + way * Y * 0.23 * sin(loops * PI * (u - x + half) / (2 * half)) * cos(t * (2.4 + loops * 1.5)), x - half, x + half, 70);
      line(wave(-1), color, 1.4, { alpha: 0.35, plain: true });
      line(wave(1), color, 3);
      dot(x - half, y, 3, ink); dot(x + half, y, 3, ink);
      ball(X * 0.8, y, size, color);
    });
  },
  graviton({ X, Y, t, a, b, line }) {
    const r = min(Y * 0.6, 34);
    for (let i = 0; i < 4; i++) { const u = (t * 0.28 + i / 4) % 1, far = r + 10 + u * (X - r); line(range(81, j => { const angle = j / 80 * turn, s = far * (1 + 0.09 * cos(2 * angle) * cos(t * 4 - u * 7)); return [s * cos(angle), s * sin(angle) * 0.62]; }), b, 1.8, { alpha: (1 - u) * 0.75, plain: true }); }
    line(range(121, j => { const angle = j / 120 * turn, s = r * (1 + 0.3 * cos(2 * angle) * cos(t * 4) + 0.03 * sin(9 * angle + t * 8)); return [s * cos(angle), s * sin(angle)]; }), a, 4);
  },
  dims({ X, Y, t, a, b, c, line, dot, word }) {
    const gap = X * 0.184, y = -4, place = i => (i - 4.5) * gap;
    [0, -turn / 4, -turn / 8].forEach((angle, i) => {
      const x = place(i), u = gap * 0.4 * cos(angle), v = gap * 0.4 * sin(angle);
      line([[x - u, y - v], [x + u, y + v]], a, 3.4);
      for (const end of [-1, 1]) for (const side of [-0.5, 0.5]) line([[x + end * u, y + end * v], [x + end * (u - 7 * cos(angle + side)), y + end * (v - 7 * sin(angle + side))]], a, 3.4);
    });
    const r = gap * 0.36, x = place(3);
    line(oval(x, y, r), c, 2.8);
    line([[x, y - r * 0.6], [x, y], [x + r * 0.5 * cos(t), y + r * 0.5 * sin(t)]], c, 2.4);
    for (let i = 4; i < 10; i++) { const s = gap * 0.26, angle = t * 2 + i; line(oval(place(i), y, s), b, 2.2, { alpha: 0.75, dash: [3, 4] }); dot(place(i) + s * cos(angle), y + s * sin(angle), 2.6, b); }
    word('we see', place(1.5), Y * 0.56);
    word('hidden?', place(6.5), Y * 0.56);
  },
  hose({ q, X, t, a, b, ink, line, dot }) {
    const u = 0.5 - 0.5 * cos(t * 0.5), r = 1.2 + 31 * u * u, squeeze = r * 0.34, count = Math.round(X / 22);
    for (const y of [-r, r]) line([[-X * 1.1, y], [X * 1.1, y]], a, 2.4);
    if (r <= 4) return;
    for (let i = -count; i <= count; i++) {
      const x = i * 22 + t * 5 % 22;
      line(oval(x, 0, squeeze, r, -turn / 4, turn / 4, 24), b, 1.8, { alpha: min(1, u * 1.4) });
      line(oval(x, 0, squeeze, r, turn / 4, turn * 0.75, 24), b, 1.2, { alpha: 0.25, dash: [2, 4], plain: true });
    }
    // An ant finds the direction that can't be seen from afar.
    const angle = sin(t * 1.7) * 1.25;
    q.save();
    q.translate(6 + squeeze * cos(angle), r * sin(angle)); q.scale(u * 1.1, u * 1.1);
    for (const part of [-7, 0, 7]) { dot(0, part, part ? 3.6 : 2.8, ink); line([[-7, part * 1.3 + 2], [0, part], [7, part * 1.3 + 2]], ink, 1.4); }
    q.restore();
  },
  ruler({ X, t, a, b, c, ink, dim, line, ball, word }) {
    // Each step along is the same number of times smaller: a person, an atom, what colliders can see, then strings.
    const end = X * 0.86, at = share => (share * 2 - 1) * end, seen = 0.55;
    line([[at(0), 0], [at(seen), 0]], a, 5);
    line([[at(seen), 0], [at(1), 0]], ink, 2.4, { dash: [2, 8] });
    for (let i = 0; i <= 7; i++) line([[at(i / 7), -5], [at(i / 7), 5]], i / 7 < seen ? a : dim, 1.8, { plain: true });
    ball(at(0), 0, 9, a);
    ball(at(0.29), 0, 7, b);
    line([[at(seen), -17], [at(seen), 17]], c, 3.6);
    line(range(61, i => { const angle = i / 60 * turn, r = 9 + 2.4 * sin(angle * 4) * cos(t * 6); return [at(1) + r * cos(angle), r * sin(angle)]; }), b, 2.6);
    word('you', at(0), 27);
    word('atom', at(0.29), 27);
    word('our limit', at(seen), -29, c);
    word('strings?', X * 0.99, 27, ink, 'right');
  },

  // The Big Bang
  stretch({ X, Y, t, a, b, c, ink, galaxy, dot }) {
    const reach = hypot(X, Y) * 1.1;
    for (let i = 0; i < 46; i++) {
      const u = (t * 0.07 + chance(i)) % 1, angle = chance(i + 200) * turn, r = reach * (exp(u * 2.4) - 1) / 10 + 3, x = r * cos(angle), y = r * sin(angle) * 0.75, alpha = min(1, u * 5);
      if (abs(x) > X * 1.1 || abs(y) > Y * 1.2) continue;
      if (i % 2) galaxy(x, y, 0.35 + u * 1.15, chance(i + 90) * 3, [a, b, c][i % 3], alpha); else dot(x, y, 0.8 + u * 1.2, ink, alpha * 0.8);
    }
  },
  rewind({ X, Y, t, a, b, c, ink, glow, galaxy, word }) {
    const u = min(1, (t % 7) / 5), near = 1 - ease(u) * 0.985;
    for (let i = 0; i < 26; i++) galaxy((chance(i) * 2 - 1) * X * near, -8 + (chance(i + 60) * 2 - 1) * Y * 0.8 * near, 0.3 + 0.9 * near, chance(i + 30) * 3, [a, b, c][i % 3]);
    if (u > 0.5) glow(0, -8, 0, 10 + 44 * (u - 0.5), '#fff1c4', floor((u - 0.5) * 2 * 255).toString(16).padStart(2, '0'));
    const ago = ease(u) * 13.8;
    word(ago < 0.05 ? 'today' : `${ago.toFixed(1)} billion years ago`, 0, Y * 0.7, ink);
  },
  everywhere({ X, Y, t, a, b, ink, dot, line, word }) {
    const u = min(1, (t % 7) / 5.5), gap = 14 + 24 * ease(u), hot = exp(-u * 4);
    for (let i = -Math.ceil(X / gap); i <= X / gap; i++) for (let j = -Math.ceil(Y / gap); j <= Y / gap; j++) {
      const x = i * gap, y = j * gap;
      if (hot > 0.03) dot(x, y, 2 + 3 * hot, a, hot * 0.8);
      dot(x, y, 2.6, b, 1 - hot);
    }
    line(oval(0, 0, 8 + sin(t * 4)), ink, 2.2);
    if (u > 0.6) word('you', 0, 20);
  },
  helium({ X, t, a, b, line, ball, glow }) {
    range(3, group => {
      const u = (t * 0.27 + group / 3) % 1, x = (group - 1) * X * 0.62, near = 1 - ease(u / 0.62), joined = u > 0.62;
      if (joined) { const go = (u - 0.62) / 0.38; glow(x, 0, 0, 46, '#fff1c4', floor(exp(-go * 4) * 230).toString(16).padStart(2, '0')); line(oval(x, 0, 14 + go * 40), a, 2, { alpha: 1 - go }); }
      range(4, i => { const angle = i * turn / 4 + u * 5 + group, r = 9 + near * 38; ball(x + r * cos(angle), r * sin(angle), 9.5, i % 2 ? a : b); });
    });
  },
  afterglow({ X, Y, t, a, b, c, dim, line, disc, q }) {
    const wide = min(X * 0.62, 108), tall = Y * 0.94;
    q.save();
    q.beginPath(); q.ellipse(0, 0, wide, tall, 0, 0, turn); q.clip();
    q.fillStyle = '#12356b'; q.fillRect(-wide, -tall, wide * 2, tall * 2);
    for (let i = 0; i < 340; i++) {
      const x = (chance(i) * 2 - 1) * wide, y = (chance(i + 400) * 2 - 1) * tall, warm = sin(x * 0.09 + 2) + cos(y * 0.13 + x * 0.04) + (chance(i + 800) - 0.5) * 2.2;
      q.globalAlpha = 0.5 + 0.22 * sin(t * 1.3 + i);
      disc(x, y, 3 + chance(i + 900) * 5.5, warm > 1.1 ? c : warm > 0.25 ? a : b);
    }
    q.restore();
    line(oval(0, 0, wide, tall), dim, 2);
  },
  clump({ X, Y, t, a, b, ink, dot, glow, galaxy }) {
    const u = ease((t % 9) / 6), spots = [[-0.72, -0.35], [-0.28, 0.42], [0.1, -0.4], [0.5, 0.25], [0.86, -0.45]];
    if (u > 0.55) for (const [x, y] of spots) glow(x * X, y * Y, 0, 26 * u, a, '66');
    for (let i = 0; i < 230; i++) {
      const x = (chance(i) * 2 - 1) * X, y = (chance(i + 300) * 2 - 1) * Y, [sx, sy] = spots.map(([p, r]) => [p * X, r * Y]).sort((p, r) => hypot(p[0] - x, p[1] - y) - hypot(r[0] - x, r[1] - y))[0], stay = 1 - u * (0.8 + chance(i + 40) * 0.17);
      dot(sx + (x - sx) * stay, sy + (y - sy) * stay, 1.5, i % 4 ? b : ink, 0.9);
    }
    if (u > 0.8) spots.forEach(([x, y], i) => galaxy(x * X, y * Y, 1.7, i * 1.3 + t * 0.2, a, (u - 0.8) * 5));
  },
  shares({ X, t, a, b, c, line, word }) {
    const x = -X * 0.56, r = 36;
    let from = -PI / 2 + sin(t * 0.3) * 0.15;
    for (const [share, color] of [[0.05, a], [0.27, b], [0.68, c]]) { const to = from + share * turn; line(oval(x, 0, r, r, from + 0.12, to - 0.12, 50), color, 13 + sin(t * 1.4) * 0.6, { plain: true }); from = to; }
    [['5% ordinary', a], ['27% dark matter', b], ['68% dark energy', c]].forEach(([name, color], i) => word(name, -X * 0.18, (i - 1) * 27, color, 'left'));
  },

  // Entropy
  egg({ t, a, ink, dim, panel, line, disc, glow, q }) {
    const u = t % 4.2, floorAt = 40, falls = 0.95, y = min(floorAt - 17, -62 + 90 * (u / falls) ** 2);
    line([[-90, floorAt], [90, floorAt]], dim, 2.4);
    if (u < falls) { q.save(); q.translate(0, y); q.rotate(u * 0.7); line(range(41, i => { const angle = i / 40 * turn; return [13 * sin(angle) * (1 - 0.13 * cos(angle)), -17 * cos(angle)]; }), ink, 2.6, { shut: true, fill: '#fff3df' }); q.restore(); return; }
    const go = min(1, (u - falls) * 3.4), out = 1 - (1 - go) ** 3;
    line(oval(0, floorAt - 3, 46 * out, 6 * out + 1), ink, 2, { fill: '#ffffff44' });
    glow(6, floorAt - 9, 0, 26, a, '66');
    disc(6, floorAt - 8, 11 * out, a);
    for (let i = 0; i < 11; i++) {
      const v = (chance(i) - 0.5) * 150, when = min(u - falls, 0.75), x = v * when, high = floorAt - 4 - max(0, (70 + chance(i + 20) * 70) * when - 170 * when * when);
      q.save(); q.translate(x, high); q.rotate(chance(i + 5) * 6 + when * 5); line([[-7, 3], [-2, -4], [2, 0], [7, -3], [4, 5]], ink, 1.8, { shut: true, fill: panel }); q.restore();
    }
  },
  shuffle({ X, Y, t, a, b, ink, line }) {
    const size = 14, columns = max(4, floor(X * 0.86 / size) * 2 >> 1), rows = X > 100 ? 5 : 4, wide = X > 100 ? columns : 5, tiles = range(wide * rows, i => i % wide < wide / 2 ? 0 : 1), gap = X > 100 ? min(24, X * 1.8 / wide) : 19;
    const swaps = floor(max(0, t % 9 - 1.2) * wide * rows / 5);
    let last = [];
    for (let i = 0; i < swaps; i++) { const one = floor(chance(i * 2 + 5) * tiles.length), two = floor(chance(i * 2 + 6.5) * tiles.length); [tiles[one], tiles[two]] = [tiles[two], tiles[one]]; last = [one, two]; }
    tiles.forEach((tile, i) => { const x = (i % wide - (wide - 1) / 2) * gap, y = (floor(i / wide) - (rows - 1) / 2) * gap * 0.92; line(box(x, y, gap * 0.36, gap * 0.34), last.includes(i) ? ink : tile ? b : a, 1.8, { shut: true, fill: (tile ? b : a) + 'aa', plain: !last.includes(i) }); });
  },
  ways({ X, t, a, b, ink, dim, line, dot, word }) {
    [1, 4, 6, 4, 1].forEach((count, k) => {
      const x = (k - 2) * X * 0.385, wide = X * 0.16;
      line(box(x, 34, wide, 13), dim, 1.8, { shut: true });
      line([[x, 21], [x, 47]], dim, 1.4, { dash: [2, 4], plain: true });
      for (let i = 0; i < 4; i++) { const right = i < k, slot = right ? i : i - k; dot(x + (right ? 1 : -1) * wide * (slot % 2 ? 0.72 : 0.28), 34 + (slot > 1 ? 6 : -6) + sin(t * 3 + i + k) * 1.2, 3.2, right ? b : a); }
      line(box(x, 15 - count * 4.4, wide * 0.7, count * 4.4), a, 1.8, { shut: true, fill: a + '44', plain: true });
      word(String(count), x, 15 - count * 8.8 - 12 + (count > 5 ? 24 : 0), ink);
    });
  },
  spread({ X, Y, t, a, b, ink, line, dot }) {
    const half = X * 0.8, tall = Y * 0.82, u = t % 9, opens = 1.8, after = max(0, u - opens);
    line(box(0, 0, half + 5, tall + 5), ink, 2.4, { shut: true });
    line([[0, -tall - 5 - after * 80], [0, tall + 5 - after * 80]].map(([x, y]) => [x, max(-tall - 5, y)]), b, 3);
    for (let i = 0; i < 90; i++) {
      const v = 26 + chance(i) * 46, [x, way] = bounce(chance(i + 100) * half + v * min(u, opens) * (i % 2 ? 1 : -1), half), [y] = bounce(chance(i + 200) * tall * 2 + v * 0.8 * u, tall * 2);
      const moving = way * (i % 2 ? 1 : -1), [far] = bounce(moving > 0 ? x + v * after : half * 4 - x + v * after, half * 2);
      dot((after ? far : x) - half, y - tall, 2.3, a);
    }
  },
  coffee({ t, a, b, ink, panel, line, dot, q }) {
    const u = min(1, (t % 10) / 8), heat = 1 - u;
    line(oval(47, 14, 15, 14, -1.5, 1.5, 20), ink, 3);
    line([[-44, -10], [-38, 36], [-26, 44], [26, 44], [38, 36], [44, -10]], ink, 2.8, { fill: panel });
    q.save(); q.globalAlpha *= 0.35 + 0.65 * heat; line(oval(0, -10, 44, 8), a, 3, { fill: '#a5602f' }); q.restore();
    line(oval(0, -10, 44, 8), b, 3, { alpha: u, fill: '#5a3a5c88' });
    for (const x of [-20, 0, 20]) line(plot(y => 0, -52, -20, 24).map(([y]) => [x + 5 * sin(y * 0.16 + t * 2.4 + x), y]), ink, 2.4, { alpha: 0.75 * heat });
    for (let i = 0; i < 26; i++) { const go = (t * 0.22 + chance(i)) % 1, angle = PI + chance(i + 40) * PI * 1.0, far = 50 + go * 110; dot(far * cos(angle) * 1.1, 8 + far * sin(angle) * 0.42, 2.4, a, (1 - go) * heat); }
  },
  fridge({ X, t, a, b, ink, panel, line, dot }) {
    line(box(-26, 0, 32, 50), ink, 2.8, { shut: true, fill: panel });
    line([[-58, -18], [6, -18]], ink, 2.2);
    for (const y of [-34, 2]) line([[-50, y - 6], [-50, y + 8]], ink, 3);
    for (let i = 0; i < 12; i++) dot(-34 + (i % 3) * 13, -4 + floor(i / 3) * 14, 3, b);
    for (let i = 0; i < 4; i++) { const y = -36 + i * 24; line([[8, y], [18, y], [18, y + 12], [8, y + 12]], a, 2.2); }
    for (let i = 0; i < 34; i++) { const go = (t * 0.26 + chance(i)) % 1, y = (chance(i + 40) * 2 - 1) * 38; dot(26 + go * (X - 30) + sin(t * 5 + i * 2) * 5, y * (0.8 + go * 0.5) + cos(t * 6 + i * 3) * 5, 2.8, a, min(1, (1 - go) * 1.6)); }
  },
  past({ X, t, a, b, ink, dim, line, dot, word }) {
    const columns = 24;
    for (let i = 0; i < columns; i++) for (let j = 0; j < 5; j++) {
      const u = i / (columns - 1), k = i * 5 + j, rough = u ** 1.4 * 17;
      dot((u * 2 - 1) * X * 0.88 + rough * sin(t * (0.5 + chance(k)) + k * 2.4), -16 + (j - 2) * 13 + rough * cos(t * (0.4 + chance(k + 50)) + k * 1.7) * 0.85, 2.7, chance(k + 9) < u * 0.6 ? b : a);
    }
    line([[-X * 0.42, 41], [X * 0.66, 41]], dim, 2.4);
    line([[X * 0.66 - 8, 35], [X * 0.66, 41], [X * 0.66 - 8, 47]], dim, 2.4);
    word('Big Bang', -X * 0.92, 41, ink, 'left');
    word('now', X * 0.92, 41, ink, 'right');
  },
};

/** Each talk's name, small picture, colors, background and slides. A slide is a picture's name and its words, at most three lines. */
export const talks = [
  {
    id: 'special', name: 'Special Relativity', emblem: 'squash', back: 'radial-gradient(130% 110% at 50% 30%,#17468a,#071128 75%)',
    colors: { a: '#ffd75e', b: '#7fc4ff', c: '#ff8fa3', ink: '#ffffff', dim: '#5b7fb8', bg: '#07142e', panel: '#12264d' },
    slides: [
      ['chase', 'Light always passes you at the same speed, even if you chase it. Everything odd here follows from that.'],
      ['lightclock', 'So moving clocks run slow. In a fast ship, a pulse of light has farther to go between ticks.'],
      ['muon', 'Muons made high in the air last so briefly that few should land. At their speed, they last long enough.'],
      ['squash', 'Fast things get shorter too, but only along the way they’re going. Nobody on board notices.'],
      ['now', 'There’s no shared “now.” Two flashes at once for you may come one after the other for someone passing.'],
      ['emc', 'Mass is packed energy. The Sun turns about four million tons of itself into energy every second.'],
      ['limit', 'Nothing with mass can reach light speed. Each push adds less, and the last step would take endless energy.'],
    ],
  },
  {
    id: 'general', name: 'General Relativity', emblem: 'orbit', back: 'radial-gradient(130% 110% at 50% 30%,#1d2b63,#090c22 75%)',
    colors: { a: '#ffb545', b: '#6db8ff', c: '#ff7d8e', ink: '#ffffff', dim: '#5a70bd', bg: '#0c1130', panel: '#141c47' },
    slides: [
      ['fall', 'Fall freely and you feel no weight. Einstein called this the happiest thought of his life.'],
      ['bend', 'So gravity isn’t a pull. Matter bends space and time, and everything else follows the bends.'],
      ['orbit', 'The Sun isn’t tugging on Earth. Earth takes the straightest path there is through curved spacetime.'],
      ['light', 'Light bends too. At a 1919 eclipse, stars near the Sun seemed to have moved, as Einstein predicted.'],
      ['clocks', 'Clocks run faster up high. GPS ones gain 38 millionths of a second a day, so they’re corrected.'],
      ['hole', 'Pack enough mass into a small space and not even light gets out. That’s a black hole.'],
      ['waves', 'When black holes collide, space itself ripples. In 2015, one moved a detector by less than a proton.'],
    ],
  },
  {
    id: 'quantum', name: 'Quantum Mechanics', emblem: 'atom', back: 'radial-gradient(130% 110% at 50% 30%,#0e4a55,#051a22 75%)',
    colors: { a: '#ffd75e', b: '#4fe3d0', c: '#ff8fb0', ink: '#ffffff', dim: '#3f8791', bg: '#062029', panel: '#0a303b' },
    slides: [
      ['quanta', 'Light comes in lumps called photons. A lamp pours out countless whole ones, and never half of one.'],
      ['slits', 'Matter acts like a wave. Fire electrons at two slits, one at a time, and stripes slowly build up.'],
      ['odds', 'The wave gives the odds. No one can say where the next electron lands, only where it’s likely to.'],
      ['fuzzy', 'Pin down where a particle is and its speed gets fuzzier. Better tools won’t help. It’s how nature works.'],
      ['blend', 'Until it’s measured, a particle can be in a blend of states. A measurement gives just one.'],
      ['pair', 'Entangled particles share one state. Measure one and you know the other, but you can’t send a message.'],
      ['chip', 'It sounds odd, but it works. Computer chips, lasers and MRI scanners all depend on it.'],
    ],
  },
  {
    id: 'standard', name: 'Standard Model', emblem: 'quarks', back: 'radial-gradient(130% 110% at 50% 30%,#7a2247,#240818 75%)',
    colors: { a: '#ffd166', b: '#74b9ff', c: '#ff7f7f', ink: '#ffffff', dim: '#a7596f', bg: '#2a0a1c', panel: '#431530' },
    slides: [
      ['bricks', 'Everything you can touch is made of three particles: up quarks, down quarks and electrons.'],
      ['families', 'Each has two heavier cousins that soon fall apart. Add three ghostly neutrinos and you have twelve.'],
      ['forces', 'Forces have particles too. Photons carry electricity and light, and gluons hold quarks together.'],
      ['weak', 'W and Z particles carry the weak force. It lets one kind of particle become another, as in the Sun.'],
      ['higgs', 'A field fills all of space and gives many particles their mass. Its own particle, the Higgs, was found in 2012.'],
      ['anti', 'Matter has an opposite twin, antimatter. When a particle meets its twin, both vanish in a burst of energy.'],
      ['gaps', 'It’s one of our best-tested theories, but it’s unfinished. It leaves out gravity and dark matter.'],
    ],
  },
  {
    id: 'string', name: 'String Theory', emblem: 'graviton', back: 'radial-gradient(130% 110% at 50% 30%,#4a1f6b,#150827 75%)',
    colors: { a: '#c9f25e', b: '#c79bff', c: '#ff9a5e', ink: '#ffffff', dim: '#7d5aa8', bg: '#1b0a30', panel: '#2a1346' },
    slides: [
      ['clash', 'Relativity rules the huge and quantum theory the tiny. Inside a black hole we need both, and they clash.'],
      ['zoom', 'One idea: zoom in far enough on any particle and you’d find a tiny vibrating string.'],
      ['notes', 'One kind of string, many notes. Each way it vibrates would look to us like a different particle.'],
      ['graviton', 'One of those notes fits the graviton, a particle that would carry gravity. That’s the big attraction.'],
      ['dims', 'The math needs ten dimensions, or eleven in one version. We notice four: three of space, plus time.'],
      ['hose', 'The rest may be curled up too small to see. From afar, a garden hose looks like a line too.'],
      ['ruler', 'Nobody has tested it. Strings may be a million billion times too small for our best colliders to see.'],
    ],
  },
  {
    id: 'bang', name: 'The Big Bang', emblem: 'stretch', back: 'radial-gradient(130% 110% at 50% 30%,#7a3516,#1c0a08 75%)',
    colors: { a: '#ffb066', b: '#8ec5ff', c: '#ff7a6b', ink: '#ffffff', dim: '#a0664a', bg: '#26100a', panel: '#43200f' },
    slides: [
      ['stretch', 'Nearly every far galaxy is rushing away from us. Space itself is stretching, everywhere at once.'],
      ['rewind', 'Run that backward and everything crowds together. Long ago, it was all incredibly hot and dense.'],
      ['everywhere', 'It wasn’t a blast into empty space. Every place was packed in there, so it happened where you are, too.'],
      ['helium', 'In the first few minutes, protons and neutrons fused. That made most of the helium there is today.'],
      ['afterglow', 'After about 380,000 years, the fog cleared. Its first light still reaches us, as faint microwaves.'],
      ['clump', 'Slightly denser spots pulled in more and more matter. They became stars, galaxies and us.'],
      ['shares', 'We only understand a sliver of it. Dark matter and dark energy are names for what we can’t explain yet.'],
    ],
  },
  {
    id: 'entropy', name: 'Entropy', emblem: 'shuffle', back: 'radial-gradient(130% 110% at 50% 30%,#1d6238,#071d0e 75%)',
    colors: { a: '#ffd36b', b: '#6fd8ff', c: '#ff9c8a', ink: '#ffffff', dim: '#4d8f6a', bg: '#08240f', panel: '#10391c' },
    slides: [
      ['egg', 'Drop an egg and it breaks. No broken egg ever puts itself back together. Why does it only go one way?'],
      ['shuffle', 'There are far more ways to be messy than tidy. Shuffle almost anything, and it ends up a mess.'],
      ['ways', 'Four balls, two sides. One way puts them all on the left, but six split them evenly. Entropy counts the ways.'],
      ['spread', 'Left alone, total entropy goes up or stays put. That’s the second law of thermodynamics.'],
      ['coffee', 'That’s why coffee cools. There are far more ways to spread its heat around the room than to keep it.'],
      ['fridge', 'Life and fridges make order, but only by making more mess elsewhere. The total still goes up.'],
      ['past', 'So the past was tidier. The universe began with very low entropy, and no one knows why.'],
    ],
  },
];
