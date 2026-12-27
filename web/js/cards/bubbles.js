import { drag, store } from '../ui.js';
import { spot } from '../calm.js';
import { canvasOf, H, play, soundOption, toy, W } from '../fidget.js';

const rows = 5, reach = 21;
/** Five rows, nine and eight bubbles in turn. The places match the sheet's pictures, and saved sheets count on the order. */
export const places = Array.from({ length: rows }, (_, row) => Array.from({ length: 9 - row % 2 }, (_, i) => ({ x: 44 + 45 * i + 22.5 * (row % 2), y: 84 + 40 * row }))).flat();

/** A sheet of bubbles. When the last one goes, a fresh sheet slides in. */
export class Sheet {
  constructor(popped = []) {
    this.ages = places.map((_, i) => popped.includes(i) ? 9 : null);
    if (!this.left) this.ages.fill(null);
    /** How far a fresh sheet has slid in, from 0 to 1. */
    this.slide = 1;
    this.wait = 0;
  }

  get left() { return this.ages.filter(age => age === null).length; }
  get popped() { return this.ages.flatMap((age, i) => age === null ? [] : [i]); }

  /** Presses along a line. Returns how many bubbles went. */
  press([x0, y0], [x, y]) {
    if (this.slide < 1 || this.wait > 0) return 0;
    const steps = Math.max(1, Math.ceil(Math.hypot(x - x0, y - y0) / 10)), before = this.left;
    for (let i = 1; i <= steps; i++) {
      const at = [x0 + (x - x0) * i / steps, y0 + (y - y0) * i / steps];
      places.forEach((place, k) => { if (this.ages[k] === null && Math.hypot(place.x - at[0], place.y - at[1]) < reach) this.ages[k] = 0; });
    }
    if (before && !this.left) this.wait = 0.55;
    return before - this.left;
  }

  /** Returns whether anything is still moving. */
  step(time) {
    let moving = false;
    this.ages = this.ages.map(age => { if (age === null || age > 0.16) return age; moving = true; return age + time; });
    if (this.wait > 0) {
      this.wait -= time;
      if (this.wait <= 0) this.slide = 0;
      return true;
    }
    if (this.slide < 1) {
      this.slide = Math.min(1, this.slide + time / 0.6);
      if (this.slide === 1) this.ages.fill(null);
      return true;
    }
    return moving;
  }

  /** A finished sheet makes way at once. */
  rest() {
    if (this.wait > 0 || this.slide < 1) this.ages.fill(null);
    this.wait = 0;
    this.slide = 1;
  }
}

export default {
  id: 'bubbles', name: 'Bubble Wrap',
  html: `${canvasOf('Bubble wrap. Tap or drag to pop it')}<div class="tally" role="status"></div>`,
  run(card, app) {
    const canvas = card.querySelector('canvas'), tally = card.querySelector('.tally');
    const sheet = new Sheet(store.get('bubbles', []));
    let from = null;
    const label = () => { const text = sheet.left ? `${sheet.left} left` : 'All popped'; if (tally.textContent !== text) tally.textContent = text; };
    const save = () => store.set('bubbles', sheet.left ? sheet.popped : []);
    const drawSheet = (c, { BubblesFull, BubblesPopped }, fresh) => {
      c.drawImage(BubblesFull, 28, 116, 840, 424, 14, 58, 420, 212);
      if (fresh) return;
      places.forEach(({ x, y }, i) => {
        const age = sheet.ages[i];
        if (age === null) return;
        c.save(); c.beginPath(); c.arc(x, y, 21.6, 0, 7); c.clip();
        c.drawImage(BubblesPopped, (x - 23) * 2, (y - 23) * 2, 92, 92, x - 23, y - 23, 46, 46);
        c.restore();
        if (age < 0.16) {
          const gone = age / 0.16;
          c.strokeStyle = `rgba(255,255,255,${0.75 * (1 - gone)})`; c.lineWidth = 3 * (1 - gone) + 0.5;
          c.beginPath(); c.arc(x, y, 17 + gone * 10, 0, 7); c.stroke();
        }
      });
    };
    const motion = toy(canvas, ['BubblesFull', 'BubblesPopped', 'BubblesPaper'], {
      step(time) {
        const waited = sheet.wait > 0, moving = sheet.step(time);
        if (waited && sheet.wait <= 0) play('sheet');
        label();
        return moving;
      },
      rest() { sheet.rest(); label(); },
      draw(c, pictures) {
        c.drawImage(pictures.BubblesPaper, 0, 0, W, H);
        if (sheet.slide === 1) return drawSheet(c, pictures);
        const along = sheet.slide ** 2 * (3 - 2 * sheet.slide);
        c.translate(-along * 470, 0); drawSheet(c, pictures);
        c.translate(470, 0); drawSheet(c, pictures, true);
      },
    });
    const press = event => {
      const to = spot(event, canvas, W, H), gone = sheet.press(from ?? to, to);
      from = to;
      for (let i = 0; i < Math.min(3, gone); i++) play('pop');
      if (gone) { label(); save(); motion.wake(); }
    };
    drag(canvas, press, press, () => { from = null; });
    label();
    return { show: motion.show, resize: motion.paint, hide: motion.hide, remove: motion.hide, options: () => [soundOption(app)] };
  },
};
