import { el, store } from '../ui.js';
import { audio, bufferOf } from '../sound.js';
import { playTune, runSoundButton, soundButton } from '../gamekit.js';
import { keep } from '../keep.js';

export const columns = 28, rows = 20;
/** A space in the last few columns starts the next line, and a place keeps only so many letters, one over another. */
const margin = 5, deepest = 5;

/** Letters, digits and signs that take one column. */
export const prints = letter => typeof letter === 'string' && [...letter].length === 1 && letter.codePointAt(0) < 0x2e80 && !/[\p{C}\p{M}\p{Z}]/u.test(letter);

/** One page. Nothing is ever erased: stepping back and typing prints over what is there. The Mac has the same rules. */
export class Page {
  constructor({ marks = [], row = 0, column = 0 } = {}) { Object.assign(this, { marks: [...marks], row, column }); }
  /** A saved page, if it still makes sense. */
  static read(saved) {
    const within = (value, end) => Number.isInteger(value) && value >= 0 && value < end;
    return Array.isArray(saved?.marks) && saved.marks.length <= rows * columns * deepest && within(saved.row, rows) && within(saved.column, columns + 1)
      && saved.marks.every(mark => Array.isArray(mark) && within(mark[0], rows) && within(mark[1], columns) && prints(mark[2]) && within(mark[3], 2)) ? new Page(saved) : null;
  }
  get blank() { return !this.marks.length; }
  /** The bell rings after the letter that leaves this many columns. */
  get rings() { return this.column === columns - margin - 1; }
  /** Prints a letter and says what the machine did: 'struck', 'spaced', 'returned', 'full' or nothing. */
  type(letter, red = 0) {
    if (letter === ' ') {
      if (this.column >= columns - margin) return this.startLine();
      this.column++;
      return 'spaced';
    }
    if (!prints(letter)) return null;
    if (this.column >= columns && this.startLine() === 'full') return 'full';
    const below = this.marks.filter(([row, column]) => row === this.row && column === this.column);
    if (below.length >= deepest) this.marks.splice(this.marks.indexOf(below[0]), 1);
    this.marks.push([this.row, this.column++, letter, red]);
    return 'struck';
  }
  startLine() {
    if (this.row >= rows - 1) return 'full';
    this.row++;
    this.column = 0;
    return 'returned';
  }
  stepBack() { if (!this.column) return false; this.column--; return true; }
  /** The last letter typed in each place. */
  get text() {
    const lines = Array.from({ length: rows }, () => Array(columns).fill(' '));
    for (const [row, column, letter] of this.marks) lines[row][column] = letter;
    return lines.map(line => line.join('').trimEnd()).join('\n').trimEnd();
  }
  get startsSentence() { return /(^|[.!?])$/.test(this.text); }
}

const rate = 22_050;
/** Each knock is a start time, a loudness, a pitch and how quickly it dies away. */
const knocks = {
  key: [[0, 0.5, 1700, 150], [0.012, 0.35, 420, 90]],
  space: [[0, 0.35, 600, 110]],
  line: [...Array.from({ length: 7 }, (_, i) => [i * 0.032, 0.14, 1300 + i * 90, 190]), [0.24, 0.5, 320, 60]],
};
export function clack(kind) {
  const parts = knocks[kind], length = parts.at(-1)[0] + 0.09;
  let noise = 1;
  return Float32Array.from({ length: Math.floor(length * rate) }, (_, frame) => {
    const time = frame / rate;
    noise = Math.imul(noise, 1_664_525) + 1_013_904_223 >>> 0;
    const hiss = (noise >>> 16) / 32_768 - 1;
    let value = 0;
    for (const [at, level, pitch, fade] of parts) {
      const since = time - at;
      if (since >= 0) value += level * Math.exp(-since * fade) * (0.6 * hiss + 0.4 * Math.sin(2 * Math.PI * pitch * since));
    }
    return Math.max(-1, Math.min(1, value * Math.min(1, (length - time) * 200)));
  });
}
const made = {};
function sound(kind) {
  if (!store.get('games.sound', true)) return;
  const context = audio();
  if (!context) return;
  try {
    made[kind] ??= bufferOf(clack(kind), rate);
    const source = context.createBufferSource();
    source.buffer = made[kind];
    source.connect(context.destination);
    source.start();
  } catch { /* Typing goes on without it. */ }
}
const bell = () => playTune({ notes: [2093], voice: 'bell', length: 1.2 });

const inks = ['#22252b', '#c2261d'];
/** From 0 to 1, and the same each time the letter is drawn, so each sits a little out of line. */
const chance = ([row, column, letter], index) => Math.abs(Math.sin(row * 91.7 + column * 37.3 + letter.codePointAt(0) * 7.1 + index % 7 * 3.3));

/** The finished page as a picture. */
async function picture(page) {
  const font = '74px "Special Elite", "Courier New", monospace';
  await document.fonts.load(font).catch(() => {});
  const across = 42, down = 76, edge = 80, canvas = Object.assign(document.createElement('canvas'), { width: columns * across + edge * 2, height: Math.round((rows + 1.2) * down) });
  const context = canvas.getContext('2d');
  context.fillStyle = '#fffaf0';
  context.fillRect(0, 0, canvas.width, canvas.height);
  Object.assign(context, { font, textAlign: 'center', textBaseline: 'middle' });
  page.marks.forEach((mark, i) => {
    const some = chance(mark, i);
    context.save();
    context.globalAlpha = 0.8 + some * 0.2;
    context.fillStyle = inks[mark[3]];
    context.translate(edge + (mark[1] + 0.5) * across, (mark[0] + 1.1) * down + some * 10 % 1 * 5.2);
    context.rotate((some - 0.5) * 3 * Math.PI / 180);
    context.fillText(mark[2], 0, 0);
    context.restore();
  });
  return canvas;
}

const names = { ',': 'Comma', '.': 'Period', '\n': 'Return' };
const enter = '<svg viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M20 5v8H5M10 8l-5 5 5 5"/></svg>';
const keyRows = ['qwertyuiop', 'asdfghjkl\n', ',zxcvbnm.'].map(row => `<div>${[...row].map(key => `<button type="button" data-key="${key}" aria-label="${names[key] ?? key.toUpperCase()}"><i>${key === '\n' ? enter : key.toUpperCase()}</i></button>`).join('')}</div>`).join('');

export default {
  id: 'typewriter', name: 'Typewriter',
  html: `<div class="desk"><div class="window"><div class="sheet-in" role="img"><span class="hint">Tap to type</span></div></div><div class="roller"></div>
    <svg class="case" viewBox="0 0 448 142" aria-hidden="true"><defs><linearGradient id="tw-paint" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2f979a"/><stop offset=".12" stop-color="#1c7579"/><stop offset="1" stop-color="#0f5054"/></linearGradient></defs><path d="M44 0H404Q434 0 438 30L448 142H0L10 30Q14 0 44 0Z" fill="url(#tw-paint)"/><path d="M44 1.500H404" stroke="#7fd0cf" stroke-width="3"/><path d="M180 0Q224 34 268 0Z" fill="#0b2c2f"/><path d="${[-4, -3, -2, -1, 0, 1, 2, 3, 4].map(i => `M${224 + i * 8} ${(13 - Math.abs(i) * 2.3).toFixed(1)}L${224 + i * 3} 1`).join('')}" stroke="#8fa3a5" stroke-width="1.600"/><path transform="translate(202 -9)" d="M1 13L10 3H17L19 7H25L27 3H34L43 13Z" fill="#c9d2d3" stroke="#56666a"/></svg>
    <i class="hammer"></i><div class="keyboard">${keyRows}</div>
    <div class="low"><button type="button" class="ribbon"><i></i><span></span></button><button type="button" class="bar-key" data-key=" " aria-label="Space"></button><button type="button" class="out">Page</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), desk = $('.desk'), sheet = $('.sheet-in'), roller = $('.roller');
    let page = Page.read(store.get('typewriter', null)) ?? new Page();
    let red = store.get('typewriter.red', false) === true ? 1 : 0;
    let lift, full = false;

    // An unseen field opens a phone's keyboard. What it holds tells the phone whether a sentence is starting.
    const field = el('<input class="unseen" type="text" autocapitalize="sentences" autocomplete="off" autocorrect="off" spellcheck="false" enterkeyhint="enter" aria-label="Type on the page">');
    let resting = '';
    const rest = () => { resting = page.startsSentence ? '. ' : 'a'; field.value = resting; try { field.setSelectionRange(resting.length, resting.length); } catch { /* Not while it is hidden. */ } };

    const letterOf = (mark, index) => {
      const some = chance(mark, index), node = el('<span></span>');
      node.textContent = mark[2];
      node.style.cssText = `left:${(mark[1] * 0.65 + 1.3).toFixed(2)}rem;top:${(mark[0] * 1.2 + 0.72 + some * 10 % 1 * 0.08).toFixed(3)}rem;color:${inks[mark[3]]};opacity:${(0.8 + some * 0.2).toFixed(2)};transform:rotate(${((some - 0.5) * 3).toFixed(2)}deg)`;
      return node;
    };
    const place = returned => {
      // The next letter meets the type at the middle of the card.
      const x = 11.2 - 1.3 - (page.column + 0.5) * 0.65;
      desk.classList.toggle('returning', returned);
      sheet.style.transform = `translate(${x.toFixed(3)}rem,${(3.9 - 0.3 - (page.row + 1) * 1.2 - 0.72).toFixed(3)}rem)`;
      roller.style.transform = `translateX(${x.toFixed(3)}rem)`;
      const text = page.text;
      sheet.setAttribute('aria-label', text ? 'Typed page: ' + text : 'Blank page');
      $('.hint').hidden = !page.blank;
    };
    /** Lays out every letter again, or only adds the newest. */
    const draw = (newest = false, returned = false) => {
      const shown = sheet.querySelectorAll('span:not(.hint)');
      if (newest && shown.length === page.marks.length - 1) sheet.append(letterOf(page.marks.at(-1), page.marks.length - 1));
      else { shown.forEach(node => node.remove()); sheet.append(...page.marks.map(letterOf)); }
      place(returned);
    };
    const save = () => store.set('typewriter', { marks: page.marks, row: page.row, column: page.column });
    const press = (key, strikes) => {
      clearTimeout(lift);
      card.querySelectorAll('.down').forEach(node => node.classList.remove('down'));
      [...card.querySelectorAll('[data-key]')].find(node => node.dataset.key === key)?.classList.add('down');
      const hammer = $('.hammer');
      hammer.classList.toggle('up', strikes);
      hammer.style.setProperty('--lean', `${(page.marks.length * 37 % 30 - 15) * 0.35}deg`);
      lift = setTimeout(() => { hammer.classList.remove('up'); card.querySelectorAll('.down').forEach(node => node.classList.remove('down')); }, 85);
    };
    const settle = (move, key) => {
      if (!move) return;
      if (move === 'full') { bell(); if (!full) { full = true; show(); } return; }
      full = false;
      sound({ struck: 'key', spaced: 'space', returned: 'line' }[move]);
      if (move === 'struck' && page.rings) bell();
      draw(move === 'struck', move === 'returned' || page.column < 2);
      press(key, move === 'struck');
      save();
    };
    const type = letter => settle(page.type(letter, red), letter.toLowerCase());
    const startLine = () => settle(page.startLine(), '\n');
    const stepBack = () => { if (page.stepBack()) { sound('space'); place(false); save(); } };

    const change = to => { page = to; full = false; draw(false, true); save(); rest(); };
    async function show() {
      field.blur();
      const copy = el('<button type="button" class="opt">Copy text</button>');
      copy.onclick = async () => {
        try { await navigator.clipboard.writeText(page.text); app.close(); app.toast('Text copied'); } catch { app.close(); app.toast('The text couldn’t be copied'); }
      };
      const fresh = el('<button type="button" class="opt">New page</button>');
      fresh.onclick = () => { const before = page; app.close(); change(new Page()); sound('line'); app.toast('New page', 'Undo', () => change(before)); };
      await keep(app, await picture(page), 'Typed page', { note: 'The page also stays in the typewriter.', more: [copy, fresh] });
    }

    const drawRibbon = () => {
      $('.ribbon i').style.background = inks[red];
      $('.ribbon span').textContent = red ? 'Red' : 'Black';
      $('.ribbon').setAttribute('aria-label', 'Ribbon: ' + (red ? 'red' : 'black'));
    };
    $('.ribbon').onclick = () => { red = 1 - red; store.set('typewriter.red', !!red); drawRibbon(); };
    $('.out').onclick = () => { if (page.blank) app.toast('Type something first'); else show(); };
    card.querySelectorAll('[data-key]').forEach(button => {
      button.onclick = () => {
        const key = button.dataset.key;
        // The card has no Shift, so sentences start with a capital by themselves.
        if (key === '\n') startLine(); else type(page.startsSentence ? key.toUpperCase() : key);
        rest();
      };
    });

    desk.append(field);
    rest();
    field.addEventListener('focus', rest);
    field.addEventListener('input', () => {
      const typed = field.value;
      if (typed.length < resting.length) stepBack();
      else for (const letter of typed.slice(resting.length)) type(letter);
      rest();
    });
    desk.addEventListener('keydown', event => {
      if (event.metaKey || event.ctrlKey || event.altKey || event.isComposing) return;
      const typing = event.target === field;
      if (event.key === 'Enter' && typing) { event.preventDefault(); startLine(); rest(); }
      else if (event.key === 'Escape' && typing) field.blur();
      // The arrow keys would turn the page of cards, or move inside the unseen field.
      else if (event.key.startsWith('Arrow') && typing) event.preventDefault();
      else if (!typing && event.key === 'Backspace') { event.preventDefault(); stepBack(); }
      else if (!typing && event.key !== ' ' && prints(event.key)) { event.preventDefault(); type(event.key); }
    });
    // A press on a key would put the phone's keyboard away.
    desk.addEventListener('mousedown', event => { if (event.target !== field) event.preventDefault(); });
    $('.window').onclick = () => field.focus({ preventScroll: true });
    const hush = el(soundButton);
    card.querySelector('.head')?.after(hush);
    const quiet = runSoundButton(hush);

    drawRibbon();
    draw();
    return { hide: () => field.blur(), remove: () => { clearTimeout(lift); quiet(); } };
  },
};
