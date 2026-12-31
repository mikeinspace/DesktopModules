import { clamp, drag, fitCanvas, icon, roundRect, store } from '../ui.js';

const shapes = [['***', '*.*'], ['**.', '***'], ['*...', '****'], ['.*.', '***', '.*.'], ['*..', '*..', '***'], ['**.', '.**', '..*'], ['*****']]
  .map(lines => lines.flatMap((line, y) => [...line].flatMap((mark, x) => mark === '*' ? [[x, y]] : [])));
const tints = ['#64dcd9', '#ffae55', '#ff637b', '#9b85ff', '#76d685', '#59a5fc', '#fdd65b'];
const widest = cells => Math.max(...cells.map(cell => cell[0]));

/** Each ten-cell stretch of a row clears on its own. Clearing several at once earns more. */
export class BlockBoard {
  static columns = 20;
  static height = 14;
  static strip = 10;
  tiles = new Array(BlockBoard.columns * BlockBoard.height).fill(null);
  y = 0; score = 0; lines = 0; over = false;
  #deck = [];

  constructor(random = Math.random) {
    this.random = random;
    this.piece = this.#deal();
    this.next = this.#deal();
    this.#enter();
  }
  #deal() {
    if (!this.#deck.length) {
      const left = shapes.map((_, i) => i);
      while (left.length) this.#deck.push(left.splice(Math.floor(this.random() * left.length), 1)[0]);
    }
    return this.#deck.pop();
  }
  #enter() {
    this.shape = shapes[this.piece];
    this.x = Math.floor((BlockBoard.columns - widest(this.shape) - 1) / 2);
    this.y = 0;
    this.over = !this.fits(this.shape, this.x, 0);
  }
  get level() { return 1 + Math.floor(this.lines / 5); }
  get delay() { return Math.max(160, 710 - (this.level - 1) * 45); }
  get landing() { let y = this.y; while (this.fits(this.shape, this.x, y + 1)) y += 1; return y; }
  fits(cells, left, top) {
    return cells.every(([x, y]) => x + left >= 0 && x + left < BlockBoard.columns && y + top < BlockBoard.height && this.tiles[(y + top) * BlockBoard.columns + x + left] === null);
  }
  shift(by) {
    if (this.over || !this.fits(this.shape, this.x + by, this.y)) return false;
    this.x += by;
    return true;
  }
  aim(column) {
    const goal = column - Math.floor(widest(this.shape) / 2);
    while (this.x !== goal && this.shift(Math.sign(goal - this.x)));
  }
  rotate() {
    if (this.over) return;
    const bottom = Math.max(...this.shape.map(cell => cell[1]));
    const turned = this.shape.map(([x, y]) => [bottom - y, x]);
    const left = Math.min(this.x, BlockBoard.columns - widest(turned) - 1);
    if (this.fits(turned, left, this.y)) { this.shape = turned; this.x = left; }
  }
  advance(drop = false) {
    if (this.over) return;
    if (drop) { const target = this.landing; this.score += target - this.y; this.y = target; }
    else if (this.fits(this.shape, this.x, this.y + 1)) { this.y += 1; return; }
    for (const [x, y] of this.shape) this.tiles[(this.y + y) * BlockBoard.columns + this.x + x] = this.piece;
    this.score += 5;
    this.clearStrips();
    this.piece = this.next;
    this.next = this.#deal();
    this.#enter();
  }
  clearStrips() {
    const { columns, height, strip } = BlockBoard;
    let cleared = 0;
    for (let start = 0; start < columns; start += strip) {
      const kept = [];
      for (let y = 0; y < height; y++) {
        const row = this.tiles.slice(y * columns + start, y * columns + start + strip);
        if (row.every(tile => tile !== null)) cleared += 1; else kept.push(row);
      }
      while (kept.length < height) kept.unshift(new Array(strip).fill(null));
      kept.forEach((row, y) => row.forEach((tile, x) => { this.tiles[y * columns + start + x] = tile; }));
    }
    this.score += cleared * cleared * 100 * this.level;
    this.lines += cleared;
  }
}

export default {
  id: 'blocks', name: 'Blockfall',
  html: `<div class="body"><div class="game"><div class="well"><canvas role="img"></canvas><div class="say r"></div></div><div class="ctl"><button type="button" aria-label="Left">${icon.left}</button><button type="button" aria-label="Rotate">${icon.turn}</button><button type="button" aria-label="Right">${icon.right}</button><button type="button" aria-label="Drop">${icon.drop}</button></div></div>
    <div class="side"><small>SCORE</small><b class="r sc"></b><small>LINES</small><b class="r ln"></b><div class="nx"><small>NEXT</small><svg viewBox="0 0 20 12" aria-hidden="true"></svg></div><button type="button" class="key"></button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const canvas = $('canvas');
    const controls = [...card.querySelectorAll('.ctl button')];
    let board = new BlockBoard(), running = false, started = false, best = store.get('blocks.best', 0), fall;

    const draw = () => {
      const { columns, height } = BlockBoard;
      const w = 7, h = 5.6;
      const context = fitCanvas(canvas, columns * w, height * h);
      const tile = (x, y, piece, ghost) => {
        roundRect(context, x * w + 0.5, y * h + 0.5, w - 1, h - 1, 1);
        if (ghost) { context.strokeStyle = tints[piece] + '9e'; context.lineWidth = 0.8; context.stroke(); return; }
        context.fillStyle = tints[piece];
        context.fill();
        context.fillStyle = '#ffffff66';
        context.fillRect(x * w + 1, y * h + 0.9, w - 2, 0.8);
      };
      board.tiles.forEach((piece, i) => {
        const x = i % columns, y = Math.floor(i / columns);
        if (piece !== null) return tile(x, y, piece);
        context.fillStyle = '#ffffff21';
        context.fillRect((x + 0.5) * w, (y + 0.5) * h, 1, 1);
      });
      context.fillStyle = '#ffffff59';
      context.fillRect(BlockBoard.strip * w - 0.5, 0, 1, height * h);
      if (!board.over) {
        const landing = board.landing;
        for (const [x, y] of board.shape) tile(board.x + x, landing + y, board.piece, true);
        for (const [x, y] of board.shape) tile(board.x + x, board.y + y, board.piece);
      }
      $('.sc').textContent = board.score.toLocaleString();
      $('.ln').textContent = board.lines;
      $('.nx svg').innerHTML = shapes[board.next].map(([x, y]) => `<rect x="${x * 4}" y="${y * 4}" width="3" height="3" fill="${tints[board.next]}"/>`).join('');
      $('.say').hidden = running;
      $('.say').textContent = `${board.over ? 'Game over' : started ? 'Paused' : 'Fill a strip of 10'}\nBest ${best.toLocaleString()}`;
      $('.key').innerHTML = (running ? icon.pause + 'Pause' : icon.play + (board.over ? 'Retry' : 'Play'));
      controls.forEach(button => { button.disabled = !running; });
      canvas.setAttribute('aria-label', `Blockfall board, ${board.lines} strips cleared`);
    };
    const pause = () => { clearTimeout(fall); if (running) { running = false; draw(); } };
    /** Landing or lowering a piece starts the fall's clock again. Moves and turns leave it alone. */
    const act = (action, falls = false) => {
      if (!running) return;
      action();
      if (board.score > best) store.set('blocks.best', best = board.score);
      if (board.over) return pause();
      draw();
      if (falls) wait();
    };
    const wait = () => { clearTimeout(fall); fall = setTimeout(() => act(() => board.advance(), true), board.delay); };
    $('.key').onclick = () => {
      if (running) return pause();
      if (!started || board.over) board = new BlockBoard();
      started = running = true;
      draw();
      wait();
    };
    [() => board.shift(-1), () => board.rotate(), () => board.shift(1), () => board.advance(true)].forEach((action, i) => {
      const press = () => act(action, i === 3);
      controls[i].addEventListener('pointerdown', event => { if (!event.button) press(); });
      controls[i].addEventListener('click', event => { if (event.detail === 0) press(); });
    });
    const aim = event => {
      const box = canvas.getBoundingClientRect();
      act(() => board.aim(Math.floor(clamp((event.clientX - box.left) / box.width, 0, 0.999) * BlockBoard.columns)));
    };
    drag(canvas, aim, aim);
    const type = event => {
      if (!running || app.busy() || event.target.closest?.('input,textarea,select')) return;
      const action = { ArrowLeft: () => board.shift(-1), ArrowRight: () => board.shift(1), ArrowUp: () => board.rotate() }[event.key];
      if (action) act(action);
      else if (event.key === 'ArrowDown') act(() => board.advance(), true);
      else if (event.key === ' ') { if (!event.repeat) act(() => board.advance(true), true); }
      else if (event.key === 'p') pause();
      else return;
      event.preventDefault();
      event.stopPropagation();
    };
    document.addEventListener('keydown', type, true);
    return { show: draw, resize: draw, hide: pause, cover: pause, remove() { pause(); document.removeEventListener('keydown', type, true); } };
  },
};
