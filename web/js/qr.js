// QR codes in byte mode at medium error correction, versions 1 to 18 (ISO/IEC 18004).
const eccPerBlock = [0, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26, 30, 22, 22, 24, 24, 28, 28, 26];
const blockCount = [0, 1, 1, 1, 2, 2, 4, 4, 4, 5, 5, 5, 8, 9, 9, 10, 10, 11, 13];
const last = 18;

/** Squares left for data and error correction once the fixed patterns are drawn. */
function dataModules(version) {
  let count = (16 * version + 128) * version + 64;
  if (version >= 2) {
    const align = Math.floor(version / 7) + 2;
    count -= (25 * align - 10) * align - 55;
    if (version >= 7) count -= 36;
  }
  return count;
}
const dataWords = version => Math.floor(dataModules(version) / 8) - eccPerBlock[version] * blockCount[version];

function times(x, y) {
  let z = 0;
  for (let i = 7; i >= 0; i--) {
    z = (z << 1) ^ ((z >>> 7) * 0x11d);
    z ^= ((y >>> i) & 1) * x;
  }
  return z;
}
function divisor(degree) {
  const result = new Array(degree).fill(0);
  result[degree - 1] = 1;
  let root = 1;
  for (let i = 0; i < degree; i++) {
    for (let j = 0; j < degree; j++) {
      result[j] = times(result[j], root);
      if (j + 1 < degree) result[j] ^= result[j + 1];
    }
    root = times(root, 2);
  }
  return result;
}
function remainder(data, by) {
  const result = by.map(() => 0);
  for (const byte of data) {
    const factor = byte ^ result.shift();
    result.push(0);
    by.forEach((value, i) => { result[i] ^= times(value, factor); });
  }
  return result;
}

function codewords(bytes, version) {
  const bits = [];
  const put = (value, length) => { for (let i = length - 1; i >= 0; i--) bits.push((value >>> i) & 1); };
  put(4, 4);
  put(bytes.length, version < 10 ? 8 : 16);
  bytes.forEach(byte => put(byte, 8));
  const capacity = dataWords(version) * 8;
  put(0, Math.min(4, capacity - bits.length));
  put(0, (8 - bits.length % 8) % 8);
  for (let pad = 0xec; bits.length < capacity; pad ^= 0xec ^ 0x11) put(pad, 8);
  const data = [];
  for (let i = 0; i < bits.length; i += 8) data.push(parseInt(bits.slice(i, i + 8).join(''), 2));

  const blocks = blockCount[version], ecc = eccPerBlock[version];
  const total = Math.floor(dataModules(version) / 8);
  const shorter = blocks - total % blocks, short = Math.floor(total / blocks) - ecc;
  const by = divisor(ecc);
  const parts = [];
  for (let i = 0, start = 0; i < blocks; i++) {
    const length = short + (i < shorter ? 0 : 1);
    const part = data.slice(start, start + length);
    start += length;
    parts.push([part, remainder(part, by)]);
  }
  const result = [];
  for (let i = 0; i <= short; i++) for (const [part] of parts) if (i < part.length) result.push(part[i]);
  for (let i = 0; i < ecc; i++) for (const [, check] of parts) result.push(check[i]);
  return result;
}

const masks = [
  (x, y) => (x + y) % 2 === 0, (x, y) => y % 2 === 0, (x) => x % 3 === 0, (x, y) => (x + y) % 3 === 0,
  (x, y) => (Math.floor(x / 3) + Math.floor(y / 2)) % 2 === 0, (x, y) => x * y % 2 + x * y % 3 === 0,
  (x, y) => (x * y % 2 + x * y % 3) % 2 === 0, (x, y) => ((x + y) % 2 + x * y % 3) % 2 === 0,
];

/** Rows of dark (true) and light squares without the blank margin, or null when the text is empty or too long. */
export function encodeQR(text) {
  const bytes = [...new TextEncoder().encode(text)];
  if (!bytes.length) return null;
  let version = 1;
  while (version <= last && 4 + (version < 10 ? 8 : 16) + bytes.length * 8 > dataWords(version) * 8) version += 1;
  if (version > last) return null;

  const size = version * 4 + 17;
  const grid = Array.from({ length: size }, () => new Array(size).fill(false));
  const fixed = Array.from({ length: size }, () => new Array(size).fill(false));
  const set = (x, y, dark) => {
    if (x < 0 || y < 0 || x >= size || y >= size) return;
    grid[y][x] = dark;
    fixed[y][x] = true;
  };
  for (let i = 0; i < size; i++) { set(6, i, i % 2 === 0); set(i, 6, i % 2 === 0); }
  for (const [cx, cy] of [[3, 3], [size - 4, 3], [3, size - 4]]) {
    for (let dy = -4; dy <= 4; dy++) for (let dx = -4; dx <= 4; dx++) {
      const ring = Math.max(Math.abs(dx), Math.abs(dy));
      set(cx + dx, cy + dy, ring !== 2 && ring !== 4);
    }
  }
  if (version > 1) {
    const align = Math.floor(version / 7) + 2;
    const step = Math.floor((version * 8 + align * 3 + 5) / (align * 4 - 4)) * 2;
    const places = [6];
    for (let place = size - 7; places.length < align; place -= step) places.splice(1, 0, place);
    places.forEach((x, i) => places.forEach((y, j) => {
      if (i === 0 && j === 0 || i === 0 && j === align - 1 || i === align - 1 && j === 0) return;
      for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) set(x + dx, y + dy, Math.max(Math.abs(dx), Math.abs(dy)) !== 1);
    }));
  }
  if (version >= 7) {
    let rest = version;
    for (let i = 0; i < 12; i++) rest = (rest << 1) ^ ((rest >>> 11) * 0x1f25);
    const bits = version << 12 | rest;
    for (let i = 0; i < 18; i++) {
      const dark = ((bits >>> i) & 1) === 1, a = size - 11 + i % 3, b = Math.floor(i / 3);
      set(a, b, dark);
      set(b, a, dark);
    }
  }
  const format = mask => {
    // Medium correction is 00, so the mask number stands alone.
    let rest = mask;
    for (let i = 0; i < 10; i++) rest = (rest << 1) ^ ((rest >>> 9) * 0x537);
    const bits = (mask << 10 | rest) ^ 0x5412;
    const bit = i => ((bits >>> i) & 1) === 1;
    for (let i = 0; i <= 5; i++) set(8, i, bit(i));
    set(8, 7, bit(6)); set(8, 8, bit(7)); set(7, 8, bit(8));
    for (let i = 9; i < 15; i++) set(14 - i, 8, bit(i));
    for (let i = 0; i < 8; i++) set(size - 1 - i, 8, bit(i));
    for (let i = 8; i < 15; i++) set(8, size - 15 + i, bit(i));
    set(8, size - 8, true);
  };
  format(0);

  const words = codewords(bytes, version);
  let at = 0;
  for (let right = size - 1; right >= 1; right -= 2) {
    if (right === 6) right = 5;
    for (let step = 0; step < size; step++) for (let j = 0; j < 2; j++) {
      const x = right - j, y = ((right + 1) & 2) === 0 ? size - 1 - step : step;
      if (fixed[y][x] || at >= words.length * 8) continue;
      grid[y][x] = ((words[at >>> 3] >>> (7 - (at & 7))) & 1) === 1;
      at += 1;
    }
  }

  const flip = mask => grid.forEach((row, y) => row.forEach((_, x) => { if (!fixed[y][x] && masks[mask](x, y)) row[x] = !row[x]; }));
  let best = 0, least = Infinity;
  for (let mask = 0; mask < 8; mask++) {
    flip(mask);
    format(mask);
    const score = penalty(grid);
    if (score < least) { least = score; best = mask; }
    flip(mask);
  }
  flip(best);
  format(best);
  return grid;
}

/** The standard's measure of how hard a pattern is to scan. */
function penalty(grid) {
  const size = grid.length;
  let score = 0, dark = 0;
  const lines = [...grid, ...grid.map((_, x) => grid.map(row => row[x]))];
  for (const line of lines) {
    let run = 1;
    for (let i = 1; i <= size; i++) {
      if (i < size && line[i] === line[i - 1]) { run += 1; continue; }
      if (run >= 5) score += run - 2;
      run = 1;
    }
    const text = line.map(Number).join('');
    for (const like of ['10111010000', '00001011101']) {
      for (let i = text.indexOf(like); i >= 0; i = text.indexOf(like, i + 1)) score += 40;
    }
  }
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    if (grid[y][x]) dark += 1;
    if (x && y && grid[y][x] === grid[y - 1][x] && grid[y][x] === grid[y][x - 1] && grid[y][x] === grid[y - 1][x - 1]) score += 3;
  }
  return score + Math.floor(Math.abs(dark * 20 - size * size * 10) / (size * size)) * 10;
}

/** One rectangle for each run of dark squares, so no seams show between neighbors. */
export function runs(grid) {
  const found = [];
  grid.forEach((row, y) => {
    for (let x = 0; x < row.length; x++) {
      if (!row[x]) continue;
      const start = x;
      while (row[x + 1]) x += 1;
      found.push([start, y, x - start + 1]);
    }
  });
  return found;
}
