import { drag, fitCanvas, icon, roundRect, stillness, store } from '../ui.js';

/** Distances are in course units. The green is 412 by 172 with a 10-unit wooden rim. */
const width = 412, height = 172, rim = 10, radius = 7, sandWidth = 36, sandHeight = 20, longest = 110;
export const course = [
  { ball: [60, 86], cup: [340, 86], walls: [], par: 2 },
  { ball: [52, 126], cup: [352, 46], sand: [206, 136], walls: [[196, 10, 18, 80], [286, 92, 18, 70]], par: 2 },
  { ball: [48, 86], cup: [362, 86], sand: [206, 36], walls: [[130, 50, 18, 72], [264, 50, 18, 72]], par: 3 },
  { ball: [52, 42], cup: [60, 132], sand: [352, 86], walls: [[10, 78, 262, 18]], par: 3 },
  { ball: [52, 86], cup: [356, 86], sand: [290, 86], walls: [[176, 10, 18, 56], [176, 106, 18, 56]], par: 2 },
  { ball: [46, 136], cup: [366, 36], sand: [150, 40], walls: [[110, 62, 18, 100], [200, 10, 18, 100], [290, 62, 18, 100]], par: 3 },
  { ball: [52, 86], cup: [320, 86], sand: [130, 130], walls: [[270, 44, 18, 84], [270, 44, 80, 18]], par: 2 },
  { ball: [52, 46], cup: [356, 126], sand: [206, 86], walls: [[120, 10, 18, 60], [274, 102, 18, 60]], par: 2 },
  { ball: [60, 132], cup: [206, 58], sand: [330, 130], walls: [[150, 20, 18, 80], [244, 20, 18, 80], [150, 100, 40, 18]], par: 3 },
];

export function limited([x, y]) {
  const length = Math.hypot(x, y);
  return length > longest ? [x * longest / length, y * longest / length] : [x, y];
}

/** One ball on one hole. Fixed steps make every putt repeatable. */
export class Green {
  constructor(hole) { this.hole = hole; [this.x, this.y] = hole.ball; this.dx = this.dy = 0; }
  /** The ball leaves in the opposite direction to the pull. */
  putt(pull) { [this.dx, this.dy] = limited(pull).map(part => -part * 0.105); }
  #blocked(x, y) {
    const edge = rim + radius;
    return x < edge || x > width - edge || y < edge || y > height - edge
      || this.hole.walls.some(([left, top, w, h]) => x > left - radius && x < left + w + radius && y > top - radius && y < top + h + radius);
  }
  /** A sixtieth of a second, in quarters so a fast ball can't pass through a wall or over the cup. */
  step() {
    const { cup, sand } = this.hole;
    const pace = Math.hypot(this.dx, this.dy);
    for (let i = 0; i < 4; i++) {
      const x = this.x + this.dx / 4;
      if (this.#blocked(x, this.y)) this.dx *= -0.85; else this.x = x;
      const y = this.y + this.dy / 4;
      if (this.#blocked(this.x, y)) this.dy *= -0.85; else this.y = y;
      if ((this.x - cup[0]) ** 2 + (this.y - cup[1]) ** 2 < 121 && pace < 8.5) {
        [this.x, this.y] = cup;
        this.dx = this.dy = 0;
        return 'holed';
      }
    }
    const slow = sand && ((this.x - sand[0]) / sandWidth) ** 2 + ((this.y - sand[1]) / sandHeight) ** 2 < 1 ? 0.92 : 0.985;
    this.dx *= slow;
    this.dy *= slow;
    if (Math.hypot(this.dx, this.dy) >= 0.16) return 'rolling';
    this.dx = this.dy = 0;
    return 'resting';
  }
}

export function score(putts, par) {
  if (putts === 1) return 'Hole in one!';
  return putts < par ? `In for ${putts}, birdie` : putts === par ? `In for ${putts}, par` : `In for ${putts}, par ${par}`;
}

export default {
  id: 'golf', name: 'Pocket Golf',
  html: `<div class="body"><div class="green"><canvas role="img"></canvas><div class="fin" hidden><span></span><button type="button"></button></div></div><div class="row"><b class="hole"></b><span class="par"></span><span class="putts" role="status"></span><button type="button" class="again" aria-label="New round">${icon.undo}</button></div></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    const canvas = $('canvas');
    let index = 0, putts = 0, rounds = [], best = store.get('golf.best', 0), green = new Green(course[0]), pull = null, rolling = 0;
    const holed = () => rounds.length > index;
    const over = () => rounds.length === course.length;

    const draw = () => {
      const c = fitCanvas(canvas, width, height);
      const { cup, sand, walls, par } = green.hole;
      const box = (x, y, w, h, r, fill) => { roundRect(c, x, y, w, h, r); c.fillStyle = fill; c.fill(); };
      const disc = (x, y, r, fill) => { c.beginPath(); c.arc(x, y, r, 0, 7); c.fillStyle = fill; c.fill(); };
      box(0, 0, width, height, 16, '#7a4a22');
      roundRect(c, 3, 3, width - 6, height - 6, 14);
      c.strokeStyle = '#b47a42'; c.lineWidth = 2; c.stroke();
      c.save();
      roundRect(c, rim, rim, width - 2 * rim, height - 2 * rim, 8);
      c.clip();
      c.fillStyle = '#5fb551'; c.fillRect(0, 0, width, height);
      c.fillStyle = '#6cc25c';
      for (let i = 1; i < 8; i += 2) c.fillRect(rim + i * 49, 0, 49, height);
      if (sand) {
        c.beginPath(); c.ellipse(sand[0], sand[1], sandWidth, sandHeight, 0, 0, 7);
        c.fillStyle = '#ecd79a'; c.fill(); c.strokeStyle = '#d3b970'; c.lineWidth = 3; c.stroke();
      }
      for (const [x, y, w, h] of walls) {
        box(x, y + 4, w, h, 4, '#2c7431');
        box(x, y, w, h, 4, '#a4642f');
        roundRect(c, x + 1, y + 1, w - 2, h - 2, 3); c.strokeStyle = '#6b3c17'; c.lineWidth = 2; c.stroke();
      }
      disc(cup[0], cup[1], 11, '#17351b');
      if (pull && Math.hypot(...pull) > 8) {
        c.beginPath();
        c.moveTo(green.x - pull[0] * 0.25, green.y - pull[1] * 0.25);
        c.lineTo(green.x - pull[0] * 1.3, green.y - pull[1] * 1.3);
        c.strokeStyle = '#fff'; c.lineWidth = 4; c.lineCap = 'round'; c.setLineDash([0.5, 9]); c.stroke(); c.setLineDash([]);
      }
      c.restore();
      if (!holed()) disc(green.x + 2, green.y + 3, radius, '#00000047');
      disc(green.x, green.y, holed() ? 5 : radius, '#fff');
      c.beginPath(); c.moveTo(...cup); c.lineTo(cup[0], cup[1] - 32);
      c.strokeStyle = '#fff'; c.lineWidth = 3; c.lineCap = 'round'; c.stroke();
      c.beginPath(); c.moveTo(cup[0], cup[1] - 34); c.lineTo(cup[0] + 22, cup[1] - 27); c.lineTo(cup[0], cup[1] - 19);
      c.fillStyle = '#ff4b3a'; c.fill();
      $('.hole').textContent = `Hole ${index + 1} of ${course.length}`;
      $('.par').textContent = holed() ? '' : 'Par ' + par;
      $('.putts').textContent = holed() ? score(putts, par) : putts === 1 ? '1 putt' : putts + ' putts';
      $('.fin').hidden = !holed();
      $('.fin span').textContent = over() ? `${rounds.reduce((a, b) => a + b, 0)} putts · Best ${best}` : '';
      $('.fin button').textContent = over() ? 'New round' : 'Next hole';
      canvas.setAttribute('aria-label', `Putting green, hole ${index + 1}. Drag back from the ball and let go to putt.`);
    };
    const settle = result => {
      rolling = 0;
      if (result !== 'holed') return;
      rounds.push(putts);
      if (!over()) return;
      const total = rounds.reduce((a, b) => a + b, 0);
      best = best ? Math.min(best, total) : total;
      store.set('golf.best', best);
    };
    const putt = () => {
      green.putt(pull);
      putts += 1;
      let last = performance.now(), owed = 0;
      if (stillness()) { let result; do result = green.step(); while (result === 'rolling'); return settle(result); }
      const frame = now => {
        owed = Math.min(6, owed + Math.max(0, now - last) * 0.06);
        last = now;
        for (; owed >= 1; owed--) {
          const result = green.step();
          if (result !== 'rolling') { settle(result); return draw(); }
        }
        draw();
        rolling = requestAnimationFrame(frame);
      };
      rolling = requestAnimationFrame(frame);
    };
    const tee = hole => { cancelAnimationFrame(rolling); rolling = 0; putts = 0; index = hole; green = new Green(course[hole]); draw(); };
    const restart = () => { rounds = []; tee(0); };
    let start;
    drag(canvas, event => { start = rolling || holed() ? null : [event.clientX, event.clientY]; }, event => {
      if (!start) return;
      const scale = width / canvas.getBoundingClientRect().width;
      pull = limited([(event.clientX - start[0]) * scale, (event.clientY - start[1]) * scale]);
      draw();
    }, (_, cancelled) => {
      // A tap or a tiny pull isn't a putt.
      if (pull && !cancelled && Math.hypot(...pull) > 8) putt();
      pull = null;
      draw();
    });
    $('.fin button').onclick = () => over() ? restart() : tee(index + 1);
    $('.again').onclick = restart;
    return { show: draw, resize: draw, remove: () => cancelAnimationFrame(rolling) };
  },
};
