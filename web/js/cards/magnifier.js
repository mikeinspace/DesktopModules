import { clamp, drag, icon, store } from '../ui.js';

/**
 * The back camera to ask for. An iPhone's Triple and Dual Wide cameras change to the close-up lens by themselves,
 * but the one a web page gets first may not. Null keeps the first one. Labels are there only once the camera is allowed.
 */
export const closeUp = devices => {
  const cameras = devices.filter(device => device.kind === 'videoinput');
  return (cameras.find(({ label }) => /back triple/i.test(label)) ?? cameras.find(({ label }) => /back dual wide/i.test(label)))?.deviceId ?? null;
};
export const least = 1, most = 10;
export const zoomWords = zoom => `${zoom >= 9.95 ? Math.round(zoom) : zoom.toFixed(1)}×`;
/** How far a held picture can move, in lens widths, before its edge would show in the glass. */
export const reach = (zoom, wide, tall) => [wide, tall].map(side => Math.max(0, (side / Math.min(wide, tall) * zoom - 1) / 2));

const reasons = { NotAllowedError: 'Allow the camera for this app, then try again.', NotFoundError: 'There’s no camera here.', NotReadableError: 'Another app is using the camera.' };

export default {
  id: 'magnifier', name: 'Loupe',
  html: `<div class="body"><div class="magnifier-glass" tabindex="0" role="group" aria-label="Magnified picture"><video playsinline muted aria-hidden="true"></video><canvas hidden></canvas><i></i></div><div class="magnifier-off"><button type="button" class="key">Turn on camera</button><p role="status"></p></div><img class="magnifier-shine" src="extras/compass/Shine.webp" alt="" draggable="false">
    <b class="magnifier-zoom"></b><span class="magnifier-state"></span><button type="button" class="magnifier-stop" aria-label="Turn off camera">${icon.offcam}</button><div class="magnifier-wheel" role="slider" tabindex="0" aria-label="Zoom" aria-valuemin="${least}" aria-valuemax="${most}"><i></i></div><button type="button" class="key magnifier-hold" aria-pressed="false">Freeze</button><button type="button" class="key magnifier-light" aria-pressed="false">Light</button></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const video = $('video'), still = $('canvas'), glass = $('.magnifier-glass'), wheel = $('.magnifier-wheel'), hold = $('.magnifier-hold'), light = $('.magnifier-light');
    let status = 'off', message = '', stream = null, turn = 0, held = false, lit = false, zoom = store.get('magnifier.zoom', 3), move = [0, 0];
    if (!(zoom >= least && zoom <= most)) zoom = 3;
    const track = () => stream?.getVideoTracks()[0];
    const canLight = () => { try { return !!track()?.getCapabilities?.().torch; } catch { return false; } };
    const place = () => {
      // Each picture fills the glass from edge to edge at 1×, whichever way the phone is turned.
      const wide = video.videoWidth || 1, tall = video.videoHeight || 1, short = Math.min(wide, tall);
      const [across, down] = reach(zoom, wide, tall);
      move = [clamp(move[0], -across, across), clamp(move[1], -down, down)];
      const side = glass.clientWidth;
      for (const view of [video, still]) {
        view.style.width = `${wide / short * 100}%`;
        view.style.height = `${tall / short * 100}%`;
        view.style.transform = `translate(-50%,-50%) translate(${(move[0] * side).toFixed(1)}px,${(move[1] * side).toFixed(1)}px) scale(${zoom.toFixed(3)})`;
      }
    };
    const draw = () => {
      const live = status === 'live';
      card.dataset.state = status;
      $('.magnifier-zoom').textContent = zoomWords(zoom);
      $('.magnifier-state').textContent = !live ? 'Camera off' : held ? 'Held still' : 'Live';
      $('.magnifier-off .key').textContent = status === 'starting' ? 'Cancel' : 'Turn on camera';
      $('.magnifier-off p').textContent = message;
      still.hidden = !held;
      hold.textContent = held ? 'Resume' : 'Freeze';
      hold.disabled = !live;
      hold.setAttribute('aria-pressed', held);
      light.disabled = !live || !canLight();
      light.setAttribute('aria-pressed', lit);
      wheel.setAttribute('aria-valuenow', zoom.toFixed(1));
      wheel.setAttribute('aria-valuetext', `${zoom.toFixed(1)} times`);
      wheel.firstElementChild.style.backgroundPosition = `0 0,0 0,${(Math.log(zoom) * 4.5).toFixed(2)}rem 0`;
      place();
    };
    const release = found => found?.getTracks().forEach(part => { part.onended = null; part.stop(); });
    const off = (words = '') => {
      turn++;
      release(stream);
      stream = video.srcObject = null;
      [status, message, held, lit, move] = ['off', words, false, false, [0, 0]];
      // A held picture can take 30 MB.
      still.width = still.height = 0;
      draw();
    };
    const ask = device => navigator.mediaDevices.getUserMedia({ audio: false, video: { ...device ? { deviceId: { exact: device } } : { facingMode: 'environment' }, width: { ideal: 3840 }, height: { ideal: 2160 } } });
    const on = async () => {
      const mine = ++turn;
      [status, message] = ['starting', ''];
      draw();
      let found;
      try {
        found = await ask();
        // It may have been cancelled, or left the page, while the phone was asking.
        if (mine !== turn) { release(found); return; }
        const near = closeUp(await navigator.mediaDevices.enumerateDevices().catch(() => []));
        if (near && near !== found.getVideoTracks()[0].getSettings().deviceId) {
          // An iPhone runs one camera at a time. If the closer one fails, the first is asked for again.
          release(found);
          found = await ask(near).catch(() => ask());
        }
        if (mine !== turn) { release(found); return; }
        stream = found;
        track().onended = () => off('The camera was interrupted.');
        video.srcObject = found;
        await video.play();
      } catch (error) {
        if (mine === turn) off(reasons[error?.name] ?? 'The camera isn’t available.'); else release(found);
        return;
      }
      if (mine !== turn) return;
      status = 'live';
      draw();
    };
    const size = value => { zoom = clamp(value, least, most); store.set('magnifier.zoom', Math.round(zoom * 100) / 100); draw(); };
    const arrows = { ArrowRight: [1, 0], ArrowLeft: [-1, 0], ArrowUp: [0, 1], ArrowDown: [0, -1] };
    let from;
    drag(glass, event => { from = [event.clientX, event.clientY, ...move]; }, event => {
      if (!held) return;
      const side = glass.getBoundingClientRect().width;
      move = [from[2] + (event.clientX - from[0]) / side, from[3] + (event.clientY - from[1]) / side];
      place();
    });
    glass.onkeydown = event => {
      const way = arrows[event.key];
      if (!way || !held || event.target !== glass) return;
      event.preventDefault();
      move = [move[0] - way[0] * 0.15, move[1] + way[1] * 0.15];
      place();
    };
    let start;
    drag(wheel, event => { start = [event.clientX, zoom]; }, event => size(start[1] * Math.exp((event.clientX - start[0]) / (wheel.getBoundingClientRect().width * 0.7))));
    wheel.onkeydown = event => {
      const way = arrows[event.key];
      if (!way) return;
      event.preventDefault();
      size(zoom * 1.12 ** (way[0] + way[1]));
    };
    $('.magnifier-off .key').onclick = () => { if (status === 'off') on(); else off(); };
    $('.magnifier-stop').onclick = () => off();
    hold.onclick = () => {
      if (held) { held = false; still.width = still.height = 0; move = [0, 0]; }
      else {
        if (!video.videoWidth) return;
        still.width = video.videoWidth;
        still.height = video.videoHeight;
        still.getContext('2d').drawImage(video, 0, 0);
        held = true;
      }
      draw();
    };
    light.onclick = async () => {
      const mine = turn, wanted = !lit;
      try { await track().applyConstraints({ advanced: [{ torch: wanted }] }); } catch { if (mine === turn) app.toast('The light isn’t available'); return; }
      if (mine === turn) { lit = wanted; draw(); }
    };
    video.onresize = place;
    draw();
    return {
      show: place,
      hide() { if (status !== 'off') off(); },
      remove() { if (status !== 'off') off(); },
    };
  },
};
