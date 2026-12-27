import { drag, store } from '../ui.js';
import { H, play, soundOption, toy, W } from '../fidget.js';

/** Where each switch is on the panel: three toggles, three keys, the rocker and the red button. The picture of everything on is cut along these. */
const parts = [[24, 68, 52, 122], [76, 68, 52, 122], [128, 68, 56, 122], [24, 190, 52, 60], [76, 190, 52, 60], [128, 190, 54, 60], [182, 110, 62, 112], [339, 108, 104, 118]];
export const marks = 11, step = 27;
const names = ['Toggle 1', 'Toggle 2', 'Toggle 3', 'Light key 1', 'Light key 2', 'Light key 3', 'Rocker switch'];
const kinds = ['toggle', 'toggle', 'toggle', 'key', 'key', 'key', 'rocker'];
/** Seven switches and the dial's mark, from what was saved. */
export const readPanel = saved => ({
  on: Array.isArray(saved?.on) && saved.on.length === names.length ? saved.on.map(Boolean) : [true, false, false, false, true, false, false],
  dial: Number.isInteger(saved?.dial) && saved.dial >= 0 && saved.dial < marks ? saved.dial : 3,
});
const box = (x, y, width, height) => `left:${x / 20}rem;top:${y / 20}rem;width:${width / 20}rem;height:${height / 20}rem`;
const places = [25, 77, 129].map(x => box(x, 70, 50, 100)).concat([25, 77, 129].map(x => box(x, 190, 50, 54)), box(188, 116, 56, 100));

export default {
  id: 'switches', name: 'Switch Panel',
  html: `<canvas class="full" aria-hidden="true"></canvas>${names.map((name, i) => `<button type="button" class="switch" aria-label="${name}" style="${places[i]}"></button>`).join('')}<div class="switch dial" role="slider" tabindex="0" aria-label="Dial" aria-valuemin="0" aria-valuemax="${marks - 1}" style="${box(248, 116, 90, 90)}"></div><button type="button" class="switch red" aria-label="Red button" style="${box(345, 122, 88, 88)}"></button>`,
  run(card, app) {
    const canvas = card.querySelector('canvas'), buttons = [...card.querySelectorAll('.switch:not(.dial,.red)')], dial = card.querySelector('.dial'), red = card.querySelector('.red');
    const panel = readPanel(store.get('switches', null));
    let pressed = false, turn = null;
    const motion = toy(canvas, ['SwitchesOff', 'SwitchesOn', 'SwitchesDial'], {
      step: () => false,
      draw(c, { SwitchesOff, SwitchesOn, SwitchesDial }) {
        c.drawImage(SwitchesOff, 0, 0, W, H);
        [...panel.on, pressed].forEach((on, i) => {
          if (!on) return;
          const [x, y, width, height] = parts[i];
          c.drawImage(SwitchesOn, x * 2, y * 2, width * 2, height * 2, x, y, width, height);
        });
        c.beginPath(); c.arc(293, 161, 42, 0, 7); c.clip();
        c.drawImage(SwitchesDial, panel.dial % 4 * 232, Math.floor(panel.dial / 4) * 232, 232, 232, 235, 102, 116, 116);
      },
    });
    const show = () => {
      buttons.forEach((button, i) => button.setAttribute('aria-pressed', panel.on[i]));
      dial.setAttribute('aria-valuenow', panel.dial);
      motion.paint();
    };
    const save = () => store.set('switches', panel);
    const click = mark => { if (mark === panel.dial) return; panel.dial = mark; play('detent'); show(); };
    const push = down => { if (down === pressed) return; pressed = down; play(down ? 'buttonDown' : 'buttonUp'); show(); };
    buttons.forEach((button, i) => { button.onclick = () => { panel.on[i] = !panel.on[i]; play(kinds[i] + (panel.on[i] ? 'On' : 'Off')); show(); save(); }; });
    const angleOf = event => { const area = dial.getBoundingClientRect(); return Math.atan2(event.clientY - area.top - area.height / 2, event.clientX - area.left - area.width / 2) * 180 / Math.PI; };
    drag(dial, event => { turn = { finger: angleOf(event), angle: panel.dial * step, far: 0 }; }, event => {
      const finger = angleOf(event), by = finger - turn.finger, near = by - 360 * Math.round(by / 360);
      turn.finger = finger;
      turn.far += Math.abs(near);
      turn.angle = Math.max(0, Math.min((marks - 1) * step, turn.angle + near));
      click(Math.round(turn.angle / step));
    }, () => {
      // A tap moves it on by one mark.
      if (turn.far < 4) click((panel.dial + 1) % marks);
      turn = null;
      save();
    });
    dial.onkeydown = event => {
      const by = { ArrowRight: 1, ArrowUp: 1, ArrowLeft: -1, ArrowDown: -1 }[event.key];
      if (!by) return;
      event.preventDefault();
      click(Math.max(0, Math.min(marks - 1, panel.dial + by)));
      save();
    };
    drag(red, () => push(true), () => {}, () => push(false));
    red.onkeydown = event => { if (event.key === ' ' || event.key === 'Enter') push(true); };
    red.onkeyup = red.onblur = () => push(false);
    show();
    return { show: motion.show, resize: motion.paint, hide() { push(false); motion.hide(); }, remove: motion.hide, options: () => [soundOption(app)] };
  },
};
