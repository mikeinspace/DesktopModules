// What the slide cards' pictures are drawn with. A picture is worked out from the time alone, so any moment can be drawn.
export const { PI, abs, cos, exp, floor, hypot, max, min, sin, sqrt } = Math;
export const turn = PI * 2;
/** The same scattered numbers every time, from 0 to 1. */
export const chance = i => { const value = sin(i * 127.1 + 11.7) * 43758.5453; return value - floor(value); };
export const range = (count, make) => Array.from({ length: count }, (_, i) => make(i));
export const oval = (x, y, r, s = r, from = 0, to = turn, n = 56) => range(n + 1, i => { const angle = from + (to - from) * i / n; return [x + r * cos(angle), y + s * sin(angle)]; });
export const plot = (rule, from, to, n = 80) => range(n + 1, i => { const x = from + (to - from) * i / n; return [x, rule(x)]; });
export const box = (x, y, wide, tall) => [[x - wide, y - tall], [x + wide, y - tall], [x + wide, y + tall], [x - wide, y + tall]];
export const ease = u => { const v = min(1, max(0, u)); return v * v * (3 - 2 * v); };
/** Where something bouncing between 0 and `width` is after going `far`, and which way it is headed. */
export const bounce = (far, width) => { const at = ((far % (width * 2)) + width * 2) % (width * 2); return at < width ? [at, 1] : [width * 2 - at, -1]; };

/** What the pictures draw with. They are drawn round a middle point and may reach X to each side and Y up and down. */
function tools(q, X, Y, t, colors, scale) {
  const { ink, dim, bg } = colors;
  const line = (points, color, width = 2, { shut = false, fill, alpha = 1, dash, plain = false } = {}) => {
    q.save();
    q.globalAlpha *= alpha;
    q.lineCap = q.lineJoin = 'round';
    if (dash) q.setLineDash(dash);
    q.beginPath();
    points.forEach(([x, y], i) => { if (i) q.lineTo(x, y); else q.moveTo(x, y); });
    if (shut) q.closePath();
    if (fill) { q.fillStyle = fill; q.fill(); }
    q.strokeStyle = color;
    if (!plain) { q.globalAlpha *= 0.22; q.lineWidth = width * 3.6; q.stroke(); q.globalAlpha /= 0.22; }
    q.lineWidth = width;
    q.stroke();
    q.restore();
  };
  const disc = (x, y, r, fill) => { q.fillStyle = fill; q.beginPath(); q.arc(x, y, max(0, r), 0, turn); q.fill(); };
  const glow = (x, y, from, to, color, strength) => {
    const shade = q.createRadialGradient(x, y, from, x, y, to);
    shade.addColorStop(0, color + strength);
    shade.addColorStop(1, color + '00');
    disc(x, y, to, shade);
  };
  const dot = (x, y, r, color, alpha = 1) => {
    if (r <= 0 || alpha <= 0) return;
    q.save();
    q.globalAlpha *= min(1, alpha);
    glow(x, y, 0, r * 3, color, '70');
    disc(x, y, r, color);
    q.restore();
  };
  const ball = (x, y, r, color) => {
    glow(x, y, r * 0.8, r * 2.1, color, '66');
    const shade = q.createRadialGradient(x - r * 0.35, y - r * 0.4, r * 0.1, x, y, r);
    shade.addColorStop(0, '#ffffff'); shade.addColorStop(0.35, color); shade.addColorStop(1, bg);
    disc(x, y, r, shade);
  };
  const word = (text, x, y, color = ink, align = 'center', size = 22) => {
    q.save();
    q.fillStyle = color; q.textAlign = align; q.textBaseline = 'middle';
    q.font = `600 ${size / scale}px -apple-system, BlinkMacSystemFont, "Helvetica Neue", Arial, sans-serif`;
    q.fillText(text, x, y);
    q.restore();
  };
  const arrow = (x, y, length, color, width = 3, alpha = 1) => {
    const way = Math.sign(length);
    line([[x, y + length], [x, y - length]], color, width, { alpha });
    line([[x - width * 2.4, y - length + way * width * 2.6], [x, y - length], [x + width * 2.4, y - length + way * width * 2.6]], color, width, { alpha });
  };
  const person = (x, y, size, angle, color) => {
    q.save();
    q.translate(x, y); q.rotate(angle); q.scale(size, size);
    dot(0, -13, 4.6, color);
    for (const limb of [[[0, -7], [0, 5]], [[-10, -9], [-5, -3], [0, -5], [6, -2], [10, -8]], [[-7, 15], [-5, 8], [0, 5], [5, 10], [8, 16]]]) line(limb, color, 2.6);
    q.restore();
  };
  /** A sheet of space seen from one side. `dip` says how far each point sinks. */
  const sheet = (dip, down = 0, deep = 36, color = dim) => {
    const place = (x, z) => [x * (1 + z / deep * 0.16), down + z + dip(x, z * 2.4)], half = X > 100 ? X : X * 0.8, columns = Math.round(half / 14);
    for (let row = -4; row <= 4; row++) line(plot(() => 0, -half, half, 60).map(([x]) => place(x, row * deep / 4)), color, 1.2, { plain: true });
    for (let i = -columns; i <= columns; i++) line(plot(() => 0, -deep, deep, 26).map(([z]) => place(i * half / columns, z)), color, 1.2, { plain: true });
    return place;
  };
  const packet = (x, y, long, color) => line(plot(u => y + 7 * exp(-((u - x) ** 2) / (long * long * 0.18)) * sin((u - x) * 0.62), x - long, x + long, 44), color, 2.6);
  /** A rocket flying right, `long` times its usual length. */
  const rocket = (x, y, long = 1) => {
    const at = points => points.map(([u, v]) => [x + u * long, y + v]);
    line(at([[-34, 0], [-46 - 5 * sin(t * 31), 0]]), colors.a, 5);
    line(at([[-20, -12], [-34, -22], [-32, -8]]), colors.c, 2.4, { shut: true, fill: colors.panel });
    line(at([[-20, 12], [-34, 22], [-32, 8]]), colors.c, 2.4, { shut: true, fill: colors.panel });
    line(at([[-32, -11], [8, -12], [26, -8], [40, 0], [26, 8], [8, 12], [-32, 11]]), ink, 2.6, { shut: true, fill: colors.panel });
    line(oval(x + 8 * long, y, 6 * long, 6), colors.b, 2.4);
  };
  const streaks = (count, speed, color = dim) => range(count, i => {
    const v = speed * (0.6 + chance(i + 50)), x = X * 1.2 - ((t * v + chance(i + 9) * 900) % (X * 2.4)), y = (chance(i) * 2 - 1) * Y;
    line([[x, y], [x + 8 + v * 0.14, y]], color, 1.6, { plain: true });
  });
  const atom = (size = 1) => range(3, i => {
    q.save();
    q.rotate(i * turn / 6 + 0.3); q.scale(size, size);
    line(oval(0, 0, 46, 17), colors.b, 2);
    const angle = t * 2.2 + i * 2;
    dot(46 * cos(angle), 17 * sin(angle), 4, colors.a);
    q.restore();
  });
  const face = (x, y, r, color, minutes) => {
    line(oval(x, y, r), color, 2.6, { fill: colors.panel });
    for (let i = 0; i < 12; i++) dot(x + r * 0.8 * sin(i * turn / 12), y + r * 0.8 * cos(i * turn / 12), i % 3 ? 0.9 : 1.7, ink);
    line([[x, y], [x + r * 0.66 * sin(minutes), y - r * 0.66 * cos(minutes)]], ink, 2.2);
    line([[x, y], [x + r * 0.44 * sin(minutes / 12), y - r * 0.44 * cos(minutes / 12)]], color, 3);
  };
  const letter = (text, x, y, r, color) => { ball(x, y, r, color); word(text, x, y + 0.5, bg); };
  const galaxy = (x, y, size, angle, color, alpha = 1) => {
    q.save();
    q.globalAlpha *= alpha; q.translate(x, y); q.rotate(angle); q.scale(size, size * 0.5);
    glow(0, 0, 0, 9, color, 'cc');
    for (const arm of [0, PI]) line(range(16, i => [(1 + i * 0.62) * cos(arm + i * 0.27), (1 + i * 0.62) * sin(arm + i * 0.27)]), color, 1.6, { plain: true });
    dot(0, 0, 1.7, '#ffffff');
    q.restore();
  };
  /** A soft closed shape that never quite holds still. */
  const blob = (x, y, wide, tall, color, { wobble = 0.05, seed = 0, fill = color + '22', width = 2.4, alpha = 1 } = {}) => line(range(49, i => {
    const angle = i / 48 * turn, r = 1 + wobble * (sin(angle * 3 + t * 1.3 + seed) + sin(angle * 2 - t * 0.9 + seed * 2));
    return [x + wide * r * cos(angle), y + tall * r * sin(angle)];
  }), color, width, { shut: true, fill, alpha });
  /** A line with a head, from one point to another. */
  const pointer = (from, to, color, width = 2.4, alpha = 1) => {
    const angle = Math.atan2(to[1] - from[1], to[0] - from[0]);
    line([from, to], color, width, { alpha });
    const [one, two] = [-0.55, 0.55].map(side => [to[0] - 9 * cos(angle + side), to[1] - 9 * sin(angle + side)]);
    line([one, to, two], color, width, { alpha });
  };
  return { q, X, Y, t, ...colors, blob, pointer, line, disc, glow, dot, ball, word, arrow, person, sheet, packet, rocket, streaks, atom, face, letter, galaxy };
}

/** Draws one picture into a box, `t` seconds after it began. */
export function draw(q, picture, [x, y, wide, tall], t, colors) {
  const scale = min(wide / 200, tall / 110);
  q.save();
  q.translate(x + wide / 2, y + tall / 2);
  q.scale(scale, scale);
  picture(tools(q, wide / 2 / scale, tall / 2 / scale, t, colors, scale));
  q.restore();
}
