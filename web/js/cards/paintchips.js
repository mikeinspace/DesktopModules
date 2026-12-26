import { clamp, drag, el, fitText, icon, store, svg } from '../ui.js';
import { choose, drawn, photos } from '../photos.js';

const limit = 10, shown = 5;
const starters = [0xe4572e, 0xf3a712, 0x4c9f70, 0x2e86ab, 0x5b3f8c];
const formats = ['HEX', 'RGB', 'HSL'];
const dropper = svg('<path d="M4 20l1-4 8.500-8.500 3 3L8 19zM12 6l6 6M14.500 8.500l3-3a2.100 2.100 0 0 1 3 3l-3 3" />', 'stroke-width="2.2"');

const parts = color => [color >> 16 & 255, color >> 8 & 255, color & 255];
const join = rgb => rgb.reduce((sum, part) => sum << 8 | clamp(Math.round(part), 0, 255), 0);
const css = color => '#' + color.toString(16).padStart(6, '0').toUpperCase();

export function colorText(color, format) {
  const [red, green, blue] = parts(color);
  if (format === 'RGB') return `rgb(${red}, ${green}, ${blue})`;
  if (format !== 'HSL') return css(color);
  const high = Math.max(red, green, blue), range = high - Math.min(red, green, blue), light = (high * 2 - range) / 510;
  if (!range) return `hsl(0, 0%, ${Math.round(light * 100)}%)`;
  const hue = high === red ? (green - blue) / range : high === green ? (blue - red) / range + 2 : (red - green) / range + 4;
  return `hsl(${Math.round((hue * 60 + 360) % 360) % 360}, ${Math.round(range / 255 / (1 - Math.abs(2 * light - 1)) * 100)}%, ${Math.round(light * 100)}%)`;
}

/** Newest first. Keeping a color again brings its chip to the front. */
export const keepChips = (chips, colors) => [...new Set([...colors, ...chips])].slice(0, limit);
export const readChips = saved => Array.isArray(saved) ? [...new Set(saved.filter(color => Number.isInteger(color) && color >= 0 && color <= 0xffffff))].slice(0, limit) : [...starters];

/** The colors that stand out in a picture: common ones first, then those least like the ones already taken. */
export function mainColors(pixels, count = 5) {
  const bins = new Map();
  for (let i = 0; i < pixels.length; i += 4) {
    const key = (pixels[i] >> 4) << 8 | (pixels[i + 1] >> 4) << 4 | pixels[i + 2] >> 4;
    const bin = bins.get(key) ?? [0, 0, 0, 0];
    bin[0]++; bin[1] += pixels[i]; bin[2] += pixels[i + 1]; bin[3] += pixels[i + 2];
    bins.set(key, bin);
  }
  const all = [...bins.values()].map(([n, r, g, b]) => ({ n, rgb: [r / n, g / n, b / n] }));
  const taken = [];
  const apart = ({ rgb }) => Math.min(...taken.map(other => Math.hypot(...rgb.map((part, i) => part - other.rgb[i]))));
  while (taken.length < Math.min(count, all.length)) {
    const score = bin => taken.length ? bin.n ** 0.4 * apart(bin) : bin.n;
    const best = all.reduce((a, b) => score(b) > score(a) ? b : a);
    if (taken.length && apart(best) < 12) break;
    taken.push(best);
  }
  return taken.map(({ rgb }) => join(rgb));
}

export default {
  id: 'paintchips', name: 'Paint Chips',
  html: `<div class="body"><div class="rack"></div><div class="row"><span class="msg" role="status"></span><button type="button" class="key form"></button><button type="button" class="key pick">${dropper}Pick</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    let chips = readChips(store.get('paintchips', null)), format = formats.includes(store.get('paintchips.format', 'HEX')) ? store.get('paintchips.format', 'HEX') : 'HEX';
    let copied = null;

    const draw = () => {
      $('.rack').replaceChildren(...Array.from({ length: shown }, (_, i) => {
        const color = chips[i];
        if (color === undefined) return el('<i></i>');
        const chip = el('<button type="button" class="chip"><i></i><span></span></button>');
        chip.firstElementChild.style.background = css(color);
        chip.lastElementChild.textContent = css(color).slice(1);
        chip.classList.toggle('up', color === copied);
        chip.setAttribute('aria-label', 'Copy ' + colorText(color, format));
        chip.onclick = () => copy(color);
        return chip;
      }));
      $('.form').textContent = format;
      $('.form').setAttribute('aria-label', 'Color format, ' + format);
      $('.msg').textContent = copied !== null ? '✓ ' + colorText(copied, format).replace(/[a-z()%]/g, '') : chips.length ? 'Tap to copy' : 'Pick a color';
      fitText($('.msg'));
    };
    const copy = async color => {
      try { await navigator.clipboard.writeText(colorText(color, format)); copied = color; } catch { copied = null; app.toast('The color couldn’t be copied'); }
      draw();
    };
    const keep = next => { chips = next; if (!store.set('paintchips', chips)) app.toast('There’s no room to save this chip'); draw(); };

    /** The photo, a magnifier that follows the finger, and the colors that stand out. */
    const pick = async () => {
      const strip = el(`<div class="film"><button type="button" class="from">${icon.plus}<span>Photo</span></button></div>`);
      const stage = el('<div class="stage" hidden><canvas class="scan" tabindex="0" role="img" aria-label="Photo. Drag to pick a color, or use the arrow keys."></canvas><i class="spot"></i><canvas class="loupe" width="33" height="33" hidden></canvas></div>');
      const mains = el('<div class="mains"></div>');
      const result = el('<div class="result" hidden><div class="big"><i></i><b></b></div><button type="button" class="main">Keep and copy</button><button type="button" class="all">Keep all 5</button></div>');
      const shot = stage.querySelector('.scan'), loupe = stage.querySelector('.loupe'), spot = stage.querySelector('.spot');
      let color = 0, at = { x: 0, y: 0 }, five = [], latest = 0;

      const select = value => {
        color = value;
        result.querySelector('i').style.background = css(value);
        result.querySelector('b').textContent = colorText(value, format);
        [...mains.children].forEach((chip, i) => chip.setAttribute('aria-pressed', five[i] === value));
      };
      const look = magnify => {
        const context = shot.getContext('2d', { willReadFrequently: true });
        const x = clamp(Math.round(at.x), 1, shot.width - 2), y = clamp(Math.round(at.y), 1, shot.height - 2);
        // Nine pixels together, so grain in a photo doesn't decide the color.
        const { data } = context.getImageData(x - 1, y - 1, 3, 3), sum = [0, 0, 0];
        for (let i = 0; i < data.length; i += 4) for (let part = 0; part < 3; part++) sum[part] += data[i + part] / 9;
        select(join(sum));
        const scale = shot.clientWidth / shot.width, left = x * scale, top = y * scale;
        spot.hidden = false;
        Object.assign(spot.style, { left: shot.offsetLeft + left + 'px', top: top + 'px', background: css(color) });
        loupe.hidden = !magnify;
        if (!magnify) return;
        const glass = loupe.getContext('2d');
        glass.fillStyle = '#000';
        glass.fillRect(0, 0, 33, 33);
        glass.drawImage(shot, x - 16, y - 16, 33, 33, 0, 0, 33, 33);
        glass.strokeStyle = '#fff';
        glass.strokeRect(14.5, 14.5, 4, 4);
        // Above the finger, or beside it near the top edge.
        const aside = top < 124;
        Object.assign(loupe.style, { left: clamp(shot.offsetLeft + left + (aside ? (left > shot.clientWidth / 2 ? -96 : 96) : 0), 54, stage.clientWidth - 54) + 'px', top: Math.max(54, aside ? top : top - 84) + 'px', borderColor: css(color) });
      };
      const open = canvas => {
        shot.width = canvas.width;
        shot.height = canvas.height;
        shot.getContext('2d', { willReadFrequently: true }).drawImage(canvas, 0, 0);
        const small = document.createElement('canvas'), scale = 96 / Math.max(canvas.width, canvas.height);
        small.width = Math.max(1, Math.round(canvas.width * scale));
        small.height = Math.max(1, Math.round(canvas.height * scale));
        const context = small.getContext('2d');
        context.drawImage(canvas, 0, 0, small.width, small.height);
        five = mainColors(context.getImageData(0, 0, small.width, small.height).data);
        mains.replaceChildren(...five.map(value => {
          const chip = el('<button type="button"></button>');
          chip.style.background = css(value);
          chip.setAttribute('aria-label', 'Main color ' + css(value));
          chip.onclick = () => { spot.hidden = true; select(value); };
          return chip;
        }));
        stage.hidden = result.hidden = false;
        spot.hidden = true;
        result.querySelector('.all').textContent = `Keep all ${five.length}`;
        select(five[0]);
      };
      const load = async (file, button) => {
        const turn = ++latest;
        let canvas;
        try { canvas = await drawn(file, 1200); } catch { canvas = null; }
        // Another photo may have been chosen meanwhile.
        if (turn !== latest) return;
        if (!canvas) { app.toast('This photo couldn’t be opened'); return; }
        open(canvas);
        for (const other of strip.children) other.setAttribute('aria-pressed', other === button);
      };
      const aim = event => {
        const box = shot.getBoundingClientRect();
        at = { x: (event.clientX - box.left) / box.width * shot.width, y: (event.clientY - box.top) / box.height * shot.height };
        look(true);
      };
      drag(shot, aim, aim, () => { loupe.hidden = true; });
      shot.onkeydown = event => {
        const by = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[event.key];
        if (!by) return;
        event.preventDefault();
        const far = event.shiftKey ? 40 : 8;
        at = { x: clamp((at.x || shot.width / 2) + by[0] * far, 0, shot.width), y: clamp((at.y || shot.height / 2) + by[1] * far, 0, shot.height) };
        look(true);
      };
      shot.onblur = () => { loupe.hidden = true; };
      const from = strip.firstElementChild;
      from.onclick = () => choose(false, ([file]) => { if (file) load(file, from); });
      result.querySelector('.main').onclick = () => { app.close(); keep(keepChips(chips, [color])); copy(color); };
      result.querySelector('.all').onclick = () => { app.close(); copied = null; keep(keepChips(chips, five)); };
      app.sheet('Pick a color', 'Drag over the photo, or tap one of its main colors. Photos stay on this phone.', [strip, stage, mains, result]);

      const list = photos.list(), now = list.findIndex(photo => photo.id === store.get('photos.now', ''));
      if (!list.length) { from.classList.add('alone'); from.lastElementChild.textContent = 'Choose a photo'; return; }
      const buttons = await Promise.all(list.map(async photo => {
        const button = el('<button type="button"><img alt="" loading="lazy"></button>');
        const link = await photos.link(photo.id).catch(() => null);
        if (!link) return null;
        button.firstElementChild.src = link;
        button.setAttribute('aria-label', 'A photo from Photo Frame');
        button.onclick = async () => load(await photos.blob(photo.id).catch(() => null), button);
        return button;
      }));
      strip.append(...buttons.filter(Boolean));
      (buttons[now] ?? buttons.find(Boolean))?.click();
    };
    const all = () => {
      const rows = chips.map(color => {
        const row = el(`<div class="opt chiprow"><i></i><button type="button" class="pick"></button><button type="button" class="cut">${icon.trash}</button></div>`);
        row.firstElementChild.style.background = css(color);
        const [value, cut] = row.querySelectorAll('button');
        value.textContent = colorText(color, format);
        value.setAttribute('aria-label', 'Copy ' + value.textContent);
        value.onclick = () => { app.close(); copy(color); };
        cut.setAttribute('aria-label', 'Remove ' + css(color));
        cut.onclick = () => { if (copied === color) copied = null; keep(chips.filter(other => other !== color)); all(); };
        return row;
      });
      app.sheet('Your chips', chips.length ? `The newest ${shown} show on the card. It keeps up to ${limit}.` : 'Pick a color from a photo to make a chip.', rows);
    };

    $('.form').onclick = () => {
      format = formats[(formats.indexOf(format) + 1) % 3];
      store.set('paintchips.format', format);
      // The clipboard still holds the last notation.
      copied = null;
      draw();
    };
    $('.pick').onclick = pick;
    draw();
    return { options: () => [['Pick from a photo…', pick], ['All chips…', all]] };
  },
};
