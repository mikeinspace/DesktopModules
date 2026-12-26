// Pages of cards. Each page has a name, which can be empty, and keeps its own cards. Nothing here changes a list it is given.
export const room = 3;
export const nameLength = 24;

const blank = () => ({ name: '', cards: [] });
const some = pages => pages.length ? pages : [blank()];
const cut = order => Array.from({ length: Math.ceil(order.length / room) }, (_, i) => order.slice(i * room, i * room + room));

/** What to call a page. */
export const pageName = (pages, i) => pages[i].name || `Page ${i + 1}`;

/**
 * The saved pages, or an older version's single list of cards cut into pages. With neither, it is a first run.
 * Unknown and repeated cards are skipped.
 */
export function savedPages(pages, order, known) {
  const seen = new Set();
  const good = list => (Array.isArray(list) ? list : []).filter(id => known.includes(id) && !seen.has(id) && seen.add(id));
  if (!Array.isArray(pages)) return some(cut(good(Array.isArray(order) ? order : known)).map(cards => ({ name: '', cards })));
  return some(pages.filter(page => page && typeof page === 'object').flatMap(page => {
    const name = typeof page.name === 'string' ? page.name.trim().slice(0, nameLength) : '';
    const [first = [], ...more] = cut(good(page.cards));
    return [{ name, cards: first }, ...more.map(cards => ({ name: '', cards }))];
  }));
}

/** Where a card is, or null. */
export function find(pages, id) {
  const page = pages.findIndex(({ cards }) => cards.includes(id));
  return page < 0 ? null : { page, at: pages[page].cards.indexOf(id) };
}

const having = (pages, i, cards) => pages.map((page, k) => k === i ? { ...page, cards } : page);
const without = (cards, id) => cards.filter(other => other !== id);
const into = (cards, at, id) => [...cards.slice(0, at), id, ...cards.slice(at)];
/** A page that has just lost its last card goes too, unless it has a name. */
const tidy = (pages, i) => some(pages.filter((page, k) => k !== i || page.name || page.cards.length));

/** Takes a card off its page. */
export function removeCard(pages, id) {
  const from = find(pages, id);
  return from ? tidy(having(pages, from.page, without(pages[from.page].cards, id)), from.page) : pages;
}

/**
 * Puts a card at a place on a page. Cards on that page shift along to make room. On a full page, it trades places
 * with the card there instead.
 */
export function moveCard(pages, id, page, at) {
  const from = find(pages, id), { cards } = pages[page];
  if (from?.page === page) return having(pages, page, into(without(cards, id), at, id));
  if (cards.length < room) {
    const next = having(pages, page, into(cards, at, id));
    return from ? tidy(having(next, from.page, without(pages[from.page].cards, id)), from.page) : next;
  }
  if (!from) return pages;
  const place = Math.min(at, cards.length - 1), other = cards[place];
  return having(having(pages, page, cards.map(card => card === other ? id : card)),
    from.page, pages[from.page].cards.map(card => card === id ? other : card));
}

/** Puts a card on a new page after the one given. */
export function startPage(pages, id, after) {
  const next = [...pages.slice(0, after + 1), { name: '', cards: [id] }, ...pages.slice(after + 1)];
  const from = find(pages, id);
  if (!from) return next;
  const old = from.page > after ? from.page + 1 : from.page;
  return tidy(having(next, old, without(pages[from.page].cards, id)), old);
}

export const addPage = pages => [...pages, blank()];
export const dropPage = (pages, i) => some(pages.filter((_, k) => k !== i));
export const renamePage = (pages, i, name) => pages.map((page, k) => k === i ? { ...page, name: name.trim().slice(0, nameLength) } : page);

/** Moves a whole page to another place. */
export function movePage(pages, from, to) {
  const next = [...pages];
  next.splice(to, 0, ...next.splice(from, 1));
  return next;
}
