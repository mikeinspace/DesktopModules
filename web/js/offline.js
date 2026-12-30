// Downloads the pictures, music and other files that cards and themes otherwise get when they are first used.
import { files } from './offlinefiles.js';
import { el, store } from './ui.js';

const megabytes = bytes => `${Math.max(0.1, bytes / 1e6).toFixed(bytes < 1e7 ? 1 : 0)} MB`;
export const sizeOf = list => list.reduce((sum, [, size]) => sum + size, 0);
/** The files that aren't on this phone yet. `kept` is every address already saved. */
export const missingFrom = kept => files.filter(([path]) => !kept.has(path));

/** Paths of the saved files, relative to the app. */
async function keptPaths() {
  const base = new URL('./', location.href).href, kept = new Set();
  for (const name of await caches.keys()) {
    if (!/^(stems|materials|extras)-/.test(name)) continue;
    for (const { url } of await (await caches.open(name)).keys()) if (url.startsWith(base)) kept.add(decodeURI(url.slice(base.length)));
  }
  return kept;
}

/** Gets each file, a few at a time. The service worker keeps what passes through it. */
export async function download(list, { get, going, tell }) {
  const queue = [...list];
  let failed = 0;
  const worker = async () => {
    // A lost connection would fail every file left, so a few failures end the run.
    while (queue.length && going() && failed < 4) {
      const [path, size] = queue.shift();
      try { await get(path); tell(size); } catch { failed += 1; }
    }
  };
  await Promise.all(Array.from({ length: 4 }, worker));
}

const get = async path => {
  const answer = await fetch(path, { signal: AbortSignal.timeout(60_000) });
  if (!answer.ok) throw new Error('HTTP ' + answer.status);
  await answer.arrayBuffer();
};

export async function offlineSheet(app, up) {
  const button = el('<button type="button" class="main wide"></button>');
  const bar = el('<progress class="fetched" max="1" value="0" aria-label="Downloaded" hidden></progress>');
  const state = el('<p role="status"></p>');
  const open = () => button.isConnected && app.busy();
  let missing = [];
  const look = async () => {
    missing = missingFrom(await keptPaths());
    const done = !missing.length;
    button.hidden = done;
    button.disabled = false;
    button.textContent = `Download ${megabytes(sizeOf(missing))}`;
    if (done) state.textContent = 'Everything is on this phone.';
    return done;
  };
  button.textContent = 'Checking…';
  button.disabled = true;
  app.sheet('Use offline', 'Some cards and themes download their pictures or music the first time you use them. Get them all now, and they work without a connection. Live prices, weather, radio, videos and most Rare Pepe pictures still need the internet.', [bar, state, button], up);
  if (!globalThis.caches || !navigator.serviceWorker?.controller) {
    button.hidden = true;
    state.textContent = 'This browser isn’t keeping the app’s files yet. Close the app, open it again and try once more.';
    return;
  }
  button.onclick = async () => {
    button.disabled = true;
    button.textContent = 'Downloading…';
    state.textContent = '';
    const whole = sizeOf(missing);
    let have = 0;
    bar.value = 0;
    bar.hidden = false;
    // Closing the sheet stops it. What has arrived stays.
    await download(missing, { get, going: open, tell(size) { have += size; bar.value = have / whole; } });
    store.set('offline', true);
    const done = await look().catch(() => false);
    bar.hidden = true;
    if (!done && open()) state.textContent = navigator.onLine ? 'Some files didn’t arrive, or this phone is short of space. Try again to get the rest.' : 'The connection was lost. Try again to get the rest.';
  };
  try { await look(); } catch { button.hidden = true; state.textContent = 'The saved files couldn’t be checked.'; }
}

/** An update can replace some files. Someone who asked for them all is offered the new ones. */
export async function offerMissing(app) {
  if (!store.get('offline', false) || !navigator.onLine || !globalThis.caches || !navigator.serviceWorker?.controller) return;
  try {
    const missing = missingFrom(await keptPaths());
    if (missing.length) app.toast(`${megabytes(sizeOf(missing))} to download for offline use`, 'Download', () => offlineSheet(app));
  } catch { /* It can be asked for from Themes. */ }
}
