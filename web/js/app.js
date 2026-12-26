import { el, icon, stillness, store } from './ui.js';
import weather from './cards/weather.js';
import timer from './cards/timer.js';
import btc from './cards/bitcoin.js';
import radio from './cards/radio.js';
import sweets from './cards/sweets.js';
import qr from './cards/qrmaker.js';
import clocks from './cards/clocks.js';
import calculator from './cards/calculator.js';
import notepad from './cards/notepad.js';
import blockfall from './cards/blockfall.js';
import minefield from './cards/minefield.js';
import golf from './cards/golf.js';
import life from './cards/life.js';
import converter from './cards/converter.js';
import dice from './cards/dice.js';
import beatbox from './cards/beatbox.js';
import mixer from './cards/mixer.js';
import moon from './cards/moon.js';
import stamps from './cards/stamps.js';
import mempool from './cards/mempool.js';
import bay from './cards/bay.js';
import honey from './cards/honey.js';
import { arrange, gripMark } from './arrange.js';
import { overview } from './overview.js';
import { moveCard, swapCards, pagesOf, returnCard, savedOrder } from './order.js';

const cards = [weather, timer, btc, radio, sweets, qr, clocks, calculator, notepad, blockfall, minefield, golf, life, converter, dice,
  beatbox, mixer, moon, stamps, mempool, bay, honey];
const byId = Object.fromEntries(cards.map(card => [card.id, card]));
// The third value names a picture in materials/, with its swatch in img/.
const themes = {
  Default: ['#08090c', '#ff9f0a'],
  'Deep Ocean': ['linear-gradient(135deg,#132a49,#126270)', '#63e4da'],
  Pine: ['linear-gradient(135deg,#0c302f,#28614e)', '#78e5b1'],
  Vaporwave: ['linear-gradient(135deg,#263882,#4e277f 50%,#903568)', '#c0ff60'],
  Merlot: ['linear-gradient(135deg,#32172d,#792d48)', '#ffa5bc'],
  'Gold Leaf': ['#d2a748', '#7a2216', 'gold-leaf'],
  'Crushed Velvet': ['#48131e', '#f0c98a', 'crushed-velvet'],
  'Damascus Steel': ['#343b43', '#8fcaf7', 'damascus-steel'],
};

const root = document.querySelector('.app');
const $ = q => root.querySelector(q);
const pager = $('.pages'), dots = $('.dots'), sheet = $('.sheet'), toast = $('.toast');
const live = new Map();
let order = savedOrder(store.get('cards', null), cards.map(card => card.id));
let page = 0;
let back = null;
let paused = false;

const hook = (id, name) => { const card = live.get(id); try { card?.hooks[name]?.(); } catch (error) { console.error(id, error); } };

const app = {
  busy: () => root.classList.contains('open'),
  close() {
    if (!app.busy()) return;
    if (sheet.contains(document.activeElement)) document.activeElement.blur();
    root.classList.remove('open');
    $('.main-view').inert = false;
    if (back?.isConnected) back.focus({ preventScroll: true });
  },
  sheet(title, note, nodes) {
    if (!app.busy()) back = document.activeElement;
    const top = el('<div class="top"><h3 id="sheet-title"></h3><button type="button" class="done">Done</button></div>');
    top.firstElementChild.textContent = title;
    top.lastElementChild.onclick = app.close;
    const words = el('<p></p>');
    words.textContent = note;
    sheet.replaceChildren(top, words, ...nodes);
    sheet.scrollTop = 0;
    root.classList.add('open');
    // A game would play on unseen.
    for (const id of order) hook(id, 'cover');
    $('.main-view').inert = true;
    sheet.focus({ preventScroll: true });
  },
  /** A short form. `done` returns a message when an answer won't do. */
  ask({ title, note, fields, confirm, done }) {
    const form = el('<form class="ask"></form>');
    const inputs = fields.map(({ label, value = '', type = 'text', long, secret, placeholder = '' }) => {
      const row = el(`<label><span></span>${long ? '<textarea rows="4"></textarea>' : '<input autocomplete="off" autocapitalize="off" spellcheck="false">'}</label>`);
      row.firstElementChild.textContent = label;
      const input = row.lastElementChild;
      if (!long) input.type = secret ? 'text' : type === 'url' ? 'text' : type;
      if (type === 'url') input.inputMode = 'url';
      input.placeholder = placeholder;
      input.value = value;
      form.append(row);
      return input;
    });
    const problem = el('<p class="problem" role="alert"></p>');
    const send = el('<button type="submit" class="main"></button>');
    send.textContent = confirm;
    form.append(problem, send);
    form.onsubmit = event => {
      event.preventDefault();
      const message = done(inputs.map(input => input.value));
      if (message) problem.textContent = message; else app.close();
    };
    app.sheet(title, note, [form]);
    inputs[0].focus({ preventScroll: true });
  },
  toast(text, action, run) {
    clearTimeout(app.hiding);
    const words = el('<span></span>');
    words.textContent = text;
    const button = el('<button type="button"></button>');
    button.textContent = action ?? 'OK';
    button.onclick = () => { toast.hidden = true; run?.(); };
    toast.replaceChildren(words, button);
    toast.hidden = false;
    app.hiding = setTimeout(() => { toast.hidden = true; }, run ? 8000 : 5000);
  },
  /** Brings a card's page into view. */
  reveal(id) { const at = order.indexOf(id); if (at >= 0) go(Math.floor(at / 3)); },
};

function go(to, smooth = true) {
  pager.scrollTo({ left: to * pager.clientWidth, behavior: smooth && !stillness() ? 'smooth' : 'instant' });
}

/** Tells cards when they come into view or leave it, so nothing loads or plays on out of sight. */
function settle(force) {
  const count = dots.childElementCount;
  const now = Math.min(count - 1, Math.max(0, Math.round(pager.scrollLeft / Math.max(1, pager.clientWidth))));
  if (now === page && !force) return;
  page = now;
  store.set('page', page);
  [...dots.children].forEach((dot, i) => dot.classList.toggle('on', i === page));
  dots.setAttribute('aria-label', `Page ${page + 1} of ${count}, show all pages`);
  order.forEach((id, i) => hook(id, Math.floor(i / 3) === page && !paused ? 'show' : 'hide'));
}

/** What dragging a card and the page overview need to know. */
const shell = {
  root, pager, dots, go,
  get order() { return order; },
  get page() { return page; },
  node: id => live.get(id)?.node,
  name: id => byId[id].name,
  busy: () => app.busy() || !!$('.ghost'),
  leave: to => go(to, false),
  opened() { paused = true; settle(true); },
  closed() { paused = false; settle(true); },
  move(id, to) { change(moveCard(order, order.indexOf(id), to), Math.floor(to / 3)); },
};

const all = overview(shell, pagesOf);

function build(card) {
  const node = el(`<article class="card ${card.id}"><button type="button" class="head">${gripMark}<h2>${card.name}</h2>${icon.chevron}</button>${card.html}</article>`);
  node.setAttribute('aria-label', card.name);
  const head = node.querySelector('.head');
  head.setAttribute('aria-label', card.name + ', card options');
  const grip = head.querySelector('.grip');
  head.onclick = () => { if (!grip.dragged) menu(card); };
  arrange(grip, card.id, shell);
  return node;
}

/** Shows the saved order. Cards that stay keep their state. */
function layout(show = page) {
  for (const [id, card] of live) {
    if (order.includes(id)) continue;
    try { card.hooks.remove?.(); } catch (error) { console.error(id, error); }
    card.node.remove();
    live.delete(id);
  }
  const pages = pagesOf(order);
  pager.replaceChildren(...pages.map((ids, i) => {
    const section = el(`<section class="page" aria-label="Page ${i + 1} of ${pages.length}"></section>`);
    for (const id of ids) {
      if (!live.has(id)) live.set(id, { node: build(byId[id]), hooks: {} });
      section.append(live.get(id).node);
    }
    if (!ids.length) {
      const empty = el('<button type="button" class="bare">Add a card</button>');
      empty.onclick = addCards;
      section.append(empty);
    }
    return section;
  }));
  // A card starts once it is on the page, where it can measure itself.
  for (const [id, card] of live) {
    if (card.started) continue;
    card.started = true;
    try { card.hooks = byId[id].run(card.node, app) ?? {}; } catch (error) { console.error(id, error); }
  }
  dots.replaceChildren(...pages.map(() => el('<span><i></i></span>')));
  dots.classList.toggle('many', pages.length > 6);
  go(Math.min(show, pages.length - 1), false);
  settle(true);
}

function change(next, show) {
  order = next;
  store.set('cards', order);
  layout(show);
}

function menu(card) {
  const at = order.indexOf(card.id);
  const option = (title, off, run, stays) => {
    const button = el('<button type="button" class="opt"></button>');
    button.textContent = title;
    button.disabled = off;
    button.onclick = () => { if (!stays) app.close(); run(); };
    return button;
  };
  const move = by => () => {
    const next = swapCards(order, at, by);
    change(next, Math.floor(next.indexOf(card.id) / 3));
  };
  const remove = () => {
    change(order.filter(id => id !== card.id));
    // Other cards may have come or moved before Undo.
    app.toast(card.name + ' removed', 'Undo', () => change(returnCard(order, card.id, at)));
  };
  app.sheet(card.name, '', [
    ...(live.get(card.id).hooks.options?.() ?? []).map(([title, run]) => option(title, false, run, true)),
    option('Move up', at === 0, move(-1)),
    option('Move down', at === order.length - 1, move(1)),
    option('Move to the page before', at < 3, move(-3)),
    option('Move to the next page', Math.floor(at / 3) === Math.floor((order.length - 1) / 3), move(3)),
    option('Remove card', false, remove),
  ]);
}

function addCards() {
  const rest = cards.filter(card => !order.includes(card.id));
  app.sheet('Add a card', rest.length ? 'New cards go on the last page.' : 'Every card is already on a page. Remove one from its own menu.', rest.map(card => {
    const button = el('<button type="button" class="opt"></button>');
    button.textContent = card.name;
    button.onclick = () => { app.close(); change([...order, card.id], Math.floor(order.length / 3)); };
    return button;
  }));
}

function paint(name) {
  const [background, accent, material = ''] = themes[name];
  root.style.setProperty('--bg', background + (material && ` url(materials/${material}.webp) 50% 0`));
  root.style.setProperty('--accent', accent);
  root.style.setProperty('--barink', name === 'Default' ? '#fff' : accent);
  root.classList.toggle('themed', name !== 'Default');
  root.classList.toggle('material', !!material);
  root.dataset.material = material;
}

function chooseTheme() {
  const grid = el('<div class="sw"></div>');
  const now = store.get('theme', 'Default');
  for (const [name, [background, , material]] of Object.entries(themes)) {
    const button = el('<button type="button"><i></i><span></span></button>');
    button.firstElementChild.style.background = material ? `url(img/${material}.webp)` : background;
    button.lastElementChild.textContent = name;
    button.setAttribute('aria-pressed', name === now);
    button.onclick = () => {
      store.set('theme', name);
      paint(name);
      for (const other of grid.children) other.setAttribute('aria-pressed', other === button);
    };
    grid.append(button);
  }
  app.sheet('Themes', 'Cards with their own artwork keep it.', [grid]);
}

/** Every measurement in the cards is in rem, a tenth of a card 22.4 rem wide. */
function fit() {
  const width = pager.clientWidth, height = pager.clientHeight;
  if (!width || !height) return;
  const beside = width > height * 1.2;
  root.classList.toggle('beside', beside);
  const card = beside ? Math.min((width - 48) / 3, (height - 8) * 1.6, 600)
    : Math.max(Math.min(width - 28, 300), Math.min(width - 28, (height - 24) / 3 * 1.6, 600));
  document.documentElement.style.fontSize = card / 22.4 + 'px';
  // Centers a full page. Pages with fewer cards start from the same place.
  root.style.setProperty('--lead', Math.max(0, beside ? (width - card * 3 - 24) / 2 : (height - card / 1.6 * 3 - 22) / 2) + 'px');
  go(page, false);
  for (const id of order) hook(id, 'resize');
  all.size();
}

// A theme that has since been removed becomes the default.
if (!themes[store.get('theme', 'Default')]) store.set('theme', 'Default');
paint(store.get('theme', 'Default'));
$('.th').onclick = chooseTheme;
$('.add').onclick = addCards;
dots.onclick = all.open;
$('.shade').onclick = app.close;
root.addEventListener('keydown', event => {
  if (event.key === 'Escape') return app.close();
  const by = { ArrowRight: 1, ArrowLeft: -1 }[event.key];
  if (by && !app.busy() && !event.target.closest('input,textarea,select')) go(page + by);
});
page = store.get('page', 0);
layout();
new ResizeObserver(fit).observe(pager);
fit();
let resting;
pager.addEventListener('scroll', () => { clearTimeout(resting); resting = setTimeout(settle, 90); }, { passive: true });
document.addEventListener('visibilitychange', () => {
  order.forEach((id, i) => { if (Math.floor(i / 3) === page && !paused) hook(id, document.hidden ? 'hide' : 'show'); });
});
setInterval(() => { if (!document.hidden && !paused) order.slice(page * 3, page * 3 + 3).forEach(id => { if (['weather', 'btc', 'moon', 'mempool'].includes(id)) hook(id, 'show'); }); }, 30_000);

// The keyboard covers the bottom of the screen, so forms move up by its height.
window.visualViewport?.addEventListener('resize', () => {
  const covered = Math.max(0, innerHeight - visualViewport.height - visualViewport.offsetTop);
  root.style.setProperty('--keyboard', (covered > 80 ? covered : 0) + 'px');
});

// Asks the browser not to clear notes when space runs low.
navigator.storage?.persist?.().catch(() => {});

if ('serviceWorker' in navigator) {
  const replaced = !!navigator.serviceWorker.controller;
  navigator.serviceWorker.register('sw.js', { updateViaCache: 'none' }).then(registration => {
    document.addEventListener('visibilitychange', () => { if (!document.hidden) registration.update().catch(() => {}); });
  }).catch(() => {});
  navigator.serviceWorker.addEventListener('controllerchange', () => {
    if (replaced) app.toast('A new version is ready', 'Reload', () => location.reload());
  });
}

const installed = navigator.standalone || matchMedia('(display-mode: standalone)').matches;
if (navigator.standalone === false && !installed && !store.get('hinted', false)) {
  store.set('hinted', true);
  app.toast('To install, tap Share, then Add to Home Screen', 'OK', () => {});
}
