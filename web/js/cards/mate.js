import { store } from '../ui.js';
import { play, soundOption } from '../fidget.js';
import data from '../learndata.js';

/** Each has a board, the one move that mates, and every move White can make. */
export const puzzles = data.chess;
const files = 'abcdefgh';
export const squares = Array.from({ length: 64 }, (_, i) => files[i % 8] + (8 - (i >> 3)));
export function piecesOf(board) {
  const found = {};
  board.split('/').forEach((row, y) => { let x = 0; for (const letter of row) if (+letter) x += +letter; else found[files[x++] + (8 - y)] = letter; });
  return found;
}
export const movesFrom = (puzzle, square) => puzzle.moves.split(' ').filter(move => move.startsWith(square)).map(move => move.slice(2));
const names = { p: 'pawn', n: 'knight', b: 'bishop', r: 'rook', q: 'queen', k: 'king' };
const shapes = {
  p: 'M22.500 8a6.500 6.500 0 0 1 4 11.500c4 2 5 7 4 11h4v7h-24v-7h4c-1-4 0-9 4-11a6.500 6.500 0 0 1 4-11.500z',
  r: 'M10 8h6v5h4V8h5v5h4V8h6v11l-4 3v9l4 3v4H10v-4l4-3v-9l-4-3z',
  n: 'M14 38c0-9 8-12 8-18-3 3-6 4-9 7l-4-4c1-7 5-12 11-14l1-4 4 4c8 2 12 10 12 29z',
  b: 'M22.500 5a3.500 3.500 0 0 1 2.500 6c6 5 8 11 4 18l3 3v2h4v4H9v-4h4v-2l3-3c-4-7-2-13 4-18a3.500 3.500 0 0 1 2.500-6z',
  q: 'M6 13l8 9 2-13 6.500 12L29 9l2 13 8-9-5 18v7H11v-7z',
  k: 'M20 4h5v4h4v5h-4v4c8-4 15 0 13 7-1 4-4 6-5 9v5H12v-5c-1-3-4-5-5-9-2-7 5-11 13-7v-4h-4V8h4z',
};

export default {
  id: 'mate', name: 'Mate in One',
  html: `<div class="body"><p aria-live="polite"></p><div class="which-puzzle"></div><button type="button" class="key hint">Hint</button><button type="button" class="key next">Next puzzle</button><div class="chess">${squares.map((_, i) => `<button type="button" class="${(i + (i >> 3)) % 2 ? 'brown' : ''}"><svg viewBox="0 0 45 45" aria-hidden="true"><path stroke-width="2.2" stroke-linejoin="round"/><circle cx="22.500" cy="22.500" r="6" fill="#1f6f3c" opacity=".7"/></svg></button>`).join('')}</div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), buttons = [...card.querySelectorAll('.chess button')];
    let at = Math.max(0, Math.round(store.get('mate', 0)) || 0) % puzzles.length, pieces, from, done, words;
    const draw = () => {
      const goals = from && !done ? movesFrom(puzzles[at], from) : [];
      $('p').textContent = words;
      $('.which-puzzle').textContent = `Puzzle ${at + 1} of ${puzzles.length}`;
      $('.next').classList.toggle('ready', done);
      $('.hint').disabled = done;
      buttons.forEach((button, i) => {
        const square = squares[i], piece = pieces[square], white = piece && piece === piece.toUpperCase(), path = button.querySelector('path');
        path.setAttribute('d', piece ? shapes[piece.toLowerCase()] : 'M0 0');
        path.setAttribute('class', white ? 'white' : 'black');
        button.classList.toggle('picked', square === from);
        button.classList.toggle('can-go', goals.includes(square));
        button.setAttribute('aria-label', `${square}${piece ? `, ${white ? 'white' : 'black'} ${names[piece.toLowerCase()]}` : ''}${goals.includes(square) ? ', can move here' : ''}`);
      });
    };
    const load = puzzle => { at = puzzle; store.set('mate', at); pieces = piecesOf(puzzles[at].board); from = ''; done = false; words = 'White to move. Find the mate.'; draw(); };
    buttons.forEach((button, i) => {
      button.onclick = () => {
        const square = squares[i], piece = pieces[square], { answer } = puzzles[at];
        if (done) return;
        if (piece && piece === piece.toUpperCase()) from = from === square ? '' : square;
        else if (!from) return;
        else if (!movesFrom(puzzles[at], from).includes(square)) { from = ''; words = 'That piece can’t go there.'; }
        else if (from + square !== answer) { from = ''; words = 'The king gets away. Try again.'; play('turn'); }
        else {
          pieces[square] = pieces[from];
          delete pieces[from];
          from = square;
          done = true;
          words = 'Checkmate!';
          play('bead');
        }
        draw();
      };
    });
    $('.hint').onclick = () => { from = puzzles[at].answer.slice(0, 2); words = `Try the ${names[pieces[from].toLowerCase()]}.`; draw(); };
    $('.next').onclick = () => load((at + 1) % puzzles.length);
    load(at);
    return { options: () => [['Start this puzzle again', () => { load(at); app.close(); }], ['Go back to puzzle 1', () => { load(0); app.close(); }], soundOption(app)] };
  },
};
