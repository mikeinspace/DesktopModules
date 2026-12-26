// Pages of cards. Each page has a name, which can be empty, and keeps its own cards. A card can be on several pages. Nothing here changes a list it is given.
export const room = 3;
export const nameLength = 24;

const blank = () => ({ name: '', cards: [] });
const some = pages => pages.length ? pages : [blank()];
const cut = order => Array.from({ length: Math.ceil(order.length / room) }, (_, i) => order.slice(i * room, i * room + room));

/** What to call a page. */
export const pageName = (pages, i) => pages[i].name || `Page ${i + 1}`;

/**
 * The saved pages, or an older version's single list of cards cut into pages. With neither, it is a first run.
 * Unknown cards are skipped, and so are cards repeated on a page.
 */
export function savedPages(pages, order, known) {
  const good = list => [...new Set(Array.isArray(list) ? list : [])].filter(id => known.includes(id));
  if (!Array.isArray(pages)) return some(cut(good(Array.isArray(order) ? order : known)).map(cards => ({ name: '', cards })));
  return some(pages.filter(page => page && typeof page === 'object').flatMap(page => {
    const name = typeof page.name === 'string' ? page.name.trim().slice(0, nameLength) : '';
    const [first = [], ...more] = cut(good(page.cards));
    return [{ name, cards: first }, ...more.map(cards => ({ name: '', cards }))];
  }));
}

/** The first page that shows a card, or -1. */
export const find = (pages, id) => pages.findIndex(({ cards }) => cards.includes(id));

const having = (pages, i, cards) => pages.map((page, k) => k === i ? { ...page, cards } : page);
const without = (cards, id) => cards.filter(other => other !== id);
const into = (cards, at, id) => [...cards.slice(0, at), id, ...cards.slice(at)];
/** A page that has just lost its last card goes too, unless it has a name. */
const tidy = (pages, i) => some(pages.filter((page, k) => k !== i || page.name || page.cards.length));

/** Takes a card off one page. Other pages that show it keep it. */
export const removeCard = (pages, id, from) => tidy(having(pages, from, without(pages[from].cards, id)), from);

/** Puts a card at the end of a page with room, and leaves it on any other page that shows it. */
export function addCard(pages, id, to) {
  const { cards } = pages[to];
  return cards.length < room && !cards.includes(id) ? having(pages, to, [...cards, id]) : pages;
}

/**
 * Moves a card from one page to a place on another, or on the same one. Cards there shift along to make room. On a
 * full page, it trades places with the card there instead. A page never shows the same card twice.
 */
export function moveCard(pages, id, from, to, at) {
  const { cards } = pages[to], left = pages[from].cards;
  const placed = having(pages, to, into(without(cards, id), at, id));
  if (from === to) return placed;
  if (cards.length < room || cards.includes(id)) return tidy(having(placed, from, without(left, id)), from);
  const other = cards[Math.min(at, cards.length - 1)];
  return having(having(pages, to, cards.map(card => card === other ? id : card)),
    from, left.includes(other) ? without(left, id) : left.map(card => card === id ? other : card));
}

/** Puts a card on a new page after the one given, and takes it off the page it is moving from, if any. */
export function startPage(pages, id, after, from = null) {
  const next = [...pages.slice(0, after + 1), { name: '', cards: [id] }, ...pages.slice(after + 1)];
  return from === null ? next : removeCard(next, id, from > after ? from + 1 : from);
}

/** Adds a ready-made workspace's pages after the others. A lone page with nothing on it gives way to them. */
export const addPages = (pages, fresh) => [...pages.length === 1 && !pages[0].name && !pages[0].cards.length ? [] : pages,
  ...fresh.map(({ name, cards }) => ({ name, cards: [...cards] }))];

/** Where a workspace's first page already is, or -1. A page that only shares its name doesn't count. */
export const findWorkspace = (pages, { pages: [first] }) => pages.findIndex(({ name, cards }) => name === first.name && cards.some(id => first.cards.includes(id)));

export const addPage = pages => [...pages, blank()];
export const dropPage = (pages, i) => some(pages.filter((_, k) => k !== i));
export const renamePage = (pages, i, name) => pages.map((page, k) => k === i ? { ...page, name: name.trim().slice(0, nameLength) } : page);

/** Moves a whole page to another place. */
export function movePage(pages, from, to) {
  const next = [...pages];
  next.splice(to, 0, ...next.splice(from, 1));
  return next;
}
