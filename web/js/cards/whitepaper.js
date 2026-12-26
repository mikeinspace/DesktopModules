import { el, icon, store } from '../ui.js';
import paper from '../paperdata.js';

/** The numbered sections, as the paper prints them. */
export const titleOf = index => index && paper.sections[index].text.length ? `${index}. ${paper.sections[index].name}` : paper.sections[index].name;
/** Sections with prose. References are only on the pages. */
export const readable = paper.sections.filter(section => section.text.length).length;

/** The section being read. The last ones may be too short to reach the top, so at the end the one chosen stays. */
export function sectionAt(offset, tops, end, chosen) {
  const reached = Math.max(0, tops.findLastIndex(top => top <= offset + 16));
  return offset >= end - 1 ? Math.max(reached, chosen) : reached;
}

export default {
  id: 'whitepaper', name: 'Bitcoin Whitepaper',
  html: `<div class="body"><div class="prose" tabindex="0" role="document" aria-label="Bitcoin whitepaper"></div><div class="row"><button type="button" class="turn-back" aria-label="Previous section">${icon.back}</button><label class="pick"><span></span><select aria-label="Section"></select></label><button type="button" class="turn-on" aria-label="Next section">${icon.forward}</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const prose = $('.prose'), menu = $('select');
    let at = Math.min(readable - 1, store.get('whitepaper', 0)), settled = false;

    const pages = () => app.sheet('The paper’s pages', 'Bitcoin: A Peer-to-Peer Electronic Cash System, by Satoshi Nakamoto. Turn the phone sideways for larger text.', paper.ends.map((end, i) => {
      const page = el('<img class="leaf" loading="lazy">');
      page.src = `extras/paper/${i + 1}.webp`;
      page.alt = `Page ${i + 1} of ${paper.ends.length}`;
      // Holds its place until it loads. The numbers are the shown part of a page, in points.
      page.width = 404;
      page.height = Math.round(end + 14 - 68);
      return page;
    }));
    prose.append(...paper.sections.slice(0, readable).map(({ name, text }, i) => {
      const section = el('<section><h3></h3></section>');
      section.firstElementChild.textContent = titleOf(i);
      section.append(...text.map(words => { const line = el('<p></p>'); line.textContent = words; return line; }));
      if (name === 'Calculations') {
        const link = el('<button type="button">See the sums and code on the paper’s pages</button>');
        link.onclick = pages;
        section.append(link);
      }
      return section;
    }));
    menu.append(...Array.from({ length: readable }, (_, i) => { const option = el('<option></option>'); option.value = i; option.textContent = titleOf(i); return option; }));

    const draw = () => {
      $('.pick span').textContent = paper.sections[at].name;
      menu.value = at;
      $('.turn-back').disabled = at === 0;
      $('.turn-on').disabled = at === readable - 1;
    };
    const keep = to => { at = to; store.set('whitepaper', at); draw(); };
    const place = () => { prose.scrollTop = at ? prose.children[at].offsetTop : 0; };
    const go = to => { keep(to); place(); };
    prose.onscroll = () => {
      // Moving the card on the page resets its scrolling, which says nothing about what is being read.
      if (!settled || !prose.clientHeight) return;
      const now = sectionAt(prose.scrollTop, [...prose.children].map(section => section.offsetTop), prose.scrollHeight - prose.clientHeight, at);
      if (now !== at) keep(now);
    };
    $('.turn-back').onclick = () => go(at - 1);
    $('.turn-on').onclick = () => go(at + 1);
    menu.onchange = () => go(Number(menu.value));
    draw();
    return {
      // A card that moves to another page loses its place.
      show() { if (!settled || at && !prose.scrollTop) place(); settled = true; },
      hide() { settled = false; },
      resize() { place(); },
      options: () => [['Read the paper’s pages', pages]],
    };
  },
};
