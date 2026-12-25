// Run with: node --test web/tests/*.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { encodeQR } from '../js/qr.js';
import { Calculator, tidy } from '../js/cards/calculator.js';
import { convert, amount } from '../js/cards/converter.js';
import { MineBoard } from '../js/cards/minefield.js';
import { BlockBoard } from '../js/cards/blockfall.js';
import { course, Green, score } from '../js/cards/golf.js';
import { advance, pattern } from '../js/cards/life.js';
import { adjacent, deal, hasMove, matches } from '../js/cards/sweets.js';
import { clock, nudge } from '../js/cards/timer.js';
import { linkText, wifiText } from '../js/cards/qrmaker.js';
import { readCandles, percent } from '../js/cards/bitcoin.js';
import { station } from '../js/cards/radio.js';
import { condition, degrees, weekday } from '../js/cards/weather.js';
import { localClock, cityName } from '../js/cards/clocks.js';
import { removeNote } from '../js/cards/notepad.js';
import { pagesOf, savedOrder, swapCards } from '../js/order.js';
import { Refresher } from '../js/net.js';
import { stamped } from '../release.mjs';

const typed = keys => { const c = new Calculator(); [...keys].forEach(key => c.press(key)); return c; };

test('calculator', () => {
  assert.equal(typed('.1+.2=').display, '0.3');
  assert.equal(typed('2+3×4=').display, '20');
  assert.equal(typed('7÷0=').display, 'Error');
  assert.equal(typed('7÷0=+5').display, '5');
  assert.equal(typed('1÷3=').display, '0.3333333333');
  assert.equal(typed('9−12=').display, '-3');
  assert.equal(typed('5+C2×2=').display, '4');
  assert.deepEqual(typed('5+5=').history, ['5 + 5 = 10']);
  assert.equal(typed('123456789012345678').display.length, 15);
  assert.equal(tidy(999999999999999 * 10), '9999999999999990');
});

test('converter', () => {
  assert.equal(convert(32, '°F', '°C'), 0);
  assert.equal(convert(2, 'km', 'm'), 2000);
  assert.equal(convert(0, 'K', '°C'), -273.15);
  assert.equal(convert(3, 'USD', 'CAD'), null);
  assert.equal(amount('1,5'), 1.5);
  assert.equal(amount(''), null);
});

test('minefield opens a clear patch and can be won', () => {
  for (let i = 0; i < 200; i++) {
    const board = new MineBoard();
    board.dig(i % 40);
    assert.equal(board.mines.size, 6);
    assert.equal(board.count(i % 40), 0);
    assert.ok(board.open.size >= 4);
    for (let j = 0; j < 40; j++) if (!board.mines.has(j)) board.dig(j);
    assert.equal(board.outcome, 'cleared');
    assert.equal(board.unmarked, 0);
  }
  const board = new MineBoard();
  board.toggleFlag(0);
  board.dig(0);
  assert.equal(board.open.size, 0);
  board.toggleFlag(0);
  board.dig(0);
  board.dig([...board.mines][0]);
  assert.equal(board.outcome, 'hit');
});

test('blockfall clears strips on their own', () => {
  const board = new BlockBoard();
  for (let x = 0; x < 10; x++) board.tiles[13 * 20 + x] = 0;
  board.tiles[12 * 20 + 3] = 1;
  board.tiles[13 * 20 + 15] = 2;
  board.clearStrips();
  assert.equal(board.lines, 1);
  assert.equal(board.score, 100);
  assert.equal(board.tiles[13 * 20 + 3], 1);
  assert.equal(board.tiles[13 * 20 + 15], 2);
  const long = new BlockBoard();
  for (let i = 0; i < 500 && !long.over; i++) { long.rotate(); long.aim(i * 7 % 20); long.advance(true); }
  assert.ok(long.over);
});

test('every golf hole can be finished in par', () => {
  // The Mac app's own known way round, so this also shows that the ball rolls the same here.
  const round = [
    [[-50, 0]], [[-91, -48]], [[-20, 0], [-68, -87]], [[-35, 0], [-79, 76]], [[-95, 0]],
    [[-71, -38], [-48, -99]], [[-91, -26]], [[-20, 0], [-79, -76]], [[-20, 0], [-25, -43]],
  ];
  round.forEach((putts, i) => {
    const green = new Green(course[i]);
    let roll;
    for (const pull of putts) {
      assert.notEqual(roll, 'holed');
      green.putt(pull);
      do roll = green.step(); while (roll === 'rolling');
    }
    assert.equal(roll, 'holed', 'hole ' + (i + 1));
    assert.ok(putts.length <= course[i].par);
  });
  assert.equal(score(2, 3), 'In for 2, birdie');
});

test('life', () => {
  const start = pattern('Glider');
  let live = start;
  for (let i = 0; i < 4; i++) live = advance(live);
  assert.deepEqual([...live].sort((a, b) => a - b), [...start].map(cell => cell + 35).sort((a, b) => a - b));
});

test('sweets', () => {
  for (let i = 0; i < 100; i++) { const board = deal(); assert.equal(matches(board).size, 0); assert.ok(hasMove(board)); }
  assert.ok(!adjacent(7, 8));
  assert.ok(adjacent(7, 15));
});

test('timer', () => {
  assert.equal(clock(59.2), '1:00');
  assert.equal(nudge(720, 5), 900);
  assert.equal(nudge(720, -5), 600);
  assert.equal(nudge(300, -5), 60);
  assert.equal(nudge(58 * 60, 5), 59 * 60);
});

test('QR text and size', () => {
  assert.equal(linkText('example.com'), 'https://example.com');
  assert.equal(linkText('mailto:a@example.com'), 'mailto:a@example.com');
  assert.equal(linkText('localhost:8080'), 'https://localhost:8080');
  assert.equal(wifiText('A;b', 'c:d'), 'WIFI:T:WPA;S:A\\;b;P:c\\:d;;');
  assert.equal(wifiText('Cafe', ''), 'WIFI:T:nopass;S:Cafe;;');
  assert.equal(encodeQR(''), null);
  assert.equal(encodeQR('a').length, 21);
  assert.equal(encodeQR('a'.repeat(500)).length, 17 * 4 + 17);
  assert.equal(encodeQR('a'.repeat(600)), null);
});

test('readings', async () => {
  const rows = Array.from({ length: 720 }, (_, i) => [i * 300, '1', '1', '1', String(100 + i), '1', '1', 1]);
  const points = readCandles({ error: [], result: { XXBTZCAD: rows, last: 1 } }, 288);
  assert.deepEqual(points.at(-1), [719 * 300_000, 819]);
  assert.equal(points[0][1], 532);
  assert.ok(points.length <= 181);
  assert.throws(() => readCandles({ error: ['EGeneral:Too many requests'] }, 288));
  assert.throws(() => readCandles({ error: [], result: { XXBTZCAD: [], last: 1 } }, 288));
  assert.equal(percent(-1.234), '−1.23%');
  assert.equal(degrees(-0.4), '0°');
  assert.equal(weekday('2026-12-25').length > 0, true);
  assert.deepEqual(condition(2), ['Partly cloudy', 'part']);
  let loads = 0;
  const refresher = new Refresher(async () => { loads += 1; return true; }, 1000, 10);
  await Promise.all([refresher.refresh(), refresher.refresh()]);
  await refresher.refresh();
  assert.equal(loads, 1);
  refresher.reset();
  await refresher.refresh();
  assert.equal(loads, 2);
});

test('radio, clocks, notes and pages', () => {
  assert.equal(station('A', 'http://example.com/a.mp3'), null);
  assert.equal(station('A', 'not an address'), null);
  assert.deepEqual(station(' ', 'https://example.com/a.mp3'), ['example.com', 'https://example.com/a.mp3']);
  assert.deepEqual(localClock(new Date('2026-07-01T04:05:06Z'), 'America/Toronto'), [0, 5, 6]);
  assert.equal(cityName('America/New_York'), 'New York');
  assert.deepEqual(removeNote([1, 2, 3], 2), { notes: [1, 2], index: 1 });
  assert.equal(removeNote([{ text: 'x' }], 0).notes[0].text, '');
  assert.deepEqual(savedOrder(['b', 'b', 'z'], ['a', 'b']), ['b']);
  assert.deepEqual(savedOrder(null, ['a', 'b']), ['a', 'b']);
  assert.deepEqual(swapCards(['a', 'b', 'c', 'd'], 2, 3), ['a', 'b', 'd', 'c']);
  assert.deepEqual(pagesOf([]), [[]]);
});

test('sw.js lists the current files', () => {
  assert.equal(readFileSync(new URL('../sw.js', import.meta.url), 'utf8'), stamped(), 'Run node web/release.mjs');
});
