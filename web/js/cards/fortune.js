import { stillness, store } from '../ui.js';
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
const crack = '100 -4 105 12 95 24 106 38 96 50 104 60 100 130';
const half = `<path d="M101 12C52 0 6 36 12 86c2 18 20 24 34 12C62 84 78 62 101 64z" fill="url(#cookie-a)"/><path d="M12 86c2 18 20 24 34 12C62 84 78 62 101 64V46C74 38 34 44 12 86z" fill="#b86a22"/><path d="M12 86C34 44 74 38 101 46" fill="none" stroke="#ffe2a6" stroke-width="3"/><path d="M27 52C38 30 60 20 84 22" fill="none" stroke="#fff3cf" stroke-width="6" stroke-linecap="round" opacity=".55"/><g fill="#8f4b12" opacity=".45"><circle cx="62" cy="34" r="2"/><circle cx="46" cy="46" r="1.600"/><circle cx="82" cy="34" r="1.700"/><circle cx="36" cy="82" r="1.800"/><circle cx="72" cy="58" r="1.600"/></g>`;
const cookie = `${half}<g transform="matrix(-1 0 0 1 200 0)">${half}</g>`;

export default {
  id: 'fortune', name: 'Fortune Cookie',
  html: `<div class="body"><div class="slipway"><div class="fortune-slip" role="status"><span></span><small></small></div></div><button type="button" class="cookie"><svg viewBox="0 0 200 124" aria-hidden="true"><defs><linearGradient id="cookie-a" x2="0" y2="1"><stop offset="0" stop-color="#ffd58a"/><stop offset=".6" stop-color="#eda94a"/><stop offset="1" stop-color="#c97c2a"/></linearGradient><clipPath id="cookie-l"><polygon points="0 -4 ${crack} 0 130"/></clipPath><clipPath id="cookie-r"><polygon points="200 -4 ${crack} 200 130"/></clipPath></defs><g class="lefty"><g clip-path="url(#cookie-l)">${cookie}</g></g><g class="righty"><g clip-path="url(#cookie-r)">${cookie}</g></g><g class="whole">${cookie}</g></svg></button><p class="when"></p></div>`,
  run(card) {
    const $ = q => card.querySelector(q);
    const draw = () => {
      const open = store.get('fortune', null)?.day === dayKey(), { text, lucky } = fortuneFor(dayKey());
      card.classList.toggle('open-cookie', open);
      $('.fortune-slip span').textContent = open ? text : '';
      $('.fortune-slip small').textContent = open ? 'Lucky numbers ' + lucky.join('  ') : '';
      $('.cookie').setAttribute('aria-label', open ? 'Opened cookie' : 'Crack open today’s cookie');
      $('.cookie').disabled = open;
      $('.when').textContent = open ? 'A new cookie\ntomorrow' : 'Tap to crack today’s cookie';
    };
    $('.cookie').onclick = () => {
      store.set('fortune', { day: dayKey() });
      playTune({ notes: [320, 210, 150], voice: 'pluck', gap: 0.025, length: 0.07 });
      draw();
      if (!stillness()) $('.cookie svg').animate([0, -4, 4, -2, 0].map(x => ({ transform: `rotate(${x}deg)` })), 260);
    };
    draw();
    return { show: draw };
  },
};
