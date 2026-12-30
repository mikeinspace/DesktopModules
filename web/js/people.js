// What the Historical Figures, US Presidents and Canadian PMs cards share: the people and their portraits.
import { el } from './ui.js';
import data from './peopledata.js';

export const { figures, presidents, ministers } = data;
export const fileOf = (group, { id }) => `extras/people/${group}-${id}.webp`;

/** Shows portraits in an `img`, and a button over it when one hasn't been downloaded and can't be. */
export function portraits(image, lost, group, people) {
  let wanted = 0;
  const show = async at => {
    const turn = ++wanted, file = fileOf(group, people[at]);
    if (image.getAttribute('src') === file && !image.hidden) return;
    const next = new Image();
    next.src = file;
    try { await next.decode(); } catch {
      if (turn !== wanted) return;
      // The words name someone else now, so the last face can't stay.
      image.hidden = true;
      lost.hidden = false;
      lost.onclick = () => show(at);
      return;
    }
    if (turn !== wanted) return;
    image.src = file;
    image.hidden = false;
    lost.hidden = true;
    // The people on either side are ready when their turn comes.
    for (const by of [1, people.length - 1]) new Image().src = fileOf(group, people[(at + by) % people.length]);
  };
  return show;
}

/** The menu row that says where a portrait comes from. */
export const about = (app, person) => ['About this portrait', () => {
  const link = el('<a class="main wide" target="_blank" rel="noopener">See the original</a>');
  link.href = person.source;
  app.sheet(person.name, `${person.credit ?? 'This portrait is in the public domain.'} It is from Wikimedia Commons, cropped and recolored for this card.`, [link]);
}];

/** Three people to choose from, one of them right, in order of name. */
export function choices(at, count, name, random = Math.random) {
  const picked = [at];
  while (picked.length < 3) {
    const other = Math.floor(random() * count);
    if (!picked.includes(other)) picked.push(other);
  }
  return picked.sort((a, b) => name(a) < name(b) ? -1 : 1);
}
