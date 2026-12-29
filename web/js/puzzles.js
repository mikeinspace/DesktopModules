// What the puzzle cards share: their stored puzzles and drawings, shuffling, and typing into squares.
import data from './puzzledata.js';
import { el } from './ui.js';

export const { grids, clues, sayings, tiles, scenes, escapes } = data;

/** Draws a stored picture. Each shape is a color, a line width (0 fills it) and a path. */
export const drawing = (shapes, side) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${side} ${side}" aria-hidden="true" stroke-linecap="round" stroke-linejoin="round">${shapes.map(shape => {
  const [color, line, path] = shape.split('|');
  return `<path d="${path}" ${line === '0' ? `fill="#${color}"` : `fill="none" stroke="#${color}" stroke-width="${line}"`}/>`;
}).join('')}</svg>`;

export function shuffled(list, random = Math.random) {
  const mixed = [...list];
  for (let i = mixed.length - 1; i > 0; i--) {
    const j = Math.floor(random() * (i + 1));
    [mixed[i], mixed[j]] = [mixed[j], mixed[i]];
  }
  return mixed;
}

/**
 * Lets a phone's keyboard fill squares. An unseen field holds one space, so the delete key always has something to
 * delete. `press` gets a capital letter, 'Backspace' or an arrow key's name.
 */
export function typing(host, press) {
  const field = el('<input class="unseen" type="text" autocapitalize="characters" autocomplete="off" autocorrect="off" spellcheck="false" enterkeyhint="done" tabindex="-1" aria-label="Type a letter">');
  const rest = () => { field.value = ' '; field.setSelectionRange(1, 1); };
  host.append(field);
  field.addEventListener('focus', rest);
  field.addEventListener('input', () => {
    const typed = field.value;
    rest();
    if (!typed) press('Backspace');
    else for (const letter of typed.toUpperCase().match(/[A-Z]/g) ?? []) press(letter);
  });
  host.addEventListener('keydown', event => {
    if (event.metaKey || event.ctrlKey || event.altKey || event.isComposing) return;
    if (event.key === 'Enter' && event.target === field) field.blur();
    else if (event.key.startsWith('Arrow')) { event.preventDefault(); press(event.key); }
    else if (event.target !== field && (event.key === 'Backspace' || /^[a-z]$/i.test(event.key))) { event.preventDefault(); press(event.key === 'Backspace' ? event.key : event.key.toUpperCase()); }
  });
  // A press on a square or button would put the phone's keyboard away.
  host.addEventListener('mousedown', event => { if (event.target !== field) event.preventDefault(); });
  return { open: () => field.focus({ preventScroll: true }), close: () => field.blur() };
}
