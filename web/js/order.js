/** Three cards fill a page. */
export const pagesOf = order => order.length ? Array.from({ length: Math.ceil(order.length / 3) }, (_, i) => order.slice(i * 3, i * 3 + 3)) : [[]];

/** Nothing saved means a first run. Unknown and repeated names are skipped. */
export function savedOrder(saved, known) {
  return Array.isArray(saved) ? [...new Set(saved)].filter(id => known.includes(id)) : [...known];
}

/** Puts the card at one place into another. The cards between shift along to make room. */
export function moveCard(order, from, to) {
  const next = [...order];
  next.splice(to, 0, ...next.splice(from, 1));
  return next;
}

/** Trades places with the card a number of places away, or the last one if there aren't that many. */
export function swapCards(order, from, by) {
  const next = [...order], to = Math.min(order.length - 1, Math.max(0, from + by));
  [next[from], next[to]] = [next[to], next[from]];
  return next;
}

/** Puts a removed card back in its old place, or at the end if there are fewer cards now. */
export function returnCard(order, id, at) {
  return order.includes(id) ? order : [...order.slice(0, at), id, ...order.slice(at)];
}
