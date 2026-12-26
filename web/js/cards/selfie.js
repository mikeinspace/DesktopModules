import { icon, store } from '../ui.js';
import { layer } from '../calm.js';
import { keep } from '../keep.js';

const reasons = { NotAllowedError: 'Allow the camera for this app, then try again.', NotFoundError: 'There’s no camera here.', NotReadableError: 'Another app is using the camera.' };

export default {
  id: 'selfie', name: 'Selfie Camera',
  html: `<div class="body"><div class="finder"><div class="dark">${icon.offcam}<b>Camera off</b><button type="button" class="key">Turn on camera</button><p role="status"></p></div>
    <video playsinline muted aria-label="Camera preview"></video><span class="live">Live</span><strong class="r" role="status"></strong>
    <div class="shots"><button type="button" class="flip">${icon.flip}</button><button type="button" class="shutter" aria-label="Take photo"></button><button type="button" class="off" aria-label="Turn off camera">${icon.offcam}</button></div></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const video = $('video');
    let status = 'off', message = '', stream = null, turn = 0, taking = false;
    let mirrored = store.get('selfie.mirror', true), delayed = store.get('selfie.delay', false);

    const draw = () => {
      card.classList.toggle('filming', status === 'live');
      video.classList.toggle('mirrored', mirrored);
      $('.dark b').textContent = status === 'starting' ? 'Starting camera…' : 'Camera off';
      $('.key').textContent = status === 'starting' ? 'Cancel' : 'Turn on camera';
      $('.dark p').textContent = message;
      $('.flip').setAttribute('aria-label', mirrored ? 'Unmirror preview' : 'Mirror preview');
      $('.shutter').disabled = taking;
    };
    const release = tracks => tracks?.getTracks().forEach(track => { track.onended = null; track.stop(); });
    const off = (words = '') => {
      turn++;
      release(stream);
      stream = video.srcObject = null;
      status = 'off';
      message = words;
      taking = false;
      $('strong').textContent = '';
      draw();
    };
    const on = async () => {
      const mine = ++turn;
      status = 'starting';
      message = '';
      draw();
      let found;
      try {
        found = await navigator.mediaDevices.getUserMedia({ audio: false, video: { facingMode: 'user', width: { ideal: 1920 }, height: { ideal: 1080 } } });
        // It may have been cancelled, or left the page, while the phone was asking.
        if (mine !== turn) { release(found); return; }
        stream = found;
        found.getVideoTracks()[0].onended = () => off('The camera was interrupted.');
        video.srcObject = found;
        await video.play();
      } catch (error) {
        if (mine === turn) off(reasons[error?.name] ?? 'The camera isn’t available.');
        return;
      }
      if (mine !== turn) return;
      status = 'live';
      draw();
    };
    const shoot = async () => {
      if (taking || status !== 'live') return;
      const mine = turn;
      taking = true;
      draw();
      for (let left = delayed ? 3 : 0; left > 0; left--) {
        $('strong').textContent = left;
        await new Promise(done => setTimeout(done, 1000));
        if (mine !== turn) return;
      }
      $('strong').textContent = '';
      const photo = layer(video.videoWidth, video.videoHeight);
      if (photo.width) {
        photo.getContext('2d').drawImage(video, 0, 0);
        const name = 'Selfie ' + new Date().toLocaleString('en-CA', { hour12: false }).replace(', ', ' ').replaceAll(':', '-');
        await keep(app, photo, name, { note: 'Not saved yet. Choose where to keep it.', type: 'image/jpeg' });
      } else app.toast('The photo couldn’t be taken');
      taking = false;
      draw();
    };
    $('.key').onclick = () => { if (status === 'off') on(); else off(); };
    $('.off').onclick = () => off();
    $('.flip').onclick = () => { mirrored = !mirrored; store.set('selfie.mirror', mirrored); draw(); };
    $('.shutter').onclick = shoot;
    draw();
    return {
      hide() { if (status !== 'off') off(); },
      remove() { off(); },
      options: () => [[delayed ? 'Take photos right away' : 'Count down from 3 before a photo', () => { delayed = !delayed; store.set('selfie.delay', delayed); app.close(); }]],
    };
  },
};
