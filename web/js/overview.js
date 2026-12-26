// Every page at once, as small pictures. Pinch in or tap the page's name to open it. Tap a page to go there, or its name to change it.
import { el, icon, picture } from './ui.js';
import { pageName } from './order.js';

const gap = 14;
/** The height of a name under its page. */
const label = 40;

/**
 * `shell` gives the current `pages`, `page` and `pager`, finds a card's `node` and `name`, and `leave`s for a page.
 * `edit` opens a page's settings and `begin` makes a new page. `opened` and `closed` pause and resume the cards behind.
 */
export function overview(shell) {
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
    const down = (tiles.clientHeight - parseFloat(style.paddingTop) - parseFloat(style.paddingBottom) - gap * (rows - 1) - label * rows) / rows / tall;
    const scale = Math.min(across, Math.max(down, across * 0.75), 0.6);
    tiles.style.gridTemplateColumns = `repeat(${columns},${wide * scale}px)`;
    tiles.style.gridAutoRows = tall * scale + label + 'px';
    tiles.style.setProperty('--shot', tall * scale + 'px');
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
  const title = (tile, i) => {
    const name = pageName(shell.pages, i), { cards } = shell.pages[i];
    tile.querySelector('.shot').setAttribute('aria-label', `${name}: ${cards.map(shell.name).join(', ') || 'empty'}`);
    tile.querySelector('.label').setAttribute('aria-label', `Change ${name}`);
    tile.querySelector('.label span').textContent = name;
  };
  const fill = () => {
    const fresh = el('<div class="tile"><button type="button" class="fresh">New page</button></div>');
    fresh.firstElementChild.onclick = shell.begin;
    tiles.replaceChildren(...shell.pages.map(({ cards }, i) => {
      const tile = el(`<div class="tile"><div class="mini" inert aria-hidden="true"></div><button type="button" class="shot"></button><button type="button" class="label"><span></span>${icon.pencil}</button></div>`);
      tile.firstElementChild.append(...cards.map(id => picture(shell.node(id))));
      const shot = tile.querySelector('.shot');
      shot.classList.toggle('none', !cards.length);
      if (i === shell.page) shot.setAttribute('aria-current', 'page');
      shot.onclick = () => { shell.leave(i); close(); };
      tile.querySelector('.label').onclick = () => shell.edit(i);
      title(tile, i);
      return tile;
    }), fresh);
    size();
  };
  const open = () => {
    if (!view.hidden) return;
    back = document.activeElement;
    shell.opened();
    view.hidden = false;
    root.querySelector('.main-view').inert = true;
    fill();
    const now = tiles.querySelector('[aria-current]');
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
  return {
    open, close, size,
    get shown() { return !view.hidden; },
    /** Keeps the pages behind a sheet out of reach. */
    set behind(covered) { view.inert = covered; },
    /** Shows changed pages, or only a changed name. */
    refresh() {
      if (view.hidden) return;
      const within = tiles.contains(document.activeElement);
      fill();
      if (within) this.focus(shell.page);
    },
    retitle(i) { if (!view.hidden) title(tiles.children[i], i); },
    /** Returns to a page's name after its sheet closes. */
    focus(i) { tiles.children[i].querySelector('.label').focus({ preventScroll: true }); },
  };
}
