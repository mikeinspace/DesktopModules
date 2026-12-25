// Dragging a card by its grip. The card menu offers the same moves without dragging.
import { clamp, drag, icon } from './ui.js';

const edge = 30;
const pause = 600;

/** A picture of the card that follows the finger. */
function copy(node, box) {
  const ghost = node.cloneNode(true);
  // A clone leaves out drawings and typed text.
  const drawings = node.querySelectorAll('canvas');
  ghost.querySelectorAll('canvas').forEach((canvas, i) => { if (drawings[i].width && drawings[i].height) canvas.getContext('2d').drawImage(drawings[i], 0, 0); });
  const fields = node.querySelectorAll('input,textarea,select');
  ghost.querySelectorAll('input,textarea,select').forEach((field, i) => { field.value = fields[i].value; });
  ghost.classList.add('ghost');
  ghost.inert = true;
  ghost.setAttribute('aria-hidden', 'true');
  Object.assign(ghost.style, { left: box.left + 'px', top: box.top + 'px' });
  return ghost;
}

/**
 * Lets a grip move its card. `shell` gives the current `order` and `page`, turns to a page with `go`, finds a card's
 * `node`, and `move`s a card to a place in the order.
 */
export function arrange(grip, id, shell) {
  const { root, pager, dots } = shell;
  let start = null, at, ghost, target = null, frame, due, waiting;

  const mark = to => {
    if (to === target) return;
    if (target !== null) shell.node(shell.order[target])?.classList.remove('landing');
    target = to;
    if (to !== null) shell.node(shell.order[to]).classList.add('landing');
  };
  /** The place under the finger, or null where letting go changes nothing. */
  const place = () => {
    const under = document.elementFromPoint(at.x, at.y), { order } = shell, from = order.indexOf(id);
    const dot = [...dots.children].indexOf(under?.closest('.dots button'));
    if (dot >= 0) return dot === Math.floor(from / 3) ? null : Math.min(dot * 3, order.length - 1);
    const page = under?.closest('.page');
    if (!page) return null;
    const card = under.closest('.card');
    const to = card ? order.findIndex(other => shell.node(other) === card)
      // Below the last card means the end.
      : page === pager.lastElementChild && at.y > page.lastElementChild.getBoundingClientRect().bottom ? order.length - 1 : from;
    return to < 0 || to === from ? null : to;
  };
  /** Where holding still turns to, or null. */
  const turning = () => {
    const box = pager.getBoundingClientRect();
    const dot = [...dots.children].indexOf(document.elementFromPoint(at.x, at.y)?.closest('.dots button'));
    const to = dot >= 0 ? dot : at.y > box.bottom ? shell.page : at.x < box.left + edge ? shell.page - 1 : at.x > box.right - edge ? shell.page + 1 : shell.page;
    return to === shell.page || to < 0 || to >= dots.childElementCount ? null : to;
  };
  const follow = now => {
    ghost.style.transform = `translate(${at.x - start.x}px,${at.y - start.y}px) scale(1.03)`;
    const to = turning();
    if (to !== waiting) { waiting = to; due = now + pause; }
    if (to !== null && now >= due) { shell.go(to); waiting = undefined; }
    // Cards on a short phone can run past the bottom of the page.
    const box = pager.getBoundingClientRect(), page = pager.children[shell.page];
    if (at.y < box.bottom) page.scrollTop += at.y < box.top + 2 * edge ? -5 : at.y > box.bottom - 2 * edge ? 5 : 0;
    mark(place());
    frame = requestAnimationFrame(follow);
  };
  const cancel = event => {
    if (event.key !== 'Escape') return;
    event.stopPropagation();
    finish(false);
  };
  const finish = drop => {
    if (!ghost) { start = null; return; }
    cancelAnimationFrame(frame);
    document.removeEventListener('keydown', cancel, true);
    const to = drop ? place() : null;
    mark(null);
    ghost.remove();
    ghost = start = null;
    shell.node(id).classList.remove('lifted');
    // Letting go of a grip is not a press of the card's header.
    grip.dragged = true;
    setTimeout(() => { grip.dragged = false; }, 50);
    if (to !== null) shell.move(id, to); else shell.go(Math.floor(shell.order.indexOf(id) / 3));
  };
  drag(grip, event => { start = at = { x: event.clientX, y: event.clientY }; }, event => {
    if (!start) return;
    const box = pager.getBoundingClientRect();
    at = { x: clamp(event.clientX, box.left, box.right - 1), y: event.clientY };
    if (ghost || Math.hypot(at.x - start.x, at.y - start.y) < 6) return;
    const node = shell.node(id);
    ghost = copy(node, node.getBoundingClientRect());
    root.append(ghost);
    node.classList.add('lifted');
    waiting = undefined;
    document.addEventListener('keydown', cancel, true);
    frame = requestAnimationFrame(follow);
  }, (_, cancelled) => finish(!cancelled));
}

export const gripMark = `<span class="grip">${icon.grip}</span>`;
