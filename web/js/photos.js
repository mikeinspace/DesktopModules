// The photos in Photo Frame. Each one is copied into this browser's database, where there is room. Their order and crops are ordinary settings.
import { clamp, store } from './ui.js';

const longest = 1600;
const links = new Map();
let opening;

const base = () => opening ??= new Promise((done, fail) => {
  const ask = indexedDB.open('modules', 1);
  ask.onupgradeneeded = () => ask.result.createObjectStore('photos');
  ask.onsuccess = () => { ask.result.onclose = () => { opening = null; }; done(ask.result); };
  ask.onerror = () => fail(ask.error);
});
/** Runs one step on the stored pictures, all or nothing. */
async function act(mode, run, again = true) {
  try {
    const deal = (await base()).transaction('photos', mode), ask = run(deal.objectStore('photos'));
    return await new Promise((done, fail) => { deal.oncomplete = () => done(ask?.result); deal.onerror = deal.onabort = () => fail(deal.error); });
  } catch (error) {
    opening = null;
    // An iPhone can drop the connection while the app is in the background.
    if (again && error?.name !== 'QuotaExceededError') return act(mode, run, false);
    throw error;
  }
}

/** Saved entries that make sense, each with a crop from -1 to 1 on both sides. */
export const readPhotos = saved => (Array.isArray(saved) ? saved : []).filter(photo => typeof photo?.id === 'string')
  .map(({ id, x, y }) => ({ id, x: clamp(Number(x) || 0, -1, 1), y: clamp(Number(y) || 0, -1, 1) }));

/** How far a picture can move each way when it fills its frame. */
export function cropLimit(image, frame) {
  const scale = Math.max(frame.width / image.width, frame.height / image.height);
  return { x: Math.max(0, (image.width * scale - frame.width) / 2), y: Math.max(0, (image.height * scale - frame.height) / 2) };
}
/** A side that already fits keeps its saved place. */
export const cropMove = (from, by, limit) => ({
  x: limit.x > 0.001 ? clamp(from.x + by.x / limit.x, -1, 1) : from.x,
  y: limit.y > 0.001 ? clamp(from.y + by.y / limit.y, -1, 1) : from.y,
});

/** Draws a chosen file, turned the right way up, with neither side longer than `side`. */
export async function drawn(file, side) {
  const image = new Image(), link = URL.createObjectURL(file);
  try {
    image.src = link;
    await image.decode();
    const scale = Math.min(1, side / Math.max(image.naturalWidth, image.naturalHeight));
    const canvas = document.createElement('canvas');
    canvas.width = Math.max(1, Math.round(image.naturalWidth * scale));
    canvas.height = Math.max(1, Math.round(image.naturalHeight * scale));
    const context = canvas.getContext('2d', { willReadFrequently: true });
    context.fillStyle = '#fff';
    context.fillRect(0, 0, canvas.width, canvas.height);
    context.drawImage(image, 0, 0, canvas.width, canvas.height);
    return canvas;
  } finally { URL.revokeObjectURL(link); }
}

const encode = blob => new Promise((done, fail) => {
  const reader = new FileReader();
  reader.onload = () => done(reader.result.split(',')[1]);
  reader.onerror = () => fail(reader.error);
  reader.readAsDataURL(blob);
});
const decode = data => new Blob([Uint8Array.from(atob(data), letter => letter.charCodeAt(0))], { type: 'image/jpeg' });

export const photos = {
  list: () => readPhotos(store.get('photos', [])),
  /** Tells Photo Frame, which may be on the page in view. */
  save(list) {
    const kept = store.set('photos', list);
    document.dispatchEvent(new Event('photos'));
    return kept;
  },
  /** A stored picture, or nothing if it is gone. */
  blob: id => act('readonly', box => box.get(id)),
  /** An address to show a picture from, or nothing if it is gone. */
  async link(id) {
    if (!links.has(id)) {
      const blob = await photos.blob(id);
      if (!blob) return null;
      links.set(id, URL.createObjectURL(blob));
    }
    return links.get(id);
  },
  /** Copies a picture into the app and returns its entry. */
  async add(file) {
    const canvas = await drawn(file, longest), id = crypto.randomUUID();
    const blob = await new Promise(done => canvas.toBlob(done, 'image/jpeg', 0.86));
    await act('readwrite', box => box.put(blob, id));
    return { id, x: 0, y: 0 };
  },
  /**
   * Deletes pictures no longer in the list. It runs when the app opens, not when a photo is removed, so that Undo
   * still has them.
   */
  async tidy() {
    const saved = store.get('photos', null);
    if (!Array.isArray(saved)) return;
    const wanted = readPhotos(saved).map(photo => photo.id);
    const extra = (await act('readonly', box => box.getAllKeys())).filter(id => !wanted.includes(id));
    if (extra.length) await act('readwrite', box => { for (const id of extra) box.delete(id); });
  },
  /** Every listed picture as text, for a backup. */
  async pack() {
    const packed = [];
    for (const { id } of photos.list()) {
      try { const blob = await photos.blob(id); if (blob) packed.push({ id, data: await encode(blob) }); } catch { /* The backup says how many are missing. */ }
    }
    return packed;
  },
  /** Stores a backup's pictures beside the ones already here. */
  async unpack(packed) {
    const blobs = packed.map(({ id, data }) => [id, decode(data)]);
    if (blobs.length) await act('readwrite', box => { for (const [id, blob] of blobs) box.put(blob, id); });
  },
};

/** Opens the phone's own photo picker, which also offers the camera. */
export function choose(many, done) {
  const input = document.createElement('input');
  Object.assign(input, { type: 'file', accept: 'image/*', multiple: many, hidden: true });
  input.onchange = () => { done([...input.files]); input.remove(); };
  input.oncancel = () => input.remove();
  document.body.append(input);
  input.click();
}
