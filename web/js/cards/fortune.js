import { store } from '../ui.js';
import { dayKey } from '../calm.js';
import { playTune } from '../gamekit.js';

// All original.
export const fortunes = ['A small errand will turn into the best part of your week.', 'Someone is about to laugh at your joke. Tell it again.', 'The thing you lost is under the thing you moved.', 'Say yes to the second invitation.', 'Your next good idea arrives in the shower. Bring a towel.', 'A quiet morning is worth more than a busy one.', 'You will soon finish something you started in spring.', 'Good news travels slowly, but it has your address.', 'Call the friend you just thought of.', 'Patience is a skill. So is leaving early.', 'A closed door may only be sticking. Push.', 'You are closer to done than you are to started.', 'The long way home has a surprise on it.', 'Today’s mess is tomorrow’s funny story.', 'Your plants think highly of you.', 'Trade one hour of worry for one hour of walking.', 'What you make this week will outlast it.', 'A stranger’s dog will improve your afternoon.', 'Rest is part of the work.', 'The answer is shorter than you expect.', 'Luck likes people who show up twice.', 'You will be asked for advice. Keep it brief.', 'An old song will come back at the right moment.', 'Something you gave away is still being enjoyed.'];
const seed = key => [...key].reduce((sum, mark) => (sum * 31 + mark.charCodeAt(0)) >>> 0, 7);
export const fortuneFor = key => {
  const start = seed(key);
  const lucky = new Set();
  for (let n = start, i = 1; lucky.size < 5; i++) { n = Math.imul(n ^ n >>> 15, 0x2c1b3c6d) + i * 7919 | 0; lucky.add((n >>> 8) % 49 + 1); }
  return { text: fortunes[start % fortunes.length], lucky: [...lucky].sort((a, b) => a - b) };
};
const part = (name, file) => `<img class="${name}" src="extras/scenes/${file}.webp" alt="" draggable="false">`;

export default {
  id: 'fortune', name: 'Fortune Cookie',
  html: `<div class="body">${part('whole', 'CookieWhole')}${part('lefty', 'CookieLeft')}${part('righty', 'CookieRight')}<div class="fortune-slip" role="status"><svg viewBox="0 0 408 96" preserveAspectRatio="none" aria-hidden="true"><defs><linearGradient id="fortune-paper" x2="1" y2=".08"><stop stop-color="#cfc6b2"/><stop offset=".07" stop-color="#f3eddd"/><stop offset=".22" stop-color="#fffdf6"/><stop offset=".5" stop-color="#f4eee0"/><stop offset=".74" stop-color="#fffcf3"/><stop offset=".94" stop-color="#eae2cf"/><stop offset="1" stop-color="#bfb59f"/></linearGradient></defs><path d="M1 8Q100-3 204 4T406 2L408 88Q306 95 204 89T2 95z" fill="url(#fortune-paper)"/></svg><span></span><small></small></div><button type="button" class="cookie"></button><p class="when"></p></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    const draw = () => {
      const open = store.get('fortune', null)?.day === dayKey(), { text, lucky } = fortuneFor(dayKey());
      card.classList.toggle('open-cookie', open);
      if (!open) card.classList.remove('cracking');
      $('.fortune-slip span').textContent = open ? text : '';
      $('.fortune-slip small').textContent = open ? 'Lucky numbers ' + lucky.join('  ') : '';
      $('.cookie').setAttribute('aria-label', open ? 'Opened cookie' : 'Crack open today’s cookie');
      $('.cookie').disabled = open;
      $('.when').textContent = open ? 'A new cookie\ntomorrow' : 'Tap to crack today’s cookie';
    };
    $('.cookie').onclick = () => {
      store.set('fortune', { day: dayKey() });
      playTune({ notes: [320, 210, 150], voice: 'pluck', gap: 0.025, length: 0.07 });
      // The halves fly apart only now, not each time the card comes back into view.
      card.classList.add('cracking');
      draw();
    };
    draw();
    return { show: draw };
  },
};
