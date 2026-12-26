// Draws a card of a stack much as its Mac would have: picture, then parts, background first.
import { layer } from './calm.js';

const usual = { 0: 'Chicago', 1: 'Geneva', 2: 'New York', 3: 'Geneva', 4: 'Monaco', 20: 'Times', 21: 'Helvetica', 22: 'Courier' };
/** These fonts left with the old Mac, so use the nearest ones on this device. */
const families = {
  Chicago: 'system-ui, sans-serif', Charcoal: 'system-ui, sans-serif', 'New York': 'ui-serif, "New York", Georgia, serif', Geneva: 'Geneva, "Helvetica Neue", Arial, sans-serif',
  Monaco: 'Monaco, ui-monospace, Menlo, monospace', Courier: '"Courier New", monospace', Times: '"Times New Roman", serif', Palatino: 'Palatino, "Palatino Linotype", serif', Helvetica: 'Helvetica, Arial, sans-serif',
};
const sizeOf = part => part.size ? Math.min(200, part.size) : 12;

function fontOf(stack, part, size = sizeOf(part)) {
  const name = stack.fonts.get(part.font) ?? usual[part.font] ?? 'Geneva';
  const weight = part.face & 1 ? 700 : ['Chicago', 'Charcoal'].includes(name) ? 600 : 400;
  // A name comes from the file, so it can't be put in as it is.
  const family = Object.hasOwn(families, name) ? families[name] : `"${name.replace(/[^\p{L}\p{N} -]/gu, '')}", ${families.Geneva}`;
  return `${part.face & 2 ? 'italic ' : ''}${weight} ${size}px ${family}`;
}

/** Breaks text into lines that fit. */
export function wrapped(text, width, measure) {
  const lines = [];
  for (const paragraph of text.split('\n')) {
    let line = '';
    for (const word of paragraph.match(/\S+\s*|\s+/g) ?? []) {
      if (line && measure((line + word).trimEnd()) > width) { lines.push(line); line = ''; }
      line += word;
      // A word longer than a line breaks where it must.
      while (line.length > 1 && measure(line.trimEnd()) > width) {
        let end = line.length - 1;
        while (end > 1 && measure(line.slice(0, end)) > width) end--;
        lines.push(line.slice(0, end));
        line = line.slice(end);
      }
    }
    lines.push(line);
  }
  return lines.map(line => line.trimEnd());
}

function bitmap(width, height, ink) {
  const canvas = layer(width, height), context = canvas.getContext('2d'), image = context.createImageData(width, height);
  for (let i = 0; i < width * height; i++) {
    const value = ink(i);
    if (value) image.data.set(value === 1 ? [255, 255, 255, 255] : [0, 0, 0, 255], i * 4);
  }
  context.putImageData(image, 0, 0);
  return canvas;
}

/** Draws a card at twice its size. Returns the page, and the fields whose text doesn't all fit, to open in full. */
export function paintCard(stack, card) {
  const canvas = layer(stack.width * 2, stack.height * 2);
  const context = canvas.getContext('2d'), readings = [];
  context.setTransform(2, 0, 0, 2, 0, 0);
  context.imageSmoothingEnabled = false;
  context.fillStyle = '#fff';
  context.fillRect(0, 0, stack.width, stack.height);

  const box = ({ x, y, width, height }, { radius = 0, fill = true, line = 1 } = {}) => {
    if (width <= line || height <= line) return;
    context.beginPath();
    context.roundRect(x + line / 2, y + line / 2, width - line, height - line, Math.min(radius, (width - line) / 2, (height - line) / 2));
    if (fill) { context.fillStyle = '#fff'; context.fill(); }
    if (line) { context.strokeStyle = '#000'; context.lineWidth = line; context.stroke(); }
  };
  const shadow = ({ x, y, width, height }, radius = 0) => {
    const face = { x, y, width: Math.max(1, width - 2), height: Math.max(1, height - 2) };
    context.beginPath();
    context.roundRect(x + 2, y + 2, face.width, face.height, Math.min(radius, face.width / 2, face.height / 2));
    context.fillStyle = '#000';
    context.fill();
    box(face, { radius });
    return face;
  };
  const clip = ({ x, y, width, height }) => { context.beginPath(); context.rect(x, y, width, height); context.clip(); };
  const alignOf = part => part.alignment === 1 ? 'center' : part.alignment === -1 ? 'right' : 'left';
  const write = (text, { x, width }, baseline, part, align) => {
    context.textAlign = align;
    const at = align === 'center' ? x + width / 2 : align === 'right' ? x + width : x;
    context.fillText(text, at, baseline);
    if (part.face & 4) {
      const long = context.measureText(text).width;
      context.fillRect(align === 'center' ? at - long / 2 : align === 'right' ? at - long : at, baseline + 1.5, long, 1);
    }
  };

  const drawField = (part, text) => {
    let face = { ...part.frame };
    if (part.style === 'opaque') box(face, { line: 0 });
    else if (part.style === 'shadow') face = shadow(face);
    else if (part.style !== 'transparent') box(face);
    if (part.style === 'scrolling' && face.width > 32) {
      box({ x: face.x + face.width - 16, y: face.y, width: 16, height: face.height });
      face.width -= 15;
    }
    const margin = part.wideMargins ? 8 : 4, top = face.y + (part.wideMargins ? 6 : 2), room = { x: face.x + margin, width: face.width - margin * 2 }, bottom = face.y + face.height;
    if (room.width <= 0 || bottom - top <= 0) return false;
    const size = sizeOf(part), ruled = part.lineHeight || Math.max(9, part.size) * 1.33, step = part.fixedLines && part.lineHeight ? part.lineHeight : size * 1.2;
    clip(face);
    if (part.showsLines) {
      context.strokeStyle = '#000';
      context.lineWidth = 0.5;
      context.setLineDash([1, 2]);
      context.beginPath();
      for (let y = top + ruled; y < bottom; y += ruled) { context.moveTo(room.x, y); context.lineTo(room.x + room.width, y); }
      context.stroke();
      context.setLineDash([]);
    }
    context.fillStyle = '#000';
    context.font = fontOf(stack, part);
    const lines = text ? wrapped(text, room.width, line => context.measureText(line).width) : [];
    lines.forEach((line, i) => { if (top + i * step < bottom) write(line, room, top + (i + 1) * step - size * 0.24, part, alignOf(part)); });
    return lines.length * step > bottom - top + ruled / 2;
  };

  const drawButton = (part, text) => {
    let face = { ...part.frame };
    const { style } = part;
    if (style === 'opaque') box(face, { line: 0 });
    else if (style === 'rectangle' || style === 'scrolling') box(face);
    else if (style === 'roundRect') face = shadow(face, 7);
    else if (style === 'shadow' || style === 'popup') face = shadow(face);
    else if (style === 'standard') box(face, { radius: 7 });
    else if (style === 'normal') {
      box(face, { radius: 11, line: 3 });
      face = { x: face.x + 4, y: face.y + 4, width: Math.max(1, face.width - 8), height: Math.max(1, face.height - 8) };
      box(face, { radius: 7 });
    }
    // A background button's highlight on this card is kept as its text.
    const on = part.shared ? part.highlighted : text === '1' || part.highlighted, middle = face.y + face.height / 2;
    clip(part.frame);
    const title = (name, room, align, size = sizeOf(part)) => {
      context.font = fontOf(stack, part, size);
      context.fillStyle = part.enabled ? '#000' : '#808080';
      write(name, room, room.y + room.height / 2 + size * 0.35, part, align);
    };
    if (style === 'checkBox' || style === 'radio') {
      const mark = { x: face.x + 3, y: middle - 6, width: 12, height: 12 }, right = mark.x + 17;
      box(mark, { radius: style === 'radio' ? 6 : 0 });
      if (on) {
        context.fillStyle = context.strokeStyle = '#000';
        context.beginPath();
        if (style === 'radio') { context.arc(mark.x + 6, middle, 3, 0, Math.PI * 2); context.fill(); }
        else { context.moveTo(mark.x, mark.y); context.lineTo(mark.x + 12, mark.y + 12); context.moveTo(mark.x + 12, mark.y); context.lineTo(mark.x, mark.y + 12); context.stroke(); }
      }
      if (part.showsName) title(part.name, { ...face, x: right, width: face.x + face.width - right }, 'left');
    } else if (style === 'popup') {
      const label = part.showsName ? Math.min(part.titleWidth, face.width) : 0, end = face.x + face.width;
      if (label) title(part.name, { ...face, x: face.x + 3, width: label }, 'left');
      title(text.split('\n').find(Boolean) ?? '', { ...face, x: face.x + label + 6 }, 'left');
      context.fillStyle = '#000';
      context.beginPath();
      context.moveTo(end - 14, middle - 3); context.lineTo(end - 4, middle - 3); context.lineTo(end - 9, middle + 3);
      context.fill();
    } else {
      if (part.icon) {
        const x = face.x + face.width / 2 - 16, y = Math.round(middle - 16 - (part.showsName ? 6 : 0)), icon = stack.icon(part.icon);
        if (icon) context.drawImage(bitmap(32, 32, i => icon[i >> 3] & 0x80 >> i % 8 ? 2 : 0), x, y);
        else {
          // The icon belonged to HyperCard or was lost in copying. Show that something is here to press.
          context.strokeStyle = '#000';
          context.lineWidth = 1;
          context.setLineDash([2, 2]);
          context.strokeRect(x + 4.5, y + 4.5, 23, 23);
          context.setLineDash([]);
        }
        if (part.showsName) title(part.name, { x: face.x, y: y + 30, width: face.width, height: 14 }, 'center', 9);
      } else if (part.showsName) title(part.name, face, alignOf(part));
      if (on) {
        context.globalCompositeOperation = 'difference';
        context.fillStyle = '#fff';
        context.fillRect(face.x + 1, face.y + 1, face.width - 2, face.height - 2);
      }
    }
  };

  const draw = (from, inBackground) => {
    const picture = from.showsPicture && stack.picture(from.picture);
    if (picture) context.drawImage(bitmap(picture.width, picture.height, i => picture.pixels[i]), 0, 0);
    for (const part of from.parts) {
      if (!part.visible || !part.frame.width || !part.frame.height) continue;
      const text = stack.text(part, card, inBackground);
      context.save();
      if (!part.isField) drawButton(part, text);
      else if (drawField(part, text)) readings.push({ name: part.name || 'Text', frame: part.frame, text });
      context.restore();
    }
  };
  if (stack.background(card)) draw(stack.background(card), true);
  draw(card, false);
  return { page: canvas, readings };
}

/** Copies a page to exactly the pixels it covers. Averaging each one keeps the dots of old pictures from turning into blotches. */
export function shrink(page, canvas, across) {
  const width = Math.max(1, Math.min(page.width, across)), height = Math.max(1, Math.round(page.height * width / page.width));
  canvas.width = width;
  canvas.height = height;
  const from = page.getContext('2d').getImageData(0, 0, page.width, page.height).data, context = canvas.getContext('2d'), image = context.createImageData(width, height);
  /** Which source pixels each finished one covers, and how much of each. */
  const cover = (many, few) => Array.from({ length: few }, (_, i) => {
    const start = i * many / few, end = (i + 1) * many / few, parts = [];
    for (let at = Math.floor(start); at < Math.min(many, end); at++) parts.push([at, (Math.min(at + 1, end) - Math.max(at, start)) * few / many]);
    return parts;
  });
  const columns = cover(page.width, width), rows = cover(page.height, height);
  // A page has only grays, so one channel is enough.
  const narrow = new Float32Array(width * page.height);
  for (let y = 0; y < page.height; y++) for (let x = 0; x < width; x++) for (const [at, part] of columns[x]) narrow[y * width + x] += from[(y * page.width + at) * 4] * part;
  for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) {
    let sum = 0;
    for (const [at, part] of rows[y]) sum += narrow[at * width + x] * part;
    const to = (y * width + x) * 4;
    image.data[to] = image.data[to + 1] = image.data[to + 2] = sum;
    image.data[to + 3] = 255;
  }
  context.putImageData(image, 0, 0);
}
