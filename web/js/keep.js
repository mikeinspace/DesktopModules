// What the drawing cards and the camera share: saving work on this phone, and handing over a finished picture.
import { el, handOver, store } from './ui.js';
import { layer } from './calm.js';
import { photos } from './photos.js';

/** Saves a drawing, and says so when it doesn't fit. */
export function saveArt(app, key, value) {
  if (!store.set(key, value)) app.toast('There isn’t enough room to save this drawing');
}

/** A copy of a drawing on a plain ground, so it looks the same everywhere. `scale` enlarges it without blurring. */
export function finished(canvas, ground, scale = 1) {
  const copy = layer(canvas.width * scale, canvas.height * scale), context = copy.getContext('2d');
  context.fillStyle = ground;
  context.fillRect(0, 0, copy.width, copy.height);
  context.imageSmoothingEnabled = false;
  context.drawImage(canvas, 0, 0, copy.width, copy.height);
  return copy;
}

/** Shows a finished picture with ways to keep it, and a card's own buttons after them. */
export async function keep(app, canvas, name, { note = 'Your drawing also stays on its card.', type = 'image/png', more = [] } = {}) {
  const blob = await new Promise(done => canvas.toBlob(done, type, 0.92));
  if (!blob) { app.toast('The picture couldn’t be made'); return; }
  const file = new File([blob], `${name}.${type === 'image/png' ? 'png' : 'jpg'}`, { type });
  const image = el('<img class="bigcode">');
  image.alt = name;
  image.src = canvas.toDataURL(type, 0.92);
  // A tall page would push its buttons out of view.
  if (canvas.height > canvas.width) Object.assign(image.style, { width: 'auto', maxHeight: '36vh' });
  const share = el('<button type="button" class="opt">Save or share…</button>');
  share.onclick = async () => { if (await handOver(file) === 'downloaded') { app.close(); app.toast('Picture downloaded'); } };
  const frame = el('<button type="button" class="opt">Send to Photo Frame</button>');
  frame.onclick = async () => {
    frame.disabled = true;
    try {
      const added = await photos.add(file);
      if (!photos.save([...photos.list(), added])) throw new Error('full');
    } catch { app.close(); app.toast('There isn’t enough room to add this picture'); return; }
    app.close();
    const shown = (store.get('pages', null) ?? []).some(({ cards }) => cards.includes('photos'));
    app.toast(shown ? 'Added to Photo Frame' : 'Added. Tap + to put Photo Frame on a page.');
  };
  app.sheet(name, note, [image, share, frame, ...more]);
}
