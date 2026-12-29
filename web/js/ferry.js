// The rules of Night Ferry. The Mac app follows the same ones, and both read the same story.
import story from './ferrydata.js';

const known = new Map(Object.entries(story.words).flatMap(([word, others]) => [word, ...others].map(other => [other, word])));
const sides = ['north', 'south', 'east', 'west', 'up', 'down'];
const parts = text => text ? text.split(' ') : [];
const flags = new Set([...Object.keys(story.items), ...story.rules.flatMap(rule => parts(rule.set))]);

/** The words the story knows, in the order they were typed. */
export const understood = text => text.toLowerCase().split(/[^a-z]+/).flatMap(word => known.get(word) ?? []);

export class Voyage {
  constructor() { Object.assign(this, { at: story.start, has: new Set(), moves: 0, home: false }); this.text = `${story.intro} ${this.view}`; }
  /** A saved voyage, if it still makes sense. */
  static read(saved) {
    const { at, has, moves, home, text } = saved ?? {};
    if (!Object.hasOwn(story.rooms, at ?? '') || !Array.isArray(has) || !has.every(flag => flags.has(flag)) || !Number.isInteger(moves) || moves < 0 || typeof home !== 'boolean' || typeof text !== 'string' || text.length > 400) return null;
    return Object.assign(new Voyage(), { at, has: new Set(has), moves, home, text });
  }
  get saved() { return { at: this.at, has: [...this.has], moves: this.moves, home: this.home, text: this.text }; }
  #holds(needs) { return parts(needs).every(need => need[0] === '!' ? !this.has.has(need.slice(1)) : this.has.has(need)); }
  get view() { return story.rooms[this.at].lines.filter(([needs]) => this.#holds(needs)).map(([, words]) => words).join(' '); }
  /** Follows one command and changes what the screen says. */
  enter(typed) {
    const words = understood(typed);
    if (this.home || words.includes('restart')) { Object.assign(this, new Voyage()); return; }
    this.moves += 1;
    this.text = this.#answer(words);
  }
  #answer(words) {
    const rule = story.rules.find(rule => (!rule.at || rule.at === this.at) && this.#holds(rule.if) && parts(rule.do).every(word => word.split('|').some(choice => words.includes(choice))));
    if (rule) {
      for (const flag of parts(rule.clear)) this.has.delete(flag);
      for (const flag of parts(rule.set)) this.has.add(flag);
      if (!rule.win) return rule.say;
      this.home = true;
      return `${rule.say} HOME IN ${this.moves} MOVES. ${story.again}`;
    }
    const side = words.find(word => sides.includes(word));
    if (side) {
      const next = story.rooms[this.at].exits[side];
      if (!next) return story.blocked;
      this.at = next;
      return this.view;
    }
    if (words.includes('help')) return story.help;
    if (words.includes('bag')) {
      const held = Object.keys(story.items).filter(item => this.has.has(item)).map(item => story.items[item]);
      return held.length ? `${story.bag} ${held.join(', ')}.` : story.empty;
    }
    if (words.length === 1 && words[0] === 'look') return this.view;
    return words.length ? story.absent : story.unknown;
  }
}
/** The shortest way home, for the tests. */
export const shortest = ['east', 'take biscuit', 'west', 'up', 'south', 'feed the gull', 'take key', 'north', 'up', 'open drawer', 'take matches', 'take fuse', 'down', 'down', 'down', 'take oil', 'fit fuse', 'press button', 'up', 'up', 'north', 'fill lamp', 'light lamp', 'south', 'up', 'steer east'];
