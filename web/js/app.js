import { el, icon, picture, stillness, store } from './ui.js';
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
import lava from './cards/lava.js';
import zen from './cards/zen.js';
import rain from './cards/rain.js';
import tank from './cards/tank.js';
import painting from './cards/paint.js';
import pixels from './cards/pixels.js';
import spin from './cards/spin.js';
import synth from './cards/synth.js';
import tip from './cards/tip.js';
import compass from './cards/compass.js';
import level from './cards/level.js';
import wayback from './cards/wayback.js';
import tuner from './cards/tuner.js';
import magnifier from './cards/magnifier.js';
import eight from './cards/eight.js';
import fortune from './cards/fortune.js';
import photoframe from './cards/photoframe.js';
import paintchips from './cards/paintchips.js';
import crossword from './cards/crossword.js';
import cryptogram from './cards/cryptogram.js';
import sudoku from './cards/sudoku.js';
import memory from './cards/memory.js';
import sliding from './cards/sliding.js';
import whitepaper from './cards/whitepaper.js';
import stackreader from './cards/stackreader.js';
import pepe from './cards/pepe.js';
import sahur from './cards/sahur.js';
import selfie from './cards/selfie.js';
import launch from './cards/launch.js';
import internet from './cards/internet.js';
import gita from './cards/gita.js';
import sunclock from './cards/sunclock.js';
import metronome from './cards/metronome.js';
import starmap from './cards/starmap.js';
import peaks from './cards/peaks.js';
import artcard from './cards/artcard.js';
import musicbox from './cards/musicbox.js';
import typewriter from './cards/typewriter.js';
import bubbles from './cards/bubbles.js';
import cradle from './cards/cradle.js';
import switches from './cards/switches.js';
import pinart from './cards/pinart.js';
import beads from './cards/beads.js';
import filings from './cards/filings.js';
import slime from './cards/slime.js';
import asmr from './cards/asmr.js';
import nixie from './cards/nixie.js';
import cardfile from './cards/cardfile.js';
import beeper from './cards/beeper.js';
import labels from './cards/labels.js';
import ticker from './cards/ticker.js';
import telegraph from './cards/telegraph.js';
import knobs from './cards/knobs.js';
import leaky from './cards/leaky.js';
import bagatelle from './cards/bagatelle.js';
import ferry from './cards/ferry.js';
import escape from './cards/escape.js';
import gist from './cards/gist.js';
import figures from './cards/figures.js';
import presidents from './cards/presidents.js';
import ministers from './cards/ministers.js';
import trivia from './cards/trivia.js';
import goodword from './cards/goodword.js';
import elements from './cards/elements.js';
import flash from './cards/flash.js';
import phrases from './cards/phrases.js';
import globe from './cards/globe.js';
import orrery from './cards/orrery.js';
import pourover from './cards/pourover.js';
import breathe from './cards/breathe.js';
import mate from './cards/mate.js';
import pi from './cards/pi.js';
import primes from './cards/primes.js';
import cat from './cards/cat.js';
import physics from './cards/physics.js';
import biology from './cards/biology.js';
import chemistry from './cards/chemistry.js';
import codes from './cards/codes.js';
import { arrange, gripMark } from './arrange.js';
import { overview } from './overview.js';
import { backupSheet, offerUndo } from './backup.js';
import { offerMissing, offlineSheet } from './offline.js';
import { addCard, addPage, addPages, dropPage, find, findWorkspace, moveCard, movePage, nameLength, pageName, removeCard, renamePage, room, savedPages, startPage } from './order.js';
import { categories, search, workspaces } from './workspaces.js';

// A first run starts with these. The rest wait in the picker.
const starters = [weather, timer, btc, radio, sweets, qr, clocks, calculator, notepad, blockfall, minefield, golf, life, converter, dice,
  beatbox, mixer, moon, stamps, mempool, bay, honey];
const cards = [...starters, lava, zen, rain, tank, painting, pixels, spin, synth, tip, eight, fortune, photoframe, paintchips, crossword, cryptogram, sudoku, memory, sliding,
  whitepaper, stackreader, pepe, sahur, selfie, launch, internet,
  sunclock, metronome, starmap, peaks, musicbox, gita, artcard, typewriter,
  bubbles, cradle, switches, pinart, beads, filings, slime,
  nixie, cardfile, beeper, labels, ticker, telegraph, knobs, leaky, bagatelle, ferry, escape,
  compass, level, wayback, magnifier, tuner, gist, goodword, elements, flash, phrases, globe, orrery, pourover, breathe, mate,
  figures, presidents, ministers, trivia,
  pi, primes, cat, physics, biology, chemistry, codes, asmr];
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
// A card can use the same class name, so this is found before there are any cards.
const where = $('.where'), running = $('.running'), spots = $('.spots');
const live = new Map();
// Versions before named pages kept one list of cards.
let pages = savedPages(store.get('pages', null), store.get('cards', starters.map(card => card.id)), cards.map(card => card.id));
let page = 0;
let back = null;
let paused = false;
/** A phone on its side shows one large card at a time. */
let solo = false;
/** The card last touched, which stays in view when the phone turns. */
let touched = null;

const hook = (id, name) => { const card = live.get(id); try { card?.hooks[name]?.(); } catch (error) { console.error(id, error); } };

/** The page that has a card itself. Any other page with the card shows a still picture of it until it comes into view. */
const home = id => [...pager.children].indexOf(live.get(id).node.parentNode);

const app = {
  busy: () => root.classList.contains('open'),
  close() {
    if (!app.busy()) return;
    if (sheet.contains(document.activeElement)) document.activeElement.blur();
    root.classList.remove('open');
    // A video would play on unseen.
    for (const frame of sheet.querySelectorAll('iframe')) frame.remove();
    $('.main-view').inert = all.shown;
    all.behind = false;
    if (back?.isConnected) back.focus({ preventScroll: true });
    else if (all.shown) all.focus(page);
  },
  /** `up` is the name of the sheet this one came from and how to return to it. */
  sheet(title, note, nodes, up) {
    if (!app.busy()) back = document.activeElement;
    const top = el('<div class="top"><h3 id="sheet-title"></h3><button type="button" class="done">Done</button></div>');
    top.firstElementChild.textContent = title;
    top.lastElementChild.onclick = app.close;
    const heading = up ? [top.firstElementChild] : [];
    if (up) {
      const button = el(`<button type="button" class="done up">${icon.back}<span></span></button>`);
      button.lastElementChild.textContent = up[0];
      button.onclick = up[1];
      top.prepend(button);
    }
    const words = el('<p></p>');
    words.textContent = note;
    sheet.replaceChildren(top, ...heading, words, ...nodes);
    sheet.scrollTop = 0;
    root.classList.add('open');
    // A game would play on unseen.
    for (const id of live.keys()) hook(id, 'cover');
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
  /** Stays long enough to read, or to undo something. It sits on the bar at the bottom, to keep off the cards. */
  toast(text, action, run, seconds = !run ? Math.max(3, text.length * 0.06) : action === 'Undo' ? 5 : 8) {
    clearTimeout(app.hiding);
    app.undoing = false;
    const words = el('<span></span>');
    words.textContent = text;
    const button = el('<button type="button"></button>');
    button.textContent = action ?? 'OK';
    button.onclick = () => { toast.hidden = true; run?.(); };
    toast.replaceChildren(words, button);
    toast.hidden = false;
    app.hiding = setTimeout(() => { toast.hidden = true; }, seconds * 1000);
  },
  /** Brings a card's page into view. */
  reveal(id) {
    const at = find(pages, id);
    if (at < 0) return;
    touched = id;
    if (pages[page].cards.includes(id)) { bring(id); return; }
    // While the pages are being laid out, the card's page is the one to open on.
    if (starting) called = at; else { bring(id, at, false); go(at); }
  },
};

function go(to, smooth = true) {
  pager.scrollTo({ left: to * pager.clientWidth, behavior: smooth && !stillness() ? 'smooth' : 'instant' });
}

/** Shows one of a page's cards when the phone is on its side. A card that isn't there leaves the page where it was. */
function bring(id, on = page, smooth = true) {
  const section = pager.children[on], at = pages[on].cards.indexOf(id);
  if (solo && at >= 0) section.scrollTo({ top: at * section.clientHeight, behavior: smooth && !stillness() ? 'smooth' : 'instant' });
}

/** The dots beside a large card, one for each place on the page. */
function spot() {
  const section = pager.children[page], { cards } = pages[page], count = section.childElementCount;
  spots.hidden = !solo || count < 2;
  if (spots.hidden) return;
  const now = Math.min(count - 1, Math.round(section.scrollTop / Math.max(1, section.clientHeight)));
  if (spots.childElementCount !== count) {
    spots.replaceChildren(...Array.from({ length: count }, (_, i) => {
      const dot = el('<button type="button"><i></i></button>');
      dot.onclick = () => { const shown = pager.children[page]; shown.scrollTo({ top: i * shown.clientHeight, behavior: stillness() ? 'instant' : 'smooth' }); };
      return dot;
    }));
  }
  [...spots.children].forEach((dot, i) => {
    dot.setAttribute('aria-label', cards[i] ? byId[cards[i]].name : 'Add a card');
    if (i === now) dot.setAttribute('aria-current', 'true'); else dot.removeAttribute('aria-current');
  });
}

/** Names what is playing or counting down on other pages, in place of this page's name. */
function showRunning() {
  const wanted = [];
  for (const [id, { hooks }] of live) {
    if (pages[page].cards.includes(id)) continue;
    const now = hooks.running?.();
    if (now) wanted.push([id, now]);
  }
  for (const old of [...running.children]) if (!wanted.some(([id]) => id === old.dataset.id)) old.remove();
  for (const [id, { text, counts, stop }] of wanted) {
    let item = [...running.children].find(({ dataset }) => dataset.id === id);
    if (!item) {
      item = el(`<div${counts ? ' class="counts"' : ''}><button type="button" class="to">${counts ? icon.watch : icon.sound}<span></span></button><button type="button" class="halt">${icon.stop}</button></div>`);
      item.dataset.id = id;
      item.firstElementChild.onclick = () => app.reveal(id);
      item.lastElementChild.setAttribute('aria-label', `Stop ${byId[id].name}`);
      // Sounds come first, then countdowns.
      if (counts) running.append(item); else running.prepend(item);
    }
    item.lastElementChild.onclick = () => { stop(); showRunning(); };
    const words = item.querySelector('span');
    if (words.textContent !== text) {
      words.textContent = text;
      item.firstElementChild.setAttribute('aria-label', `${byId[id].name}${text === byId[id].name ? '' : `, ${text}`}, show card`);
    }
  }
  running.hidden = !wanted.length;
  where.classList.toggle('brief', !running.hidden);
}

/** A picture that stands in for a card on a page out of view. */
function still(id) {
  const copy = picture(live.get(id).node);
  copy.classList.add('still');
  copy.dataset.card = id;
  return copy;
}

/** Brings the pictures up to date, before a swipe can show them. */
function redraw() {
  for (const old of pager.querySelectorAll('.still')) old.replaceWith(still(old.dataset.card));
}

/** Gives the page in view its cards, in place of their pictures. */
function gather() {
  // Moving a card while it is being dragged would drop it.
  if ($('.ghost')) return;
  const section = pager.children[page];
  for (const old of section.querySelectorAll('.still')) {
    const id = old.dataset.card, { node } = live.get(id);
    node.replaceWith(still(id));
    old.replaceWith(node);
  }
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
  gather();
  spot();
  for (const id of live.keys()) hook(id, pages[page].cards.includes(id) && !paused ? 'show' : 'hide');
  showRunning();
}

/** Shows the page's name over the dots. */
function title() {
  const name = pageName(pages, page);
  where.querySelector('b').textContent = name;
  where.setAttribute('aria-label', `${name}, page ${page + 1} of ${pages.length}, show all pages`);
}

/** What dragging a card and the page overview need to know. */
const shell = {
  root, pager, dots, go, home,
  get pages() { return pages; },
  get page() { return page; },
  node: id => live.get(id)?.node,
  name: id => byId[id].name,
  busy: () => app.busy() || !!$('.ghost'),
  leave: to => go(to, false),
  opened() { paused = true; settle(true); },
  closed() { paused = false; settle(true); },
  move(id, to, at) { const from = home(id); land(moveCard(pages, id, from, to, at), from, to); },
  edit: editPage,
  begin() { change(addPage(pages), pages.length); editPage(pages.length - 1); },
};

const all = overview(shell);

function build(card) {
  const node = el(`<article class="card ${card.id}"><header class="head">${gripMark}<h2>${card.name}</h2><button type="button" class="card-menu">${icon.chevron}</button></header>${card.html}</article>`);
  node.setAttribute('aria-label', card.name);
  node.dataset.id = card.id;
  // Only the chevron opens the menu, because a tap meant for the top of a card often lands on its name.
  const chevron = node.querySelector('.card-menu');
  chevron.setAttribute('aria-label', card.name + ', card options');
  chevron.onclick = () => menu(card);
  arrange(node.querySelector('.grip'), card.id, shell);
  return node;
}

let starting = false, called = null;
/** Shows the saved pages. Cards that stay keep their state. */
function layout(show = page) {
  const place = solo ? Math.round((pager.children[page]?.scrollTop ?? 0) / Math.max(1, pager.clientHeight)) : 0;
  const wanted = pages.flatMap(({ cards }) => cards), to = Math.min(show, pages.length - 1);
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
      const { node } = live.get(id), here = i === (pages[to].cards.includes(id) ? to : find(pages, id));
      // Its picture is drawn once the card has started.
      section.append(here ? node : el(`<div class="card still" data-card="${id}"></div>`));
    }
    if (ids.length < room) {
      const empty = el('<button type="button" class="bare">Add a card</button>');
      empty.onclick = () => add();
      section.append(empty);
    }
    return section;
  }));
  // A card starts once it is on the page, where it can measure itself.
  starting = true;
  called = null;
  for (const [id, card] of live) {
    if (card.started) continue;
    card.started = true;
    try { card.hooks = byId[id].run(card.node, app) ?? {}; } catch (error) { console.error(id, error); }
  }
  starting = false;
  redraw();
  dots.replaceChildren(...pages.map(() => el('<span><i></i></span>')));
  go(called ?? to, false);
  if (solo) {
    const shown = pager.children[called ?? to];
    shown.scrollTop = place * shown.clientHeight;
    bring(touched, called ?? to, false);
  }
  settle(true);
}

/** Undo would lose what has changed since. */
function forget() {
  if (app.undoing) { toast.hidden = true; app.undoing = false; }
}

function change(next, show) {
  forget();
  pages = next;
  // The older list goes only once the pages that replace it are saved.
  if (store.set('pages', pages)) store.remove('cards');
  layout(show);
  all.refresh();
}

/** Shows a card's new page, which is one earlier if the page it left before that is gone. */
const land = (next, from, to) => change(next, to - (next.length < pages.length && from < to));

/** Says what a change did, and offers to put the pages back. */
function offerBack(words, before, at, seconds) {
  app.toast(words, 'Undo', () => change(before, at), seconds);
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
  const on = home(card.id), { cards: beside } = pages[on], at = beside.indexOf(card.id);
  const move = (to, place) => () => land(moveCard(pages, card.id, on, to, Math.min(place, pages[to].cards.length)), on, to);
  const before = on > 0 ? pageName(pages, on - 1) : 'the page before';
  const after = on < pages.length - 1 ? pageName(pages, on + 1) : 'the next page';
  app.sheet(card.name, '', [
    ...(live.get(card.id).hooks.options?.() ?? []).map(([title, run]) => option(title, false, run, true)),
    option('Move up', at === 0, move(on, at - 1)),
    option('Move down', at === beside.length - 1, move(on, at + 1)),
    option(`Move to ${before}`, on === 0, move(on - 1, at)),
    option(`Move to ${after}`, on === pages.length - 1, move(on + 1, at)),
    option('Move to a new page', beside.length === 1, () => change(startPage(pages, card.id, on, on), on + 1)),
    option('Remove card', false, () => {
      const old = pages;
      const others = pages.filter(({ cards }) => cards.includes(card.id)).length > 1;
      change(removeCard(pages, card.id, on));
      offerBack(`${card.name} removed${others ? ` from ${pageName(old, on)}` : ''}`, old, on);
    }),
  ]);
}

/** What the plus offers: cards by category, or ready-made workspaces. */
function add(tab = 'Cards') {
  const which = el('<div class="which" role="group" aria-label="What to add"></div>'), panel = el('<div class="panel"></div>');
  const choose = name => {
    for (const button of which.children) button.setAttribute('aria-pressed', button.textContent === name);
    panel.replaceChildren(...name === 'Cards' ? cardChoices() : workspaceChoices());
    sheet.scrollTop = 0;
  };
  which.append(...['Cards', 'Workspaces'].map(name => chip(name, () => choose(name))));
  choose(tab);
  const field = el(`<div class="seek">${icon.search}<input type="text" enterkeyhint="search" autocomplete="off" autocapitalize="off" autocorrect="off" spellcheck="false" aria-label="Search cards and workspaces"><button type="button" aria-label="Clear search" hidden>${icon.close}</button></div>`);
  const input = field.querySelector('input'), clear = field.lastElementChild, results = el('<div class="hits" hidden></div>');
  input.placeholder = `Search ${cards.length} cards`;
  input.oninput = () => {
    const typed = input.value.trim();
    clear.hidden = !input.value;
    which.hidden = panel.hidden = !!typed;
    results.hidden = !typed;
    if (typed) results.replaceChildren(...matches(typed));
    sheet.scrollTop = 0;
  };
  input.onkeydown = event => { if (event.key === 'Enter' && !event.isComposing) input.blur(); };
  clear.onclick = () => { input.value = ''; input.oninput(); input.focus({ preventScroll: true }); };
  app.sheet('Add or find', '', [field, which, panel, results]);
}

/** What a search finds: cards to go to, then ones to add. */
function matches(typed) {
  const found = search(typed, Object.fromEntries(cards.map(({ id, name }) => [id, name])));
  const groups = [], to = pages[page].cards.length < room ? page : null;
  const group = (title, nodes, gallery) => {
    if (!nodes.length) return;
    const section = el(`<section><h4></h4><div${gallery ? ' class="gallery"' : ''}></div></section>`);
    section.setAttribute('aria-label', title);
    section.firstElementChild.textContent = title;
    section.lastElementChild.append(...nodes);
    groups.push(section);
  };
  const placed = found.cards.filter(({ id }) => find(pages, id) >= 0);
  group('On your pages', placed.map(({ id }) => tile(id, `On ${whereabouts(id)}`, () => { app.close(); app.reveal(id); })), true);
  group('Add a card', found.cards.filter(card => !placed.includes(card)).map(({ id, category }) => tile(id, category, () => put(byId[id], to))), true);
  group('Workspaces', found.workspaces.map(spaceButton));
  const said = el('<p role="status"></p>'), count = found.cards.length + found.workspaces.length;
  said.textContent = count ? `${count} found` : 'Nothing matches. Try a name, or a kind such as Games.';
  if (count) said.className = 'aloud';
  return [said, ...groups];
}

/** A card's picture and name, to choose it by. */
function tile(id, note, run) {
  const button = el(`<button type="button"><img alt="" src="img/cards/${id}.webp"><span></span></button>`);
  button.lastElementChild.textContent = byId[id].name;
  if (note) {
    const words = el('<small></small>');
    words.textContent = note;
    button.append(words);
  }
  button.onclick = run;
  return button;
}

/** Puts a card on a page, or on a new one when `to` is null. */
function put(card, to) {
  const old = pages, at = page;
  app.close();
  touched = card.id;
  if (pages[to]?.cards.includes(card.id)) { go(to); bring(card.id, to, false); return; }
  if (to === null) change(startPage(pages, card.id, page), page + 1); else change(addCard(pages, card.id, to), to);
  offerBack(`${card.name} added to ${to === null ? 'a new page' : pageName(old, to)}`, old, at, 3);
}

function chip(name, run) {
  const button = el('<button type="button"></button>');
  button.textContent = name;
  button.onclick = run;
  return button;
}

/** The names of the pages a card is on. */
const whereabouts = id => pages.flatMap(({ cards }, i) => cards.includes(id) ? [pageName(pages, i)] : []).join(', ');

/** Pictures of every card, to put on the page in view, another with room, or a new one. */
function cardChoices() {
  let to = pages[page].cards.length < room ? page : null;
  const goal = el(`<button type="button" class="goal" aria-expanded="false"><span>Goes on</span><b></b>${icon.chevron}</button>`);
  const spots = el('<div class="chips" role="group" aria-label="Page" hidden></div>');
  const open = shown => { spots.hidden = !shown; goal.setAttribute('aria-expanded', shown); };
  const aim = (i, button) => {
    to = i;
    goal.querySelector('b').textContent = button.textContent;
    for (const other of spots.children) other.setAttribute('aria-pressed', other === button);
  };
  const free = pages.flatMap(({ cards }, i) => cards.length < room ? [i] : []);
  for (const i of [...free, null]) {
    const button = chip(i === null ? 'New page' : pageName(pages, i), () => { aim(i, button); open(false); goal.focus({ preventScroll: true }); });
    spots.append(button);
    if (i === to) aim(i, button);
  }
  goal.onclick = () => open(spots.hidden);

  const groups = Object.entries(categories).map(([name, ids]) => {
    const group = el('<section><h4></h4><div class="gallery"></div></section>');
    group.setAttribute('aria-label', name);
    group.firstElementChild.textContent = name;
    group.lastElementChild.append(...ids.map(id => {
      const on = whereabouts(id);
      return tile(id, on && `On ${on}`, () => put(byId[id], to));
    }));
    return group;
  });
  const tabs = el('<div class="chips tabs" role="group" aria-label="Category"></div>'), list = el('<div class="groups"></div>');
  tabs.append(...['All', ...Object.keys(categories)].map(name => {
    const button = chip(name, () => {
      for (const other of tabs.children) other.setAttribute('aria-pressed', other === button);
      groups.forEach(group => { group.hidden = name !== 'All' && group.getAttribute('aria-label') !== name; });
      button.scrollIntoView({ block: 'nearest', inline: 'center' });
      // Shows a category from its start, with the tabs still in view.
      sheet.scrollTop = Math.min(sheet.scrollTop, goal.offsetTop - goal.offsetHeight);
    });
    button.setAttribute('aria-pressed', name === 'All');
    return button;
  }));
  list.append(...groups);
  return [goal, spots, tabs, list];
}

function workspaceChoices() {
  const words = el('<p>Each one adds pages after yours. Nothing you’ve arranged moves.</p>');
  return [words, ...workspaces.map(spaceButton)];
}

function spaceButton(workspace) {
  const button = el('<button type="button" class="space"><span class="row"><b></b><small></small></span><span class="q"></span><span class="strip"></span></button>');
  button.querySelector('b').textContent = workspace.name;
  button.querySelector('small').textContent = findWorkspace(pages, workspace) >= 0 ? 'Added' : workspace.pages.length > 1 ? `${workspace.pages.length} pages` : '';
  button.querySelector('.q').textContent = workspace.note;
  button.querySelector('.strip').append(...workspace.pages[0].cards.map(id => {
    const image = el(`<img src="img/cards/${id}.webp">`);
    image.alt = byId[id].name;
    return image;
  }));
  button.onclick = () => preview(workspace);
  return button;
}

/** What a workspace adds, before it is added. */
function preview(workspace) {
  const { name, note, pages: fresh } = workspace, there = findWorkspace(pages, workspace);
  const rows = fresh.flatMap(({ name: title, cards }) => {
    const heading = el('<h4></h4>');
    heading.textContent = `New page: ${title}`;
    return [heading, ...cards.map(id => {
      const row = el(`<div class="entry"><img alt="" src="img/cards/${id}.webp"><div><b></b><small></small></div></div>`), on = whereabouts(id);
      row.querySelector('b').textContent = byId[id].name;
      row.querySelector('small').textContent = there >= 0 ? `On ${on}` : on ? `Also stays on ${on}` : 'New to your pages';
      return row;
    })];
  });
  const foot = el('<div class="foot"><p></p><button type="button" class="main"></button></div>');
  foot.firstElementChild.textContent = there >= 0 ? `${name} is already one of your pages.`
    : fresh.some(({ cards }) => cards.some(whereabouts)) ? 'It’s the same card on both pages, so notes and timers match.' : 'Your other pages stay as they are.';
  foot.lastElementChild.textContent = there >= 0 ? `Go to ${name}` : `Add ${name}`;
  foot.lastElementChild.onclick = () => {
    app.close();
    if (there >= 0) { go(there); return; }
    const old = pages, at = page, next = addPages(pages, fresh);
    change(next, next.length - fresh.length);
    offerBack(`${name} added`, old, at, 3);
  };
  app.sheet(name, note, [...rows, foot], ['Workspaces', () => add('Workspaces')]);
}

/** A page's name, place and removal, from the view of all pages. */
function editPage(i) {
  const input = el(`<input class="rename" aria-label="Page name" autocomplete="off" enterkeyhint="done" maxlength="${nameLength}">`);
  input.placeholder = `Page ${i + 1}`;
  input.value = pages[i].name;
  const rename = () => {
    forget();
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
  const offline = el('<button type="button" class="opt">Use offline…</button>');
  offline.onclick = () => offlineSheet(app, ['Themes', chooseTheme]);
  app.sheet('Themes', 'Cards with their own artwork keep it.', [grid, backup, offline]);
}

/** Every measurement in the cards is in rem, a tenth of a card 22.4 rem wide. */
function fit() {
  // The whole screen decides this, because the bar goes away with it.
  const alone = root.clientHeight < 500 && root.clientWidth > root.clientHeight * 1.2;
  if (alone !== solo) {
    solo = alone;
    root.classList.toggle('solo', solo);
    if (!solo) for (const section of pager.children) section.scrollTop = 0;
  }
  const width = pager.clientWidth, height = pager.clientHeight;
  if (!width || !height) return;
  const beside = solo || width > height * 1.2;
  root.classList.toggle('beside', beside);
  // A large card leaves room for the dots at its side.
  const card = solo ? Math.min((height - 28) * 1.6, width - 112) : beside ? Math.min((width - 48) / 3, (height - 8) * 1.6, 600)
    : Math.max(Math.min(width - 28, 300), Math.min(width - 28, (height - 24) / 3 * 1.6, 600));
  document.documentElement.style.fontSize = card / 22.4 + 'px';
  // Centers a full page. Pages with fewer cards start from the same place.
  root.style.setProperty('--lead', Math.max(0, beside ? (width - card * 3 - 24) / 2 : (height - card / 1.6 * 3 - 22) / 2) + 'px');
  root.style.setProperty('--space', Math.max(0, (height - card / 1.6) / 2) + 'px');
  go(page, false);
  bring(touched, page, false);
  spot();
  for (const id of live.keys()) hook(id, 'resize');
  all.size();
}

// A theme that has since been removed becomes the default.
if (!themes[store.get('theme', 'Default')]) store.set('theme', 'Default');
paint(store.get('theme', 'Default'));
$('.th').onclick = chooseTheme;
$('.add').onclick = () => add();
where.onclick = all.open;
$('.shade').onclick = app.close;
root.addEventListener('keydown', event => {
  if (event.key === 'Escape') return app.close();
  const by = { ArrowRight: 1, ArrowLeft: -1 }[event.key];
  // A card that used the key has already said so.
  if (by && !event.defaultPrevented && !app.busy() && !event.target.closest('input,textarea,select')) go(page + by);
});
page = Math.min(pages.length - 1, store.get('page', 0));
layout();
new ResizeObserver(fit).observe(pager);
fit();
let resting;
pager.addEventListener('scroll', () => {
  if (!resting) redraw();
  clearTimeout(resting);
  resting = setTimeout(() => { resting = 0; settle(); }, 90);
}, { passive: true });
// A page's own scrolling, which only the dots follow.
pager.addEventListener('scroll', event => { if (event.target !== pager) spot(); }, { passive: true, capture: true });
pager.addEventListener('pointerdown', ({ target }) => { touched = target.closest('.card')?.dataset.id ?? touched; }, { passive: true, capture: true });
setInterval(() => { if (!document.hidden) showRunning(); }, 250);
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
if (toast.hidden) offerMissing(app);
