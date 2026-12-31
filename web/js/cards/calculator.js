import { el, icon, store } from '../ui.js';

/** A sum keeps the decimal places of its larger number. The rest is binary rounding. */
const places = (value, ...of) => Number(value.toFixed(Math.min(100, Math.max(0, 14 - Math.floor(Math.log10(Math.max(1e-80, ...of.map(Math.abs))))))));
const operations = { '+': (a, b) => places(a + b, a, b), '−': (a, b) => places(a - b, a, b), '×': (a, b) => a * b, '÷': (a, b) => b === 0 ? NaN : a / b };

/** Hides binary rounding, so 0.1 + 0.2 reads 0.3. */
export function tidy(value) {
  if (!Number.isFinite(value)) return 'Error';
  const near = Number(value.toPrecision(15));
  // Ten decimal places would lose a very small number, so it keeps ten digits instead.
  const rounded = Math.abs(near) < 1e-6 ? Number(near.toPrecision(10)) : Math.abs(near) < 1e9 ? Number(near.toFixed(10)) : near;
  return String(rounded === 0 ? 0 : rounded);
}

export class Calculator {
  display = '0'; expression = ''; history = [];
  #stored = null; #operation = null; #fresh = true;

  press(key) {
    if (key === 'C') { Object.assign(this, { display: '0', expression: '' }); this.#stored = this.#operation = null; this.#fresh = true; }
    else if (key === '=') this.#finish();
    else if (operations[key]) this.#prepare(key);
    else if (/^[0-9.]$/.test(key)) this.#type(key);
  }
  #type(key) {
    if (this.#fresh) {
      this.display = '0';
      if (!this.#operation) this.expression = '';
      this.#fresh = false;
    }
    if (key === '.') { if (!this.display.includes('.')) this.display += '.'; }
    else if (this.display === '0') this.display = key;
    // Fifteen digits is as many as a number here keeps exactly.
    else if (this.display.replace('.', '').length < 15) this.display += key;
  }
  #prepare(next) {
    if (this.#operation && !this.#fresh) this.#finish();
    const current = Number(this.display);
    if (Number.isNaN(current)) return;
    this.#stored = current;
    this.#operation = next;
    this.expression = `${tidy(current)} ${next}`;
    this.#fresh = true;
  }
  #finish() {
    if (!this.#operation || this.#fresh) return;
    const right = Number(this.display);
    this.expression = `${tidy(this.#stored)} ${this.#operation} ${tidy(right)}`;
    this.display = tidy(operations[this.#operation](this.#stored, right));
    this.history = [`${this.expression} = ${this.display}`, ...this.history].slice(0, 30);
    this.#stored = this.#operation = null;
    this.#fresh = true;
  }
}

const keys = ['7', '8', '9', '÷', '4', '5', '6', '×', '1', '2', '3', '−', '0', '.', '+', '='];
const names = { '÷': 'Divide', '×': 'Multiply', '−': 'Subtract', '+': 'Add', '=': 'Equals', '.': 'Decimal point', C: 'Clear' };
const button = key => `<button type="button" data-key="${key}" class="${/[=C]/.test(key) ? 'hot' : /[0-9.]/.test(key) ? '' : 'op'}"${names[key] ? ` aria-label="${names[key]}"` : ''}>${key}</button>`;

export default {
  id: 'calc', name: 'Calculator',
  html: `<div class="body">${button('C')}<div class="lcd"><button type="button" class="past" aria-label="Calculation history">${icon.clock}</button><span class="ex"></span><output></output></div>${keys.map(button).join('')}</div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const calculator = new Calculator();
    calculator.history = store.get('calc.history', []);
    const draw = () => {
      $('.ex').textContent = calculator.expression;
      $('output').textContent = calculator.display;
      $('output').classList.toggle('long', calculator.display.length > 10);
    };
    // Acts on the press itself, so quick two-thumb typing never drops a digit.
    const press = key => { calculator.press(key); if (key === '=') store.set('calc.history', calculator.history); draw(); };
    for (const node of card.querySelectorAll('[data-key]')) {
      node.addEventListener('pointerdown', event => { if (!event.button) press(node.dataset.key); });
      node.addEventListener('click', event => { if (event.detail === 0) press(node.dataset.key); });
    }
    $('.past').onclick = () => {
      const rows = calculator.history.map(line => { const row = el('<div class="opt sum"></div>'); row.textContent = line; return row; });
      const clear = el('<button type="button" class="opt accent">Clear history</button>');
      clear.onclick = () => { calculator.history = []; store.set('calc.history', []); app.close(); };
      app.sheet('Calculations', rows.length ? '' : 'No calculations yet.', rows.length ? [...rows, clear] : []);
    };
    draw();
    return {};
  },
};
