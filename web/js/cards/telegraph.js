import { store } from '../ui.js';
import { audio } from '../sound.js';

export const morse = { A: '.-', B: '-...', C: '-.-.', D: '-..', E: '.', F: '..-.', G: '--.', H: '....', I: '..', J: '.---', K: '-.-', L: '.-..', M: '--', N: '-.', O: '---', P: '.--.', Q: '--.-', R: '.-.', S: '...', T: '-', U: '..-', V: '...-', W: '.--', X: '-..-', Y: '-.--', Z: '--..',
  0: '-----', 1: '.----', 2: '..---', 3: '...--', 4: '....-', 5: '.....', 6: '-....', 7: '--...', 8: '---..', 9: '----.', '?': '..--..', '.': '.-.-.-', ',': '--..--', '/': '-..-.' };
const letters = new Map(Object.entries(morse).map(([letter, code]) => [code, letter]));
/** In thousandths of a second: a longer press is a dash, and rests end a letter and then a word. */
export const dash = 190, letterRest = 480, wordRest = 1380, unit = 75;

/** What came over the wire, as marks and as letters. */
export class Wire {
  constructor() { this.clear(); }
  clear() { this.code = ''; this.words = ''; this.open = ''; }
  press(length) { const mark = length < dash ? '.' : '-'; this.open += mark; this.code = (this.code + mark).slice(-60); }
  /** Rests after a press. True once something changed. */
  rest(length) {
    if (this.open && length >= letterRest) {
      this.words = (this.words + (letters.get(this.open) ?? '?')).slice(-60);
      this.open = '';
      this.code += ' ';
      return true;
    }
    if (!this.open && length >= wordRest && this.words && !this.words.endsWith(' ')) { this.words += ' '; return true; }
    return false;
  }
}
/** A message as presses and rests, one after the other. */
export function keyed(text) {
  const beats = [];
  for (const word of text.toUpperCase().split(/\s+/).map(word => [...word].filter(letter => morse[letter])).filter(word => word.length)) {
    for (const letter of word) {
      for (const mark of morse[letter]) beats.push([true, mark === '.' ? unit : unit * 3], [false, unit]);
      beats.at(-1)[1] = unit * 3;
    }
    beats.at(-1)[1] = unit * 7;
  }
  return beats;
}

const brass = 'fill="url(#tg-brass)" stroke="#7a5414"';
const key = `<svg viewBox="0 0 232 134" aria-hidden="true"><defs><linearGradient id="tg-brass" x2="0" y2="1"><stop stop-color="#fae6a4"/><stop offset=".5" stop-color="#d3a845"/><stop offset="1" stop-color="#8f661c"/></linearGradient><radialGradient id="tg-knob" cx=".35" cy=".25" r=".9"><stop stop-color="#6d6d72"/><stop offset=".45" stop-color="#26262a"/><stop offset="1" stop-color="#0b0b0d"/></radialGradient></defs><rect x="8" y="106" width="216" height="20" rx="8" fill="#2b1606"/><rect x="16" y="96" width="200" height="14" rx="6" ${brass}/><rect x="54" y="84" width="22" height="13" rx="3" ${brass}/><path d="M168 96l5-10-10-6 10-6-8-6" fill="none" stroke="#e8e1d2" stroke-width="3"/>
  <g class="lever"><rect x="30" y="54" width="182" height="13" rx="6" ${brass}/><rect x="60" y="66" width="9" height="12" ${brass}/><rect x="196" y="46" width="13" height="30" rx="4" ${brass}/><rect x="38" y="40" width="12" height="15" fill="#8f661c"/><ellipse cx="44" cy="36" rx="40" ry="8" fill="#17171a"/><path d="M14 30c2-20 58-20 60 0-8 8-52 8-60 0z" fill="url(#tg-knob)"/></g><path d="M112 96l8-40h12l8 40z" ${brass}/><circle cx="126" cy="60" r="8" fill="#f6dd94" stroke="#7a5414" stroke-width="2"/><path d="M121 60h10" stroke="#7a5414" stroke-width="2"/></svg>`;

export default {
  id: 'telegraph', name: 'Telegraph',
  html: `<div class="wire"><div class="marks" aria-hidden="true"></div><div class="heard" aria-live="polite"></div></div><div class="body"><div class="side"><input aria-label="Message to send" placeholder="Message" maxlength="40" autocomplete="off" autocorrect="off" spellcheck="false" enterkeyhint="send"><button type="button" class="key"></button></div><button type="button" class="brasskey" aria-label="Telegraph key. Hold briefly for a dot, longer for a dash">${key}</button></div>`,
  run(card) {
    const $ = q => card.querySelector(q), field = $('input'), send = $('.key'), lever = $('.brasskey');
    const wire = new Wire();
    let tone = null, down = 0, resting, sending = 0;
    field.value = store.get('telegraph.text', 'Tea is ready');
    const draw = () => {
      $('.marks').replaceChildren(...[...wire.code.slice(-32)].map(mark => Object.assign(document.createElement('i'), { className: mark === '.' ? 'dot' : mark === '-' ? 'dash' : '' })));
      $('.heard').textContent = wire.words || (wire.code ? '' : 'Hold the key');
      send.textContent = sending ? 'Stop' : 'Send';
      send.disabled = !sending && !keyed(field.value).length;
    };
    const sound = on => {
      lever.classList.toggle('down', on);
      if (on && !tone) {
        const context = audio();
        if (!context) return;
        const source = context.createOscillator(), volume = context.createGain(), now = context.currentTime;
        source.frequency.value = 620;
        volume.gain.setValueAtTime(0, now);
        volume.gain.linearRampToValueAtTime(0.12, now + 0.006);
        source.connect(volume).connect(context.destination);
        source.start();
        tone = [context, source, volume];
      } else if (!on && tone) {
        const [context, source, volume] = tone;
        tone = null;
        volume.gain.cancelScheduledValues(context.currentTime);
        volume.gain.setTargetAtTime(0, context.currentTime, 0.005);
        source.stop(context.currentTime + 0.05);
      }
    };
    const stop = () => { clearTimeout(resting); wire.rest(letterRest); sending = 0; down = 0; sound(false); draw(); };
    /** Ends the letter after a short rest, and the word after a longer one. */
    const listen = (after = letterRest) => { clearTimeout(resting); resting = setTimeout(() => { wire.rest(after); draw(); if (after === letterRest) listen(wordRest); }, after === letterRest ? letterRest : wordRest - letterRest); };
    const press = () => { if (sending || down) return; clearTimeout(resting); down = performance.now(); sound(true); };
    const lift = () => { if (!down) return; const length = performance.now() - down; down = 0; sound(false); wire.press(length); draw(); listen(); };
    const transmit = async () => {
      if (sending) { stop(); return; }
      stop();
      const run = sending = Date.now() + Math.random(), beats = keyed(field.value);
      if (!beats.length) { sending = 0; return; }
      wire.clear();
      draw();
      let due = performance.now();
      for (const [on, length] of beats) {
        if (on) sound(true);
        due += length;
        await new Promise(done => setTimeout(done, due - performance.now()));
        if (sending !== run) return;
        if (on) { sound(false); wire.press(length); } else { if (length > unit) wire.rest(letterRest); if (length > unit * 3) wire.rest(wordRest); }
        draw();
      }
      stop();
    };
    lever.addEventListener('pointerdown', event => { if (event.button) return; try { lever.setPointerCapture(event.pointerId); } catch { /* A made-up pointer can't be captured. */ } press(); });
    for (const name of ['pointerup', 'pointercancel', 'blur']) lever.addEventListener(name, lift);
    lever.onkeydown = event => { if (event.key !== ' ' && event.key !== 'Enter') return; event.preventDefault(); if (!event.repeat) press(); };
    lever.onkeyup = event => { if (event.key === ' ' || event.key === 'Enter') { event.preventDefault(); lift(); } };
    field.oninput = () => { store.set('telegraph.text', field.value); draw(); };
    field.onkeydown = event => { if (event.key === 'Enter' && !event.isComposing) { field.blur(); if (!sending) transmit(); } };
    send.onclick = transmit;
    draw();
    return { hide: stop, cover: stop, remove: stop };
  },
};
