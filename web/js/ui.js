// Small helpers shared by the shell and the cards. Safe to import without a page, for the tests.
// An attribute given twice keeps its first value, so a drawing's own come before the usual ones.
export const svg = (paths, attributes = '') => `<svg ${attributes} viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${paths}</svg>`;

export const icon = {
  chevron: svg('<path d="M4 8l8 8 8-8"/>', 'stroke-width="2.6"'),
  back: svg('<path d="M15 4l-8 8 8 8"/>', 'stroke-width="2.4"'),
  forward: svg('<path d="M9 4l8 8-8 8"/>', 'stroke-width="2.4"'),
  search: svg('<circle cx="10.500" cy="10.500" r="6.500"/><path d="M15.500 15.500L20.500 20.500"/>', 'stroke-width="2.2"'),
  close: svg('<path d="M6 6l12 12M18 6L6 18"/>', 'stroke-width="2.4"'),
  plus: svg('<path d="M12 5v14M5 12h14"/>', 'stroke-width="2.4"'),
  minus: svg('<path d="M5 12h14"/>', 'stroke-width="2.4"'),
  trash: svg('<path d="M4 7h16M9 7V4h6v3M6 7l1 14h10l1-14M10 11v6M14 11v6"/>', 'stroke-width="2"'),
  pencil: svg('<path d="M4 20l1-5L16 4l4 4L9 19z"/>', 'stroke-width="2.2"'),
  dots: svg('<path d="M5 12v.01M12 12v.01M19 12v.01"/>', 'stroke-width="3.4"'),
  play: svg('<path d="M7 4l13 8-13 8z" fill="currentColor"/>'),
  pause: svg('<path d="M8 5v14M16 5v14"/>', 'stroke-width="4"'),
  next: svg('<path d="M5 5l10 7-10 7zM19 5v14" fill="currentColor"/>', 'stroke-width="2.4"'),
  undo: svg('<path d="M4 4v6h6M4.500 10a8 8 0 1 1-.5 4"/>', 'stroke-width="2.2"'),
  turn: svg('<path d="M20 4v6h-6M19.500 10a8 8 0 1 0 .5 4"/>', 'stroke-width="2.4"'),
  grid: svg('<path d="M5 5h.01M12 5h.01M19 5h.01M5 12h.01M12 12h.01M19 12h.01M5 19h.01M12 19h.01M19 19h.01"/>', 'stroke-width="5" stroke-linecap="square"'),
  left: svg('<path d="M20 12H4M10 6l-6 6 6 6"/>', 'stroke-width="2.6"'),
  right: svg('<path d="M4 12h16M14 6l6 6-6 6"/>', 'stroke-width="2.6"'),
  drop: svg('<path d="M12 3v12M6 10l6 6 6-6M5 21h14"/>', 'stroke-width="2.6"'),
  swap: svg('<path d="M8 20V4M4 8l4-4 4 4M16 4v16M12 16l4 4 4-4"/>', 'stroke-width="2.2"'),
  clock: svg('<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>', 'stroke-width="2"'),
  share: svg('<path d="M12 15V3M8 6.500L12 2.500l4 4M7 10H5v11h14V10h-2"/>', 'stroke-width="2.200"'),
  theme: svg('<circle cx="12" cy="12" r="9"/><path d="M12 3a9 9 0 0 1 0 18z" fill="currentColor"/>'),
  grip: `<svg viewBox="0 0 10 10" fill="currentColor" aria-hidden="true">${[1, 5, 9].flatMap(y => [1, 5, 9].map(x => `<circle cx="${x}" cy="${y}" r="1"/>`)).join('')}</svg>`,
  sound: svg('<path d="M4 9.500h3.500L12 5.500v13l-4.500-4H4z" fill="currentColor"/><path d="M15.500 9a4.500 4.500 0 0 1 0 6M18 6.500a8 8 0 0 1 0 11"/>', 'stroke-width="2"'),
  mute: svg('<path d="M4 9.500h3.500L12 5.500v13l-4.500-4H4z" fill="currentColor"/><path d="M16 9.500l5 5M21 9.500l-5 5"/>', 'stroke-width="2"'),
  stop: svg('<rect x="6" y="6" width="12" height="12" rx="1.500" fill="currentColor"/>'),
  out: svg('<path d="M7 17L17 7M8 7h9v9"/>', 'stroke-width="2.6"'),
  heart: svg('<path d="M12 20C4 14.500 3 11 3 8.500A4.500 4.500 0 0 1 12 7a4.500 4.500 0 0 1 9 1.500c0 2.500-1 6-9 11.500z"/>', 'stroke-width="2"'),
  note: svg('<path d="M9 18V5l10-2v13"/><ellipse cx="6.500" cy="18" rx="2.500" ry="2" fill="currentColor"/><ellipse cx="16.500" cy="16" rx="2.500" ry="2" fill="currentColor"/>', 'stroke-width="2.200"'),
  tap: svg('<path d="M9 14V6.500a1.500 1.500 0 0 1 3 0V12l5.500 1.200c1.300.300 2 1.300 1.800 2.600L18.500 21h-8L6 15.500c-.700-1 .600-2.300 1.700-1.500zM6 8a4.800 4.800 0 1 1 9 0"/>'),
  shuffle: svg('<path d="M3 7h4l10 10h4M3 17h4l3-3M14 10l3-3h4M18 4l3 3-3 3M18 14l3 3-3 3"/>', 'stroke-width="2"'),
  globe: svg('<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c5 5 5 13 0 18M12 3c-5 5-5 13 0 18"/>'),
  watch: svg('<circle cx="12" cy="14" r="7.500"/><path d="M12 14V10M9.500 2.500h5M12 2.500v4"/>', 'stroke-width="2"'),
  wifi: svg('<path d="M2.500 9.500a14 14 0 0 1 19 0M6 13.500a9 9 0 0 1 12 0M9.300 17a4.200 4.200 0 0 1 5.400 0M12 20v.01"/>', 'stroke-width="2.400"'),
  offline: svg('<path d="M2.500 9.500a14 14 0 0 1 4-2.600M11 5.800a14 14 0 0 1 10.500 3.700M6 13.500a9 9 0 0 1 4-2.200M9.300 17a4.200 4.200 0 0 1 5.400 0M12 20v.01M4 3l16 18"/>', 'stroke-width="2.200"'),
  reply: svg('<circle cx="12" cy="12" r="10" fill="currentColor" stroke="none"/><path d="M12 7v5l3 2" stroke="#0b2130"/>', 'stroke-width="2.400"'),
  load: svg('<circle cx="12" cy="12" r="10" fill="currentColor" stroke="none"/><path d="M12 7v9M8.500 12.500L12 16l3.500-3.500" stroke="#0b2130"/>', 'stroke-width="2.400"'),
  offcam: svg('<path d="M3 3l18 18M8 6h6a2 2 0 0 1 2 2v5M16 16.500a2 2 0 0 1-2 1.500H5a2 2 0 0 1-2-2V8a2 2 0 0 1 1.500-2M16 11l5-3.500v9l-3-2"/>'),
  flip: svg('<path d="M4 8h15M16 4.500L19.500 8 16 11.500M20 16H5M8 12.500L4.500 16 8 19.500"/>', 'stroke-width="2"'),
  sun: svg('<circle cx="12" cy="12" r="4.500" fill="currentColor"/><path d="M12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.400 1.400M17.600 17.600L19 19M5 19l1.400-1.400M17.600 6.400L19 5"/>'),
  moon: svg('<path d="M20 14.500A8.500 8.500 0 1 1 9.500 4a7 7 0 0 0 10.500 10.500z" fill="currentColor"/>'),
};

/** Markup must be fixed text. Put anything typed or downloaded in with textContent. */
export function el(html) {
  const holder = document.createElement('template');
  holder.innerHTML = html.trim();
  return holder.content.firstElementChild;
}

export const stillness = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
export const clamp = (value, low, high) => Math.min(high, Math.max(low, value));

/** A still copy of a card, to show it somewhere else. */
export function picture(node) {
  const copy = node.cloneNode(true);
  // A clone leaves out drawings and typed text.
  const drawings = node.querySelectorAll('canvas');
  copy.querySelectorAll('canvas').forEach((canvas, i) => { if (drawings[i].width && drawings[i].height) canvas.getContext('2d').drawImage(drawings[i], 0, 0); });
  const fields = node.querySelectorAll('input,textarea,select');
  copy.querySelectorAll('input,textarea,select').forEach((field, i) => { field.value = fields[i].value; });
  const text = node.querySelector('.prose');
  // A clone also starts from the top.
  if (text?.scrollTop) copy.querySelector('.prose').firstElementChild.style.marginTop = `-${text.scrollTop}px`;
  copy.inert = true;
  copy.setAttribute('aria-hidden', 'true');
  return copy;
}

/** Follows one finger or the mouse from press to release. */
export function drag(node, down, move, up) {
  let pointer = null;
  node.addEventListener('pointerdown', event => {
    if (pointer !== null || event.button) return;
    pointer = event.pointerId;
    try { node.setPointerCapture(pointer); } catch { /* A made-up pointer can't be captured. */ }
    down(event);
  });
  node.addEventListener('pointermove', event => { if (event.pointerId === pointer) move(event); });
  for (const name of ['pointerup', 'pointercancel']) {
    node.addEventListener(name, event => {
      if (event.pointerId !== pointer) return;
      pointer = null;
      up?.(event, name === 'pointercancel');
    });
  }
}

/** Gives the owner a file: a phone's share sheet can save it, and a computer downloads it. Reports which one happened. */
export async function handOver(file) {
  if (matchMedia('(pointer: coarse)').matches && navigator.canShare?.({ files: [file] })) {
    try { await navigator.share({ files: [file] }); return 'shared'; } catch (error) { if (error.name === 'AbortError') return 'cancelled'; }
  }
  const link = el('<a></a>');
  link.href = URL.createObjectURL(file);
  link.download = file.name;
  // A link does nothing until it is on the page.
  document.body.append(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(link.href), 60_000);
  return 'downloaded';
}

/** Settings and notes, kept only in this browser. */
export const store = {
  get(key, fallback) {
    try {
      const text = localStorage.getItem('modules.' + key);
      return text === null ? fallback : JSON.parse(text);
    } catch { return fallback; }
  },
  /** Reports whether it was saved, so a full or blocked store never loses text silently. */
  set(key, value) {
    try { localStorage.setItem('modules.' + key, JSON.stringify(value)); return true; } catch { return false; }
  },
  remove(key) { try { localStorage.removeItem('modules.' + key); } catch { /* Nothing was stored. */ } },
};

/** Sizes a canvas for the screen and returns a context measured in the card's own units. */
export function fitCanvas(canvas, width, height) {
  const box = canvas.getBoundingClientRect();
  const scale = window.devicePixelRatio || 1;
  const across = Math.max(1, Math.round(box.width * scale)), down = Math.max(1, Math.round(box.height * scale));
  if (canvas.width !== across || canvas.height !== down) { canvas.width = across; canvas.height = down; }
  const context = canvas.getContext('2d');
  context.setTransform(across / width, 0, 0, down / height, 0, 0);
  context.clearRect(0, 0, width, height);
  return context;
}

/** Makes words smaller, by a fifth at most, until they end above what is below them. Phones differ in how much fits on a line. */
export function fitWords(words, below) {
  words.style.fontSize = words.style.lineHeight = '';
  const { fontSize, lineHeight } = getComputedStyle(words), tall = parseFloat(lineHeight) / parseFloat(fontSize);
  for (let size = 0.96; size >= 0.8 && words.offsetHeight && words.getBoundingClientRect().bottom > below.getBoundingClientRect().top; size -= 0.04) {
    words.style.fontSize = `${size}em`;
    words.style.lineHeight = tall;
  }
}

export function roundRect(context, x, y, width, height, radius) {
  context.beginPath();
  context.roundRect(x, y, width, height, radius);
}

/** Shrinks one line of text until it fits, down to two thirds of its usual size. */
export function fitText(node, size = 1.1) {
  node.style.fontSize = '';
  const room = node.clientWidth, needed = node.scrollWidth;
  if (room && needed > room) node.style.fontSize = `${(size * Math.max(0.65, room / needed * 0.98)).toFixed(3)}rem`;
}
