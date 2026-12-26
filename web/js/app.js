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
import { backupSheet, offerUndo } from './backup.js';
import { addPage, dropPage, find, moveCard, movePage, nameLength, pageName, removeCard, renamePage, room, savedPages, startPage } from './order.js';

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
// Versions before named pages kept one list of cards.
let pages = savedPages(store.get('pages', null), store.get('cards', null), cards.map(card => card.id));
let page = 0;
let back = null;
let paused = false;

const hook = (id, name) => { const card = live.get(id); try { card?.hooks[name]?.(); } catch (error) { console.error(id, error); } };

/** Every card on a page, in order. */
const placed = () => pages.flatMap(({ cards }) => cards);

const app = {
  busy: () => root.classList.contains('open'),
  close() {
    if (!app.busy()) return;
    if (sheet.contains(document.activeElement)) document.activeElement.blur();
    root.classList.remove('open');
    $('.main-view').inert = all.shown;
    all.behind = false;
    if (back?.isConnected) back.focus({ preventScroll: true });
    else if (all.shown) all.focus(page);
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
    for (const id of placed()) hook(id, 'cover');
    $('.main-view').inert = true;
    all.behind = true;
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
    app.undoing = false;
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
  reveal(id) { const at = find(pages, id); if (at) go(at.page); },
};

function go(to, smooth = true) {
  pager.scrollTo({ left: to * pager.clientWidth, behavior: smooth && !stillness() ? 'smooth' : 'instant' });
}

/** Tells cards when they come into view or leave it, so nothing loads or plays on out of sight. */
function settle(force) {
  const count = pages.length;
  const now = Math.min(count - 1, Math.max(0, Math.round(pager.scrollLeft / Math.max(1, pager.clientWidth))));
  if (now === page && !force) return;
  page = now;
  store.set('page', page);
  [...dots.children].forEach((dot, i) => dot.classList.toggle('on', i === page));
  title();
  pages.forEach(({ cards }, i) => { for (const id of cards) hook(id, i === page && !paused ? 'show' : 'hide'); });
}

/** Shows the page's name over the dots. */
function title() {
  const name = pageName(pages, page);
  $('.where b').textContent = name;
  $('.where').setAttribute('aria-label', `${name}, page ${page + 1} of ${pages.length}, show all pages`);
}

/** What dragging a card and the page overview need to know. */
const shell = {
  root, pager, dots, go,
  get pages() { return pages; },
  get page() { return page; },
  node: id => live.get(id)?.node,
  name: id => byId[id].name,
  busy: () => app.busy() || !!$('.ghost'),
  leave: to => go(to, false),
  opened() { paused = true; settle(true); },
  closed() { paused = false; settle(true); },
  move: (id, to, at) => put(moveCard(pages, id, to, at), id),
  edit: editPage,
  begin() { change(addPage(pages), pages.length); editPage(pages.length - 1); },
};

const all = overview(shell);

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

/** Shows the saved pages. Cards that stay keep their state. */
function layout(show = page) {
  const wanted = placed();
  for (const [id, card] of live) {
    if (wanted.includes(id)) continue;
    try { card.hooks.remove?.(); } catch (error) { console.error(id, error); }
    card.node.remove();
    live.delete(id);
  }
  pager.replaceChildren(...pages.map(({ cards: ids }, i) => {
    const section = el('<section class="page"></section>');
    section.setAttribute('aria-label', pageName(pages, i));
    for (const id of ids) {
      if (!live.has(id)) live.set(id, { node: build(byId[id]), hooks: {} });
      section.append(live.get(id).node);
    }
    if (ids.length < room) {
      const empty = el('<button type="button" class="bare">Add a card</button>');
      empty.onclick = () => addCards();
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
  go(Math.min(show, pages.length - 1), false);
  settle(true);
}

function change(next, show) {
  // Undo would lose what has changed since.
  if (app.undoing) { toast.hidden = true; app.undoing = false; }
  pages = next;
  // The older list goes only once the pages that replace it are saved.
  if (store.set('pages', pages)) store.remove('cards');
  layout(show);
  all.refresh();
}

/** Changes the pages and goes to where a card ended up. */
const put = (next, id) => change(next, find(next, id).page);

/** Says what a change did, and offers to put the pages back. */
function offerBack(words, before, at) {
  app.toast(words, 'Undo', () => change(before, at));
  app.undoing = true;
}

function option(title, off, run, stays) {
  const button = el('<button type="button" class="opt"></button>');
  button.textContent = title;
  button.disabled = off;
  button.onclick = () => { if (!stays) app.close(); run(); };
  return button;
}

function menu(card) {
  const { page: on, at } = find(pages, card.id), { cards: beside } = pages[on];
  const move = (to, place) => () => put(moveCard(pages, card.id, to, Math.min(place, pages[to].cards.length)), card.id);
  const before = on > 0 ? pageName(pages, on - 1) : 'the page before';
  const after = on < pages.length - 1 ? pageName(pages, on + 1) : 'the next page';
  app.sheet(card.name, '', [
    ...(live.get(card.id).hooks.options?.() ?? []).map(([title, run]) => option(title, false, run, true)),
    option('Move up', at === 0, move(on, at - 1)),
    option('Move down', at === beside.length - 1, move(on, at + 1)),
    option(`Move to ${before}`, on === 0, move(on - 1, at)),
    option(`Move to ${after}`, on === pages.length - 1, move(on + 1, at)),
    option('Move to a new page', beside.length === 1, () => put(startPage(pages, card.id, on), card.id)),
    option('Remove card', false, () => {
      const old = pages;
      change(removeCard(pages, card.id));
      offerBack(`${card.name} removed`, old, on);
    }),
  ]);
}

/** Pictures of every card, to put on the page in view, another with room, or a new one. */
function addCards(to = pages[page].cards.length < room ? page : null) {
  const chips = el('<div class="chips" role="group" aria-label="Page"></div>');
  const spots = pages.flatMap(({ cards }, i) => cards.length < room ? [[pageName(pages, i), i]] : []);
  for (const [name, i] of [...spots, ['New page', null]]) {
    const chip = el('<button type="button"></button>');
    chip.textContent = name;
    chip.setAttribute('aria-pressed', i === to);
    chip.onclick = () => {
      to = i;
      for (const other of chips.children) other.setAttribute('aria-pressed', other === chip);
    };
    chips.append(chip);
  }
  const add = card => {
    const old = pages, at = page, from = find(pages, card.id);
    app.close();
    if (from && from.page === to) { go(to); return; }
    put(to === null ? startPage(pages, card.id, page) : moveCard(pages, card.id, to, pages[to].cards.length), card.id);
    offerBack(`${card.name} ${from ? 'moved' : 'added'} to ${to === null ? 'a new page' : pageName(old, to)}`, old, at);
  };
  const gallery = list => {
    const grid = el('<div class="gallery"></div>');
    for (const card of list) {
      const from = find(pages, card.id);
      const button = el('<button type="button"><img alt=""><span></span></button>');
      button.firstElementChild.src = `img/cards/${card.id}.webp`;
      button.lastElementChild.textContent = card.name;
      if (from) {
        const on = el('<small></small>');
        on.textContent = `On ${pageName(pages, from.page)}`;
        button.append(on);
      }
      button.onclick = () => add(card);
      grid.append(button);
    }
    return grid;
  };
  const rest = cards.filter(card => !find(pages, card.id)), used = cards.filter(card => find(pages, card.id));
  app.sheet('Add a card', to === null ? `${pageName(pages, page)} is full, so the card starts a new page after it.` : 'Choose where it goes, then a card.', [
    chips,
    ...(rest.length ? [gallery(rest)] : []),
    ...(used.length ? [el('<h4>Already on a page</h4>'), el('<p>Choosing one moves it.</p>'), gallery(used)] : []),
  ]);
}

/** A page's name, place and removal, from the view of all pages. */
function editPage(i) {
  const input = el(`<input class="rename" aria-label="Page name" autocomplete="off" enterkeyhint="done" maxlength="${nameLength}">`);
  input.placeholder = `Page ${i + 1}`;
  input.value = pages[i].name;
  const rename = () => {
    pages = renamePage(pages, i, input.value);
    if (store.set('pages', pages)) store.remove('cards');
    pager.children[i].setAttribute('aria-label', pageName(pages, i));
    title();
    all.retitle(i);
  };
  input.oninput = rename;
  input.onkeydown = event => {
    if (event.key !== 'Enter' || event.isComposing) return;
    // The same press would open the name that focus returns to.
    event.preventDefault();
    app.close();
  };
  const chips = el('<div class="chips" role="group" aria-label="Suggested names"></div>');
  for (const name of ['Everyday', 'Money', 'Music', 'Games', 'Tools']) {
    const chip = el('<button type="button"></button>');
    chip.textContent = name;
    chip.onclick = () => { input.value = name; rename(); };
    chips.append(chip);
  }
  const shift = by => () => { change(movePage(pages, i, i + by), i + by); editPage(i + by); };
  app.sheet('Page name', '', [
    input, chips,
    option('Move page earlier', i === 0, shift(-1), true),
    option('Move page later', i === pages.length - 1, shift(1), true),
    option('Remove page', pages.length === 1, () => {
      const old = pages, name = pageName(pages, i);
      change(dropPage(pages, i), Math.max(0, i - 1));
      offerBack(`${name} removed`, old, i);
    }),
  ]);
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
  const backup = el('<button type="button" class="opt after">Backup and restore…</button>');
  backup.onclick = () => backupSheet(app);
  app.sheet('Themes', 'Cards with their own artwork keep it.', [grid, backup]);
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
  for (const id of placed()) hook(id, 'resize');
  all.size();
}

// A theme that has since been removed becomes the default.
if (!themes[store.get('theme', 'Default')]) store.set('theme', 'Default');
paint(store.get('theme', 'Default'));
$('.th').onclick = chooseTheme;
$('.add').onclick = () => addCards();
$('.where').onclick = all.open;
$('.shade').onclick = app.close;
root.addEventListener('keydown', event => {
  if (event.key === 'Escape') return app.close();
  const by = { ArrowRight: 1, ArrowLeft: -1 }[event.key];
  if (by && !app.busy() && !event.target.closest('input,textarea,select')) go(page + by);
});
page = Math.min(pages.length - 1, store.get('page', 0));
layout();
new ResizeObserver(fit).observe(pager);
fit();
let resting;
pager.addEventListener('scroll', () => { clearTimeout(resting); resting = setTimeout(settle, 90); }, { passive: true });
document.addEventListener('visibilitychange', () => {
  if (!paused) for (const id of pages[page].cards) hook(id, document.hidden ? 'hide' : 'show');
});
setInterval(() => { if (!document.hidden && !paused) pages[page].cards.forEach(id => { if (['weather', 'btc', 'moon', 'mempool'].includes(id)) hook(id, 'show'); }); }, 30_000);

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

offerUndo(app);
