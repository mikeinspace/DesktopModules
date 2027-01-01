// Run with: node --test web/tests/*.mjs
import assert from 'node:assert/strict';
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import test from 'node:test';
import { isDeepStrictEqual } from 'node:util';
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
import { drumSound, isOn, pattern as beatOf } from '../js/cards/beatbox.js';
import { loopLength, needleAt, tunes } from '../js/cards/mixer.js';
import { fullMoon, light, nextFull, reading } from '../js/cards/moon.js';
import { makeStamp, readStamps } from '../js/cards/stamps.js';
import { age, rate, readMempool } from '../js/cards/mempool.js';
import { Bay } from '../js/cards/bay.js';
import { events, Trail } from '../js/cards/honey.js';
import { fill } from '../js/cards/paint.js';
import { centsIn, split } from '../js/cards/tip.js';
import { between, courseWords, headingFrom, Rose, windFor } from '../js/cards/compass.js';
import { Bubble, degrees as tiltWords, isLevel, isZero, tiltFrom } from '../js/cards/level.js';
import { answers, shakes } from '../js/cards/eight.js';
import { fortuneFor, fortunes } from '../js/cards/fortune.js';
import { pose } from '../js/cards/tank.js';
import { Sand } from '../js/cards/zen.js';
import { Crossword, entries, puzzleFor } from '../js/cards/crossword.js';
import { Cryptogram, lettersOf, makeKey } from '../js/cards/cryptogram.js';
import { makeSudoku, related, solutions, Sudoku } from '../js/cards/sudoku.js';
import { MemoryBoard } from '../js/cards/memory.js';
import { SlidingBoard } from '../js/cards/sliding.js';
import { declination } from '../js/north.js';
import { closeUp, reach, zoomWords } from '../js/cards/magnifier.js';
import { centsWords, Ear, inTune, Needle, noteFor, pitchOf, resting } from '../js/cards/tuner.js';
import { bearing, farWords, isBack, isSpot, metersBetween, savedWords, wayWords } from '../js/cards/wayback.js';
import { level } from '../js/cards/sunclock.js';
import * as sky from '../js/sky.js';
import { digits, placeOf as piPlace, readRun, slicesLeft } from '../js/cards/pi.js';
import * as primeCard from '../js/cards/primes.js';
import { chance, halves, newGame, readGame, treatsAfter } from '../js/cards/cat.js';
import * as physics from '../js/slides/physics.js';
import * as biology from '../js/slides/biology.js';
import * as chemistry from '../js/slides/chemistry.js';
import * as codes from '../js/slides/codes.js';
import { draw } from '../js/slides/tools.js';
import { readPlace, shown, step } from '../js/slides.js';
import skyData from '../js/skydata.js';
import { automatic } from '../js/place.js';
import { lean, Taps, tempoWord, weightHeight } from '../js/cards/metronome.js';
import { Peaks, spots } from '../js/cards/peaks.js';
import { artists, fileOf, lineOf, placeOf } from '../js/cards/artcard.js';
import { firstTune, isPunched, punch, readPaper } from '../js/cards/musicbox.js';
import { clack, columns, Page, prints, rows } from '../js/cards/typewriter.js';
import { clues, grids, sayings, scenes, tiles } from '../js/puzzles.js';
import puzzleData from '../js/puzzledata.js';
import { tuneSamples } from '../js/gamekit.js';
import { addCard, addPage, addPages, dropPage, find, findWorkspace, moveCard, movePage, nameLength, pageName, removeCard, renamePage, room, savedPages, startPage } from '../js/order.js';
import { Sheet, places } from '../js/cards/bubbles.js';
import { Swing } from '../js/cards/cradle.js';
import { readPanel } from '../js/cards/switches.js';
import { Bed } from '../js/cards/pinart.js';
import { makeCords } from '../js/cards/beads.js';
import { Filings } from '../js/cards/filings.js';
import { Blob as Slime } from '../js/cards/slime.js';
import { tubes, wires } from '../js/cards/nixie.js';
import { sorted, tabOf, tabsNear } from '../js/cards/cardfile.js';
import { countdown, nudge as nudgeState } from '../js/cards/beeper.js';
import { punched, wobble } from '../js/cards/labels.js';
import { strips } from '../js/cards/ticker.js';
import { keyed, morse, unit, Wire } from '../js/cards/telegraph.js';
import { Line, skyline } from '../js/cards/knobs.js';
import { LeakyRoof, segments } from '../js/cards/leaky.js';
import { Table } from '../js/cards/bagatelle.js';
import { shortest, understood, Voyage } from '../js/ferry.js';
import ferryStory from '../js/ferrydata.js';
import { Escape, puzzles as escapePuzzles } from '../js/cards/escape.js';
import { sounds as fidgetSounds, soundSamples } from '../js/fidget.js';
import { notes, shelves, tabs as gistTabs } from '../js/cards/gist.js';
import { wordFor, words } from '../js/cards/goodword.js';
import { elementAt, elements, familyOf, placeOf as elementPlace } from '../js/cards/elements.js';
import { bundled, readDeck, Round } from '../js/cards/flash.js';
import { languages, phrases } from '../js/cards/phrases.js';
import { cities, distance, distanceText, overhead, project } from '../js/cards/globe.js';
import { heading, nearest, planets, spotOf } from '../js/cards/orrery.js';
import { brew, finish, minutes, recipe } from '../js/cards/pourover.js';
import { breath, ways } from '../js/cards/breathe.js';
import { movesFrom, piecesOf, puzzles as mates, squares } from '../js/cards/mate.js';
import { voiceFor } from '../js/speech.js';
import gistData from '../js/gistdata.js';
import learnData from '../js/learndata.js';
import globeData from '../js/globedata.js';
import peopleData from '../js/peopledata.js';
import triviaData from '../js/triviadata.js';
import { choices, figures, fileOf as portraitOf, ministers, presidents } from '../js/people.js';
import { dailyFor, extraFrom, questions, ranks, round } from '../js/cards/trivia.js';
import { cellAt, corner as trayCorner, loudnessAt as asmrLoudness, ridges, session, smooths, Wanderer } from '../js/cards/asmr.js';
import { strokeSamples, tapSamples, textures, versions as tapVersions } from '../js/textures.js';
import { categories, search, workspaces } from '../js/workspaces.js';
import { Refresher } from '../js/net.js';
import { backupText, collect, contentsOf, readBackup, replaceSaved } from '../js/backup.js';
import { cropLimit, cropMove, readPhotos } from '../js/photos.js';
import { colorText, keepChips, mainColors, readChips } from '../js/cards/paintchips.js';
import { readAction, buttonsOn, StackFile, StackReader, unpack } from '../js/stackfile.js';
import { wrapped } from '../js/stackpaint.js';
import { samples } from '../js/cards/stackreader.js';
import { readable, sectionAt, titleOf } from '../js/cards/whitepaper.js';
import { chapters, turned } from '../js/cards/gita.js';
import { cards as pepes, daily } from '../js/cards/pepe.js';
import { another, beside, videos } from '../js/cards/sahur.js';
import { address, nameFor, readLinks } from '../js/cards/launch.js';
import { speedText, typical } from '../js/cards/internet.js';
import paper from '../js/paperdata.js';
import pepeData from '../js/pepedata.js';
import { listed, stamped } from '../release.mjs';
import { download, missingFrom, sizeOf } from '../js/offline.js';
import { files as laterFiles } from '../js/offlinefiles.js';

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
  assert.equal(typed('1÷100000000000=').display, '1e-11');
  assert.equal(typed('1÷100000000000=×100000000000=').display, '1');
  assert.equal(typed('1÷3000000000=').display, '3.333333333e-10');
  assert.equal(typed('1.0000001−1=').display, '1e-7');
  assert.equal(typed('.3−.1=−.2=').display, '0');
  assert.equal(typed('1.1−1=').display, '0.1');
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

test('radio, clocks and notes', () => {
  assert.equal(station('A', 'http://example.com/a.mp3'), null);
  assert.equal(station('A', 'not an address'), null);
  assert.deepEqual(station(' ', 'https://example.com/a.mp3'), ['example.com', 'https://example.com/a.mp3']);
  assert.deepEqual(localClock(new Date('2026-07-01T04:05:06Z'), 'America/Toronto'), [0, 5, 6]);
  assert.equal(cityName('America/New_York'), 'New York');
  assert.deepEqual(removeNote([1, 2, 3], 2), { notes: [1, 2], index: 1 });
  assert.equal(removeNote([{ text: 'x' }], 0).notes[0].text, '');
});

const page = (cards, name = '') => ({ name, cards: [...cards] });

test('saved pages', () => {
  const known = [...'abcdefg'];
  // Nothing saved is a first run, and an older version saved one list.
  assert.deepEqual(savedPages(null, null, known), [page('abc'), page('def'), page('g')]);
  assert.deepEqual(savedPages(null, ['b', 'b', 'z', 'a', 'd', 'c'], known), [page('bad'), page('c')]);
  assert.deepEqual(savedPages(null, [], known), [page('')]);
  // Saved pages win, and an empty page stays.
  assert.deepEqual(savedPages([page('ab', 'Money'), page('')], ['c'], known), [page('ab', 'Money'), page('')]);
  // Damaged ones are put right.
  assert.deepEqual(savedPages([page('abcd', 'Games'), null, { name: 4 }, page('az')], null, known), [page('abc', 'Games'), page('d'), page(''), page('a')]);
  assert.deepEqual(savedPages([], null, known), [page('')]);
  // A card can be on several pages, but only once on each.
  assert.deepEqual(savedPages([page('aba'), page('ca')], null, known), [page('ab'), page('ca')]);
});

test('moving cards between pages', () => {
  const pages = [page('abc', 'One'), page('de'), page('f')];
  const before = structuredClone(pages);
  assert.deepEqual(moveCard(pages, 'a', 0, 0, 2)[0], page('bca', 'One'));
  assert.deepEqual(moveCard(pages, 'c', 0, 0, 0)[0], page('cab', 'One'));
  // A page with room takes the card. Nothing on other pages moves up to fill the gap.
  assert.deepEqual(moveCard(pages, 'a', 0, 1, 1), [page('bc', 'One'), page('dae'), page('f')]);
  // A full page trades.
  assert.deepEqual(moveCard(pages, 'e', 1, 0, 0), [page('ebc', 'One'), page('da'), page('f')]);
  assert.deepEqual(moveCard(pages, 'f', 2, 0, 9), [page('abf', 'One'), page('de'), page('c')]);
  // A page left empty goes, unless it has a name.
  assert.deepEqual(moveCard(pages, 'f', 2, 1, 2), [page('abc', 'One'), page('def')]);
  assert.deepEqual(removeCard([page('a', 'One'), page('b')], 'a', 0), [page('', 'One'), page('b')]);
  assert.deepEqual(removeCard([page('a')], 'a', 0), [page('')]);
  // New cards.
  assert.deepEqual(addCard(pages, 'g', 2)[2], page('fg'));
  assert.equal(addCard(pages, 'g', 0), pages);
  assert.deepEqual(startPage(pages, 'g', 0), [page('abc', 'One'), page('g'), page('de'), page('f')]);
  assert.deepEqual(startPage(pages, 'f', 0, 2), [page('abc', 'One'), page('f'), page('de')]);
  assert.deepEqual(startPage(pages, 'a', 1, 0), [page('bc', 'One'), page('de'), page('a'), page('f')]);
  assert.equal(find(pages, 'e'), 1);
  assert.equal(find(pages, 'z'), -1);
  assert.deepEqual(pages, before);
});

test('a card on several pages', () => {
  const pages = [page('abc', 'One'), page('ad'), page('a')];
  // Adding leaves the card where it was, and removing takes it off one page only.
  assert.deepEqual(addCard(pages, 'b', 1), [page('abc', 'One'), page('adb'), page('a')]);
  assert.equal(addCard(pages, 'a', 1), pages);
  assert.deepEqual(removeCard(pages, 'a', 0), [page('bc', 'One'), page('ad'), page('a')]);
  // Moving to a page that has the card leaves it there once, even when that page is full.
  assert.deepEqual(moveCard(pages, 'a', 2, 1, 1), [page('abc', 'One'), page('da')]);
  assert.deepEqual(moveCard(pages, 'a', 1, 0, 2), [page('bca', 'One'), page('d'), page('a')]);
  // A trade never gives a page a card it already has.
  assert.deepEqual(moveCard(pages, 'd', 1, 0, 0), [page('dbc', 'One'), page('a'), page('a')]);
});

test('categories and workspaces', () => {
  const ids = readdirSync(new URL('../js/cards/', import.meta.url)).map(file => readFileSync(new URL(`../js/cards/${file}`, import.meta.url), 'utf8').match(/^\s+id: '([^']+)'/m)[1]);
  assert.deepEqual(Object.values(categories).flat().sort(), ids.sort(), 'Every card has one category');
  for (const { pages } of workspaces) {
    for (const { name, cards } of pages) {
      assert.ok(name && name.length <= nameLength);
      assert.ok(cards.length <= room && new Set(cards).size === cards.length && cards.every(id => ids.includes(id)), name);
    }
  }
  assert.equal(new Set(workspaces.map(({ name }) => name)).size, workspaces.length);
  // A page added before a workspace changed still counts as that workspace.
  for (const [name, ...cards] of [['Focus', 'timer', 'notepad', 'calc'], ['Unwind', 'lava', 'moon', 'mixer'], ['Markets', 'btc', 'mempool', 'convert'], ['Play', 'blocks', 'golf', 'mines'], ['Travel', 'weather', 'clocks', 'convert'], ['Studio', 'beatbox', 'mixer', 'radio']]) assert.equal(findWorkspace([{ name, cards }], workspaces.find(workspace => workspace.name === name)), 0);
  const [focus] = workspaces, mine = [page(''), { name: 'Desk', cards: ['timer'] }];
  assert.deepEqual(addPages(mine, focus.pages), [...mine, ...focus.pages]);
  assert.deepEqual(addPages([page('')], focus.pages), focus.pages);
  assert.equal(findWorkspace(mine, focus), -1);
  assert.equal(findWorkspace([{ name: 'Focus', cards: ['radio'] }], focus), -1);
  assert.equal(findWorkspace(addPages(mine, focus.pages), focus), 2);
});

test('naming and arranging pages', () => {
  const pages = [page('a', 'One'), page('b')];
  assert.equal(pageName(pages, 0), 'One');
  assert.equal(pageName(pages, 1), 'Page 2');
  assert.equal(renamePage(pages, 1, '  A name that is far too long to keep ')[1].name, 'A name that is far too l');
  assert.deepEqual(movePage(pages, 1, 0), [page('b'), page('a', 'One')]);
  assert.deepEqual(addPage(pages)[2], page(''));
  assert.deepEqual(dropPage([page('a')], 0), [page('')]);
});

test('stored puzzles', () => {
  assert.deepEqual(puzzleData, JSON.parse(readFileSync(new URL('../../macOS/Resources/Puzzles.json', import.meta.url), 'utf8')), 'the Mac has the same puzzles');
  assert.equal(new Set(grids).size, 100);
  for (const grid of grids) {
    assert.match(grid, /^[A-Z#]{25}$/);
    const words = entries(grid);
    assert.ok(words.length >= 6 && words.every(({ word, clue }) => word.length > 2 && clue && !clue.toUpperCase().split(/[^A-Z]+/).includes(word)), grid);
    assert.equal(new Set(words.map(({ word }) => word)).size, words.length, grid);
    // Every square belongs to an answer.
    assert.equal(new Set(words.flatMap(({ cells }) => cells)).size, [...grid].filter(letter => letter !== '#').length, grid);
  }
  assert.ok(Object.values(clues).every(clue => clue.length < 30));
  assert.equal(new Set(sayings).size, 100);
  for (const saying of sayings) assert.ok(/^[A-Z ]{1,14}\|[A-Z ]{1,14}$/.test(saying), saying);
  // The Mac draws paths made from these commands only.
  for (const { shapes } of [...tiles, ...scenes]) for (const shape of shapes) assert.match(shape, /^[\da-f]{6}\|\d+\|[MLHVCQTZmlhvcqtz\d\s.,-]+$/);
});

test('mini crossword', () => {
  assert.equal(puzzleFor('1970-01-02'), 1);
  assert.equal(puzzleFor('2026-12-27'), (puzzleFor('2026-12-26') + 1) % 100);
  const grid = '##DIE#TONYWROTEHERO#YES##', game = new Crossword(grid);
  assert.deepEqual(game.words.map(({ number, way, word }) => `${number}${way[0]} ${word}`),
    ['1A DIE', '4A TONY', '5A WROTE', '6A HERO', '7A YES', '1D DOORS', '2D INTO', '3D EYE', '4D TREE', '5D WHY']);
  assert.equal(game.cell, 2);
  game.pick(2);
  assert.equal(game.entry.word, 'DOORS');
  game.put('X');
  assert.equal(game.cell, 7);
  assert.equal(game.check(), 1);
  game.erase();
  assert.deepEqual([game.cell, game.letters[2], game.wrong.size], [2, '', 0]);
  game.move(0, -1);
  game.move(1, 0);
  assert.deepEqual([game.cell, game.entry.word], [3, 'DIE']);
  game.go(-1);
  assert.equal(game.entry.word, 'WHY');
  for (const { cells, word } of game.words) cells.forEach((cell, i) => { game.pick(cell); game.put(word[i]); });
  assert.ok(game.solved);
  assert.deepEqual(new Crossword(grid, ['Z', 5, 'D', 'q']).letters.slice(0, 5), ['', '', 'D', '', '']);
});

test('typewriter', () => {
  // The Mac's self-test expects the same lines.
  let page = new Page();
  assert.ok(page.startsSentence && page.text === '' && page.blank);
  for (const letter of 'Dear Ada, the harbor was loud all night.') assert.ok(page.type(letter));
  assert.equal(page.text, 'Dear Ada, the harbor was\nloud all night.');
  assert.deepEqual([page.row, page.column, page.startsSentence], [1, 15, true]);
  assert.ok(page.stepBack() && page.type('!', 1) === 'struck' && page.text.endsWith('night!') && page.marks.length === 34);
  for (const bad of ['\u001b', '🙂', 'ab', '', '\u0301', undefined]) assert.equal(prints(bad), false);
  assert.equal(page.type('é'), 'struck');
  for (let i = 0; i < 8; i++) assert.ok(page.stepBack() && page.type('x') === 'struck');
  assert.equal(page.marks.filter(([row, column]) => row === page.row && column === page.column - 1).length, 5);
  const saved = JSON.parse(JSON.stringify({ marks: page.marks, row: page.row, column: page.column }));
  assert.equal(Page.read(saved).text, page.text);

  page = new Page();
  assert.equal(page.stepBack(), false);
  let rings = 0;
  for (let i = 0; i < columns; i++) { page.type('m'); if (page.rings) rings++; }
  assert.equal(rings, 1);
  page.type('m');
  assert.deepEqual([page.row, page.column], [1, 1]);
  while (page.row < rows - 1) assert.equal(page.startLine(), 'returned');
  assert.equal(page.startLine(), 'full');
  for (let i = 0; i < columns; i++) page.type('w');
  assert.equal(page.type('w'), 'full');
  assert.equal(page.type(' '), 'full');
  for (const bad of [null, {}, { marks: [], row: 20, column: 0 }, { marks: [[0, 28, 'a', 0]], row: 0, column: 0 }, { marks: [[0, 0, 'ab', 0]], row: 0, column: 0 }]) assert.equal(Page.read(bad), null);
  for (const kind of ['key', 'space', 'line']) { const samples = clack(kind); assert.ok(samples.some(value => Math.abs(value) > 0.06) && Math.abs(samples.at(-1)) < 0.01); }
});

test('cryptogram', () => {
  for (let seed = 1; seed < 30; seed++) {
    const key = makeKey(steady(seed));
    assert.equal(new Set(key).size, 26);
    assert.ok([...key].every((letter, i) => letter.charCodeAt(0) !== 65 + i));
  }
  const game = Cryptogram.deal(sayings[0], steady(4));
  assert.notEqual(game.text, sayings[0]);
  assert.ok(!game.solved && [2, 3].includes(game.letters.length - game.left));
  assert.deepEqual(Cryptogram.read(JSON.parse(JSON.stringify(game.saved))).saved, game.saved);
  const [first, second] = game.letters.filter(letter => !game.guesses[letter]);
  game.put('Q', first);
  game.put('Q', second);
  assert.deepEqual([game.guesses[first], game.guesses[second]], [undefined, 'Q']);
  while (!game.solved) game.hint();
  assert.equal(game.left, 0);
  assert.deepEqual(lettersOf('ALL|IN ALL'), ['A', 'L', 'I', 'N']);
  for (const bad of [null, {}, { ...game.saved, key: 'ABC' }, { ...game.saved, text: 'constructor' }, { ...game.saved, guesses: { [game.letters[0]]: 'A', [game.letters[1]]: 'A' } }]) assert.equal(Cryptogram.read(bad), null);
});

test('mini sudoku', () => {
  for (let seed = 1; seed < 15; seed++) {
    const givens = makeSudoku(17, steady(seed));
    assert.equal(solutions([...givens]), 1);
    assert.ok(givens.filter(Boolean).length < 20);
    const answer = [...givens];
    solutions(answer, 1, undefined, true);
    const game = new Sudoku(givens);
    answer.forEach((digit, i) => { game.at = i; game.put(digit); });
    assert.ok(game.solved);
    assert.ok(Sudoku.read(game.saved).solved);
  }
  assert.ok(related(0, 8) && related(0, 5) && related(0, 30) && !related(0, 9) && !related(0, 12 + 1) && !related(4, 4));
  const game = new Sudoku([1, ...Array(35).fill(0)]);
  game.put(1);
  assert.ok(game.clashes(0) && game.clashes(1));
  game.put(1);
  assert.equal(game.values[1], 0);
  game.at = 0;
  game.put(3);
  assert.equal(game.values[0], 1, 'a given number stays');
  for (const bad of [null, {}, { givens: '1', values: '1' }, game.saved]) assert.equal(Sudoku.read(bad), null);
});

test('memory match', () => {
  const board = MemoryBoard.deal(steady(3)), { deck } = board, twin = deck.lastIndexOf(deck[0]), other = deck.findIndex(name => name !== deck[0]);
  assert.equal(board.flip(0), 'first');
  assert.equal(board.flip(0), null);
  assert.equal(board.flip(other), 'miss');
  assert.equal(board.flip(twin), null);
  board.up = [];
  board.flip(0);
  assert.equal(board.flip(twin), 'pair');
  assert.deepEqual([board.turns, board.found.size, board.shows(twin)], [2, 1, true]);
  assert.deepEqual(MemoryBoard.read(board.saved).saved, board.saved);
  for (const name of new Set(deck)) { board.flip(deck.indexOf(name)); board.flip(deck.lastIndexOf(name)); }
  assert.ok(board.done);
  for (const bad of [null, {}, { deck: ['constructor'], found: [], turns: 0 }, { ...board.saved, deck: Array(18).fill('Sun') }]) assert.equal(MemoryBoard.read(bad), null);
});

test('sliding tiles', () => {
  for (const size of [3, 4]) for (let seed = 1; seed < 60; seed++) {
    const board = SlidingBoard.shuffled(size, steady(seed));
    assert.ok(!board.solved && board.moves === 0);
    assert.ok(SlidingBoard.read(board), 'a shuffle can be solved');
    const { tiles } = board, [a, b] = tiles.map((tile, i) => [tile, i]).filter(([tile]) => tile !== board.gap).map(([, i]) => i);
    [tiles[a], tiles[b]] = [tiles[b], tiles[a]];
    assert.equal(SlidingBoard.read(board), null, 'two swapped pieces can’t');
  }
  const board = new SlidingBoard(3, [0, 1, 2, 3, 4, 5, 8, 6, 7]);
  assert.equal(board.slide(1), false);
  assert.equal(board.slide(8), true);
  assert.deepEqual([board.solved, board.moves, board.slide(0)], [true, 2, false]);
  for (const bad of [undefined, {}, { size: 3, tiles: Array(9).fill(0) }, { size: 5, tiles: [] }]) assert.equal(SlidingBoard.read(bad), null);
});

test('the sun', () => {
  const place = zone => ({ zone, spot: sky.zones[zone] });
  const clock = (date, zone) => date && date.toLocaleTimeString('en-GB', { timeZone: zone, hour: '2-digit', minute: '2-digit' });
  const times = (day, zone) => { const { rise, golden, set } = sky.sunTimes(new Date(day), place(zone)); return [rise, golden, set].map(time => clock(time, zone)); };
  // The Mac's self-test expects these same times.
  assert.deepEqual(times('2026-12-26T17:00:00Z', 'America/Toronto'), ['07:49', '15:59', '16:46']);
  assert.deepEqual(times('2026-06-21T02:00:00Z', 'Australia/Sydney'), ['07:00', '16:15', '16:53']);
  assert.deepEqual(times('2026-06-21T12:00:00Z', 'Arctic/Longyearbyen'), [null, null, null], 'the sun stays up');
  assert.ok(sky.sunHeight(new Date('2026-06-21T00:00:00Z'), sky.zones['Arctic/Longyearbyen']) > 5);
  // Clocks change on these days, and noon is still noon.
  for (const day of ['2026-03-08', '2026-11-01']) assert.equal(clock(sky.noon(new Date(day + 'T15:00:00Z'), 'America/Toronto'), 'America/Toronto'), '12:00');
  assert.equal(clock(sky.noon(new Date('2026-12-26T23:30:00Z'), 'Pacific/Auckland'), 'Pacific/Auckland'), '12:00');
  assert.ok(level(90) > 70 && level(0) === 130 && level(-90) < 170);
  assert.deepEqual(sky.shade(-40), [[13, 22, 54], [22, 34, 78]]);
  assert.deepEqual(sky.shade(60), [[22, 100, 176], [30, 110, 180]]);
  assert.deepEqual(sky.shade(8), [[40, 84, 156], [178, 80, 30]]);
});

test('the stars', () => {
  assert.ok(isDeepStrictEqual(JSON.parse(readFileSync(new URL('../../macOS/Resources/Sky.json', import.meta.url), 'utf8')), skyData), 'matches the Mac');
  assert.equal(new Set(sky.patterns.map(({ name }) => name)).size, sky.patterns.length);
  assert.ok(sky.patterns.every(({ lines }) => lines.flat().every(star => sky.stars[star])));
  const night = new Date('2026-12-27T03:00:00Z'), toronto = sky.starMap(night, sky.zones['America/Toronto']);
  const names = toronto.up.map(({ name }) => name);
  assert.ok(['Orion', 'Big Dipper', 'Gemini'].every(name => names.includes(name)) && !names.includes('Southern Cross') && !names.includes('Scorpius'));
  const of = (map, wanted) => sky.whereabouts(sky.middle(sky.patterns.find(({ name }) => name === wanted), map.seen));
  assert.equal(of(toronto, 'Orion'), 'Midway, southeast');
  assert.ok(sky.starMap(new Date('2026-06-21T11:00:00Z'), sky.zones['Australia/Sydney']).up.some(({ name }) => name === 'Southern Cross'));
  // The pole star stays put, as high as the place is north.
  const pole = sky.look([37.95, 89.26], night, sky.zones['America/Toronto']);
  assert.ok(Math.abs(pole.height - 43.6) < 1 && (pole.toward < 2 || pole.toward > 358));
  assert.equal(sky.startingHour(new Date('2026-12-26T19:00:00Z'), 'America/Toronto'), 3);
  assert.equal(sky.startingHour(new Date('2026-12-27T07:00:00Z'), 'America/Toronto'), 8);
  assert.equal(sky.startingHour(new Date('2026-12-26T23:30:00Z'), 'America/Toronto'), 0.5);
});

test('the city for the sky', () => {
  const now = new Date('2026-12-26T12:00:00Z'), city = { id: 7, name: 'Ottawa', latitude: 45.4, longitude: -75.7 };
  const from = (home, timezone, id = 7) => automatic(home, city, { place: id, forecast: { timezone } }, now);
  assert.deepEqual(from('America/New_York', 'America/Toronto'), { name: 'Ottawa', zone: 'America/New_York', spot: [45.4, -75.7] });
  assert.equal(from('Europe/Lisbon', 'America/Toronto').name, 'Lisbon');
  assert.equal(from('America/Toronto', 'America/Toronto', 8).name, 'Toronto');
  assert.equal(from('America/Toronto', undefined).name, 'Toronto');
  assert.equal(automatic('America/Toronto', null, null, now).name, 'Toronto');
  assert.equal(automatic('Etc/UTC', null, null, now).name, 'London');
});

test('metronome', () => {
  assert.deepEqual([40, 60, 76, 108, 120, 168, 208].map(tempoWord), ['Largo', 'Adagio', 'Andante', 'Moderato', 'Allegro', 'Presto', 'Presto']);
  const taps = new Taps();
  assert.equal(taps.tap(1000), null);
  assert.deepEqual([1500, 2010, 2500].map(time => taps.tap(time)), [120, 119, 120]);
  assert.equal(taps.tap(5000), null, 'a pause starts over');
  assert.equal(taps.tap(5010), 208);
  assert.ok(lean(0, 0) === 24 && lean(1, 0) === -24 && Math.abs(lean(0, 1) + 24) < 1e-9 && Math.abs(lean(0, 0.5)) < 1e-9);
  // The weight stays on the rod, and lower means faster.
  assert.ok(weightHeight(40) < 1.72 && weightHeight(40) > weightHeight(120) && weightHeight(208) - 0.26 > 0.1);
});

test('three peaks', () => {
  let won = 0;
  for (let seed = 1; seed <= 60; seed++) {
    const game = Peaks.deal(steady(seed));
    assert.equal(new Set([...game.table, ...game.stock, game.waste]).size, 52);
    assert.equal(spots.filter((_, i) => game.isOpen(i)).length, 10);
    const first = JSON.stringify(game.state);
    let moves = 0;
    while (game.left && !game.stuck) {
      const next = spots.findIndex((_, i) => game.fits(i));
      assert.ok(next < 0 ? game.turn() : game.play(next));
      moves += 1;
      assert.deepEqual(Peaks.read(JSON.parse(JSON.stringify(game.state)))?.state, game.state);
    }
    if (!game.left) { won += 1; assert.ok(!game.turn()); }
    for (; moves; moves--) assert.ok(game.undo());
    assert.ok(!game.undo());
    assert.equal(JSON.stringify(game.state), first);
  }
  assert.ok(won > 5, 'Some deals can be won without planning');
  const king = new Peaks({ table: [...Array(18).fill(null), 12, 0, 1, 14, ...Array(6).fill(null)], stock: [], waste: 13 });
  assert.deepEqual([18, 19, 20, 21, 0].map(i => king.fits(i)), [true, false, true, true, false]);
  const { state } = Peaks.deal(steady(3));
  assert.equal(Peaks.read({ ...state, waste: state.table[0] }), null, 'no card twice');
  assert.equal(Peaks.read({ ...state, table: state.table.with(0, null) }), null, 'no gap under other cards');
  assert.equal(Peaks.read({ ...state, table: [1] }), null);
});

test('music box', () => {
  assert.ok(isPunched(firstTune, 0, 5) && isPunched(firstTune, 2, 2) && isPunched(firstTune, 2, 3) && !isPunched(firstTune, 1, 0));
  assert.deepEqual(punch(punch(firstTune, 4, 1), 4, 1), firstTune);
  assert.ok(isPunched(punch(firstTune, 4, 1), 4, 1));
  for (const bad of [null, [1], Array(12).fill(64), Array(12).fill('1')]) assert.equal(readPaper(bad), firstTune);
  assert.deepEqual(readPaper(Array(12).fill(0)), Array(12).fill(0));
});

test('art gallery', () => {
  assert.equal(lineOf(['', 'Senecio', '1922']), 'Senecio, 1922');
  assert.equal(lineOf(['', 'Farmhouse in Provence', '1888']), 'Farmhouse in Provence');
  assert.equal(artists[placeOf(null).artist].id, 'vangogh');
  const klee = artists.findIndex(({ id }) => id === 'klee');
  assert.deepEqual(placeOf({ artist: 'klee', work: 'klee-2' }), { artist: klee, index: 1 });
  assert.deepEqual([placeOf({ artist: 'klee', work: 'gone' }), placeOf({ artist: 'gone' })], [{ artist: klee, index: 0 }, { artist: 0, index: 0 }]);
});

test('every card has a picture for the picker', () => {
  for (const file of readdirSync(new URL('../js/cards/', import.meta.url))) {
    const [, id] = readFileSync(new URL(`../js/cards/${file}`, import.meta.url), 'utf8').match(/^\s+id: '([^']+)'/m);
    assert.ok(existsSync(new URL(`../img/cards/${id}.webp`, import.meta.url)), `${id} has no picture. Run node web/pictures.mjs`);
  }
});

/** The same numbers every run. */
const steady = seed => () => {
  seed = (seed + 0x6d2b79f5) | 0;
  let mixed = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  mixed = (mixed + Math.imul(mixed ^ (mixed >>> 7), 61 | mixed)) ^ mixed;
  return ((mixed ^ (mixed >>> 14)) >>> 0) / 2 ** 32;
};
const loudest = sound => sound.reduce((most, value) => Math.max(most, Math.abs(value)), 0);

test('beat box and mixer', () => {
  for (let drum = 0; drum < 4; drum++) {
    const sound = drumSound(drum);
    assert.ok(loudest(sound) > 0.05 && loudest(sound) < 0.8 && Math.abs(sound.at(-1)) < 0.01, 'drum ' + drum);
  }
  const beat = beatOf(['x.......', '', '..x.....', '.......x']);
  const on = Array.from({ length: 32 }, (_, i) => i).filter(i => isOn(beat, Math.floor(i / 8), i % 8));
  assert.deepEqual(on, [0, 18, 31]);
  assert.deepEqual(Object.keys(tunes).map(loopLength), [25.6, 19.2, 24]);
  for (const [name, [, stems]] of Object.entries(tunes)) {
    for (const stem of stems) {
      const file = `${name}-${stem}.m4a`;
      assert.ok(readFileSync(new URL('../stems/' + file, import.meta.url)).equals(readFileSync(new URL('../../macOS/Resources/Stems/' + file, import.meta.url))), file + ' matches the Mac');
    }
  }
  assert.equal(needleAt(0), 0);
  assert.equal(needleAt(1), 1);
  assert.ok(needleAt(0.1) > 0.4);
  const samples = tuneSamples({ notes: [440, 660] });
  assert.equal(samples.length, Math.floor(0.53 * 22_050));
  assert.ok(loudest(samples) > 0.06 && Math.abs(samples.at(-1)) < 0.006);
});

test('moon', () => {
  const dark = Date.UTC(2000, 0, 6, 18, 14);
  assert.ok(reading(new Date(dark)).fraction < 0.001);
  assert.equal(reading(new Date(dark + 14.765 * 86_400_000)).name, 'Full moon');
  assert.equal(reading(new Date(dark + 7.4 * 86_400_000)).name, 'First quarter');
  for (let day = 0; day < 60; day++) {
    const date = new Date(dark + day * 86_400_000), wait = nextFull(date) - date;
    assert.ok(wait >= 0 && wait <= 29.6 * 86_400_000);
    assert.ok(reading(nextFull(date)).fraction > 0.999);
    assert.match(fullMoon(date), /^(Full|Peaks|Next) about /);
  }
  // Waxing lights the right edge, and a crescent's inner edge bulges the same way.
  assert.equal(light({ cycle: 0.1, fraction: 0.1 }, 10), 'M0 -10A10 10 0 0 1 0 10A8.000 10 0 0 0 0 -10z');
  assert.equal(light({ cycle: 0.4, fraction: 0.9 }, 10), 'M0 -10A10 10 0 0 1 0 10A8.000 10 0 0 1 0 -10z');
  assert.equal(light({ cycle: 0.9, fraction: 0.1 }, 10), 'M0 -10A10 10 0 0 0 0 10A8.000 10 0 0 1 0 -10z');
});

test('stamps and mempool', () => {
  assert.equal(readStamps(null).length, 4);
  assert.deepEqual(readStamps([{ name: 'A', text: 'b' }, null, { text: 5 }])[0], { name: 'A', text: 'b' });
  assert.deepEqual(makeStamp(' ', 'Kind regards, Sam'), { name: 'Kind regards,', text: 'Kind regards, Sam' });
  assert.deepEqual(makeStamp('Name', ' '), { name: '', text: '' });
  const block = { id: 'a'.repeat(64), height: 900000, timestamp: 1 }, fees = { hourFee: 1, halfHourFee: 2, fastestFee: 3 };
  assert.deepEqual(readMempool([{ medianFee: 1.5 }], [block], fees), { ...block, fees: [1, 2, 3], rates: [1.5] });
  assert.throws(() => readMempool([], [{ ...block, id: '../x' }], fees));
  assert.throws(() => readMempool([{ medianFee: null }], [block], fees));
  assert.throws(() => readMempool([], [], fees));
  assert.equal(rate(0.004), '<0.01');
  assert.deepEqual([59, 60, 7199].map(age), ['<1m ago', '1m ago', '1h ago']);
});

test('Glimmer Bay', () => {
  // Left alone, the glims take every lamp. A keeper who aims clears waves of all three shapes.
  for (const keeper of [false, true]) {
    const bay = new Bay(steady(11));
    let dark = false;
    for (let step = 0; !dark && step < 60 * 120; step++) {
      const wanted = bay.glims.find(glim => glim.mood !== 'drifting') ?? bay.glims[0];
      dark = bay.advance(keeper ? wanted.x - 11 : 40, keeper).some(([name]) => name === 'dark');
      assert.ok(bay.boat >= 28 && bay.boat <= 384 && bay.shots.length <= 4);
      assert.ok(bay.glims.every(({ x, y }) => x >= -60 && x <= 472 && y >= -27 && y <= 140));
    }
    if (keeper) assert.ok(bay.wave > 3 && bay.score > 300); else assert.ok(dark && bay.score === 0 && !bay.lit.includes(true));
  }
});

test('The Honey Road', () => {
  for (const event of events) {
    for (const option of event.choices) {
      const trail = new Trail([event]);
      while (!trail.event) trail.travel(false);
      assert.equal(trail.mile, event.mile);
      const { day } = trail;
      trail.travel(false);
      assert.equal(trail.day, day);
      assert.ok(trail.choose(option));
      assert.deepEqual([trail.line, trail.day], [option.result, day + option.days]);
    }
  }
  // Careful travelers always make it, whichever events come up. Nothing ever goes below zero.
  const random = steady(11);
  let arrivals = 0;
  for (let trip = 0; trip < 400; trip++) {
    const trail = new Trail(events.filter(event => event.always || random() < 0.5)), careful = trip < 200;
    for (let turn = 0; trail.outcome === 'traveling'; turn++) {
      assert.ok(turn < 60);
      const { mile } = trail.event ?? {}, { honey, oats } = trail.goods;
      if (trail.event) {
        const wise = careful ? mile === 25 && honey > 1 || mile === 38 || mile === 63 && honey > 0 : random() < 0.5;
        const [first, second] = trail.event.choices;
        if (!trail.choose(wise ? first : second)) trail.choose(second);
      } else if (careful ? honey < 2 && oats > 6 && trail.day < 9 : random() < 0.33) trail.feedBees();
      else trail.travel(!careful && random() < 0.5);
      assert.ok(Object.values(trail.goods).every(amount => amount >= 0) && trail.mile <= 100);
    }
    if (trail.outcome === 'arrived') arrivals += 1;
    assert.ok(!careful || trail.outcome === 'arrived');
  }
  assert.ok(arrivals < 400);
});

test('filling in Paint', () => {
  // A wall down the middle, with a gap only at the corners of cells.
  const cells = Uint32Array.from('..#...#.#..'.padEnd(12, '#'), mark => mark === '#' ? 1 : 0);
  assert.ok(fill(cells, 4, 0, 0, 7));
  assert.deepEqual([...cells], [7, 7, 1, 0, 7, 7, 1, 0, 1, 7, 7, 1]);
  assert.equal(fill(cells, 4, 0, 0, 7), false, 'Filling with the same color changes nothing');
  assert.equal(fill(cells, 4, 4, 0, 5), false, 'Outside the drawing');
  assert.equal(fill(cells, 4, 0, -1, 5), false);
});

test('tip splitter', () => {
  for (const [text, cents] of [['86.40', 8640], ['$86.4', 8640], ['86,40', 8640], ['1,234.56', 123456], ['1.234,56', 123456], ['1,234', 123400], ['.5', 50], ['86.', 8600], ['86', 8600], ['', 0], ['abc', 0], ['99999999', 9_999_999]]) {
    assert.equal(centsIn(text), cents, text);
  }
  assert.deepEqual(split({ bill: 8640, rate: 18, people: 3, round: false }), { tip: 1557, total: 10197, share: 3399 });
  assert.deepEqual(split({ bill: 8640, rate: 18, people: 4, round: true }), { tip: 1760, total: 10400, share: 2600 });
  assert.deepEqual(split({ bill: 0, rate: 20, people: 2, round: true }), { tip: 0, total: 0, share: 0 });
  for (let bill = 1; bill < 4000; bill += 37) for (const people of [1, 3, 7]) {
    const { tip, total, share } = split({ bill, rate: 15, people, round: false });
    assert.ok(share * people === total && total - tip === bill && tip >= Math.round(bill * 0.15), `${bill} for ${people}`);
  }
});

test('raked sand and turning fish', () => {
  const sand = new Sand(), run = { wide: true };
  assert.equal(sand.pull(run, 20, 50), undefined);
  assert.equal(sand.pull(run, 21, 50), undefined, 'too short to leave a mark');
  const [x0, y0, x1, y1] = sand.pull(run, 60, 50), at = (x, y) => sand.height[y * 4 * 172 * 4 + x * 4];
  assert.ok(x0 < 80 && x1 > 240 && y0 < 200 && y1 > 200);
  assert.ok(Math.abs(at(40, 50) + 0.5) < 0.01, 'a groove under the middle tine');
  assert.ok(sand.height[(50 * 4 + 7) * 688 + 160] > 0.4, 'a ridge beside it');
  const before = at(150, 20);
  sand.ring([100, 50, 10]);
  assert.equal(at(150, 20), before, 'sand out of reach stays as it was');
  assert.ok(Math.abs(at(100, 50) + 0.4) < 0.01);
  const bytes = new Uint8ClampedArray(688 * 408 * 4);
  sand.light([0, 0, 688, 408], bytes);
  assert.ok(bytes[0] > bytes[2] && bytes[3] === 255);
  // Off the edge of the tray.
  assert.doesNotThrow(() => { sand.ring([-90, 300, 14]); const off = { wide: false }; sand.pull(off, -80, -80); sand.pull(off, 400, 300); });
  assert.deepEqual([0, 45, 90, 135, 180].map(pose), [{ mirrored: false, row: 0 }, { mirrored: false, row: 3 }, { mirrored: false, row: 6 }, { mirrored: true, row: 3 }, { mirrored: true, row: 0 }]);
});

test('compass', () => {
  for (const name of ['Deck', 'Rose', 'Rim', 'Cap', 'Shine']) assert.ok(existsSync(web(`extras/compass/${name}.webp`)), name);
  // An iPhone counts clockwise from north and others the other way, from north only when the reading is absolute.
  assert.equal(headingFrom({ webkitCompassHeading: 312, alpha: 5, absolute: false }), 312);
  assert.equal(headingFrom({ webkitCompassHeading: 312 }, 90), 42);
  assert.equal(headingFrom({ webkitCompassHeading: -1, alpha: 5, absolute: true }), null);
  assert.equal(headingFrom({ alpha: 48, absolute: true }), 312);
  assert.equal(headingFrom({ alpha: 0, absolute: true }), 0);
  assert.equal(headingFrom({ alpha: 48, absolute: false }), null);
  assert.equal(headingFrom({ alpha: null, absolute: true }), null);
  assert.deepEqual([between(350, 10), between(10, 350), between(0, 180), between(90, 90)], [20, -20, 180, 0]);
  assert.deepEqual([0, 22, 23, 180, 337, 338, 360].map(windFor), ['North', 'North', 'Northeast', 'South', 'Northwest', 'North', 'North']);
  assert.deepEqual([courseWords(350, 10), courseWords(10, 350), courseWords(359.6, 2), courseWords(40, 37)], ['20° to the right', '20° to the left', 'On course', '3° to the left']);
  // The card takes the short way round, swings past and settles on the heading.
  const rose = new Rose(350);
  let farthest = 0, time = 0;
  while (rose.step(10, 1 / 60)) { farthest = Math.max(farthest, between(10, rose.angle)); time += 1 / 60; assert.ok(Math.abs(between(0, rose.angle)) < 30 && time < 10); }
  assert.ok(farthest > 1 && farthest < 12 && time > 1);
  assert.equal(rose.angle, 10);
});

test('level', () => {
  for (const name of ['Plate', 'Bubble', 'BubbleUp']) assert.ok(existsSync(web(`extras/level/${name}.webp`)), name);
  const about = (tilt, expected) => tilt.forEach((part, i) => assert.ok(Math.abs(part - expected[i]) < 0.01, `${tilt} is not ${expected}`));
  about(tiltFrom({ beta: 0, gamma: 0 }), [0, 0]);
  // A positive gamma lowers the right side, and a positive beta raises the top.
  about(tiltFrom({ beta: 0, gamma: 3 }), [-3, 0]);
  about(tiltFrom({ beta: 2, gamma: 0 }), [0, 2]);
  about(tiltFrom({ beta: 90, gamma: 0 }), [0, 90]);
  // On its side the top edge points left or right, so the same tilt runs the other way across the screen.
  about(tiltFrom({ beta: 2, gamma: 0 }, 90), [-2, 0]);
  about(tiltFrom({ beta: 2, gamma: 0 }, 270), [2, 0]);
  about(tiltFrom({ beta: 0, gamma: -3 }, 90), [0, 3]);
  // Standing on its long edge, with the top to the left.
  about(tiltFrom({ beta: 0, gamma: -90 }, 90), [0, 90]);
  assert.equal(tiltFrom({ beta: null, gamma: null }), null);
  assert.deepEqual([[0.2, -0.2], [0.3, 0], [0, 88], [0, 30]].map(isLevel), [true, false, true, false]);
  assert.equal(tiltWords(-1.26), '1.3°');
  assert.deepEqual([[1, -2], [91, 0], [1], null].map(isZero), [true, false, false, false]);
  // The bubble runs to the high side, swings past, settles where it belongs and never leaves its tube.
  const bubble = new Bubble(4);
  let farthest = 0, longest = 0, time = 0;
  while (bubble.step(2.5, 1 / 60)) { farthest = Math.max(farthest, bubble.at); longest = Math.max(longest, bubble.stretch); time += 1 / 60; assert.ok(time < 8); }
  assert.equal(bubble.at, 2);
  assert.ok(farthest > 2.2 && farthest < 3 && longest > 0.05 && time > 1.5 && time < 5, `${farthest} ${longest} ${time}`);
  for (let i = 0; i < 300; i++) { bubble.step(i % 60 < 30 ? 80 : -80, 1 / 20); assert.ok(Math.abs(bubble.at) <= 4.1 && Math.abs(bubble.stretch) <= 0.24); }
});

test('eight ball and fortunes', () => {
  assert.ok(answers.every(lines => lines.length <= 3 && lines.every(line => line.length <= 11)), 'Answers fit the triangle');
  const shake = shakes();
  assert.deepEqual([[20, 0], [20, 40], [5, 200], [20, 200], [20, 400], [20, 500]].map(([force, at]) => shake(force, at)), [false, false, false, false, true, false]);
  const silent = shakes();
  assert.ok(![0, 200, 400, 600].some(at => silent(NaN, at)), 'A phone that reports no force is not shaking');
  const slow = shakes();
  assert.ok(![0, 1000, 2000, 3000].some(at => slow(20, at)), 'Walking is not a shake');
  const days = Array.from({ length: 60 }, (_, i) => fortuneFor(`2027-01-${i}`));
  assert.deepEqual(fortuneFor('2026-12-26'), fortuneFor('2026-12-26'));
  assert.ok(new Set(days.map(day => day.text)).size > fortunes.length / 2);
  for (const { text, lucky } of days) assert.ok(text && lucky.length === 5 && new Set(lucky).size === 5 && lucky.every(n => n >= 1 && n <= 49), lucky.join());
});

test('theme materials', () => {
  const app = readFileSync(new URL('../js/app.js', import.meta.url), 'utf8');
  const worker = readFileSync(new URL('../sw.js', import.meta.url), 'utf8');
  const names = [...app.matchAll(/'#\w{6}', '#\w{6}', '([\w-]+)'\]/g)].map(match => match[1]);
  assert.equal(names.length, 3);
  for (const name of names) {
    // Three pixels to a point across 960 points covers the longest iPhone without enlarging.
    const picture = readFileSync(new URL(`../materials/${name}.webp`, import.meta.url));
    assert.deepEqual([picture.readUInt16LE(26) & 0x3fff, picture.readUInt16LE(28) & 0x3fff], [2880, 2880]);
    assert.ok(worker.includes(`"img/${name}.webp"`), 'The swatch comes with the app');
    assert.ok(!worker.includes(`materials/${name}`), 'The material downloads when it is picked');
  }
});

/** Stands in for the browser's storage, with room for a set number of characters. */
function shelf(values = {}, room = Infinity) {
  const map = new Map(Object.entries(values).map(([key, value]) => ['modules.' + key, JSON.stringify(value)]));
  return {
    get length() { return map.size; },
    key: i => [...map.keys()][i],
    getItem: key => map.get(key) ?? null,
    removeItem: key => map.delete(key),
    setItem(key, value) {
      const used = [...map].reduce((sum, [other, kept]) => other === key ? sum : sum + kept.length, 0);
      if (used + value.length > room) throw new Error('Full');
      map.set(key, value);
    },
  };
}

test('way back', () => {
  for (const name of ['Dial', 'Arrow']) assert.ok(existsSync(web(`extras/wayback/${name}.webp`)), name);
  const near = (value, wanted, slack) => assert.ok(Math.abs(value - wanted) <= slack, `${value}, not ${wanted}`);
  const toronto = { latitude: 43.6426, longitude: -79.3871 }, montreal = { latitude: 45.5017, longitude: -73.5673 };
  // A degree of latitude is about 111 km, and one of longitude shrinks away from the equator.
  near(metersBetween({ latitude: 0, longitude: 0 }, { latitude: 1, longitude: 0 }), 111_195, 1);
  near(metersBetween({ latitude: 60, longitude: 0 }, { latitude: 60, longitude: 1 }), 55_597, 5);
  near(metersBetween(toronto, montreal), 504_000, 3000);
  assert.equal(metersBetween(toronto, toronto), 0);
  const middle = { latitude: 0, longitude: 179.9 };
  for (const [latitude, longitude, way] of [[1, 179.9, 0], [0, -179.9, 90], [-1, 179.9, 180], [0, 179, 270]]) near(bearing(middle, { latitude, longitude }), way, 0.001);
  // True north differs from a compass's north. These are from the World Magnetic Model for 2025.
  const day = new Date('2026-12-31T00:00:00Z');
  near(declination(43.65, -79.38, day), -10.13, 0.05);
  assert.ok(declination(49.28, -123.12, day) > 10 && declination(-33.87, 151.21, day) > 10);
  assert.deepEqual([0, 7.4, 99, 142, 994, 1000, 9949, 9951, 99_600, 1_234_567].map(farWords), ['0 m', '7 m', '99 m', '140 m', '995 m', '1.0 km', '9.9 km', '10 km', '100 km', '1,235 km']);
  assert.deepEqual([0, -11, 30, -30, 90, -90, 150, -150, 180].map(wayWords), ['Straight ahead', 'Straight ahead', 'Ahead, to the right', 'Ahead, to the left', 'To your right', 'To your left', 'Behind, to the right', 'Behind, to the left', 'Behind you']);
  assert.ok(isBack(8, 3) && !isBack(9, 3) && isBack(20, 20) && !isBack(26, 500));
  const now = new Date(2026, 11, 31, 18, 0);
  assert.match(savedWords(new Date(2026, 11, 31, 9, 5).getTime(), now), /^Saved 9:05/);
  assert.match(savedWords(new Date(2026, 11, 29, 9, 5).getTime(), now), /^Saved Tue.* 9:05/);
  assert.match(savedWords(new Date(2026, 10, 2).getTime(), now), /^Saved (Nov|2)/);
  assert.ok(isSpot({ ...toronto, at: 1 }));
  for (const bad of [null, {}, toronto, { ...toronto, at: '1' }, { latitude: 91, longitude: 0, at: 1 }, { latitude: 0, longitude: 181, at: 1 }]) assert.ok(!isSpot(bad));
});

test('tuner', () => {
  assert.ok(existsSync(web('extras/tuner/Meter.webp')));
  assert.deepEqual(noteFor(440), { name: 'A', octave: 4, cents: 0 });
  assert.deepEqual([82.41, 110, 146.83, 196, 246.94, 329.63, 261.63, 30.87].map(hertz => { const { name, octave } = noteFor(hertz); return name + octave; }), ['E2', 'A2', 'D3', 'G3', 'B3', 'E4', 'C4', 'B0']);
  assert.ok(Math.abs(noteFor(440 * 2 ** (20 / 1200)).cents - 20) < 1e-6 && Math.abs(noteFor(440 * 2 ** (-20 / 1200)).cents + 20) < 1e-6);
  assert.deepEqual([0.2, 1, -4.6, 12].map(centsWords), ['Spot on', '1 cent sharp', '5 cents flat', '12 cents sharp']);
  assert.ok(inTune(3) && inTune(-3) && !inTune(3.1));
  const rate = 48_000, tone = (hertz, parts, size = 0.1) => Float32Array.from({ length: 4096 }, (_, i) => size * parts.reduce((sum, part, n) => sum + part * Math.sin(2 * Math.PI * hertz * (n + 1) * i / rate), 0));
  const off = (hertz, parts, size) => Math.abs(1200 * Math.log2(pitchOf(tone(hertz, parts, size), rate) / hertz));
  // A low string on a phone's microphone is mostly overtones.
  for (const hertz of [41.2, 82.41, 110, 196, 329.63, 440, 659.26, 1318.5]) for (const parts of [[1], [1, 0.6, 0.4, 0.2], [0.1, 1, 0.7, 0.4]]) assert.ok(off(hertz, parts) < 1.5, `${hertz} with ${parts}: ${off(hertz, parts)} cents`);
  let seed = 7;
  const noise = Float32Array.from({ length: 4096 }, () => ((seed = seed * 16807 % 2147483647) / 2147483647 - 0.5) * 0.2);
  assert.equal(pitchOf(noise, rate), null);
  assert.equal(pitchOf(new Float32Array(4096), rate), null);
  assert.equal(pitchOf(tone(220, [1], 0.0005), rate), null);
  // One stray reading is passed over, three that agree are a new note, and a note fades a moment after the sound.
  const ear = new Ear();
  ear.hear(110, 0);
  assert.equal(ear.hear(220, 50), 110);
  assert.equal(ear.hear(110.2, 100) > 109, true);
  for (const at of [150, 200]) assert.ok(ear.hear(147, at) < 111);
  assert.equal(ear.hear(147, 250), 147);
  assert.equal(ear.hear(null, 1400), 147);
  assert.equal(ear.hear(null, 1500), null);
  const needle = new Needle();
  let steps = 0, furthest = resting;
  while (needle.step(10, 1 / 60) && steps < 600) { steps++; furthest = Math.max(furthest, needle.at); }
  assert.ok(needle.at === 10 && steps < 180 && furthest > 10 && furthest < 30);
  needle.step(500, 1);
  assert.ok(needle.at <= -resting);
});

test('loupe', () => {
  assert.ok(existsSync(web('extras/magnifier/Glass.webp')));
  const camera = (label, deviceId) => ({ kind: 'videoinput', label, deviceId });
  assert.equal(closeUp([camera('Front Camera', 'f'), camera('Back Camera', 'b'), camera('Back Dual Wide Camera', 'd'), camera('Back Triple Camera', 't')]), 't');
  assert.equal(closeUp([camera('Back Camera', 'b'), camera('Back Dual Wide Camera', 'd'), { kind: 'audioinput', label: 'Back Triple', deviceId: 'a' }]), 'd');
  assert.equal(closeUp([camera('Back Camera', 'b')]), null);
  assert.deepEqual([1, 3.04, 9.94, 9.96].map(zoomWords), ['1.0×', '3.0×', '9.9×', '10×']);
  // At 1× a tall picture can only move up and down.
  assert.deepEqual(reach(1, 1080, 1920).map(far => +far.toFixed(3)), [0, 0.389]);
  assert.deepEqual(reach(3, 1000, 1000), [1, 1]);
});

test('backup and restore', () => {
  const mine = {
    cards: ['notepad', 'stamps'], theme: 'Pine', notes: [{ text: 'Milk “2%”\n🥛', bold: true }, { text: '', bold: false }], 'notes.index': 1,
    stamps: [{ name: 'Hi', text: 'Hello' }, { name: '', text: '' }], 'games.sound': false, 'golf.best': 21, 'later.key': ['Later'],
  };
  const phone = shelf({ ...mine, 'timer.end': 5, 'weather.last': { place: 1 }, page: 3 });
  phone.setItem('unrelated', 'x');
  const read = readBackup(backupText(phone, new Date('2026-12-25T12:00:00Z')));
  // Readings and the running timer stay behind. Keys this version doesn't know are kept.
  assert.deepEqual(read.saved, mine);
  assert.equal(read.skipped, 0);
  assert.equal(read.date.toISOString(), '2026-12-25T12:00:00.000Z');
  assert.equal(contentsOf(read.saved), '1 note, 1 stamp and 2 cards');
  assert.equal(contentsOf({}), '0 notes and 0 stamps');
  const pages = [{ name: 'Home', cards: ['notepad', 'golf'] }, { name: 'Empty', cards: [] }, { name: '', cards: ['life', 'golf'] }];
  // A card on two pages counts once.
  assert.equal(contentsOf({ pages, cards: undefined }), '0 notes, 0 stamps and 3 cards');

  const other = shelf({ notes: [{ text: 'Old', bold: false }], 'qr.note': 'Gone', 'timer.end': 9 });
  assert.ok(replaceSaved(other, read.saved));
  assert.deepEqual(collect(other), mine);
  // An older backup's list of cards must not lose to the pages saved here.
  const named = shelf({ pages });
  assert.ok(replaceSaved(named, read.saved));
  assert.equal(named.getItem('modules.pages'), null);
  assert.equal(other.getItem('modules.timer.end'), '9');

  // A phone without room keeps what it had.
  const small = { notes: [{ text: 'Old', bold: false }], theme: 'Merlot' };
  const full = shelf(small, 80);
  assert.equal(replaceSaved(full, read.saved), false);
  assert.deepEqual(collect(full), small);
});

test('drawings in backups', () => {
  const art = {
    paint: 'data:image/png;base64,AAAA', 'spin.paper': 'data:image/jpeg;base64,AAAA', 'compass.course': 359, 'level.zero': [0.4, -1.2], 'magnifier.zoom': 4.5, pixels: Array(4).fill(Array(256).fill(null).with(3, 8)),
    zen: { marks: [{ wide: true, path: [[1, 2], [3.5, 4]] }, { ring: [5, 6, 7] }], stones: [{ x: -1, y: 2, r: 9, look: 0 }] },
    tip: { bill: 0, rate: 18, people: 3, round: false }, 'tank.fed': { day: '2026-12-26', count: 4 }, fortune: { day: '2026-12-26' },
    crossword: { day: '2026-12-26', letters: Array(25).fill('') }, cryptogram: { text: 'A', key: 'B', guesses: {} }, sudoku: { givens: '1', values: '1' }, memory: { deck: ['Sun'], found: [], turns: 2 }, sliding: { size: 3, tiles: [0], moves: 4, picture: 'Cabin' }, 'lava.wax': 'Lime', 'synth.octave': -2,
    whitepaper: 4, gita: 17, stackreader: { sample: '', name: 'Mine', card: 7 }, 'pepe.loved': ['RAREPEPE'], 'sahur.taps': 12, 'sahur.muted': true, 'selfie.mirror': false, typewriter: { marks: [[0, 0, 'A', 1]], row: 0, column: 1 }, 'typewriter.red': true, launch: [{ name: 'Maps', link: 'https://maps.apple.com/' }],
    bubbles: [0, 42], switches: { on: Array(7).fill(true), dial: 10 },
  };
  assert.deepEqual(readBackup(backupText(shelf(art))).saved, art);
  const damaged = readBackup(JSON.stringify({ kind: 'desktop-modules-web', version: 1, saved: {
    paint: 'https://example.com/a.png', 'spin.paper': 5, pixels: [[1]], zen: { marks: [{}], stones: [] }, tip: { bill: 5 }, 'tank.fed': {}, fortune: { day: 'x' },
    crossword: { day: '2026-12-26', letters: [] }, cryptogram: { text: 'A' }, sudoku: {}, memory: { deck: 5 }, sliding: { size: 3 },
    'lava.wax': 'toString', 'synth.octave': 9, 'eight.motion': 1, 'compass.course': 360, 'level.zero': [1, 100], 'magnifier.zoom': 11, theme: 'Pine',
    whitepaper: 1.5, gita: -1, stackreader: null, 'pepe.loved': [5], 'sahur.taps': -1, typewriter: { marks: [[0, 99, 'A', 1]], row: 0, column: 1 }, launch: [{ name: 'Bad', link: 'javascript:alert(1)' }],
    bubbles: ['x'], switches: { on: [true], dial: 1 },
  } }));
  assert.deepEqual(damaged.saved, { theme: 'Pine' });
  assert.equal(damaged.skipped, 27);
});

test('damaged and foreign backups', () => {
  const file = (saved, more) => JSON.stringify({ kind: 'desktop-modules-web', version: 1, saved, ...more });
  for (const text of ['', 'null', '[]', '{"version":1}', '{"modules":[]}', file([]), file({}), file({ notes: 'x' })]) assert.ok(readBackup(text).problem, text);
  assert.match(readBackup(file({ theme: 'Pine' }, { version: 2 })).problem, /newer/);
  // Bad values would stop a card from starting, so only they are left out.
  const damaged = readBackup(file({
    theme: 'constructor', pages: [{ name: 'x' }], notes: [{ text: 5 }], 'notes.index': 'x', clocks: ['Asia/Tokyo'], 'btc.span': 'toString',
    'radio.stations': [['Bad', 'http://example.com/a']], 'mixer.levels': [1, 2, 3, 4], 'qr.note': 'Kept', 'timer.end': 1,
  }));
  assert.deepEqual(damaged.saved, { 'qr.note': 'Kept' });
  assert.equal(damaged.skipped, 8);
  assert.equal(damaged.date, null);
});

test('photo crops', () => {
  // A square photo in a wide frame moves only up and down.
  const limit = cropLimit({ width: 100, height: 100 }, { width: 224, height: 140 });
  assert.deepEqual([limit.x, limit.y].map(Math.round), [0, 42]);
  assert.deepEqual(cropMove({ x: 0.5, y: 0 }, { x: 30, y: 21 }, { x: 0, y: 42 }), { x: 0.5, y: 0.5 });
  assert.deepEqual(cropMove({ x: 0, y: 0 }, { x: 0, y: -900 }, limit), { x: 0, y: -1 });
  assert.deepEqual(readPhotos([{ id: 'a', x: 7, y: 'x' }, { x: 1 }, null]), [{ id: 'a', x: 1, y: 0 }]);
  assert.deepEqual(readPhotos('x'), []);
});

test('paint chips', () => {
  assert.equal(colorText(0x2e86ab, 'HEX'), '#2E86AB');
  assert.equal(colorText(0x2e86ab, 'RGB'), 'rgb(46, 134, 171)');
  assert.equal(colorText(0x2e86ab, 'HSL'), 'hsl(198, 58%, 43%)');
  assert.equal(colorText(0x00000a, 'HEX'), '#00000A');
  assert.equal(colorText(0x808080, 'HSL'), 'hsl(0, 0%, 50%)');
  assert.equal(colorText(0xffffff, 'HSL'), 'hsl(0, 0%, 100%)');
  assert.deepEqual(keepChips([1, 2, 3], [3, 9]), [3, 9, 1, 2]);
  assert.equal(keepChips([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], [11]).length, 10);
  assert.deepEqual(readChips([5, 5, -1, 'x', 0x1000000]), [5]);
  assert.equal(readChips(null).length, 5);
  const area = (color, count) => Array.from({ length: count }, () => [color >> 16, color >> 8 & 255, color & 255, 255]).flat();
  // A small bright spot still counts beside large quiet areas.
  assert.deepEqual(mainColors([...area(0x204060, 500), ...area(0xe0d0c0, 300), ...area(0xff2010, 20)]).sort(), [0x204060, 0xe0d0c0, 0xff2010].sort());
});

test('photos in a backup', () => {
  const frame = [{ id: 'a', x: 0, y: 0.5 }, { id: 'b', x: 0, y: 0 }];
  const phone = shelf({ photos: frame, theme: 'Pine' });
  const read = readBackup(backupText(phone, new Date(), [{ id: 'a', data: '/9j/4AAQ' }, { id: 'c', data: '/9j/4AAQ' }]));
  // One has no picture, and one isn't in the frame.
  assert.deepEqual(read.saved.photos, [frame[0]]);
  assert.deepEqual(read.photos, [{ id: 'a', data: '/9j/4AAQ' }]);
  assert.equal(read.skipped, 1);
  assert.equal(contentsOf(read.saved), '0 notes, 0 stamps and 1 photo');
  const bad = readBackup(backupText(phone, new Date(), [{ id: 'a', data: '<svg>' }, { id: 'b', data: '/9j/4AA' }]));
  assert.deepEqual([bad.saved.photos, bad.photos, bad.skipped], [[], [], 2]);
  assert.deepEqual(readBackup(backupText(shelf({ theme: 'Pine' }))).photos, []);
});

const mac = name => new URL('../../macOS/' + name, import.meta.url);
const web = name => new URL('../' + name, import.meta.url);

test('files copied from the Mac app are current', () => {
  const same = (copy, original) => assert.ok(readFileSync(web(copy)).equals(readFileSync(mac(original))), `${copy} is old. Run macOS/WebExtras.py`);
  for (const name of Object.keys(samples)) same(`extras/stacks/${name}.stack`, `Resources/${name}.stack`);
  assert.equal(readdirSync(web('extras/stacks/')).length, Object.keys(samples).length);
  const scenes = readdirSync(mac('Resources/Scenes/')).filter(name => name.endsWith('.webp') && !name.startsWith('Spinner'));
  assert.deepEqual(readdirSync(web('extras/scenes/')).sort(), scenes.sort());
  for (const name of scenes) same(`extras/scenes/${name}`, `Resources/Scenes/${name}`);
  same('sound/knock.wav', 'Resources/Sahur.wav');
  same('extras/night/SahurNight.wav', 'Resources/SahurNight.wav');
  assert.deepEqual(paper, JSON.parse(readFileSync(mac('Resources/WhitePaper/paper.json'), 'utf8')));
  assert.equal(readdirSync(web('extras/paper/')).length, paper.ends.length);
  const catalog = JSON.parse(readFileSync(mac('Resources/RarePepe/catalog.json'), 'utf8'));
  assert.deepEqual(pepes.map(({ name, series, number, artist }) => [name, series, number, artist ?? null]), catalog.map(({ name, series, number, artist }) => [name, series, number, artist ?? null]));
  pepes.forEach(({ name, art }, i) => {
    if (pepeData.bundled.includes(name)) assert.ok(existsSync(web(art)), art); else assert.equal(art, catalog[i].artworkURL);
  });
  assert.equal(readdirSync(web('extras/pepe/')).length, readdirSync(mac('Resources/RarePepe/')).length - 1);
  assert.deepEqual(chapters, JSON.parse(readFileSync(mac('Resources/Gita/gita.json'), 'utf8')).chapters);
  const pictures = readdirSync(mac('Resources/Gita/')).filter(name => name.endsWith('.jpg')).map(name => name.replace('.jpg', '.webp'));
  assert.deepEqual(readdirSync(web('extras/gita/')).sort(), pictures.sort());
  const art = JSON.parse(readFileSync(mac('Resources/Art/art.json'), 'utf8')).artists;
  assert.deepEqual(artists, art.map(({ id, name, short, works }) => ({ id, name, short, works: works.map(({ file, title, year, down }) => down ? [file, title, year, down] : [file, title, year]) })));
  const paintings = art.flatMap(({ id, works }) => [id, ...works.map(({ file }) => file)]).map(name => fileOf(name).split('/').pop());
  assert.deepEqual(readdirSync(web('extras/art/')).sort(), paintings.sort());
  const swift = readFileSync(mac('Sources/SahurCard.swift'), 'utf8');
  assert.deepEqual(videos, swift.match(/"\d{19}"/g).map(id => id.slice(1, -1)));
});

test('whitepaper', () => {
  assert.equal(readable, 13);
  assert.equal(titleOf(0), 'Abstract');
  assert.equal(titleOf(4), '4. Proof-of-Work');
  assert.equal(titleOf(13), 'References');
  const tops = [0, 100, 300, 380];
  assert.equal(sectionAt(0, tops, 350, 0), 0);
  assert.equal(sectionAt(90, tops, 350, 0), 1);
  // The last section can't reach the top, so the one chosen stays.
  assert.equal(sectionAt(350, tops, 350, 3), 3);
  assert.equal(sectionAt(200, tops, 350, 3), 1);
});

test('gita chapters', () => {
  assert.equal(chapters.length, 18);
  for (const { title, question, answer, telling } of chapters) assert.ok(title && question && answer && telling.length > answer.length, title);
  chapters.forEach((_, i) => assert.ok(existsSync(web(`extras/gita/wide${i + 1}.webp`)) && existsSync(web(`extras/gita/tall${i + 1}.webp`))));
  assert.equal(turned(17, 1), 0);
  assert.equal(turned(0, -1), 17);
  assert.equal(turned(4, 1), 5);
});

test('rare pepe of the day', () => {
  const start = new Date(2026, 11, 13, 12), day = i => new Date(2026, 11, 13 + i, Math.abs(i) % 24);
  const round = Array.from({ length: pepes.length }, (_, i) => daily(day(i)).name);
  assert.equal(new Set(round).size, pepes.length);
  for (let i = -3 * pepes.length; i < 3 * pepes.length; i++) assert.notEqual(daily(day(i)), daily(day(i + 1)));
  assert.equal(daily(start), daily(new Date(2026, 11, 13, 0, 1)));
  assert.equal(daily(start), daily(new Date(2026, 11, 13, 23, 59)));
});

test('sahur videos', () => {
  assert.equal(new Set(videos).size, 25);
  for (const id of videos) for (const chance of [0, 0.5, 0.999]) assert.ok(videos.includes(another(id, () => chance)) && another(id, () => chance) !== id);
  assert.ok(videos.includes(another('')));
  assert.equal(beside(videos[0], -1), videos[24]);
  assert.equal(beside(videos[24], 1), videos[0]);
});

test('quick launch addresses', () => {
  assert.equal(address('example.com'), 'https://example.com/');
  assert.equal(address(' http://example.com/a?b=1 '), 'http://example.com/a?b=1');
  assert.equal(address('example.com:8080/x'), 'https://example.com:8080/x');
  assert.equal(address('localhost:3000'), 'https://localhost:3000/');
  assert.equal(address('spotify:'), 'spotify:');
  assert.equal(address('shortcuts://run-shortcut?name=Home'), 'shortcuts://run-shortcut?name=Home');
  assert.equal(address('mailto:me@example.com'), 'mailto:me@example.com');
  for (const bad of ['', 'maps', 'two words', 'https://', 'javascript:alert(1)', ' JavaScript:alert(1)', 'java\nscript:alert(1)', 'data:text/html,x', 'blob:https://example.com/a', 'file:///etc', 'about:blank']) assert.equal(address(bad), null, bad);
  assert.equal(nameFor('https://www.example.com/a'), 'example.com');
  assert.equal(nameFor('spotify:'), 'spotify');
  const good = { name: 'Maps', link: 'https://maps.apple.com/' };
  assert.deepEqual(readLinks([good, { name: 'x', link: 'javascript:alert(1)' }, null, { name: 5 }]), [good]);
  assert.deepEqual(readLinks('x'), []);
});

test('internet readings', () => {
  assert.deepEqual(speedText(512), ['512', 'B/s']);
  assert.deepEqual(speedText(6000), [(6).toLocaleString(undefined, { minimumFractionDigits: 1 }), 'KB/s']);
  assert.deepEqual(speedText(999_600), [(1).toLocaleString(undefined, { minimumFractionDigits: 1 }), 'MB/s']);
  assert.equal(typical([]), null);
  assert.equal(typical([null, 20, 900, 25]), 25);
});

test('stack pictures unpack', () => {
  const rows = (bytes, count) => { const flat = [...unpack(Uint8Array.from(bytes), 4, count)]; return Array.from({ length: count }, (_, i) => flat.slice(i * 4, i * 4 + 4)); };
  const full = [255, 255, 255, 255], none = [0, 0, 0, 0];
  assert.deepEqual(rows([0x80, 1, 2, 3, 4, 0x82, 0x81, 0x87], 4), [[1, 2, 3, 4], full, none, [1, 2, 3, 4]]);
  assert.deepEqual(rows([0x84, 0x83, 7, 0x85, 0x86], 4), [[170, 170, 170, 170], [7, 7, 7, 7], [7, 7, 7, 7], [7, 7, 7, 7]]);
  assert.deepEqual(rows([0x21, 9, 8, 0x10, 5], 1), [[0, 9, 8, 5]]);
  assert.deepEqual(rows([0x10, 6, 0xe1, 0x82], 2), [[6, 0, 0, 0], full]);
  assert.deepEqual(rows([0xa3, 0x82, 0x81], 4), [full, full, full, none]);
  assert.deepEqual(rows([0x8f, 0x13, 0xff, 0x10, 0x80], 1), [[0, 0, 0, 255]]);
  assert.deepEqual(rows([0x8f, 0x10, 0x81, 0x03], 1), [[129, 129, 129, 129]]);
  assert.deepEqual(rows([0x82, 0x8a, 0x10, 0x0f, 0x03], 2), [full, [240, 255, 255, 255]]);
  assert.deepEqual([...unpack(Uint8Array.of(0xc1, 1, 2, 3, 4, 5, 6, 7, 8), 8, 1)], [1, 2, 3, 4, 5, 6, 7, 8]);
  assert.deepEqual(rows([0x80, 1], 2), [none, none]);
});

test('stack scripts', () => {
  const action = line => readAction(`on mouseUp\n  ${line}\nend mouseUp`);
  for (const [line, ...wanted] of [
    ['go to next card', 'offset', 1], ['go prev', 'offset', -1], ['GO TO LAST CARD', 'last'], ['go to card "Grey Heron" -- the bird', 'named', 'Grey Heron'],
    ['go card id 4021', 'id', 4021], ['go to first card', 'position', 0], ['go to card 7', 'position', 6], ['go back', 'back'],
    ['go next card with visual effect dissolve', 'offset', 1], ['go to stack "Addresses"', 'otherStack'], ['go home', 'otherStack'], ['go "Addresses"', 'otherStack'],
    ['go to card theNumber', 'unsupported'], ['put 3 into it', 'unsupported'], ['visual effect wipe left\n  go to next card', 'offset', 1], ['beep', 'none'],
    // A script that does more than move is left alone, wherever the extra step comes.
    ['go to next card\n  add 1 to field "Count"', 'unsupported'], ['if the shiftKey is down then beep\n  go to next card', 'unsupported'],
  ]) assert.deepEqual(action(line), wanted, line);
  assert.deepEqual(readAction(''), ['none']);
  assert.deepEqual(readAction('on mouseEnter\n  go next\nend mouseEnter'), ['none']);
});

const stackData = name => new Uint8Array(readFileSync(web(`extras/stacks/${name}.stack`)));

test('reading a stack', () => {
  const data = stackData('PondNotes'), stack = new StackFile(data), failure = bytes => { try { new StackFile(bytes); return null; } catch (error) { return error.reason; } };
  assert.equal(failure(new Uint8Array()), 'notAStack');
  assert.equal(failure(new TextEncoder().encode('A plain note')), 'notAStack');
  assert.deepEqual([stack.width, stack.height, stack.cards.map(card => card.name)], [512, 342, ['Cover', 'Contents', 'Newt', 'Heron', 'Skater']]);
  assert.deepEqual([...stack.fonts].sort(), [[2, 'New York'], [3, 'Geneva']]);
  assert.equal(stack.backgrounds.size, 3);
  assert.ok(!stack.hidesScripts && stack.script);
  assert.match(stack.searchable(stack.cards[2]), /Hides under the\nflat stone/);
  const { pixels } = stack.picture(stack.cards[2].picture);
  assert.deepEqual([pixels.length, pixels[0], pixels[72 * 512 + 24], pixels.includes(1)], [512 * 342, 0, 2, true]);

  // Old, locked and cut-off files are refused or read as far as they go.
  const edited = (at, bytes) => { const copy = data.slice(); copy.set(bytes, at); return copy; };
  assert.equal(failure(edited(16, [0, 0, 0, 8])), 'tooOld');
  assert.equal(failure(edited(76, [0x30, 0])), 'locked');
  assert.ok(new StackFile(edited(76, [0x14, 0])).hidesScripts);
  assert.equal(failure(data.slice(0, 2800)), 'damaged');
  assert.equal(new StackFile(data.slice(0, 3500)).cards.length, 2);
  const random = steady(5), below = top => Math.floor(random() * top);
  for (let i = 0; i < 150; i++) {
    const broken = data.slice();
    for (let j = 0; j < 12; j++) broken[2048 + below(4400 - 2048)] = below(256);
    broken[4400 + below(data.length - 4400)] = below(256);
    let read;
    try { read = new StackFile(broken); } catch (error) { assert.ok(error.reason, error.stack); continue; }
    for (const card of read.cards) { read.searchable(card); read.picture(card.picture); buttonsOn(read, card); }
  }

  // A MacBinary copy keeps the icons that a plain copy loses.
  const big = (value, width) => Array.from({ length: width }, (_, i) => value / 2 ** ((width - 1 - i) * 8) & 0xff), image = Array(128).fill(0x81);
  const fork = [...big(256, 4), ...big(388, 4), ...big(132, 4), ...big(50, 4), ...Array(240).fill(0), ...big(128, 4), ...image, ...Array(24).fill(0), ...big(28, 2), ...big(50, 2),
    ...big(0, 2), ...new TextEncoder().encode('ICON'), ...big(0, 2), ...big(10, 2), ...big(1007, 2), ...big(0xffff, 2), ...big(0, 4), ...big(0, 4)];
  const head = Array(128).fill(0);
  head.splice(83, 8, ...big(data.length, 4), ...big(fork.length, 4));
  const binary = new StackFile(Uint8Array.from([...head, ...data, ...Array((128 - data.length % 128) % 128).fill(0), ...fork]));
  assert.equal(binary.cards.length, 5);
  assert.deepEqual([...binary.icon(1007)], image);
  assert.equal(binary.icon(1), undefined);
  assert.equal(stack.icon(1007), undefined);
});

test('turning a stack’s pages', () => {
  const reader = new StackReader(), press = name => { const spot = buttonsOn(reader.stack, reader.card).find(button => button.name === name); assert.ok(spot, name); reader.follow(spot.action); };
  reader.show(new StackFile(stackData('PondNotes')));
  assert.deepEqual([reader.count, reader.index], [5, 0]);
  press('Open');
  assert.deepEqual([reader.index, buttonsOn(reader.stack, reader.card).map(button => button.name)], [1, ['Smooth newt', 'Grey heron', 'Pond skater']]);
  press('Grey heron');
  assert.equal(reader.index, 3);
  assert.match(reader.scripts, /go to card "Contents"/);
  reader.follow(['back']);
  assert.equal(reader.index, 1);
  press('Pond skater');
  press('Splash');
  assert.deepEqual([reader.index, reader.note], [4, 'This button’s script can’t run here.']);
  press('Contents');
  assert.deepEqual([reader.index, reader.note], [1, '']);
  reader.find('FLAT stone');
  assert.equal(reader.index, 2);
  reader.find('flat stone');
  assert.match(reader.note, /^Only this card/);
  reader.find('otter');
  assert.match(reader.note, /^No card/);
  reader.step(-3);
  assert.equal(reader.index, 4);
  reader.step(1);
  assert.equal(reader.index, 0);
  reader.show(reader.stack, 4004);
  assert.equal(reader.index, 3);

  // Every page of every sample can be reached by its buttons alone.
  for (const [name, count] of [['PondNotes', 5], ['BlockByBlock', 7], ['LowTide', 11], ['WinterSky', 6]]) {
    const stack = new StackFile(stackData(name)), found = new Set([0]), waiting = [0];
    reader.show(stack);
    assert.equal(reader.count, count);
    while (waiting.length) {
      const index = waiting.pop();
      for (const spot of buttonsOn(stack, stack.cards[index])) {
        reader.go(index);
        reader.follow(spot.action);
        // Splash asks for an add-on on purpose.
        assert.ok(!reader.note || spot.name === 'Splash', `${spot.name} in ${name}`);
        if (!found.has(reader.index)) { found.add(reader.index); waiting.push(reader.index); }
      }
    }
    assert.equal(found.size, count, name);
  }
});

test('wrapping a stack’s text', () => {
  const measure = text => text.length;
  assert.deepEqual(wrapped('one two three', 7, measure), ['one two', 'three']);
  assert.deepEqual(wrapped('one\n\ntwo', 9, measure), ['one', '', 'two']);
  assert.deepEqual(wrapped('abcdefgh ij', 3, measure), ['abc', 'def', 'gh', 'ij']);
  assert.deepEqual(wrapped('ab', 0, measure), ['a', 'b']);
});

test('downloading everything for offline use', async () => {
  assert.equal(readFileSync(web('js/offlinefiles.js'), 'utf8'), listed(), 'Run node web/release.mjs');
  assert.equal(missingFrom(new Set()).length, laterFiles.length);
  assert.equal(missingFrom(new Set(laterFiles.map(([path]) => path))).length, 0);
  assert.equal(sizeOf([['a', 2], ['b', 3]]), 5);
  const list = Array.from({ length: 20 }, (_, i) => ['f' + i, 1]), asked = [];
  let have = 0;
  await download(list, { get: async path => { asked.push(path); if (path === 'f3') throw new Error(); }, going: () => true, tell: size => { have += size; } });
  assert.deepEqual([asked.length, have], [20, 19]);
  // Without a connection it soon gives up, and closing the sheet stops it.
  let tries = 0;
  await download(list, { get: async () => { tries += 1; throw new Error(); }, going: () => true, tell() {} });
  assert.ok(tries < 10);
  await download(list, { get: async () => assert.fail(), going: () => false, tell() {} });
});

test('search in the plus sheet', () => {
  const names = Object.fromEntries(Object.values(categories).flat().map(id => [id, id]));
  Object.assign(names, { musicbox: 'Music Box', beatbox: 'Beat Box', cat: 'Schrödinger’s Cat', cradle: 'Newton’s Cradle', mempool: 'mempool.space', btc: 'BTC Price', mate: 'Mate in One', timer: 'Kitchen Timer' });
  const found = typed => search(typed, names).cards.map(({ id }) => id);
  assert.deepEqual(found('  '), []);
  assert.equal(found('music')[0], 'musicbox', 'A name comes before a category');
  for (const id of categories.Music) assert.ok(found('MUSIC').includes(id), id);
  assert.equal(found('box').slice(0, 2).sort().join(), 'beatbox,musicbox');
  assert.deepEqual(found('schrodingers'), ['cat'], 'Accents and apostrophes don’t matter');
  assert.deepEqual(found('newton\'s'), ['cradle']);
  assert.deepEqual(found('chess'), ['mate']);
  assert.ok(found('bitcoin').includes('btc'));
  assert.deepEqual(found('zzz'), []);
  assert.equal(search('trav', names).workspaces[0].name, 'Travel');
});

test('sw.js lists the current files', () => {
  assert.equal(readFileSync(new URL('../sw.js', import.meta.url), 'utf8'), stamped(), 'Run node web/release.mjs');
});

/** Runs a toy at 60 steps a second until it rests, for at most so many seconds. Returns how long it took. */
const settle = (move, most) => { let time = 0; while (move(1 / 60) && time < most) time += 1 / 60; return time; };

test('bubble wrap', () => {
  const sheet = new Sheet();
  assert.equal(sheet.left, 43);
  const row = places.filter(place => place.y === 84);
  assert.equal(sheet.press([row[0].x, 84], [row[0].x, 84]), 1);
  assert.equal(sheet.press([row[0].x, 84], [row.at(-1).x, 84]), 8, 'A quick drag pops the whole row');
  assert.deepEqual(new Sheet(sheet.popped).popped, sheet.popped);
  for (const { x, y } of places) sheet.press([x, y], [x, y]);
  assert.equal(sheet.left, 0);
  assert.equal(sheet.press([44, 84], [44, 84]), 0);
  const time = settle(step => sheet.step(step), 5);
  assert.ok(time > 1 && time < 1.5 && sheet.left === 43 && sheet.slide === 1);
  assert.equal(new Sheet(places.map((_, i) => i)).left, 43, 'A finished sheet comes back whole');
});

test('newton’s cradle', () => {
  for (const pulled of [1, 2, 3]) {
    const swing = new Swing();
    for (let i = 0; i < pulled; i++) swing.angles[i] = -0.6;
    const out = [0, 0, 0, 0, 0];
    let knock = 0;
    for (let i = 0; i < 40; i++) { knock = Math.max(knock, swing.step(1 / 60).knock); swing.angles.forEach((angle, k) => { out[k] = Math.max(out[k], angle); }); }
    // As many balls swing out as came in.
    assert.equal(out.filter(angle => angle > 0.4).length, pulled);
    assert.ok(knock > 3);
  }
  const swing = new Swing();
  assert.ok(!swing.grab([10, 60]) && swing.grab([224 + 89.6, 188]));
  assert.equal(swing.held, 4);
  swing.pull([440, 100]);
  for (let i = 0; i < 30; i++) swing.step(1 / 60);
  assert.ok(Math.abs(swing.angles[4] - 0.95) < 0.02);
  swing.letGo();
  assert.ok(settle(step => swing.step(step).moving, 300) < 180);
  for (let i = 1; i < 5; i++) assert.ok(swing.angles[i] - swing.angles[i - 1] > -0.02);
});

test('switch panel', () => {
  assert.deepEqual(readPanel({ on: Array(7).fill(true), dial: 10 }), { on: Array(7).fill(true), dial: 10 });
  for (const bad of [null, {}, { on: [true], dial: 11 }]) assert.deepEqual(readPanel(bad), { on: [true, false, false, false, true, false, false], dial: 3 });
});

test('pin art', () => {
  const bed = new Bed('Flat'), out = () => bed.pins.filter(pin => pin.out > 0.3).length;
  assert.equal(out(), 0);
  assert.ok(bed.push([100, 100], [200, 100]) > 40);
  assert.equal(bed.push([100, 100], [200, 100]), 0, 'Pins stay where they were pushed');
  assert.ok(settle(step => bed.step(step), 3) < 1 && out() > 40);
  bed.press('Heart');
  settle(step => bed.step(step), 3);
  const lifted = (x, y) => bed.pins.reduce((best, pin) => Math.hypot(pin.x - x, pin.y - y) < Math.hypot(best.x - x, best.y - y) ? pin : best).out;
  assert.ok(lifted(181, 180) > 0.5 && lifted(40, 90) === 0 && lifted(181, 105) < 0.3);
});

test('worry beads', () => {
  const [cord] = makeCords(), gap = () => Math.min(...cord.beads.slice(1).map((bead, i) => bead.x - cord.beads[i].x));
  cord.beads[2].speed = 700;
  let knock = 0;
  const time = settle(step => { const now = cord.step(step); knock = Math.max(knock, now.knock); return now.moving; }, 10);
  assert.ok(knock > 200 && time < 5 && gap() > 47.4);
  // One bead pushes all the others to the end.
  cord.grab(0);
  cord.goal = 900;
  for (let i = 0; i < 90; i++) cord.step(1 / 60);
  assert.ok(Math.abs(cord.beads[5].x - 399) < 1 && Math.abs(cord.beads[0].x - 161.5) < 1 && gap() > 47);
});

test('magnetic sand', () => {
  const filings = new Filings(), { magnet } = filings;
  const near = () => filings.x.filter((x, i) => Math.min(Math.hypot(x - magnet.x + 70, filings.y[i] - magnet.y), Math.hypot(x - magnet.x - 70, filings.y[i] - magnet.y)) < 60).length;
  const before = near();
  filings.rest();
  assert.ok(near() > before * 1.4);
  const inside = () => filings.x.filter((x, i) => Math.abs(x - magnet.x) < 77 && Math.abs(filings.y[i] - magnet.y) < 19).length;
  assert.equal(inside(), 0);
  assert.ok(filings.x.every(x => x >= 3 && x <= 445) && filings.y.every(y => y >= 58 && y <= 277));
  assert.ok(filings.covers([196, 172]) && !filings.covers([196, 230]));
  filings.put([999, 999]);
  assert.deepEqual([magnet.x, magnet.y], [364, 254]);
  filings.turn();
  assert.deepEqual([magnet.x, magnet.y, magnet.upright], [364, 196, true]);
});

test('slime', () => {
  const blob = new Slime(), wide = () => Math.max(...blob.points.map(point => point.x)) - Math.min(...blob.points.map(point => point.x));
  const usual = wide();
  assert.ok(!blob.grab([20, 60]) && blob.grab([340, 168]));
  blob.pull([420, 168]);
  for (let i = 0; i < 60; i++) blob.step(1 / 60);
  assert.ok(wide() > usual + 25);
  blob.letGo();
  const time = settle(step => blob.step(step), 30);
  assert.ok(time > 0.5 && time < 12 && Math.abs(wide() - usual) < 1.5 && blob.dents.length === 0, `${time}`);
});

test('ASMR tray', () => {
  assert.deepEqual([[80, 110], [224, 110], [368, 218], [20, 58], [224, 30], [446, 110]].map(cellAt), [0, 1, 5, 0, -1, -1]);
  for (let cell = 0; cell < 6; cell++) { const [x, y] = trayCorner(cell); assert.deepEqual([cellAt([x, y]), cellAt([x + 135, y + 99])], [cell, cell]); }
  assert.deepEqual([smooths(-9, 2), smooths(9, -2), smooths(1, -9), smooths(1, 9)], [true, false, true, false]);
  assert.deepEqual([ridges(20, 22), ridges(20, 60), ridges(60, 20)], [0, 5, 5]);
  // Hands-free stays inside one compartment at a time, lifts in between and gets to all six.
  const wanderer = new Wanderer(steady(5)), seen = new Set();
  let before = -1, lifted = true;
  for (let i = 0; i < 60 * 240; i++) {
    const at = wanderer.step(1 / 60);
    if (at) {
      assert.equal(cellAt(at), wanderer.cell);
      if (wanderer.cell !== before) assert.ok(lifted);
      seen.add(wanderer.cell); before = wanderer.cell;
    }
    lifted = !at;
  }
  assert.equal(seen.size, 6);
  assert.deepEqual([asmrLoudness(session), asmrLoudness(60), asmrLoudness(0), asmrLoudness(-1)], [1, 1, 0, 0]);
  assert.ok(asmrLoudness(30) > 0.3 && asmrLoudness(30) < 0.4);
  for (const name of ['Smooth', 'Stroked']) assert.ok(existsSync(web(`extras/asmr/${name}.webp`)), name);
});

test('ASMR sounds', () => {
  for (const name of textures) {
    const loop = strokeSamples(name), most = loop.reduce((best, value) => Math.max(best, Math.abs(value)), 0), steps = loop.map((value, i) => Math.abs(value - loop.at(i - 1)));
    assert.ok(most > 0.05 && most <= 0.7501 && loop.length === 51_200, name);
    // The end runs into the start without a click.
    assert.ok(steps[0] <= steps.slice(1).reduce((best, value) => Math.max(best, value), 0), name);
    for (let i = 0; i < tapVersions; i++) {
      const tap = tapSamples(name, i), loudest = tap.reduce((best, value) => Math.max(best, Math.abs(value)), 0);
      assert.ok(loudest > 0.15 && loudest < 0.45 && Math.abs(tap.at(-1)) < 0.001, `${name} ${i}`);
    }
  }
});

test('fidget sounds', () => {
  for (const [name, [peak, versions]] of Object.entries(fidgetSounds)) for (let i = 0; i < versions; i++) {
    const samples = soundSamples(name, i), most = Math.max(...samples.map(Math.abs));
    assert.ok(Math.abs(most - peak) < 0.001 && samples.length < 22_050 && Math.abs(samples.at(-1)) < 0.02, name);
  }
});

/** Chance that comes out the same each time. */
const seeded = seed => () => { seed = Math.imul(seed, 1664525) + 1013904223 >>> 0; return seed / 4294967296; };

test('nixie clock', () => {
  const noon = new Date(2027, 0, 9, 0, 5, 7);
  assert.deepEqual([tubes(noon, false, false), tubes(noon, false, true), tubes(noon, true, false)], ['120507', '000507', '010927']);
  assert.equal(tubes(new Date(2027, 0, 9, 13, 5, 7), false, false), '010507');
  assert.equal(wires.length, 10);
});

test('card file', () => {
  const cards = sorted([['The Mill', '5', ''], ['', ' ', ''], ['Dr. Abel', '1', ''], ['Éclair', '3', ''], ['zoo', '4', ''], ['3 Pines', '2', ''], 'x']);
  assert.deepEqual(cards.map(([name]) => name), ['3 Pines', 'Dr. Abel', 'The Mill', 'zoo', 'Éclair']);
  assert.deepEqual(cards.map(([name]) => tabOf(name)), ['#', 'A', 'M', 'Z', 'E']);
  const many = sorted([...'ABBCDEFG'].map(letter => [letter, '', '']));
  assert.deepEqual(tabsNear(many, 0).map(tab => tab.letter).join(''), 'ABCDE');
  assert.deepEqual(tabsNear(many, 7).map(tab => [tab.letter, tab.at, tab.on]).at(-1), ['G', 7, true]);
  assert.equal(tabsNear(many, 4).find(tab => tab.on).letter, 'D');
  assert.deepEqual([tabsNear([], 0), sorted(null)], [[], []]);
});

test('beeper', () => {
  assert.deepEqual([nudgeState(0, 5), nudgeState(300_000, 0), nudgeState(5, 5)], [['idle', 0], ['waiting', 300], ['ringing', 0]]);
  assert.deepEqual([countdown(300), countdown(3600), countdown(9)], ['5:00', '60:00', '0:09']);
});

test('label maker', () => {
  assert.equal(punched('Do not touch~ é😀'), 'DO NOT TOUCH É');
  assert.equal(punched('abcdefghijklmnopqrstuvwxyz').length, 16);
  assert.ok([...'ABCXYZ'].every((letter, i) => Math.abs(wobble(letter, i)) <= 2));
});

test('ticker tape', () => {
  assert.deepEqual(strips.Prices({ points: [[0, 100], [1, 120], [2, 110]] }), [['Bitcoin', 'C$110'], ['24 hours', '+10.00%'], ['High', 'C$120'], ['Low', 'C$100']]);
  assert.deepEqual(strips.Blocks({ height: 900_000, timestamp: 1000, fees: [1, 2, 3] }, 1_300_000), [['Block', '#900000'], ['Mined', '5m ago'], ['Low fee', '1 sat/vB'], ['High fee', '3 sat/vB']]);
  const weather = { current: { temperature_2m: 18, weather_code: 0 }, daily: { time: ['2026-12-28', '2026-12-29'], temperature_2m_max: [19, 3.6], weather_code: [0, 71] } };
  assert.deepEqual(strips.Weather(weather, 'Lisbon').map(row => row[1]), ['18° Clear', '4° Snow']);
  for (const kind of Object.keys(strips)) assert.deepEqual(strips[kind](null), []);
});

test('telegraph', () => {
  assert.equal(new Set(Object.values(morse)).size, Object.keys(morse).length);
  const wire = new Wire(), send = text => { wire.clear(); for (const [on, length] of keyed(text)) { if (on) wire.press(length); else { if (length > unit) wire.rest(480); if (length > unit * 3) wire.rest(1380); } } return wire.words; };
  assert.equal(send('Tea is ready!'), 'TEA IS READY ');
  assert.deepEqual(keyed('et'), [[true, 75], [false, 225], [true, 225], [false, 525]]);
  assert.deepEqual(keyed(' ~ '), []);
  wire.clear();
  for (let i = 0; i < 7; i++) wire.press(50);
  assert.deepEqual([wire.rest(100), wire.rest(480), wire.words, wire.rest(480), wire.rest(1380), wire.words], [false, true, '?', false, true, '? ']);
});

test('two-knob sketch', () => {
  const line = new Line();
  line.turn(0, 100); line.turn(0, 100);
  assert.deepEqual(line.points, [[220, 188], [330, 188]]);
  line.turn(0, -20); line.turn(1, 100);
  assert.deepEqual(line.points.slice(2), [[319, 188], [319, 133]]);
  line.turn(1, 9999);
  assert.deepEqual(line.end, [319, 8]);
  assert.equal(line.turn(1, 5), false);
  line.shake();
  assert.deepEqual(line.points, [[319, 8]]);
  assert.ok(Line.read(skyline) && !Line.read([[0, 0]]) && !Line.read([]) && !Line.read([['a', 9]]));
});

test('leaky roof', () => {
  const idle = new LeakyRoof();
  let steps = 0;
  while (!idle.over && steps < 500) { idle.step(() => 0); idle.bucket = 3; steps++; }
  assert.ok(idle.over && idle.missed === 3 && idle.step() === null);
  // A careful player can always reach the lowest drip.
  const random = seeded(4), game = new LeakyRoof();
  for (let i = 0; i < 3000; i++) {
    const next = game.drops.reduce((low, drop) => !low || drop[1] > low[1] ? drop : low, null);
    if (next) game.move(Math.sign(next[0] - game.bucket));
    game.step(random);
  }
  assert.deepEqual([game.missed, game.pace], [0, 0.24]);
  assert.ok(game.score > 1000);
  assert.equal(segments(8, 0).match(/M/g).length, 7);
});

test('bagatelle', () => {
  const random = seeded(9), table = new Table();
  const roll = pull => { assert.ok(table.launch(pull)); for (let i = 0; i < 20_000; i++) { const now = table.step(random); if (now === 'back' || Number.isFinite(now)) return now; } return 'lost'; };
  assert.equal(roll(0), 'back', 'A weak pull comes back');
  assert.equal(table.left, 5);
  const landed = { 20: 0, 50: 0, 100: 0 };
  for (let round = 0; round < 40; round++) {
    table.fresh();
    let total = 0;
    while (table.left) { const now = roll(0.3 + random() * 0.7); if (now === 'back') continue; assert.ok(Number.isFinite(now), String(now)); landed[now]++; total += now; }
    assert.ok(table.score === total && table.rested.every(([x, y]) => x > 0 && x < 262 && y > 100) && !table.launch(1));
  }
  assert.ok(Object.values(landed).every(count => count > 8), JSON.stringify(landed));
});

test('night ferry', () => {
  assert.deepEqual(ferryStory, JSON.parse(readFileSync(new URL('../../macOS/Resources/NightFerry.json', import.meta.url))));
  const trip = new Voyage();
  for (const command of shortest) { assert.ok(!trip.home); trip.enter(command); }
  assert.ok(trip.home && trip.moves === 26 && trip.text.includes('HOME IN 26 MOVES'));
  trip.enter('');
  assert.deepEqual([trip.home, trip.moves, trip.at], [false, 0, 'saloon']);
  const lines = text => { let used = 0, count = 1; for (const word of text.split(' ')) { if (used && used + 1 + word.length > 31) { count++; used = word.length; } else used += (used ? 1 : 0) + word.length; } return count; };
  const commands = ferryStory.rules.flatMap(rule => rule.do.split(' ').reduce((made, word) => made.flatMap(start => word.split('|').map(choice => `${start} ${choice}`)), ['']));
  commands.push('north', 'south', 'east', 'west', 'up', 'down', 'look', 'bag', 'help', 'xyzzy');
  const random = seeded(2), said = new Set();
  for (let game = 0; game < 400; game++) {
    const walk = new Voyage();
    for (const command of shortest.slice(0, Math.floor(random() * 26))) walk.enter(command);
    for (let i = 0; i < 120 && !walk.home; i++) {
      walk.enter(commands[Math.floor(random() * commands.length)]);
      said.add(walk.text);
      assert.ok(lines(walk.text) <= 4 + !walk.moves, walk.text);
      assert.deepEqual(Voyage.read(walk.saved).saved, walk.saved);
    }
  }
  for (const { say } of ferryStory.rules) assert.ok([...said].some(text => text.startsWith(say)), say);
  assert.ok(understood('Feed the GULL!').join(' ') === 'give gull' && !Voyage.read({ at: 'moon', has: [], moves: 0, home: false, text: '' }) && !Voyage.read({ at: 'toString', has: [], moves: 0, home: false, text: '' }));
});

test('block escape', () => {
  /** The fewest slides, by trying everything. Blocks of one shape can stand in for each other. */
  const fewest = level => {
    const start = new Escape(level), blocks = start.names.map(name => { const { x, y, width, height } = start.box(name); return { at: y * 5 + x, width, height, big: name === 'H', kind: name === 'H' ? 9 : width * 3 + height }; });
    const covers = (block, at) => { const spots = []; for (let i = 0; i < block.width * block.height; i++) spots.push(at + Math.floor(i / block.width) * 5 + i % block.width); return spots; };
    const plan = places => { const cells = Array(20).fill(0); places.forEach((at, i) => { for (const spot of covers(blocks[i], at)) cells[spot] = blocks[i].kind * 16 + (spot === at); }); return String.fromCharCode(...cells); };
    const big = blocks.findIndex(block => block.big), first = blocks.map(block => block.at), seen = new Set([plan(first)]);
    let edge = [first];
    for (let moves = 0; edge.length; moves++) {
      const next = [];
      for (const places of edge) {
        if (places[big] === 8) return moves;
        const owner = Array(20).fill(-1);
        places.forEach((at, i) => { for (const spot of covers(blocks[i], at)) owner[spot] = i; });
        blocks.forEach((block, i) => {
          const reach = [places[i]], tried = new Set(reach);
          while (reach.length) {
            const from = reach.pop(), x = from % 5, y = Math.floor(from / 5);
            for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
              const to = from + dy * 5 + dx;
              if (x + dx < 0 || y + dy < 0 || x + dx + block.width > 5 || y + dy + block.height > 4 || tried.has(to) || covers(block, to).some(spot => owner[spot] >= 0 && owner[spot] !== i)) continue;
              tried.add(to); reach.push(to);
              const made = places.with(i, to), name = plan(made);
              if (!seen.has(name)) { seen.add(name); next.push(made); }
            }
          }
        });
      }
      edge = next;
    }
    return null;
  };
  escapePuzzles.forEach(([cells, count], level) => { assert.equal(cells.length, 20); assert.ok(new Escape(level).names.every(name => new Escape(level).box(name))); assert.equal(fewest(level), count, `Puzzle ${level + 1}`); });
  const game = new Escape(0);
  assert.ok(!game.nudge('H', -1, 0) && Escape.read({ level: 0, cells: game.cells, moves: 0 }));
  for (const bad of [null, { level: 99, cells: game.cells, moves: 0 }, { level: 0, cells: '.'.repeat(20), moves: 0 }, { level: 0, cells: [...game.cells].reverse().join('').replace(/^./, 'H'), moves: 0 }]) assert.equal(Escape.read(bad), null);
});

test('retro cards in backups', () => {
  const kept = { 'nixie.date': true, cardfile: [['A', '1', '']], 'beeper.text': 'Tea', 'labels.tape': 'Blue', knobs: [[20, 30], [40, 30]], 'leaky.best': 9, ferry: new Voyage().saved, escape: { level: 0, cells: escapePuzzles[0][0], moves: 0 }, 'escape.best': [4, 0] };
  assert.deepEqual(readBackup(backupText(shelf(kept))).saved, kept);
  const bad = readBackup(JSON.stringify({ kind: 'desktop-modules-web', version: 1, saved: { theme: 'Pine', 'nixie.date': 1, cardfile: [['A']], 'beeper.text': 5, knobs: [[-1, 3]], ferry: {}, escape: { level: 0 }, 'escape.best': [null] } }));
  assert.deepEqual([bad.saved, bad.skipped], [{ theme: 'Pine' }, 7]);
});

test('styles that place things keep to their own card', () => {
  const css = readFileSync(new URL('../app.css', import.meta.url), 'utf8').replace(/\/\*.*?\*\//gs, '');
  const folder = new URL('../js/cards/', import.meta.url);
  const sources = readdirSync(folder).map(name => readFileSync(new URL(name, folder), 'utf8'));
  // These are meant for every card that uses them.
  const shared = ['body', 'fin', 'unseen', 'works'];
  for (const [, selectors, body] of css.matchAll(/([^{}]+)\{([^{}]*)\}/g)) {
    if (!/position:absolute/.test(body)) continue;
    for (const [, name] of selectors.matchAll(/(?:^|,)\s*\.([\w-]+)\s*(?=,|$)/g)) {
      if (shared.includes(name)) continue;
      const users = sources.filter(source => new RegExp(`class="([^"]* )?${name}[ "]|part\\('${name}'`).test(source)).length;
      assert.ok(users < 2, `.${name} places something in ${users} cards. Put its card's class in front`);
    }
  }
});

test('the learning cards’ words are current', () => {
  for (const [copy, name] of [[gistData, 'Gist'], [learnData, 'Learning'], [globeData, 'Globe']]) assert.deepEqual(copy, JSON.parse(readFileSync(mac(`Resources/${name}.json`), 'utf8')), name);
});

test('the gist', () => {
  assert.ok(notes.length >= 30 && shelves.every(shelf => shelf.notes.length === 9));
  assert.equal(new Set(notes.map(({ title }) => title)).size, notes.length);
  for (const { title, spine, by, text, kind } of notes) {
    assert.ok(by && spine.length <= 17 && gistTabs[kind].length === 4, title);
    // Four lines on a card.
    assert.ok(text.length === 4 && text.every(part => part.length > 60 && part.length <= 162), title);
  }
});

test('good word', () => {
  assert.ok(words.length > 30 && new Set(words.map(({ word }) => word)).size === words.length);
  assert.ok(words.every(({ say, kind, means, from, used }) => say && ['noun', 'verb', 'adjective'].includes(kind) && means && from && used));
  // Every word gets its day before one comes back.
  const days = words.map((_, i) => wordFor(new Date(Date.UTC(2026, 11, 30 + i)).toISOString().slice(0, 10)));
  assert.equal(new Set(days).size, words.length);
});

test('elements', () => {
  assert.equal(elements.length, 118);
  assert.equal(new Set(elements.map((_, i) => elementPlace(i + 1).join())).size, 118);
  assert.deepEqual([1, 2, 5, 21, 57, 58, 71, 72, 89, 103, 104, 118].map(elementPlace), [[0, 0], [17, 0], [12, 1], [2, 3], [3, 7], [4, 7], [17, 7], [3, 5], [3, 8], [17, 8], [3, 6], [17, 6]]);
  assert.deepEqual([26, 80, 92, 10, 35, 6, 118].map(familyOf), ['transition', 'transition', 'actinide', 'noble', 'halogen', 'nonmetal', 'unknown']);
  elements.forEach((_, i) => { const [column, row] = elementPlace(i + 1); assert.equal(elementAt([column * 22.9 + 11, row * 23 + (row > 6 ? 9 : 0) + 11]), i + 1); });
  assert.equal(elementAt([180, 10]), null);
});

test('flash cards', () => {
  for (const [name, cards] of Object.entries(bundled)) assert.ok(cards.length >= 24 && readDeck(cards).length === cards.length && new Set(cards.map(([front]) => front)).size === cards.length, name);
  const round = new Round(bundled.Capitals, () => 0.5), first = round.card;
  assert.equal(round.total, 12);
  round.answer(false);
  assert.ok(round.known === 0 && round.card !== first && round.left.at(-1) === first);
  while (round.card) round.answer(true);
  round.answer(true);
  assert.equal(round.known, 12);
  assert.deepEqual(readDeck([['a', ' b '], ['a', ' '], ['a'], 5, ['x'.repeat(90), 'y']]), [['a', 'b'], ['x'.repeat(40), 'y']]);
  assert.deepEqual(readDeck(null), []);
});

test('phrase book', () => {
  assert.equal(languages.length, 5);
  assert.ok(phrases.length >= 10 && phrases.every(({ en, says }) => en && says.length === 5 && says.every(([text, how]) => text && how)));
  const voices = [{ lang: 'en-US' }, { lang: 'fr-CA' }, { lang: 'fr_FR' }, { lang: 'es-MX' }];
  assert.equal(voiceFor('fr-FR', voices), voices[2]);
  assert.equal(voiceFor('es-ES', voices), voices[3]);
  assert.equal(voiceFor('ja-JP', voices), undefined);
});

test('pocket globe', () => {
  for (const { name, at, zone } of cities) { assert.ok(Math.abs(at[0]) <= 90 && Math.abs(at[1]) <= 180, name); new Intl.DateTimeFormat('en', { timeZone: zone }); }
  // London to New York is about 5,570 kilometers.
  assert.ok(Math.abs(distance([51.5, -0.1], [40.7, -74]) - 5570) < 30);
  assert.equal(distanceText([51.5, -0.1], [40.7, -74], 'en-CA'), '5,570 km away');
  assert.equal(distanceText([51.5, -0.1], [40.7, -74], 'en-US'), '3,460 miles away');
  const [north, across] = overhead(new Date('2026-06-21T12:00:00Z'));
  assert.ok(Math.abs(north - 23.43) < 0.05 && Math.abs(across) < 1);
  assert.ok(Math.abs(Math.abs(overhead(new Date('2026-12-21T00:00:00Z'))[1]) - 180) < 1);
  const [x, y, near] = project([30, 40], [30, 40]);
  assert.ok(Math.abs(x) < 1e-9 && Math.abs(y) < 1e-9 && near > 0.999);
  assert.ok(project([-30, -140], [30, 40])[2] < -0.999);
});

test('orrery', () => {
  const start = Date.UTC(2000, 0, 1, 12), day = 86_400_000;
  assert.ok(Math.abs(heading(2, start) - 100.46) < 1e-6);
  // Seen from the sun, Earth points away from where the sun is in our sky.
  const sunward = heading(2, Date.UTC(2026, 2, 20, 14, 46));
  assert.ok(Math.abs(sunward - 180) < 3, sunward);
  for (const [i, years] of [[0, 0.2408], [2, 1], [4, 11.86], [7, 164.8]]) { const turned = Math.abs(heading(i, start + years * 365.25 * day) - heading(i, start)); assert.ok(Math.min(turned, 360 - turned) < 1, planets[i][0]); }
  planets.forEach((_, i) => { const at = spotOf(i, start); assert.equal(nearest([at.x, at.y], start), i); });
});

test('pour over', () => {
  assert.deepEqual([1, 2, 3].map(cups => Object.values(recipe(cups))), [[15, 45, 150, 250], [30, 90, 300, 500], [45, 135, 450, 750]]);
  for (const cups of [1, 2, 3]) {
    let last = brew(cups, 0);
    for (let time = 0; time <= finish; time += 0.5) {
      const now = brew(cups, time);
      assert.ok(now.poured >= last.poured && now.through >= last.through && now.through <= now.poured && now.step >= last.step, `${cups} ${time}`);
      last = now;
    }
    assert.equal(last.poured, recipe(cups).all);
  }
  assert.deepEqual([[0, true], [20, false], [50, true], [75, false], [90, true], [120, false], [180, false]].map(([time]) => brew(1, time).pouring), [true, false, true, false, true, false, false]);
  assert.ok(brew(1, 180).say.startsWith('Done') && minutes(179.9) === '2:59');
});

test('breathe', () => {
  assert.deepEqual([0, 4, 8, 12, 16].map(time => { const { part, breaths } = breath(0, time); return [part, breaths]; }), [[0, 0], [1, 0], [2, 0], [3, 0], [0, 1]]);
  assert.deepEqual([3.9, 4, 11, 18.9, 19].map(time => breath(1, time).part), [0, 1, 2, 2, 0]);
  assert.deepEqual([4.9, 5, 10].map(time => breath(2, time).part), [0, 2, 0]);
  assert.ok(ways.every(([, label, lengths]) => label && lengths.length === 4));
});

test('mate in one', () => {
  assert.ok(mates.length >= 30 && new Set(mates.map(({ board }) => board)).size === mates.length);
  for (const puzzle of mates) {
    const pieces = piecesOf(puzzle.board), count = letter => Object.values(pieces).filter(piece => piece === letter).length;
    assert.ok(count('K') === 1 && count('k') === 1 && Object.keys(pieces).every(square => squares.includes(square)), puzzle.board);
    assert.ok(movesFrom(puzzle, puzzle.answer.slice(0, 2)).includes(puzzle.answer.slice(2)));
    for (const move of puzzle.moves.split(' ')) assert.ok(/^[a-h][1-8][a-h][1-8]$/.test(move) && /[KQRBNP]/.test(pieces[move.slice(0, 2)]) && !/[KQRBNPk]/.test(pieces[move.slice(2)] ?? ''), move);
  }
});

test('learning cards in backups', () => {
  const kept = { gist: { title: 'Dracula', part: 2 }, elements: 26, 'flash.mine': [['a', 'b']], 'flash.deck': 'Mine', phrases: 'Italian', pourover: 2, breathe: 'Even', mate: 4 };
  assert.deepEqual(readBackup(backupText(shelf(kept))).saved, kept);
  const bad = readBackup(JSON.stringify({ kind: 'desktop-modules-web', version: 1, saved: { theme: 'Pine', gist: { title: 'Dracula', part: 9 }, elements: 'x', 'flash.mine': [['a']], 'flash.deck': 'toString', phrases: 1, pourover: null, breathe: 2, mate: -1 } }));
  assert.deepEqual([bad.saved, bad.skipped], [{ theme: 'Pine' }, 8]);
});

test('history and trivia data', () => {
  for (const [name, copy] of [['People', peopleData], ['Trivia', triviaData]]) {
    assert.deepEqual(copy, JSON.parse(readFileSync(web(`../macOS/Resources/${name}.json`), 'utf8')), 'Run python3 macOS/LearningCopies.py');
  }
  // Grover Cleveland and Donald Trump each hold two numbers.
  assert.deepEqual(presidents.flatMap(({ number }) => String(number).split(' & ').map(Number)).sort((a, b) => a - b), Array.from({ length: 47 }, (_, i) => i + 1));
  assert.deepEqual(ministers.map(({ number }) => Number(number)), Array.from({ length: 24 }, (_, i) => i + 1));
  const pictures = JSON.parse(readFileSync(web('../macOS/PeoplePictures.json'), 'utf8'));
  const used = new Set();
  for (const [group, people] of [['hf', figures], ['us', presidents], ['pm', ministers]]) {
    for (const person of people) {
      const file = portraitOf(group, person), picture = pictures[`${group}-${person.id}`];
      used.add(file.split('/').pop());
      assert.ok(existsSync(web(file)), file);
      assert.match(person.source, /^https:\/\/commons\.wikimedia\.org\/wiki\/File:/);
      assert.equal(person.credit, picture.credit);
      // Anything but the public domain needs its credit shown.
      if (!/public domain|^pd|^cc0/i.test(picture.license)) assert.ok(person.credit, file);
    }
  }
  assert.deepEqual(readdirSync(web('extras/people')).filter(name => !used.has(name)), []);
  assert.deepEqual(choices(4, 45, i => presidents[i].name).length, 3);
  assert.ok(choices(4, 45, i => presidents[i].name).includes(4));
});

test('90s trivia', () => {
  assert.equal(new Set(questions.map(({ ask }) => ask)).size, questions.length);
  for (const { ask, answers } of questions) assert.equal(new Set(answers).size, 4, ask);
  assert.equal(ranks.length, round + 1);
  const seen = new Set();
  for (let i = 0; i < questions.length / round; i++) {
    for (const question of dailyFor(new Date(Date.UTC(2027, 0, 1 + i)).toISOString().slice(0, 10))) seen.add(question);
  }
  assert.equal(seen.size, questions.length);
  const today = dailyFor('2027-03-04'), extra = new Set();
  let at = 0;
  for (let i = 0; i < 60; i++) {
    const { list, next } = extraFrom(at, '2027-03-04');
    at = next;
    for (const question of list) { assert.ok(!today.includes(question)); extra.add(question); }
  }
  assert.equal(extra.size, questions.length - round);
});

test('history cards in backups', () => {
  const kept = { figures: 'lovelace', presidents: 15, ministers: 6, trivia: { day: '2026-12-29', n: 2, right: 1, at: 5 } };
  assert.deepEqual(readBackup(backupText(shelf(kept))).saved, kept);
});

test('pi', () => {
  assert.equal(digits.length, 100_000);
  // Worked out again another way, by Euler's series, for the first thousand places.
  const one = 10n ** 1020n;
  let term = 2n * one, sum = term;
  for (let k = 1n; term; k++) { term = term * k / (2n * k + 1n); sum += term; }
  assert.equal(digits.slice(0, 1000), String(sum).slice(1, 1001));
  assert.ok(digits.endsWith('5493624646'));
  for (let run = 0; run < 10_000; run++) assert.ok(piPlace(String(run).padStart(4, '0')) > 0);
  assert.deepEqual([piPlace('1'), piPlace('26535'), piPlace('999999')], [1, 6, 762]);
  assert.deepEqual([0, 1, 9, 10, 11, 20].map(slicesLeft), [10, 9, 1, 0, 9, 0]);
  assert.deepEqual(readRun({ known: 12, helped: true }), { known: 12, helped: true });
  for (const bad of [null, 'x', { known: -1 }, { known: 1.5 }, { known: 1e9 }]) assert.deepEqual(readRun(bad), { known: 0, helped: false });
});

test('primes', () => {
  const { describe, dots, factors, isPrime, last, numberAt, primes, rings, spiral } = primeCard;
  assert.equal(primes.length, 162);
  assert.deepEqual(primes.slice(0, 10), [2, 3, 5, 7, 11, 13, 17, 19, 23, 29]);
  const taken = new Set();
  for (let number = 1; number <= last; number++) {
    assert.equal(factors(number).reduce((product, prime) => product * prime, 1), number);
    assert.equal(rings(number).reduce((product, part) => product * part, 1), number);
    const places = dots(number);
    assert.equal(places.length, number);
    assert.ok(places.every(([x, y]) => Math.hypot(x, y) <= 1 + 1e-9), `${number} fits its circle`);
    const [x, y] = spiral[number];
    assert.ok(Math.abs(x) <= 15 && Math.abs(y) <= 15);
    taken.add(`${x},${y}`);
    if (number > 1) assert.equal(Math.abs(x - spiral[number - 1][0]) + Math.abs(y - spiral[number - 1][1]), 1);
    if (isPrime(number)) assert.equal(numberAt([x * 6.8 + 108, y * 6.8 + 108]), number);
  }
  assert.equal(taken.size, last);
  assert.deepEqual([1, 2, 7, 60, 101, 512].map(describe), [['Not a prime', 'One divisor'], ['1st prime', 'No twin'], ['4th prime', 'Its twin is 5'], ['2² × 3 × 5', '12 divisors'], ['26th prime', 'Its twin is 103'], ['2⁹', '10 divisors']]);
  assert.deepEqual([describe(5)[1], describe(37)[0], describe(3)[0]], ['Twins 3, 7', '12th prime', '2nd prime']);
});

test('schrödinger’s cat', () => {
  for (const name of ['seen-alive', 'seen-dead', 'maybe-alive', 'maybe-dead']) assert.ok(existsSync(web(`extras/cat/${name}.webp`)), name);
  assert.equal(chance(0, 4), 1);
  assert.equal(chance(4, 4), 0.5);
  assert.equal(chance(12, 4), 0.125);
  assert.deepEqual([treatsAfter(0.3), treatsAfter(2.4)], [0, 7]);
  const game = newGame(() => 0);
  assert.deepEqual([...game.order].sort((a, b) => a - b), halves);
  assert.notDeepEqual(game.order, halves);
  assert.deepEqual(readGame({ ...game, box: 3, total: 20 }), { ...game, box: 3, total: 20 });
  for (const bad of [null, {}, { ...game, box: 9 }, { ...game, total: -1 }, { ...game, order: [1, 2, 3] }, { ...game, order: Array(9).fill(8) }]) assert.equal(readGame(bad), null);
});

test('number and cat cards in backups', () => {
  const saved = { pi: { known: 12, helped: false }, 'pi.best': 40, primes: 97, 'primes.spiral': true, cat: { order: [8, 2, 2, 3, 3, 4, 5, 6, 7], box: 2, total: 9 }, 'cat.best': 71 };
  const file = extra => JSON.stringify({ kind: 'desktop-modules-web', version: 1, saved: extra });
  assert.equal(readBackup(file(saved)).skipped, 0);
  assert.equal(readBackup(file({ theme: 'Pine', pi: 3, 'pi.best': -1, primes: 'x', 'primes.spiral': 1, cat: { order: [], box: 0, total: 0 }, 'cat.best': null })).skipped, 6);
});

test('slide cards', () => {
  // A stand-in for a drawing surface that fails on any number that isn't one.
  const surface = new Proxy({ globalAlpha: 1 }, {
    get: (target, name) => name in target ? target[name] : (...values) => { for (const value of values) if (typeof value === 'number') assert.ok(Number.isFinite(value), String(name)); return { addColorStop(_, color) { assert.match(color, /^#[0-9a-f]{6}([0-9a-f]{2})?$/i); } }; },
    set: (target, name, value) => { assert.ok(typeof value !== 'number' || Number.isFinite(value), String(name)); if (name === 'globalAlpha') target[name] = value; return true; },
  });
  for (const { talks, pictures } of [physics, biology, chemistry, codes]) {
    assert.equal(new Set(talks.map(({ id }) => id)).size, talks.length);
    const used = new Set();
    for (const { id, name, emblem, colors, back, slides } of talks) {
      assert.ok(id && name.length <= 18 && back && slides.length >= 6 && slides.length <= 7, name);
      for (const [picture, words] of [[emblem, ''], ...slides]) {
        assert.ok(pictures[picture], `${name}: ${picture}`);
        assert.ok(words.length <= 112, words);
        used.add(picture);
        for (let time = 0; time < 24; time += 0.37) draw(surface, pictures[picture], words ? [0, 46, 448, 132] : [73, 65, 92, 60], time, colors);
      }
    }
    assert.deepEqual(Object.keys(pictures).filter(name => !used.has(name)), []);
    const last = { talk: talks.length - 1, at: talks.at(-1).slides.length - 1 };
    assert.deepEqual([step(talks, { talk: 0, at: 0 }, 1), step(talks, { talk: 0, at: 0 }, -1), step(talks, last, 1), step(talks, last, -1)], [{ talk: 0, at: 1 }, null, null, { ...last, at: last.at - 1 }]);
    assert.deepEqual(readPlace(talks, { talk: talks[1].id, at: 2 }), { talk: 1, at: 2 });
    for (const bad of [null, 3, {}, { talk: 'gone', at: 0 }, { talk: talks[0].id, at: 7 }, { talk: talks[0].id, at: 0.5 }]) assert.equal(readPlace(talks, bad), null);
  }
  assert.equal(shown, 4);
  const file = value => JSON.stringify({ kind: 'desktop-modules-web', version: 1, saved: { theme: 'Pine', physics: value } });
  assert.deepEqual([readBackup(file({ talk: 'string', at: 2 })).skipped, readBackup(file({ talk: 5, at: 'x' })).skipped], [0, 1]);
});
