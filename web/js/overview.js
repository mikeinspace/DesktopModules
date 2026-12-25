// Every page at once, as small pictures. Pinch in or tap the page dots to open it, and tap a page to go there.
import { el, picture } from './ui.js';

const gap = 14;

/**
 * `shell` gives the current `order`, `page` and `pager`, finds a card's `node` and `name`, and `leave`s for a page.
 * `opened` and `closed` pause and resume the cards behind.
 */
export function overview(shell, pagesOf) {
  const { root, pager } = shell;
  const view = el('<div class="overview" role="dialog" aria-modal="true" aria-label="All pages" hidden><div class="top"><h3>All pages</h3><button type="button" class="done">Done</button></div><div class="tiles"></div></div>');
  const tiles = view.querySelector('.tiles');
  let back = null, apart = 0, done = false;
  root.append(view);

  /** Fits every page on the screen, or lets them scroll where they would be too small. */
  const size = () => {
    if (view.hidden) return;
    const first = tiles.querySelector('.mini'), count = tiles.childElementCount;
    const wide = first.offsetWidth, tall = first.offsetHeight;
    const columns = Math.min(count, wide > tall ? 2 : 3), rows = Math.ceil(count / columns);
    const style = getComputedStyle(tiles);
    const across = (tiles.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight) - gap * (columns - 1)) / columns / wide;
    const down = (tiles.clientHeight - parseFloat(style.paddingTop) - parseFloat(style.paddingBottom) - gap * (rows - 1)) / rows / tall;
    const scale = Math.min(across, Math.max(down, across * 0.75), 0.6);
    tiles.style.gridTemplateColumns = `repeat(${columns},${wide * scale}px)`;
    tiles.style.gridAutoRows = tall * scale + 'px';
    tiles.style.setProperty('--scale', scale);
  };
  const close = () => {
    if (view.hidden) return;
    view.hidden = true;
    // A pinch that closes this is still sending its touches to the pictures, so they stay until next time.
    if (!done) tiles.replaceChildren();
    root.querySelector('.main-view').inert = false;
    if (back?.isConnected) back.focus({ preventScroll: true });
    shell.closed();
  };
  const open = () => {
    if (!view.hidden) return;
    back = document.activeElement;
    shell.opened();
    const pages = pagesOf(shell.order);
    tiles.replaceChildren(...pages.map((ids, i) => {
      const tile = el(`<div class="tile"><div class="mini" inert aria-hidden="true"></div><button type="button"></button></div>`);
      tile.firstElementChild.append(...ids.map(id => picture(shell.node(id))));
      const button = tile.lastElementChild;
      button.setAttribute('aria-label', `Page ${i + 1}: ${ids.map(shell.name).join(', ') || 'empty'}`);
      if (i === shell.page) button.setAttribute('aria-current', 'page');
      button.onclick = () => { shell.leave(i); close(); };
      return tile;
    }));
    view.hidden = false;
    root.querySelector('.main-view').inert = true;
    size();
    const now = tiles.querySelector('.tile>[aria-current]');
    now.scrollIntoView({ block: 'nearest' });
    now.focus({ preventScroll: true });
  };
  view.querySelector('.done').onclick = close;
  view.addEventListener('keydown', event => {
    if (event.key === 'Escape') { event.stopPropagation(); close(); }
  });

  // Fingers moving together open it, and apart close it.
  const distance = ({ touches: [a, b] }) => Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY);
  const watch = (node, wanted, run) => {
    node.addEventListener('touchstart', event => {
      done = false;
      apart = event.touches.length === 2 && !shell.busy() && (window.visualViewport?.scale ?? 1) < 1.05 ? distance(event) : 0;
    }, { passive: true });
    node.addEventListener('touchmove', event => {
      if (!apart || event.touches.length !== 2) return;
      const ratio = distance(event) / apart;
      if (!done && !wanted(ratio, 1.02)) return;
      // Keeps the browser from zooming the page itself.
      if (event.cancelable) event.preventDefault();
      if (!done && wanted(ratio, 0.8)) { done = true; run(); }
    }, { passive: false });
  };
  watch(pager, (ratio, limit) => ratio < limit, open);
  watch(view, (ratio, limit) => ratio > 1 / limit, close);
  return { open, close, size };
}
