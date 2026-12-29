import { icon, stillness, store } from '../ui.js';
import { play, soundOption } from '../fidget.js';

export const longestFile = 300;
const lengths = [40, 40, 80];
/** Titles don't count when names are put in order. */
export const filed = name => name.trim().replace(/^(dr|mr|mrs|ms|the)\b\.?\s+/i, '').toLowerCase();
export const tabOf = name => { const first = [...filed(name)][0]?.normalize('NFD')[0].toUpperCase() ?? ''; return /[A-Z]/.test(first) ? first : '#'; };
/** The cards worth keeping, in order. Each is a name, a number and a note. */
export function sorted(cards) {
  return (Array.isArray(cards) ? cards : []).filter(card => Array.isArray(card) && card.length === 3 && card.every(part => typeof part === 'string') && card.some(part => part.trim()))
    .slice(0, longestFile).map(card => card.map((part, i) => part.slice(0, lengths[i])))
    .sort((a, b) => filed(a[0]) < filed(b[0]) ? -1 : filed(a[0]) > filed(b[0]) ? 1 : 0);
}
/** Up to five tabs around a card, each with the place of its first card. */
export function tabsNear(cards, at) {
  const tabs = [];
  cards.forEach(([name], i) => { const letter = tabOf(name); if (!tabs.some(tab => tab.letter === letter)) tabs.push({ letter, at: i }); });
  const now = tabs.findIndex(tab => tab.letter === tabOf(cards[at]?.[0] ?? ''));
  const from = Math.max(0, Math.min(now - 2, tabs.length - 5));
  return tabs.slice(from, from + 5).map((tab, i) => ({ ...tab, on: from + i === now }));
}

const names = ['Name', 'Number', 'Note'];
const knob = (side, label, path) => `<button type="button" class="turner ${side}" aria-label="${label}"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="${path}" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/></svg></button>`;

export default {
  id: 'cardfile', name: 'Card File',
  html: `<div class="body"><i class="rod"></i><div class="tabs"></div><div class="behind"></div><div class="slipcard">${names.map((name, i) => `<input aria-label="${name}" placeholder="${name}" maxlength="${lengths[i]}" autocomplete="off" autocorrect="off" spellcheck="false" enterkeyhint="done"${i ? '' : ' autocapitalize="words"'}>`).join('')}<p>Keep numbers you look up often. Tap New card to start.</p><i></i><i></i></div>
    ${knob('left', 'Previous card', 'M7 14l5-5 5 5')}${knob('right', 'Next card', 'M7 10l5 5 5-5')}<div class="two low"><button type="button" class="key">New card</button><button type="button" class="key copy">Copy number</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), face = $('.slipcard'), fields = [...card.querySelectorAll('input')], [fresh, copy] = card.querySelectorAll('.low .key');
    let cards = sorted(store.get('cardfile', [])), at = 0, wait;
    const draw = () => {
      const now = cards[at];
      face.classList.toggle('none', !now);
      fields.forEach((field, i) => { field.disabled = !now; field.value = now?.[i] ?? ''; });
      $('.tabs').replaceChildren(...tabsNear(cards, at).map(tab => {
        const button = Object.assign(document.createElement('button'), { type: 'button', textContent: tab.letter, onclick: () => turn(tab.at) });
        button.setAttribute('aria-label', 'Go to ' + tab.letter);
        button.setAttribute('aria-pressed', tab.on);
        return button;
      }));
      card.querySelectorAll('.turner').forEach(button => { button.disabled = cards.length < 2; });
      copy.disabled = !now?.[1].trim();
      copy.textContent = 'Copy number';
    };
    const save = () => { if (!store.set('cardfile', sorted(cards))) app.toast('There isn’t enough room to save this card'); };
    /** Puts an edited card where its name belongs, and lets go of an empty one. */
    const file = () => {
      const now = cards[at], next = sorted(cards);
      const same = next.findIndex(other => other.every((part, i) => part === now?.[i]));
      cards = next;
      at = Math.max(0, same < 0 ? Math.min(at, cards.length - 1) : same);
      save();
    };
    const flip = back => {
      play('page');
      if (!stillness()) face.animate([{ transform: `perspective(35rem) rotateX(${back ? 80 : -80}deg)` }, { transform: 'perspective(35rem)' }], { duration: 240, easing: 'ease-out' });
    };
    const turn = to => {
      if (!cards.length) return;
      const from = at;
      at = (to + cards.length) % cards.length;
      draw();
      flip(to < from);
    };
    fields.forEach((field, i) => {
      field.oninput = () => { if (cards[at]) { cards[at][i] = field.value; copy.disabled = !cards[at][1].trim(); save(); } };
      field.onkeydown = event => { if (event.key === 'Enter' && !event.isComposing) field.blur(); };
      // Moving on to the card's next line isn't leaving it.
      field.onblur = event => { if (!fields.includes(event.relatedTarget)) { file(); draw(); } };
    });
    card.querySelector('.left').onclick = () => turn(at - 1);
    card.querySelector('.right').onclick = () => turn(at + 1);
    // A press on a button takes the keyboard away first, which files the card.
    fresh.onclick = () => {
      if (cards.length >= longestFile) { app.toast('The file is full'); return; }
      cards.push(['', '', '']);
      at = cards.length - 1;
      draw();
      flip(false);
      fields[0].focus({ preventScroll: true });
    };
    copy.onclick = async () => {
      try { await navigator.clipboard.writeText(cards[at][1].trim()); } catch { app.toast('The number couldn’t be copied'); return; }
      copy.textContent = 'Copied';
      clearTimeout(wait);
      wait = setTimeout(draw, 1500);
    };
    const remove = () => {
      const before = cards.map(row => [...row]), was = at;
      cards.splice(at, 1);
      at = Math.max(0, Math.min(at, cards.length - 1));
      save(); draw(); app.close();
      app.toast('Card removed', 'Undo', () => { cards = before; at = was; save(); draw(); });
    };
    draw();
    return { remove: () => clearTimeout(wait), options: () => [...cards.length ? [['Remove this index card', remove]] : [], soundOption(app)] };
  },
};
