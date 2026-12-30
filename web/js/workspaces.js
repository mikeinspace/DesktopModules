// How the picker groups cards, and the ready-made workspaces. A test checks that every card has one category.
export const categories = {
  Everyday: ['weather', 'clocks', 'timer', 'calc', 'convert', 'tip', 'nixie', 'beeper', 'pourover', 'compass', 'internet'],
  Desk: ['notepad', 'cardfile', 'typewriter', 'stamps', 'labels', 'qr', 'launch'],
  Money: ['btc', 'mempool', 'ticker', 'whitepaper'],
  Learn: ['gist', 'physics', 'biology', 'chemistry', 'codes', 'goodword', 'flash', 'phrases', 'elements', 'pi', 'primes', 'globe', 'gita', 'artcard', 'figures', 'presidents', 'ministers'],
  Sky: ['moon', 'sunclock', 'starmap', 'orrery'],
  Puzzles: ['trivia', 'crossword', 'cryptogram', 'sudoku', 'mate', 'escape', 'sliding', 'memory', 'mines'],
  Games: ['sweets', 'blocks', 'golf', 'peaks', 'bay', 'honey', 'ferry', 'cat', 'leaky', 'bagatelle', 'dice'],
  Music: ['radio', 'mixer', 'beatbox', 'synth', 'musicbox', 'metronome', 'telegraph'],
  Create: ['photos', 'selfie', 'paint', 'pixels', 'knobs', 'spin', 'paintchips'],
  Calm: ['breathe', 'asmr', 'lava', 'zen', 'rain', 'tank', 'life'],
  Fidget: ['bubbles', 'cradle', 'switches', 'pinart', 'beads', 'filings', 'slime'],
  Curios: ['fortune', 'eight', 'stackreader', 'pepe', 'sahur'],
};

/** Each adds its pages after the owner's own. */
export const workspaces = [
  { name: 'Focus', note: 'Set a timer, jot things down, do the sums.', pages: [{ name: 'Focus', cards: ['timer', 'notepad', 'calc'] }] },
  { name: 'Travel', note: 'The weather and time back home, then phrases, places and tips.', pages: [{ name: 'Travel', cards: ['weather', 'clocks', 'convert'] }, { name: 'On the Road', cards: ['phrases', 'globe', 'tip'] }] },
  { name: 'Markets', note: 'Bitcoin, the next blocks and a ticker tape.', pages: [{ name: 'Markets', cards: ['btc', 'mempool', 'ticker'] }] },
  { name: 'Science', note: 'Short talks, famous numbers and a few experiments.', pages: [{ name: 'Science', cards: ['physics', 'chemistry', 'biology'] }, { name: 'Numbers', cards: ['codes', 'pi', 'primes'] }, { name: 'Experiments', cards: ['elements', 'orrery', 'cat'] }] },
  { name: 'History', note: 'Great figures, US presidents and Canadian PMs.', pages: [{ name: 'History', cards: ['figures', 'presidents', 'ministers'] }] },
  { name: 'Reading Room', note: 'Big books in brief, a good word and the Gita.', pages: [{ name: 'Reading Room', cards: ['gist', 'goodword', 'gita'] }] },
  { name: 'Stargazing', note: 'Tonight’s stars, the moon and the planets.', pages: [{ name: 'Stargazing', cards: ['starmap', 'moon', 'orrery'] }] },
  { name: 'Brain Teasers', note: 'Daily puzzles first, then codes, chess and a jam to escape.', pages: [{ name: 'Brain Teasers', cards: ['crossword', 'sudoku', 'trivia'] }, { name: 'Tougher Ones', cards: ['cryptogram', 'mate', 'escape'] }] },
  { name: 'Play', note: 'Quick games on one page, longer ones on the next.', pages: [{ name: 'Play', cards: ['blocks', 'golf', 'mines'] }, { name: 'Adventures', cards: ['bay', 'honey', 'ferry'] }] },
  { name: 'Retro', note: 'Glowing tubes, a typewriter and toys from the old days.', pages: [{ name: 'Retro', cards: ['nixie', 'typewriter', 'beeper'] }, { name: 'Toy Box', cards: ['knobs', 'bagatelle', 'leaky'] }] },
  { name: 'Unwind', note: 'Slow breaths and a soft mix, then sand, rain and fish.', pages: [{ name: 'Unwind', cards: ['lava', 'breathe', 'mixer'] }, { name: 'Quiet', cards: ['zen', 'rain', 'tank'] }] },
  { name: 'Fidget', note: 'Things to pop, squish, flick and swing.', pages: [{ name: 'Fidget', cards: ['bubbles', 'slime', 'switches'] }, { name: 'More to Fidget', cards: ['cradle', 'beads', 'filings'] }] },
  { name: 'Sketchbook', note: 'Paint, make pixel art or spin some color.', pages: [{ name: 'Sketchbook', cards: ['paint', 'pixels', 'spin'] }] },
  { name: 'Studio', note: 'Program a beat, play the synth or mix a tune.', pages: [{ name: 'Studio', cards: ['beatbox', 'synth', 'mixer'] }] },
];
