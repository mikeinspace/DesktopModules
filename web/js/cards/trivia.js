import { icon, store } from '../ui.js';
import { dayKey } from '../calm.js';
import data from '../triviadata.js';

export const { questions } = data;
export const round = 5;
const rounds = Math.floor(questions.length / round);
/** The same five questions all day, by this phone's calendar. Every group has its day before one comes back. */
export function dailyFor(day) {
  const group = ((Math.round(Date.parse(day + 'T00:00:00Z') / 86_400_000) % rounds) + rounds) % rounds;
  return Array.from({ length: round }, (_, i) => group * round + i);
}
/** The next questions for an extra round, and where the round after it starts. Today's five are left out. */
export function extraFrom(at, day) {
  const today = dailyFor(day), list = [];
  let next = at;
  while (list.length < round) {
    // A step with no factor in common with the count meets every question once.
    const question = next * stride % questions.length;
    next = (next + 1) % questions.length;
    if (!today.includes(question)) list.push(question);
  }
  return { list, next };
}
const shared = (a, b) => b ? shared(b, a % b) : a;
const stride = [87, 89, 91, 97].find(step => shared(step, questions.length) === 1);
export const ranks = ['Were you even there?', 'You taped over it, didn’t you?', 'Not bad. Be kind, rewind.', 'All that and a bag of chips.', 'Talk to the hand. You know this.', 'Totally the bomb!'];

const peaks = 'M-14 74' + Array.from({ length: 26 }, (_, i) => `l18 ${i % 2 ? 20 : -20}`).join('');
const cup = `<svg class="cup" viewBox="0 0 448 280" aria-hidden="true"><g fill="none" stroke-linecap="round" stroke-linejoin="round"><path d="M-20 34C40 12 70 44 128 28S214 12 262 30s86 18 128 0 60-14 90-8" stroke="#3cc9c2" stroke-width="52"/><path d="M-10 14c60-14 90 14 150 2s90-10 150 4 90 6 170-8" stroke="#a5efe9" stroke-width="5" stroke-dasharray="120 16 60 22"/><path d="${peaks}" stroke="#6a35b8" stroke-width="7"/></g></svg>`;

export default {
  id: 'trivia', name: '90s Trivia',
  html: `${cup}<div class="body"><b class="kind"></b><div class="ask" aria-live="polite"><p></p><button type="button" class="key on" aria-label="Next question" hidden>${icon.forward}</button></div>
    <div class="answers">${'<button type="button" class="key"></button>'.repeat(4)}</div>
    <div class="outcome" hidden><strong></strong><span></span><button type="button" class="key again"></button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q), buttons = [...card.querySelectorAll('.answers .key')];
    let day, n, right, extra, at, list, order, pick, daily;
    const save = () => store.set('trivia', { day, n, right, at });
    const shuffle = () => { order = [0, 1, 2, 3]; for (let i = 3; i; i--) { const j = Math.floor(Math.random() * (i + 1)); [order[i], order[j]] = [order[j], order[i]]; } };
    const start = () => {
      const kept = store.get('trivia', null);
      day = dayKey();
      const same = kept?.day === day;
      n = same ? Math.min(round, kept.n) : 0;
      right = same ? Math.min(n, kept.right) : 0;
      at = Number.isInteger(kept?.at) ? kept.at % questions.length : 0;
      daily = true;
      extra = { n: 0, right: 0 };
      list = dailyFor(day);
      pick = null;
      shuffle();
      draw();
    };
    const count = () => daily ? { n, right } : extra;
    const draw = () => {
      const now = count(), shown = pick === null ? now.n : now.n - 1, over = shown >= round;
      $('.ask').hidden = $('.answers').hidden = over;
      $('.outcome').hidden = !over;
      card.classList.toggle('answered', pick !== null);
      $('.on').hidden = pick === null;
      if (over) {
        $('.kind').textContent = daily ? 'Today’s round' : 'Extra round';
        $('.outcome strong').textContent = `${now.right} out of ${round}`;
        $('.outcome span').textContent = ranks[now.right];
        $('.again').textContent = daily ? 'Play an extra round' : 'Play another';
        return;
      }
      const question = questions[list[shown]];
      $('.kind').textContent = pick === null ? `${question.kind} ${shown + 1} of ${round}` : pick === 0 ? 'Right!' : 'Not quite';
      $('.ask p').textContent = pick === null ? question.ask : question.fact;
      buttons.forEach((button, i) => {
        const which = order[i];
        button.textContent = question.answers[which];
        button.classList.toggle('long', question.answers[which].length > 16);
        button.classList.toggle('right', pick !== null && which === 0);
        button.classList.toggle('wrong', pick === which && which !== 0);
        button.classList.toggle('faded', pick !== null && which !== 0 && which !== pick);
      });
    };
    buttons.forEach((button, i) => {
      button.onclick = () => {
        if (pick !== null) return;
        pick = order[i];
        // An answer counts at once, so opening the app again can't take it back.
        const won = pick === 0 ? 1 : 0;
        if (daily) { n += 1; right += won; save(); } else { extra.n += 1; extra.right += won; }
        draw();
      };
    });
    $('.on').onclick = () => { pick = null; shuffle(); draw(); };
    const more = () => {
      const { list: chosen, next } = extraFrom(at, day);
      daily = false;
      list = chosen;
      at = next;
      extra = { n: 0, right: 0 };
      pick = null;
      save();
      shuffle();
      draw();
    };
    $('.again').onclick = more;
    start();
    return {
      show() { if (day !== dayKey() && pick === null && (daily || extra.n >= round || !extra.n)) start(); },
      options: () => daily ? n >= round ? [['Play an extra round', () => { app.close(); more(); }]] : [] : [['Back to today’s round', () => { app.close(); start(); }]],
    };
  },
};
