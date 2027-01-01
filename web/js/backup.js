// One file that holds everything saved on this phone, to keep somewhere safe or move to a new phone.
import { Page } from './cards/typewriter.js';
import { el, handOver } from './ui.js';
import { photos } from './photos.js';
import { station } from './cards/radio.js';
import { spans } from './cards/bitcoin.js';
import { address } from './cards/launch.js';
import { Escape } from './cards/escape.js';
import { Line } from './cards/knobs.js';
import { readGame } from './cards/cat.js';
import { Voyage } from './ferry.js';

const prefix = 'modules.';
const kind = 'desktop-modules-web';
/** Raise this only when an older app would misread the file. New saved keys don't need it. */
const version = 1;
const before = 'modules.before-restore';

/** Downloaded readings, and what only matters on this phone right now. */
const passing = ['weather.last', 'btc.last', 'mempool.last', 'timer.end', 'beeper.end', 'page', 'hinted', 'wayback.spot'];

const text = value => typeof value === 'string';
const number = value => Number.isFinite(value) && value >= 0;
const list = (value, check, length) => Array.isArray(value) && (length === undefined || value.length === length) && value.every(check);
const flag = value => typeof value === 'boolean';
const day = value => text(value) && /^\d{4}-\d\d-\d\d$/.test(value);
const picture = value => text(value) && /^data:image\/(png|jpeg);base64,/.test(value);
const points = (value, length) => list(value, Number.isFinite, length);
/** A name that is looked up in an object mustn't find something every object has. */
const name = value => text(value) && !(value in {});

/** A file can be edited or damaged, so a card's value must have the shape the card expects. Other keys are kept as they are. */
const shapes = {
  pages: value => list(value, page => text(page?.name) && list(page.cards, text)),
  // Backups from before pages had names hold one list. The app converts it when it opens.
  cards: value => list(value, text),
  theme: name,
  notes: value => list(value, note => text(note?.text) && typeof note.bold === 'boolean') && value.length > 0,
  'notes.index': value => Number.isInteger(value) && value >= 0,
  stamps: value => list(value, stamp => text(stamp?.name) && text(stamp.text)),
  clocks: value => list(value, text, 3),
  convert: value => list(value, name, 3),
  'weather.place': value => text(value?.name) && Number.isFinite(value.latitude) && Number.isFinite(value.longitude),
  'radio.stations': value => list(value, item => list(item, text, 2) && !!station(...item)),
  'calc.history': value => list(value, text),
  'qr.kind': value => ['Link', 'Wi-Fi', 'Note'].includes(value),
  'qr.link': text,
  'qr.note': text,
  'btc.span': value => Object.hasOwn(spans, value),
  'mixer.tune': name,
  'mixer.levels': value => list(value, level => number(level) && level <= 1, 4),
  'beat.pattern': number,
  'beat.tempo': number,
  'dice.count': number,
  'timer.last': number,
  photos: value => list(value, photo => text(photo?.id) && Number.isFinite(photo.x) && Number.isFinite(photo.y)),
  'games.sound': flag,
  'lava.wax': name,
  zen: value => list(value?.marks, mark => mark?.ring ? points(mark.ring, 3) : list(mark?.path, point => points(point, 2)))
    && list(value.stones, stone => stone && points([stone.x, stone.y, stone.r, stone.look], 4)),
  'rain.heavy': flag,
  'tank.fish': number,
  'tank.fed': value => day(value?.day) && number(value.count),
  paint: picture,
  pixels: value => list(value, frame => list(frame, dot => dot === null || Number.isInteger(dot) && dot >= 0 && dot < 9, 256), 4),
  'spin.speed': number,
  'spin.paper': picture,
  'synth.voice': name,
  'synth.octave': value => Number.isInteger(value) && Math.abs(value) <= 2,
  tip: value => number(value?.bill) && number(value.rate) && Number.isInteger(value.people) && value.people > 0 && value.people <= 20 && flag(value.round),
  'eight.motion': flag,
  'compass.course': value => Number.isInteger(value) && value >= 0 && value < 360,
  'level.zero': value => list(value, part => Number.isFinite(part) && Math.abs(part) <= 90, 2),
  'magnifier.zoom': value => number(value) && value >= 1 && value <= 10,
  fortune: value => day(value?.day),
  crossword: value => day(value?.day) && list(value.letters, text, 25),
  cryptogram: value => text(value?.text) && text(value.key) && !!value.guesses && typeof value.guesses === 'object',
  sudoku: value => text(value?.givens) && text(value.values),
  memory: value => list(value?.deck, text) && list(value.found, text) && number(value.turns),
  sliding: value => number(value?.size) && list(value.tiles, number) && number(value.moves) && text(value.picture),
  whitepaper: value => Number.isInteger(value) && value >= 0,
  gita: value => Number.isInteger(value) && value >= 0,
  stackreader: value => !!value && ['sample', 'name'].every(key => value[key] === undefined || text(value[key])),
  'pepe.loved': value => list(value, text),
  'sahur.taps': number,
  'sahur.muted': flag,
  'selfie.mirror': flag,
  'selfie.delay': flag,
  'sky.city': text,
  metronome: number,
  peaks: value => list(value?.table, card => card === null || number(card), 28) && list(value.stock, number) && number(value.waste),
  art: value => text(value?.artist) && text(value.work) && flag(value.paused),
  'musicbox.paper': value => list(value, number, 12),
  'musicbox.speed': number,
  typewriter: value => !!Page.read(value),
  'typewriter.red': flag,
  bubbles: value => list(value, number),
  switches: value => list(value?.on, flag, 7) && number(value.dial),
  launch: value => list(value, item => text(item?.name) && !!item.name && text(item.link) && address(item.link) === item.link),
  ...Object.fromEntries(['sweets', 'blocks', 'golf', 'honey', 'bay'].map(game => [game + '.best', number])),
  'nixie.date': flag,
  'nixie.whole': flag,
  cardfile: value => list(value, card => list(card, text, 3)),
  'beeper.text': text,
  'labels.text': text,
  'labels.tape': text,
  'ticker.kind': text,
  'telegraph.text': text,
  knobs: value => !!Line.read(value),
  'leaky.best': number,
  'bagatelle.best': number,
  ferry: value => !!Voyage.read(value),
  'ferry.best': number,
  escape: value => !!Escape.read(value),
  'escape.best': value => list(value, number),
  gist: value => text(value?.title) && number(value.part) && value.part < 4,
  elements: number,
  'flash.mine': value => list(value, card => list(card, text, 2)),
  'flash.deck': name,
  phrases: text,
  pourover: number,
  breathe: text,
  mate: number,
  figures: text,
  presidents: number,
  ministers: number,
  trivia: value => day(value?.day) && [value.n, value.right, value.at].every(part => Number.isInteger(part) && part >= 0),
  pi: value => Number.isInteger(value?.known) && value.known >= 0 && flag(value.helped),
  'pi.best': number,
  primes: number,
  'primes.spiral': flag,
  cat: value => !!readGame(value),
  'cat.best': number,
  physics: value => text(value?.talk) && number(value.at),
  biology: value => text(value?.talk) && number(value.at),
  chemistry: value => text(value?.talk) && number(value.at),
  codes: value => text(value?.talk) && number(value.at),
  offline: flag,
};

const keysIn = storage => Array.from({ length: storage.length }, (_, i) => storage.key(i))
  .filter(key => key.startsWith(prefix) && key !== before && !passing.includes(key.slice(prefix.length)));

/** Everything worth keeping, by key without the prefix. */
export function collect(storage) {
  const saved = {};
  for (const key of keysIn(storage).sort()) {
    try { saved[key.slice(prefix.length)] = JSON.parse(storage.getItem(key)); } catch { /* The app can't read it either. */ }
  }
  return saved;
}

/** `saved.photos` has the order and crops. The pictures themselves are in `packed`, as text. */
export const backupText = (storage, date = new Date(), packed = []) => JSON.stringify({ kind, version, date: date.toISOString(), saved: collect(storage), photos: packed }, null, 1);

/** Reads a file's text. `problem` says why it can't be used, and `skipped` counts damaged values left out. */
export function readBackup(contents) {
  let file;
  try { file = JSON.parse(contents); } catch { return { problem: 'This file isn’t a Desktop Modules backup, or it’s damaged.' }; }
  if (file?.kind !== kind || !Number.isInteger(file.version) || !file.saved || typeof file.saved !== 'object' || Array.isArray(file.saved)) {
    return { problem: 'This file isn’t a backup from this app.' };
  }
  if (file.version > version) return { problem: 'This backup is from a newer version. Update the app, then try again.' };
  const all = Object.entries(file.saved).filter(([key]) => !passing.includes(key) && prefix + key !== before);
  const good = all.filter(([key, value]) => !Object.hasOwn(shapes, key) || shapes[key](value));
  const saved = Object.fromEntries(good);
  // A photo needs both its place in the frame and its picture, which is always a JPEG.
  const packed = (Array.isArray(file.photos) ? file.photos : []).filter(photo => text(photo?.id) && text(photo.data) && /^\/9j\/[\w+/]*={0,2}$/.test(photo.data) && photo.data.length % 4 === 0);
  const listed = saved.photos ?? [];
  if (saved.photos) saved.photos = listed.filter(({ id }) => packed.some(photo => photo.id === id));
  const lost = listed.length - (saved.photos?.length ?? 0);
  if (!good.length) return { problem: 'There’s nothing in this backup to restore.' };
  const date = new Date(file.date);
  return { saved, photos: packed.filter(({ id }) => saved.photos?.some(photo => photo.id === id)), skipped: all.length - good.length + lost, date: Number.isNaN(date.getTime()) ? null : date };
}

/** Replaces what is saved. Reports false, with nothing changed, when it doesn't fit. */
export function replaceSaved(storage, saved) {
  const old = keysIn(storage).map(key => [key, storage.getItem(key)]);
  const clear = () => { for (const key of keysIn(storage)) storage.removeItem(key); };
  try {
    clear();
    for (const [key, value] of Object.entries(saved)) storage.setItem(prefix + key, JSON.stringify(value));
    return true;
  } catch {
    clear();
    for (const [key, value] of old) storage.setItem(key, value);
    return false;
  }
}

const count = (number, one) => `${number} ${one}${number === 1 ? '' : 's'}`;

/** What a backup holds, in words. */
export function contentsOf({ notes = [], stamps = [], photos: frame = [], pages, cards = pages?.flatMap(page => page.cards) }) {
  const parts = [count(notes.filter(note => note.text).length, 'note'), count(stamps.filter(stamp => stamp.text).length, 'stamp')];
  if (cards) parts.push(count(new Set(cards).size, 'card'));
  if (frame.length) parts.push(count(frame.length, 'photo'));
  return `${parts.slice(0, -1).join(', ')} and ${parts.at(-1)}`;
}

async function save(app, packed) {
  const file = new File([backupText(localStorage, new Date(), packed)], `Desktop Modules ${new Date().toLocaleDateString('en-CA')}.json`, { type: 'application/json' });
  if (await handOver(file) !== 'downloaded') return;
  app.close();
  app.toast('Backup downloaded');
}

function confirmRestore(app, { saved, photos: packed, skipped, date }) {
  const made = date ? `This backup from ${date.toLocaleString(undefined, { dateStyle: 'long', timeStyle: 'short' })}` : 'This backup';
  const left = skipped ? ` ${count(skipped, 'damaged item')} will be left out.` : '';
  const problem = el('<p class="problem" role="alert"></p>');
  const go = el('<button type="button" class="main wide">Replace and restore</button>');
  go.onclick = async () => {
    go.disabled = true;
    const old = collect(localStorage);
    // The pictures here now stay until the app next opens without an Undo to offer. The empty list lets them go then.
    const stored = await photos.unpack(packed).then(() => true, () => false);
    if (!stored || !replaceSaved(localStorage, { photos: [], ...saved })) {
      problem.textContent = 'There isn’t enough room to restore this backup. Nothing was changed.';
      go.disabled = false;
      return;
    }
    // Undo waits in this tab until the app has reopened.
    try { sessionStorage.setItem(before, JSON.stringify({ photos: [], ...old })); } catch { /* Too big to keep twice. */ }
    // Cards read what is saved only when they start.
    location.reload();
  };
  app.sheet('Restore this backup?', `${made} holds ${contentsOf(saved)}.${left} It replaces the ${contentsOf(collect(localStorage))} on this phone now, along with your theme, settings and best scores.`, [problem, go]);
}

export function backupSheet(app) {
  const problem = el('<p class="problem" role="alert"></p>');
  const picker = el('<input type="file" accept=".json,application/json" hidden>');
  const option = (title, run) => {
    const button = el('<button type="button" class="opt"></button>');
    button.textContent = title;
    button.onclick = run;
    return button;
  };
  picker.onchange = async () => {
    const [file] = picker.files;
    if (!file) return;
    let read;
    try { read = readBackup(await file.text()); } catch { read = { problem: 'This file couldn’t be opened.' }; }
    picker.value = '';
    // The sheet may have been closed while the file opened.
    if (!picker.isConnected || !app.busy()) return;
    if (read.problem) problem.textContent = read.problem; else confirmRestore(app, read);
  };
  // A phone only opens its share sheet right after a tap, so the photos are read before then.
  const keep = option('Save a backup…', () => save(app, packed));
  let packed = [];
  const { length } = photos.list();
  if (length) {
    keep.disabled = true;
    photos.pack().then(all => {
      packed = all;
      keep.disabled = false;
      if (all.length < length) problem.textContent = `${count(length - all.length, 'photo')} couldn’t be read and won’t be in the backup.`;
    });
  }
  app.sheet('Backup', 'Notes, stamps, drawings, photos, cards and settings are saved only on this phone. Keep a copy in iCloud Drive or Files, or use it to move to a new phone. Anyone who opens the file can read your notes and see your photos.', [
    problem, keep, option('Restore from a backup…', () => { problem.textContent = ''; picker.click(); }), picker,
  ]);
}

/** After a restore reopens the app, offers the way back. */
export function offerUndo(app) {
  let old;
  try {
    old = JSON.parse(sessionStorage.getItem(before));
    sessionStorage.removeItem(before);
  } catch { return; }
  if (!old) { photos.tidy().catch(() => {}); return; }
  app.toast('Backup restored', 'Undo', () => {
    if (replaceSaved(localStorage, old)) location.reload(); else app.toast('The restore couldn’t be undone');
  });
}
