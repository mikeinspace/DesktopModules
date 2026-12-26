// Reads HyperCard 2.x stacks as the Mac app's StackFile.swift does: pages, pictures, text, buttons and scripts.
// Every offset comes from the file, so every read is checked and damage can only leave something out.

export const largestFile = 64 << 20;
/** HyperCard's own limit. */
const largestSide = 1280;
const styles = ['transparent', 'opaque', 'rectangle', 'roundRect', 'shadow', 'checkBox', 'radio', 'scrolling', 'standard', 'normal', 'oval', 'popup'];
const roman = new TextDecoder('macintosh');

/** Why a file can't be opened: notAStack, tooOld, locked, damaged or tooLarge. */
export class StackError extends Error {
  constructor(reason) { super(reason); this.reason = reason; }
}

/** Big-endian reads that return nothing beyond the end. */
class Bytes {
  constructor(values) { this.values = values; }
  get count() { return this.values.length; }
  u8(at) { return at >= 0 ? this.values[at] : undefined; }
  u16(at) { return at >= 0 && at + 2 <= this.count ? this.values[at] << 8 | this.values[at + 1] : undefined; }
  u32(at) { return at >= 0 && at + 4 <= this.count ? this.u16(at) * 65_536 + this.u16(at + 2) : undefined; }
  i16(at) { const value = this.u16(at); return value === undefined ? undefined : value << 16 >> 16; }
  i32(at) { const value = this.u32(at); return value === undefined ? undefined : value | 0; }
  slice(at, length) { return at >= 0 && length >= 0 && at + length <= this.count ? this.values.subarray(at, at + length) : undefined; }
  type(at) { const four = this.slice(at, 4); return four && roman.decode(four); }
  /** Reads up to a zero or the limit, and says where the next item starts. */
  string(at, limit) {
    limit = Math.min(limit, this.count);
    if (!(at >= 0 && at <= limit)) return undefined;
    let end = at;
    while (end < limit && this.values[end]) end++;
    return { text: roman.decode(this.values.subarray(at, end)).replaceAll('\r', '\n'), next: end + 1 };
  }
}

export class StackFile {
  #bytes;
  #pictures;
  #icons;

  constructor(data) {
    if (data.length > largestFile) throw new StackError('tooLarge');
    let file = new Bytes(data), fork = new Bytes(new Uint8Array());
    if (file.type(4) !== 'STAK' && file.type(132) === 'STAK') {
      // A MacBinary file holds both halves of the original, each padded to 128 bytes.
      const length = file.u32(83), extra = file.u32(87);
      fork = new Bytes(file.slice(128 + Math.floor((length + 127) / 128) * 128, extra) ?? new Uint8Array());
      file = new Bytes(file.slice(128, Math.min(length, file.count - 128)));
    }
    const format = file.u32(16);
    if (file.type(4) !== 'STAK' || format === undefined || format > 10) throw new StackError('notAStack');
    if (format < 9) throw new StackError('tooOld');
    const flags = file.u16(76) ?? 0;
    if (flags & 0x2000) throw new StackError('locked');

    const blocks = {};
    for (let at = 0; ;) {
      const size = file.u32(at), type = file.type(at + 4), id = file.i32(at + 8);
      if (!(size >= 16) || at + size > file.count || id === undefined) break;
      const kind = blocks[type] ??= new Map();
      if (!kind.has(id)) kind.set(id, [at, at + size]);
      if (type === 'TAIL') break;
      at += size;
    }
    const first = type => blocks[type]?.values().next().value;

    const tall = file.u16(0x1b8) ?? 0, wide = file.u16(0x1ba) ?? 0;
    const sized = [tall, wide].every(side => side >= 32 && side <= largestSide);
    this.width = sized ? wide : 512;
    this.height = sized ? tall : 342;
    this.hidesScripts = !!(flags & 0x0400);
    this.script = file.string(0x600, first('STAK')?.[1] ?? 0)?.text ?? '';
    this.fonts = first('FTBL') ? readFonts(file, first('FTBL')) : new Map();
    this.#pictures = blocks.BMAP ?? new Map();
    this.#icons = readIcons(fork);
    this.#bytes = file;

    this.backgrounds = new Map([...blocks.BKGD ?? []].map(([id, range]) => [id, readLayer(file, range, id, false)]).filter(([, layer]) => layer));
    const found = blocks.CARD ?? new Map();
    let order = readOrder(file, first('LIST'), blocks.PAGE ?? new Map()).filter(id => found.has(id));
    // Without a usable list, the order in the file is the best guess.
    if (!order.length) order = [...found].sort((a, b) => a[1][0] - b[1][0]).map(([id]) => id);
    this.cards = order.map(id => readLayer(file, found.get(id), id, true)).filter(Boolean);
    if (!this.cards.length) throw new StackError('damaged');
  }

  index(id) { return this.cards.findIndex(card => card.id === id); }
  background(card) { return this.backgrounds.get(card.background); }

  /** The text a part shows on one card. On a card, a negative number is one of its own parts. */
  text(part, card, inBackground) {
    if (!inBackground) return card.texts.get(-part.id) ?? '';
    return (part.shared ? this.background(card)?.texts.get(part.id) : card.texts.get(part.id)) ?? '';
  }

  /** Everything on a card that can be searched. */
  searchable(card) {
    const fields = (layer, inBackground) => (layer?.parts ?? []).filter(part => part.isField).map(part => this.text(part, card, inBackground));
    return [card.name, ...fields(this.background(card), true), ...fields(card, false)].join('\n');
  }

  /** An icon stored in the stack, as 128 bytes of 32 by 32 pixels. */
  icon(id) { return this.#icons.get(id); }

  /** One byte for each pixel: 0 is clear, 1 is white and 2 is black. */
  picture(id) {
    const range = id ? this.#pictures.get(id) : undefined;
    if (!range) return null;
    const bytes = this.#bytes, [start, end] = range, { width, height } = this;
    const maskSize = bytes.u32(start + 56), imageSize = bytes.u32(start + 60);
    if (imageSize === undefined || start + 64 + maskSize + imageSize > end) return null;
    const rect = offset => {
      const [top, left, bottom, right] = [0, 2, 4, 6].map(step => bytes.i16(start + offset + step));
      return top >= 0 && left >= 0 && bottom > top && right > left && bottom <= largestSide && right <= largestSide ? { top, left, bottom, right } : null;
    };
    const pixels = new Uint8Array(width * height);
    const lay = ({ top, left, bottom, right }, offset, size, value) => {
      const from = Math.floor(left / 32) * 32, row = Math.floor((right + 31) / 32) * 4 - from / 8;
      const packed = bytes.slice(offset, size);
      if (!packed) return;
      const rows = unpack(packed, row, bottom - top);
      for (let y = top; y < Math.min(height, bottom); y++) {
        for (let x = from; x < Math.min(width, from + row * 8); x++) {
          if (rows[(y - top) * row + (x - from >> 3)] & 0x80 >> (x - from) % 8) pixels[y * width + x] = value;
        }
      }
    };
    const mask = rect(32), image = rect(40);
    if (mask && maskSize) lay(mask, start + 64, maskSize, 1);
    // A mask with a size and no data covers its whole rectangle.
    else if (mask) for (let y = mask.top; y < Math.min(height, mask.bottom); y++) pixels.fill(1, y * width + Math.min(width, mask.left), y * width + Math.min(width, mask.right));
    if (image && imageSize) lay(image, start + 64 + maskSize, imageSize, 2);
    return { width, height, pixels };
  }
}

function readOrder(file, list, pages) {
  const [start, end] = list ?? [], count = file.u32(start + 16), entry = file.u16(start + 28);
  if (!list || count === undefined || !(entry >= 4)) return [];
  const cards = new Set();
  for (let index = 0; index < Math.min(count, Math.floor((end - start) / 6)); index++) {
    const at = start + 48 + index * 6, page = pages.get(file.i32(at)), entries = file.u16(at + 4);
    if (at + 6 > end || !page || entries === undefined) continue;
    for (let row = 0; row < entries; row++) {
      const place = page[0] + 24 + row * entry, card = file.i32(place);
      if (place + 4 > page[1] || card === undefined) break;
      cards.add(card);
    }
  }
  return [...cards];
}

/** A card, or the background that several cards share. */
function readLayer(file, [start, limit], id, isCard) {
  const picture = file.i32(start + 16), flags = file.u16(start + 20), parts = file.u16(start + (isCard ? 40 : 36)), texts = file.u16(start + (isCard ? 48 : 44));
  if ([picture, flags, parts, texts].includes(undefined)) return null;
  const layer = { id, picture, showsPicture: !(flags & 0x2000), background: isCard ? file.i32(start + 36) ?? 0 : 0, parts: [], texts: new Map(), name: '', script: '' };
  let at = start + (isCard ? 54 : 50);
  for (let i = 0; i < parts; i++) {
    const size = file.u16(at);
    if (!(size >= 30) || at + size > limit) return layer;
    const part = readPart(file, at, at + size);
    if (part) layer.parts.push(part);
    at += size;
  }
  for (let i = 0; i < texts; i++) {
    const owner = file.i16(at), size = file.u16(at + 2);
    if (size === undefined || at + 4 + size > limit) return layer;
    const end = at + 4 + size;
    let text = at + 4;
    // Plain text follows a zero. Styled text follows a list of style changes that counts its own length.
    if (size) text += file.u8(text) & 0x80 ? Math.max(2, (file.u16(text) ?? 2) & 0x7fff) : 1;
    layer.texts.set(owner, file.string(Math.min(text, end), end)?.text ?? '');
    at = end + size % 2;
  }
  const name = file.string(at, limit);
  if (name) {
    layer.name = name.text;
    layer.script = file.string(name.next, limit)?.text ?? '';
  }
  return layer;
}

function readPart(file, at, end) {
  const [top, left, bottom, right] = [6, 8, 10, 12].map(step => file.i16(at + step));
  if (file.u16(at + 28) === undefined || bottom < top || right < left) return null;
  const isField = file.u8(at + 4) === 2, flags = file.u8(at + 5), more = file.u8(at + 14);
  const name = file.string(at + 30, end);
  return {
    id: file.i16(at + 2), isField, visible: !(flags & 0x80), enabled: isField || !(flags & 0x01),
    // The same text or highlight on every card of the background.
    shared: isField ? !!(flags & 0x08) : !(more & 0x10),
    frame: { x: left, y: top, width: right - left, height: bottom - top },
    showsName: !isField && !!(more & 0x80), highlighted: !isField && !!(more & 0x40),
    showsLines: isField && !!(more & 0x40), wideMargins: isField && !!(more & 0x20), fixedLines: !(flags & 0x04),
    style: styles[file.u8(at + 15) & 0x0f] ?? 'transparent', titleWidth: file.u16(at + 16), icon: isField ? 0 : file.i16(at + 18),
    alignment: file.i16(at + 20), font: file.i16(at + 22), size: file.u16(at + 24), face: file.u8(at + 26), lineHeight: file.u16(at + 28),
    name: name?.text ?? '',
    // One zero byte separates the name from the script.
    script: name && file.string(name.next + 1, end)?.text || '',
  };
}

function readFonts(file, [start, end]) {
  const count = file.u32(start + 16);
  // Descriptions of the format disagree about the width of a font's number. Only the right one gives clean names.
  const read = width => {
    const fonts = new Map();
    let at = start + 24;
    for (let i = 0; i < count; i++) {
      const id = width === 2 ? file.i16(at) : file.i32(at), name = file.string(at + width, end);
      if (id === undefined || !name?.text || /[\0-\x1f]/.test(name.text)) return null;
      fonts.set(id, name.text);
      at = name.next + (name.next - start) % 2;
    }
    return fonts;
  };
  return count < 4096 ? read(2) ?? read(4) ?? new Map() : new Map();
}

/** Finds the ICON entries in a resource fork. */
function readIcons(fork) {
  const icons = new Map(), data = fork.u32(0), map = fork.u32(4), types = fork.u16(map + 24), list = map + types, kinds = fork.u16(list);
  if (kinds === undefined) return icons;
  for (let kind = 0; kind < (kinds + 1 & 0xffff); kind++) {
    const entry = list + 2 + kind * 8, count = fork.u16(entry + 4), first = fork.u16(entry + 6);
    if (fork.type(entry) !== 'ICON' || first === undefined) continue;
    for (let index = 0; index <= count; index++) {
      const item = list + first + index * 12, id = fork.i16(item), place = fork.u32(item + 4);
      if (place === undefined) break;
      const start = data + place % 0x1000000, image = fork.slice(start + 4, 128);
      if (fork.u32(start) >= 128 && image) icons.set(id, image);
    }
  }
  return icons;
}

/** Undoes the row-by-row packing of a one-bit picture. Bad data leaves the remaining rows white. */
export function unpack(source, rowBytes, rows) {
  if (rowBytes <= 0 || rows <= 0) return new Uint8Array();
  const output = new Uint8Array(rowBytes * rows), patterns = [0xaa, 0x55, 0xaa, 0x55, 0xaa, 0x55, 0xaa, 0x55];
  let shift = 0, back = 0, x = 0, y = 0, at = 0;
  const finishRow = () => {
    const start = y * rowBytes;
    if (shift) {
      for (let bit = shift; bit < rowBytes * 8; bit++) {
        const from = bit - shift;
        if (output[start + (from >> 3)] & 0x80 >> from % 8) output[start + (bit >> 3)] ^= 0x80 >> bit % 8;
      }
    }
    if (back && y >= back) for (let column = 0; column < rowBytes; column++) output[start + column] ^= output[start - back * rowBytes + column];
    x = 0;
    y++;
  };
  const put = byte => { if (x < rowBytes) output[y * rowBytes + x++] = byte; };
  const fillRow = byte => { for (let column = 0; column < rowBytes; column++) output[y * rowBytes + column] = byte(column); y++; };

  while (y < rows && at < source.length) {
    let times = 1, code = source[at++];
    if ((code & 0xe0) === 0xa0) {
      times = code & 0x1f;
      if (at >= source.length) break;
      code = source[at++];
    }
    if (code >= 0x80 && code < 0xc0 && x > 0) {
      finishRow();
      if (y >= rows) break;
    }
    // A repeated instruction reads the same bytes every time.
    const [zeros, count] = code < 0x80 ? [code & 0x0f, code >> 4] : code === 0x80 ? [0, rowBytes] : code === 0x83 ? [0, 1]
      : code >= 0xe0 ? [(code & 0x1f) * 16, 0] : code >= 0xc0 ? [0, (code & 0x1f) * 8] : [0, 0];
    if (at + count > source.length) break;
    for (let time = 0; time < times && y < rows; time++) {
      if (code === 0x80) fillRow(column => source[at + column]);
      else if (code === 0x81) fillRow(() => 0);
      else if (code === 0x82) fillRow(() => 0xff);
      else if (code === 0x83) { patterns[y % 8] = source[at]; fillRow(() => source[at]); }
      else if (code === 0x84) { const byte = patterns[y % 8]; fillRow(() => byte); }
      else if (code >= 0x85 && code <= 0x87) {
        const from = (y - (code - 0x84)) * rowBytes;
        if (from >= 0) output.copyWithin(y * rowBytes, from, from + rowBytes);
        y++;
      } else if (code >= 0x88 && code <= 0x8f) [shift, back] = [[16, 0], [0, 0], [0, 1], [0, 2], [1, 0], [1, 1], [2, 2], [8, 0]][code - 0x88];
      else if (code < 0x80 || code >= 0xc0) {
        for (let i = 0; i < zeros; i++) put(0);
        for (let i = 0; i < count; i++) put(source[at + i]);
        if (x >= rowBytes) finishRow();
      }
    }
    at += count;
  }
  if (x > 0 && y < rows) finishRow();
  return output;
}

const words = text => text.toLowerCase().split(' ').filter(Boolean);
const ordinals = ['first', 'second', 'third', 'fourth', 'fifth', 'sixth', 'seventh', 'eighth', 'ninth', 'tenth'];

function uncommented(line) {
  let quoted = false;
  for (let i = 0; i < line.length; i++) {
    if (line[i] === '"') quoted = !quoted;
    if (!quoted && line[i] === '-' && line[i - 1] === '-') return line.slice(0, i - 1);
  }
  return line;
}

function destination(line) {
  // Names keep their spaces and capitals, so take a quoted one out first.
  const pieces = line.split('"');
  if (pieces.length !== 1 && pieces.length !== 3) return ['unsupported'];
  const [, name] = pieces, before = effect => { const at = effect.indexOf('with'); return at < 0 ? effect : effect.slice(0, at); };
  let said = words(pieces[0]);
  const rest = before(words(pieces[2] ?? ''));
  if (name === undefined) said = before(said);
  said = said.slice(1).filter(word => word !== 'to' && word !== 'the');
  if (said.includes('stack') || rest.includes('stack') || said[0] === 'home') return ['otherStack'];
  if (rest.length) return ['unsupported'];
  const card = said.includes('card') || said.includes('cd');
  said = said.filter(word => word !== 'card' && word !== 'cd');
  // A bare name in quotes is another stack.
  if (name !== undefined) return said.length ? ['unsupported'] : card ? ['named', name] : ['otherStack'];
  if (said.length === 2 && said[0] === 'id' && card && /^[+-]?\d+$/.test(said[1])) return ['id', Number(said[1])];
  if (said.length !== 1) return ['unsupported'];
  const [word] = said;
  if (word === 'next') return ['offset', 1];
  if (word === 'previous' || word === 'prev') return ['offset', -1];
  if (word === 'last') return ['last'];
  if (word === 'back' || word === 'recent') return ['back'];
  if (ordinals.includes(word)) return ['position', ordinals.indexOf(word)];
  return card && /^\d+$/.test(word) && Number(word) > 0 ? ['position', Number(word) - 1] : ['unsupported'];
}

/** The part of a button's script that this reader can follow: moving to another card. */
export function readAction(script) {
  let inside = false, action = ['none'];
  // A line may continue on the next one after the ¬ sign.
  for (const raw of script.replaceAll('¬\n', ' ').split('\n')) {
    const line = uncommented(raw).trim(), said = words(line);
    if (!said.length) continue;
    if (!inside) {
      inside = said.join(' ') === 'on mouseup';
      continue;
    }
    if (said.join(' ') === 'end mouseup') break;
    if (said[0] === 'go' && action[0] === 'none') action = destination(line);
    // Effects and sounds don't change where a button leads.
    else if (!['visual', 'play', 'beep', 'wait', 'lock', 'unlock', 'pass'].includes(said[0])) action = ['unsupported'];
    if (action[0] === 'unsupported') break;
  }
  return action;
}

/** One open stack and the page it is on. */
export class StackReader {
  stack = null;
  index = 0;
  note = '';
  overlay = null;
  #history = [];

  get card() { return this.stack?.cards[this.index]; }
  get count() { return this.stack?.cards.length ?? 0; }

  show(stack, card) {
    this.stack = stack;
    this.#history = [];
    this.#turn(Math.max(0, stack.index(card)));
  }
  #turn(to) {
    if (!this.stack?.cards[to]) return;
    Object.assign(this, { index: to, note: '', overlay: null });
  }
  go(to) {
    if (to === this.index) return;
    this.#history = [...this.#history, this.index].slice(-100);
    this.#turn(to);
  }
  step(by) { if (this.count) this.go(((this.index + by) % this.count + this.count) % this.count); }

  follow([kind, value]) {
    Object.assign(this, { overlay: null, note: '' });
    if (kind === 'none') return;
    if (kind === 'unsupported') { this.note = 'This button’s script can’t run here.'; return; }
    if (kind === 'otherStack') { this.note = 'This button opens another stack.'; return; }
    if (kind === 'back') { if (this.#history.length) this.#turn(this.#history.pop()); return; }
    if (kind === 'offset') { this.step(value); return; }
    const to = kind === 'position' ? value : kind === 'last' ? this.count - 1 : kind === 'id' ? this.stack.index(value)
      : this.stack.cards.findIndex(card => card.name.toLowerCase() === value.toLowerCase());
    if (this.stack.cards[to]) this.go(to); else this.note = 'That card isn’t in this stack.';
  }

  /** Looks through the following cards first, then comes round to this one. */
  find(text) {
    const plain = value => value.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase(), wanted = text.trim();
    if (!this.stack || !wanted) return;
    this.overlay = null;
    for (let by = 1; by <= this.count; by++) {
      const to = (this.index + by) % this.count;
      if (!plain(this.stack.searchable(this.stack.cards[to])).includes(plain(wanted))) continue;
      if (to === this.index) this.note = `Only this card mentions “${wanted}”.`; else this.go(to);
      return;
    }
    this.note = `No card mentions “${wanted}”.`;
  }

  /** Every script on this page, ready to read. */
  get scripts() {
    const { stack, card } = this;
    if (!card) return '';
    if (stack.hidesScripts) return 'This stack keeps its scripts private.';
    const all = [], add = (owner, script) => { if (script.trim()) all.push(`-- ${owner}\n${script.trim()}`); };
    const layer = (kind, { parts, script }) => {
      for (const part of parts) add(`${part.isField ? 'Field' : 'Button'} ${part.name ? `“${part.name}”` : part.id}`, part.script);
      add(kind, script);
    };
    layer('Card', card);
    if (stack.background(card)) layer('Background', stack.background(card));
    add('Stack', stack.script);
    return all.join('\n\n') || 'No scripts on this card.';
  }
}

/** The buttons on a card that do something, in the order they are drawn. */
export function buttonsOn(stack, card) {
  return [...stack.background(card)?.parts ?? [], ...card.parts]
    .filter(part => !part.isField && part.visible && part.enabled && part.frame.width > 0 && part.frame.height > 0)
    .map(({ name, frame, script }) => ({ name: name || 'Button', frame, action: readAction(script) }))
    .filter(({ action }) => action[0] !== 'none');
}
