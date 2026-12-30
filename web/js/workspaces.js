// How the picker groups cards, and the ready-made workspaces. A test checks that every card has one category.
export const categories = {
  Everyday: ['weather', 'clocks', 'timer', 'calc', 'convert', 'tip', 'nixie', 'beeper', 'pourover', 'internet'],
  Desk: ['notepad', 'cardfile', 'typewriter', 'stamps', 'labels', 'qr', 'launch'],
  Money: ['btc', 'mempool', 'ticker', 'whitepaper'],
  Learn: ['gist', 'physics', 'biology', 'chemistry', 'codes', 'goodword', 'flash', 'phrases', 'elements', 'pi', 'primes', 'globe', 'gita', 'artcard', 'figures', 'presidents', 'ministers'],
  Sky: ['moon', 'sunclock', 'starmap', 'orrery'],
  Puzzles: ['trivia', 'crossword', 'cryptogram', 'sudoku', 'mate', 'escape', 'sliding', 'memory', 'mines'],
  Games: ['sweets', 'blocks', 'golf', 'peaks', 'bay', 'honey', 'ferry', 'cat', 'leaky', 'bagatelle', 'dice'],
  Music: ['radio', 'mixer', 'beatbox', 'synth', 'musicbox', 'metronome', 'telegraph'],
  Create: ['photos', 'selfie', 'paint', 'pixels', 'knobs', 'spin', 'paintchips'],
  Calm: ['breathe', 'lava', 'zen', 'rain', 'tank', 'life'],
  Fidget: ['bubbles', 'cradle', 'switches', 'pinart', 'beads', 'filings', 'slime'],
  Curios: ['fortune', 'eight', 'stackreader', 'pepe', 'sahur'],
};

/** Each adds its pages after the owner's own. */
export const workspaces = [
  { name: 'Focus', note: 'Set a timer, jot things down, do the sums.', pages: [{ name: 'Focus', cards: ['timer', 'notepad', 'calc'] }] },
  { name: 'Unwind', note: 'A lava lamp, the moon and a slow mix.', pages: [{ name: 'Unwind', cards: ['lava', 'moon', 'mixer'] }] },
  { name: 'Markets', note: 'Bitcoin, the next blocks and currency rates.', pages: [{ name: 'Markets', cards: ['btc', 'mempool', 'convert'] }] },
  { name: 'Play', note: 'Quick games on one page, longer ones on the next.', pages: [{ name: 'Play', cards: ['blocks', 'golf', 'mines'] }, { name: 'Adventures', cards: ['bay', 'honey', 'sweets'] }] },
  { name: 'Travel', note: 'The weather, the time back home and conversions.', pages: [{ name: 'Travel', cards: ['weather', 'clocks', 'convert'] }] },
  { name: 'Studio', note: 'Program a beat, mix a tune or find a station.', pages: [{ name: 'Studio', cards: ['beatbox', 'mixer', 'radio'] }] },
];
