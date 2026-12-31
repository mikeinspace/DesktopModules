import { icon, stillness, store } from '../ui.js';
import { play, soundOption } from '../fidget.js';
import data from '../learndata.js';

export const longestDeck = 300, longestSide = 40, round = 12;
export const bundled = Object.fromEntries([...data.decks.map(({ name, cards }) => [name, cards]), ['Elements', data.elements.slice(0, 86).map(([symbol, name]) => [name, symbol])]]);
/** The owner's own cards that can be used: a front and a back, neither empty. */
export const readDeck = cards => (Array.isArray(cards) ? cards : []).filter(card => Array.isArray(card) && card.length === 2 && card.every(side => typeof side === 'string' && side.trim()))
  .slice(0, longestDeck).map(card => card.map(side => side.trim().slice(0, longestSide)));

/** One round. Cards that were missed come back at the end, until every one is known. */
export class Round {
  constructor(cards, random = Math.random) {
    const mixed = [...cards];
    for (let i = mixed.length - 1; i > 0; i--) { const j = Math.floor(random() * (i + 1)); [mixed[i], mixed[j]] = [mixed[j], mixed[i]]; }
    this.left = mixed.slice(0, round);
    this.total = this.left.length;
  }
  get card() { return this.left[0]; }
  get known() { return this.total - this.left.length; }
  answer(knew) { const card = this.left.shift(); if (card && !knew) this.left.push(card); }
}

export default {
  id: 'flash', name: 'Flash Cards',
  html: `<div class="body"><div class="tally"></div><button type="button" class="addone" aria-label="Add a card">${icon.plus}</button><i class="under"></i><i class="under"></i><button type="button" class="face"><b></b><span></span></button><div class="two low"><button type="button" class="key which-deck"></button><button type="button" class="key unsure">Again</button><button type="button" class="key sure">Got it</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), face = $('.face');
    let mine = readDeck(store.get('flash.mine', [])), deck = store.get('flash.deck', 'Capitals'), back = false, game;
    const names = () => [...Object.keys(bundled), ...mine.length ? ['Mine'] : []];
    const cardsIn = name => name === 'Mine' ? mine : bundled[name];
    const draw = () => {
      const now = game.card;
      $('b').textContent = !now ? 'All done' : now[back ? 1 : 0];
      $('b').className = $('b').textContent.length > 17 ? 'long' : '';
      face.lastElementChild.textContent = !now ? 'Tap to go again' : back ? now[0] : 'Tap to turn over';
      face.classList.toggle('turned', back);
      $('.tally').textContent = `${game.known} of ${game.total}`;
      $('.which-deck').textContent = deck;
      $('.which-deck').setAttribute('aria-label', `Deck: ${deck}. Tap for the next one`);
      $('.unsure').disabled = $('.sure').disabled = !now;
    };
    const flip = () => { play('page'); if (!stillness()) face.animate([{ transform: 'perspective(45rem) rotateX(-90deg)' }, { transform: 'perspective(45rem)' }], { duration: 220, easing: 'ease-out' }); };
    const open = name => {
      deck = names().includes(name) ? name : 'Capitals';
      store.set('flash.deck', deck);
      game = new Round(cardsIn(deck));
      back = false;
      draw();
    };
    const answer = knew => () => { game.answer(knew); back = false; draw(); flip(); };
    face.onclick = () => { if (game.card) { back = !back; draw(); } else open(deck); flip(); };
    $('.unsure').onclick = answer(false);
    $('.sure').onclick = answer(true);
    $('.which-deck').onclick = () => { const all = names(); open(all[(all.indexOf(deck) + 1) % all.length]); flip(); };
    const add = () => app.ask({
      title: 'Add a card', note: 'It goes in a deck called Mine, which stays on this phone.', confirm: 'Add',
      fields: [{ label: 'Front', placeholder: 'The question' }, { label: 'Back', placeholder: 'The answer' }],
      done: sides => {
        const [fresh] = readDeck([sides]);
        if (!fresh) return 'Fill in both sides.';
        if (sides.some(side => side.trim().length > longestSide)) return `Keep each side to ${longestSide} characters.`;
        if (mine.length >= longestDeck) return 'This deck is full.';
        mine.push(fresh);
        if (!store.set('flash.mine', mine)) { mine.pop(); return 'There isn’t enough room to save this card.'; }
        open('Mine');
      },
    });
    $('.addone').onclick = add;
    const remove = () => {
      const gone = game.card, at = mine.findIndex(other => other === gone);
      mine = mine.filter(other => other !== gone);
      store.set('flash.mine', mine);
      open('Mine');
      app.close();
      app.toast('Card removed', 'Undo', () => { mine.splice(at, 0, gone); store.set('flash.mine', mine); open('Mine'); });
    };
    open(deck);
    return { options: () => [
      ...names().filter(name => name !== deck).map(name => [`Study ${name}`, () => { open(name); app.close(); }]),
      ['Add a card', add], ...deck === 'Mine' && game.card ? [['Remove this card from Mine', remove]] : [], soundOption(app)] };
  },
};
