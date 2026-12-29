// How the picker groups cards, and the ready-made workspaces. A test checks that every card has one category.
export const categories = {
  Everyday: ['weather', 'clocks', 'timer', 'notepad', 'calc', 'convert', 'tip', 'launch', 'internet', 'nixie', 'cardfile', 'beeper'],
  Money: ['btc', 'mempool', 'whitepaper', 'ticker'],
  Music: ['radio', 'mixer', 'beatbox', 'synth', 'metronome', 'musicbox', 'telegraph'],
  Games: ['sweets', 'blocks', 'mines', 'golf', 'dice', 'bay', 'honey', 'eight', 'fortune', 'crossword', 'cryptogram', 'sudoku', 'memory', 'sliding', 'peaks', 'sahur', 'pepe', 'stackreader', 'leaky', 'bagatelle', 'ferry', 'escape'],
  Create: ['photos', 'selfie', 'paintchips', 'paint', 'pixels', 'spin', 'typewriter', 'qr', 'stamps', 'labels', 'knobs'],
  Calm: ['lava', 'zen', 'rain', 'tank', 'moon', 'sunclock', 'starmap', 'kaleido', 'artcard', 'life', 'gita'],
  Fidget: ['bubbles', 'cradle', 'spinner', 'switches', 'pinart', 'beads', 'filings', 'slime'],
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
