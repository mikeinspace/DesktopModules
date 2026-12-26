import { el, store } from '../ui.js';
import { layer } from '../calm.js';
import { playTune } from '../gamekit.js';
import { photos } from '../photos.js';
import { drawing, scenes } from '../puzzles.js';

/** `tiles` lists the piece in each place. The highest number is the gap. */
export class SlidingBoard {
  constructor(size, tiles = Array.from({ length: size * size }, (_, i) => i), moves = 0) { Object.assign(this, { size, tiles, moves }); }
  get gap() { return this.tiles.length - 1; }
  get solved() { return this.tiles.every((tile, i) => tile === i); }
  /** Slides every piece between a place and the gap, when they share a row or column. */
  slide(at) {
    const { size, tiles, gap } = this;
    let hole = tiles.indexOf(gap);
    const column = at % size === hole % size, row = Math.floor(at / size) === Math.floor(hole / size);
    if (this.solved || at === hole || !column && !row) return false;
    const step = (column ? size : 1) * Math.sign(at - hole);
    for (; hole !== at; hole += step) { tiles[hole] = tiles[hole + step]; this.moves++; }
    tiles[at] = gap;
    return true;
  }
  /** Moves the gap about at random, so the picture can always be put back. */
  static shuffled(size, random = Math.random) {
    const board = new SlidingBoard(size), { tiles, gap } = board;
    let hole = gap, last = -1;
    do {
      for (let turn = 0; turn < size * size * 25; turn++) {
        const near = [hole % size ? hole - 1 : -1, (hole + 1) % size ? hole + 1 : -1, hole - size, hole + size].filter(i => i >= 0 && i <= gap && i !== last);
        const next = near[Math.floor(random() * near.length)];
        tiles[hole] = tiles[next];
        tiles[next] = gap;
        last = hole;
        hole = next;
      }
    } while (board.solved);
    return board;
  }
  /** Only an even arrangement can be solved. */
  static read({ size, tiles, moves } = {}) {
    if (![3, 4].includes(size) || !Array.isArray(tiles) || tiles.length !== size * size || new Set(tiles).size !== tiles.length || !tiles.every(tile => Number.isInteger(tile) && tile >= 0 && tile < tiles.length)) return null;
    const gap = tiles.length - 1, hole = tiles.indexOf(gap);
    let odd = (size - 1 - hole % size + size - 1 - Math.floor(hole / size)) % 2;
    tiles.forEach((tile, i) => { for (let j = i + 1; j < tiles.length; j++) if (tiles[j] < tile) odd ^= 1; });
    return odd ? null : new SlidingBoard(size, [...tiles], Number.isInteger(moves) && moves >= 0 ? moves : 0);
  }
}

const sceneLink = shapes => 'data:image/svg+xml,' + encodeURIComponent(drawing(shapes, 240));

/** The middle of a photo, cut square. */
async function photoLink(id) {
  const link = await photos.link(id);
  if (!link) return null;
  const image = new Image();
  image.src = link;
  await image.decode();
  const canvas = layer(640, 640), { naturalWidth: width, naturalHeight: height } = image, side = Math.min(width, height);
  canvas.getContext('2d').drawImage(image, (width - side) / 2, (height - side) / 2, side, side, 0, 0, 640, 640);
  return canvas.toDataURL('image/jpeg', 0.88);
}

const arrows = { ArrowLeft: [1, 0], ArrowRight: [-1, 0], ArrowUp: [0, 1], ArrowDown: [0, -1] };

export default {
  id: 'sliding', name: 'Sliding Tiles',
  html: '<div class="body"><div class="jigsaw"></div><div class="side"><div class="goal-row"><div class="whole-one" role="img" aria-label="The finished picture"></div><div><span></span><b role="status"></b></div></div><div class="do"><button type="button" class="key"></button><button type="button" class="key">Picture</button></div><button type="button" class="key mix">Shuffle</button></div></div>',
  run(card) {
    const $ = q => card.querySelector(q), tray = $('.jigsaw'), whole = $('.whole-one');
    const [size, swap] = card.querySelectorAll('.do button');
    const saved = store.get('sliding', null);
    let board = SlidingBoard.read(saved ?? {}) ?? SlidingBoard.shuffled(3);
    let picture = typeof saved?.picture === 'string' ? saved.picture : scenes[0].name, pieces = [], asked = 0;
    const keep = () => store.set('sliding', { size: board.size, tiles: board.tiles, moves: board.moves, picture });
    const draw = () => {
      const { size: n, solved, gap } = board;
      card.classList.toggle('solved', solved);
      pieces.forEach((piece, tile) => {
        const at = board.tiles.indexOf(tile), row = Math.floor(at / n), column = at % n;
        piece.style.transform = `translate(${column * 100}%,${row * 100}%)`;
        piece.hidden = tile === gap && !solved;
        piece.setAttribute('aria-label', `Piece ${tile + 1}, row ${row + 1}, column ${column + 1}`);
      });
      $('.goal-row span').textContent = solved ? 'Done!' : 'Moves';
      $('.goal-row b').textContent = board.moves;
      size.textContent = n === 3 ? '4 × 4' : '3 × 3';
    };
    const slide = at => {
      if (!board.slide(at)) return;
      if (board.solved) playTune({ notes: [523, 659, 784, 1047] });
      keep();
      draw();
    };
    const lay = () => {
      const n = board.size;
      pieces = board.tiles.map((_, tile) => {
        const piece = el('<button type="button"><i></i></button>');
        piece.style.width = piece.style.height = `${100 / n}%`;
        const face = piece.firstElementChild.style;
        face.backgroundSize = `${n * 100}%`;
        face.backgroundPosition = `${tile % n / (n - 1) * 100}% ${Math.floor(tile / n) / (n - 1) * 100}%`;
        piece.onclick = () => slide(board.tiles.indexOf(tile));
        return piece;
      });
      tray.replaceChildren(...pieces);
    };
    /** Shows the chosen picture, or the first drawing if its photo has gone. */
    const paint = async () => {
      const turn = ++asked;
      let link = null;
      const scene = scenes.find(({ name }) => name === picture);
      if (scene) link = sceneLink(scene.shapes);
      else if (photos.list().some(({ id }) => id === picture)) { try { link = await photoLink(picture); } catch { /* It can't be read. */ } }
      if (turn !== asked) return;
      if (!link) { picture = scenes[0].name; link = sceneLink(scenes[0].shapes); }
      card.style.setProperty('--picture', `url("${link}")`);
    };
    const mix = n => { board = SlidingBoard.shuffled(n); lay(); keep(); draw(); };
    size.onclick = () => mix(board.size === 3 ? 4 : 3);
    $('.mix').onclick = () => mix(board.size);
    swap.onclick = () => {
      const choices = [...scenes.map(({ name }) => name), ...photos.list().map(({ id }) => id)];
      picture = choices[(choices.indexOf(picture) + 1) % choices.length];
      keep();
      paint();
    };
    tray.addEventListener('keydown', event => {
      if (!arrows[event.key] || event.metaKey || event.ctrlKey || event.altKey) return;
      event.preventDefault();
      const n = board.size, hole = board.tiles.indexOf(board.gap), x = hole % n + arrows[event.key][0], y = Math.floor(hole / n) + arrows[event.key][1];
      if (x >= 0 && y >= 0 && x < n && y < n) slide(y * n + x);
    });
    const changed = () => { if (!scenes.some(({ name }) => name === picture)) paint(); };
    document.addEventListener('photos', changed);
    if (!saved) keep();
    lay();
    draw();
    paint();
    return { remove: () => document.removeEventListener('photos', changed) };
  },
};
