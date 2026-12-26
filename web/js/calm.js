// Moving pictures: they run while in view. With Reduce Motion they hold still, and move only for a moment after a touch.
import { stillness } from './ui.js';

export function calm(step) {
  let id = 0, last = 0, until = 0;
  const run = now => {
    const time = Math.min(0.05, Math.max(0, (now - last) / 1000));
    last = now;
    id = stillness() && now > until ? 0 : requestAnimationFrame(run);
    step(time);
  };
  const start = () => { if (!id) { last = performance.now(); id = requestAnimationFrame(run); } };
  return {
    show() { step(0); if (!stillness()) start(); },
    hide() { cancelAnimationFrame(id); id = 0; },
    poke() { until = performance.now() + 2500; start(); },
  };
}

/** Where a pointer is over a node, in the units its drawing uses. */
export function spot(event, node, width, height) {
  const box = node.getBoundingClientRect();
  return [(event.clientX - box.left) / box.width * width, (event.clientY - box.top) / box.height * height];
}
export const between = (low, high) => low + Math.random() * (high - low);
export const layer = (width, height) => Object.assign(document.createElement('canvas'), { width, height });
/** A local date as text, such as 2026-12-26. */
export const dayKey = (date = new Date()) => [date.getFullYear(), String(date.getMonth() + 1).padStart(2, '0'), String(date.getDate()).padStart(2, '0')].join('-');
