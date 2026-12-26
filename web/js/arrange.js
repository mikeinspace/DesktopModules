// Dragging a card by its grip. The card menu offers the same moves without dragging.
import { clamp, drag, icon, picture } from './ui.js';
import { room } from './order.js';

const edge = 30;
const pause = 600;

/** The copy of a card that follows the finger. */
function lift(node) {
  const box = node.getBoundingClientRect(), ghost = picture(node);
  ghost.classList.add('ghost');
  Object.assign(ghost.style, { left: box.left + 'px', top: box.top + 'px' });
  return ghost;
}

/**
 * Lets a grip move its card. `shell` gives the current `pages` and `page`, turns to a page with `go`, finds a card's
 * `node` and the `home` page that has it, and `move`s a card from there to a place on a page.
 */
export function arrange(grip, id, shell) {
  const { root, pager, dots } = shell;
  let start = null, at, ghost, target = null, frame, due, waiting;

  const mark = to => {
    if (to === target) return;
    target?.classList.remove('landing');
    target = to;
    to?.classList.add('landing');
  };
  /** The dot under the finger, or -1. Dots are small, so the whole height of the bar counts. */
  const dotted = () => at.y <= pager.getBoundingClientRect().bottom ? -1 : [...dots.children].findIndex(dot => {
    const box = dot.getBoundingClientRect();
    return at.x >= box.left && at.x < box.right;
  });
  /** The place under the finger and what to light up there, or null where letting go changes nothing. */
  const place = () => {
    const home = shell.home(id), from = { page: home, at: shell.pages[home].cards.indexOf(id) }, dot = dotted();
    if (dot >= 0) return dot === from.page ? null : { page: dot, at: from.at, node: dots.children[dot] };
    const under = document.elementFromPoint(at.x, at.y), section = under?.closest('.page');
    if (!section) return null;
    const page = [...pager.children].indexOf(section), { cards } = shell.pages[page];
    // A still picture of a card is inert, so it is never what is under the finger.
    const card = under.closest('.card') ?? [...section.querySelectorAll('.still')].find(still => {
      const box = still.getBoundingClientRect();
      return at.x >= box.left && at.x < box.right && at.y >= box.top && at.y < box.bottom;
    });
    const to = card ? [...section.children].indexOf(card)
      // Below the last card, or on the empty place there, means the end.
      : under.closest('.bare') || at.y > section.lastElementChild.getBoundingClientRect().bottom ? cards.length - (page === from.page) : -1;
    if (to < 0 || page === from.page && to === from.at) return null;
    // A full page has no end to join, only cards to trade with.
    if (page !== from.page && to >= room) return null;
    return { page, at: to, node: card ?? section.lastElementChild };
  };
  /** Where holding still turns to, or null. */
  const turning = () => {
    const box = pager.getBoundingClientRect(), dot = dotted();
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
    mark(place()?.node ?? null);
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
    if (to) shell.move(id, to.page, to.at); else shell.go(shell.home(id));
  };
  drag(grip, event => { start = at = { x: event.clientX, y: event.clientY }; }, event => {
    if (!start) return;
    const box = pager.getBoundingClientRect();
    at = { x: clamp(event.clientX, box.left, box.right - 1), y: event.clientY };
    if (ghost || Math.hypot(at.x - start.x, at.y - start.y) < 6) return;
    const node = shell.node(id);
    ghost = lift(node);
    root.append(ghost);
    node.classList.add('lifted');
    waiting = undefined;
    document.addEventListener('keydown', cancel, true);
    frame = requestAnimationFrame(follow);
  }, (_, cancelled) => finish(!cancelled));
}

export const gripMark = `<span class="grip">${icon.grip}</span>`;
