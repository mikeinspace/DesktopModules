import { stillness, store } from '../ui.js';
import { play } from '../fidget.js';
import { keep } from '../keep.js';

export const longestLabel = 16;
export const tapes = [['Red', '#c3191f'], ['Blue', '#1c4fa3'], ['Green', '#1e6b3c'], ['Black', '#1f1f22'], ['Wood', '#7a4a25']];
/** What the machine can punch: capitals, digits and the signs its lettering has. */
export const punched = text => [...text.toUpperCase()].filter(letter => /[A-Z0-9À-ÖØ-Þ .,:;!?&'"’()+\-/*#%$@=]/.test(letter)).slice(0, longestLabel).join('');
/** How far out of line each letter sits, in half points. The same letter in the same place always sits the same way. */
export const wobble = (letter, index) => [0, 1, -1, 0, 2, 0, -1][(index * 5 + letter.codePointAt(0)) % 7];

const font = '84px "Share Tech Mono", ui-monospace, Menlo, monospace';
/** The label as a picture, twice the size it has on a Mac. */
async function picture(text, color) {
  await document.fonts.load(font).catch(() => {});
  const letters = [...text], canvas = Object.assign(document.createElement('canvas'), { width: letters.length * 47 + 72, height: 120 }), c = canvas.getContext('2d');
  c.fillStyle = color;
  c.fillRect(0, 0, canvas.width, 120);
  const shade = c.createLinearGradient(0, 0, 0, 120);
  for (const [at, tint] of [[0, '#ffffff61'], [0.16, '#ffffff0d'], [0.6, '#fff0'], [1, '#0000003d']]) shade.addColorStop(at, tint);
  c.fillStyle = shade;
  c.fillRect(0, 0, canvas.width, 120);
  Object.assign(c, { font, textAlign: 'center', fillStyle: '#fff', shadowColor: '#fff', shadowBlur: 8 });
  letters.forEach((letter, i) => c.fillText(letter, 36 + 47 * (i + 0.5), 89 + wobble(letter, i) * 2));
  return canvas;
}

export default {
  id: 'labels', name: 'Label Maker',
  html: `<div class="slotway"><div class="tape" role="img"></div></div><div class="body"><input aria-label="Label text" placeholder="Type a label" maxlength="40" autocomplete="off" autocorrect="off" autocapitalize="characters" spellcheck="false" enterkeyhint="done">
    <div class="low">${tapes.map(([name, color]) => `<button type="button" class="dye" aria-label="${name} tape" style="--dye:${color}"></button>`).join('')}<button type="button" class="key">Print</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), tape = $('.tape'), field = $('input'), dyes = [...card.querySelectorAll('.dye')], print = $('.key');
    let text = punched(store.get('labels.text', 'Do not touch')), color = Math.max(0, tapes.findIndex(([name]) => name === store.get('labels.tape', 'Red')));
    field.value = text;
    const draw = () => {
      tape.replaceChildren(...[...text].map((letter, i) => {
        const node = Object.assign(document.createElement('span'), { textContent: letter });
        node.style.transform = `translateY(${wobble(letter, i) / 20}rem)`;
        return node;
      }));
      tape.style.setProperty('--dye', tapes[color][1]);
      tape.setAttribute('aria-label', text ? 'Label reading ' + text : 'Blank tape');
      dyes.forEach((button, i) => button.setAttribute('aria-pressed', i === color));
      print.disabled = !text.trim();
    };
    field.oninput = () => {
      const longer = text.length;
      text = punched(field.value);
      if (text.length > longer) play('punch');
      store.set('labels.text', text);
      draw();
    };
    field.onblur = () => { field.value = text; };
    field.onkeydown = event => { if (event.key === 'Enter' && !event.isComposing) field.blur(); };
    dyes.forEach((button, i) => { button.onclick = () => { color = i; store.set('labels.tape', tapes[i][0]); draw(); }; });
    print.onclick = async () => {
      play('punch');
      if (!stillness()) await tape.animate([{ transform: 'translateX(-23rem)' }, { transform: 'none' }], { duration: 600, easing: 'steps(14)' }).finished.catch(() => {});
      keep(app, await picture(text.trim(), tapes[color][1]), 'Label', { note: 'The label also stays in the machine.' });
    };
    draw();
    return { hide: () => field.blur() };
  },
};
