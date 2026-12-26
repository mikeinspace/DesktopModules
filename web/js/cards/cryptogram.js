import { el, store } from '../ui.js';
import { playTune } from '../gamekit.js';
import { sayings, shuffled, typing } from '../puzzles.js';

const alphabet = [...'ABCDEFGHIJKLMNOPQRSTUVWXYZ'];
export const lettersOf = text => [...new Set(text.replace(/[^A-Z]/g, ''))];

/** A code in which no letter stands for itself. */
export function makeKey(random = Math.random) {
  for (;;) {
    const key = shuffled(alphabet, random);
    if (key.every((letter, i) => letter !== alphabet[i])) return key.join('');
  }
}

/** One saying in code. `guesses` goes from a true letter to the letter the player gave it. */
export class Cryptogram {
  constructor({ text, key, guesses }) {
    Object.assign(this, { text, key, guesses: { ...guesses } });
    this.letters = lettersOf(text);
    this.at = this.letters.find(letter => !this.guesses[letter]) ?? this.letters[0];
  }
  /** Starts with a few letters filled in: two, or three in a saying with many. */
  static deal(last, random = Math.random) {
    const choices = sayings.filter(text => text !== last), text = choices[Math.floor(random() * choices.length)], letters = lettersOf(text);
    const given = shuffled(letters, random).slice(0, letters.length > 10 ? 3 : 2);
    return new Cryptogram({ text, key: makeKey(random), guesses: Object.fromEntries(given.map(letter => [letter, letter])) });
  }
  /** What was saved, if it still makes sense. */
  static read(saved) {
    const { text, key, guesses } = saved ?? {};
    const one = letter => typeof letter === 'string' && /^[A-Z]$/.test(letter);
    if (!sayings.includes(text) || typeof key !== 'string' || [...key].sort().join('') !== alphabet.join('') || !guesses || typeof guesses !== 'object') return null;
    const letters = lettersOf(text), kept = Object.entries(guesses).filter(([letter, guess]) => letters.includes(letter) && one(guess));
    return new Set(kept.map(([, guess]) => guess)).size === kept.length ? new Cryptogram({ text, key, guesses: Object.fromEntries(kept) }) : null;
  }
  get saved() { return { text: this.text, key: this.key, guesses: this.guesses }; }
  get solved() { return this.letters.every(letter => this.guesses[letter] === letter); }
  get left() { return this.letters.filter(letter => !this.guesses[letter]).length; }
  code(letter) { return this.key[alphabet.indexOf(letter)]; }
  /** A letter can stand for only one code, so it leaves the one that had it. */
  put(guess, letter = this.at) {
    if (this.solved) return;
    for (const other of this.letters) if (this.guesses[other] === guess) delete this.guesses[other];
    this.guesses[letter] = guess;
    const from = this.letters.indexOf(letter);
    this.at = [...this.letters.slice(from + 1), ...this.letters.slice(0, from)].find(next => !this.guesses[next]) ?? letter;
  }
  erase() { if (!this.solved) delete this.guesses[this.at]; }
  move(step) { this.at = this.letters[(this.letters.indexOf(this.at) + step + this.letters.length) % this.letters.length]; }
  hint() {
    const letter = this.guesses[this.at] === this.at ? this.letters.find(other => this.guesses[other] !== other) : this.at;
    if (letter) this.put(letter, letter);
  }
}

export default {
  id: 'cryptogram', name: 'Cryptogram',
  html: '<div class="body"><div class="strips"></div><div class="row"><span role="status"></span><button type="button" class="key hint">Hint</button><button type="button" class="key fresh-one">New</button></div></div>',
  run(card) {
    const $ = q => card.querySelector(q), strips = $('.strips');
    let game, cells = [];
    const lay = () => {
      cells = [];
      strips.querySelectorAll('.strip-row').forEach(row => row.remove());
      strips.prepend(...game.text.split('|').map(line => {
        const row = el('<div class="strip-row"></div>');
        row.style.setProperty('--cell', `${Math.min(1.55, 20.2 / line.length)}rem`);
        row.append(...[...line].map(letter => {
          if (letter === ' ') return el('<i></i>');
          const cell = el('<button type="button"><b></b><span></span></button>');
          cell.lastElementChild.textContent = game.code(letter);
          cell.onclick = () => { if (!game.solved) { game.at = letter; keys.open(); draw(); } };
          cells.push([cell, letter]);
          return cell;
        }));
        return row;
      }));
    };
    const draw = () => {
      const { solved, left } = game;
      card.classList.toggle('solved', solved);
      for (const [cell, letter] of cells) {
        const guess = game.guesses[letter];
        cell.className = !solved && letter === game.at ? 'at' : '';
        cell.firstElementChild.textContent = guess ?? '';
        cell.setAttribute('aria-label', `Code ${game.code(letter)}, ${guess ? 'guess ' + guess : 'no guess'}`);
      }
      $('[role=status]').textContent = solved ? 'Solved!' : left ? `${left} letter${left === 1 ? '' : 's'} left` : 'Not quite yet';
      $('.hint').disabled = solved;
    };
    const changed = () => {
      store.set('cryptogram', game.saved);
      if (game.solved) { keys.close(); playTune({ notes: [523, 659, 784, 1047] }); }
      draw();
    };
    const keys = typing(strips, key => {
      if (game.solved) return;
      if (key.startsWith('Arrow')) { game.move(key === 'ArrowLeft' || key === 'ArrowUp' ? -1 : 1); draw(); return; }
      if (key === 'Backspace') game.erase(); else game.put(key);
      changed();
    });
    $('.row').addEventListener('mousedown', event => event.preventDefault());
    $('.hint').onclick = () => { game.hint(); changed(); };
    $('.fresh-one').onclick = () => { game = Cryptogram.deal(game.text); lay(); changed(); };
    game = Cryptogram.read(store.get('cryptogram', null));
    if (!game) { game = Cryptogram.deal(); store.set('cryptogram', game.saved); }
    lay();
    draw();
    return { hide: () => keys.close() };
  },
};
