/** Reads JSON from a public service. Nothing personal is sent beyond the request itself. */
export async function getJSON(address) {
  const response = await fetch(address, { signal: AbortSignal.timeout(12_000), credentials: 'omit', referrerPolicy: 'no-referrer' });
  if (!response.ok) throw new Error('HTTP ' + response.status);
  return response.json();
}

/** Loads again only when the last reading is old enough, and waits less after a failure. */
export class Refresher {
  #next = 0;
  #run = 0;
  #busy = false;
  constructor(load, every, retry) { Object.assign(this, { load, every, retry }); }
  /** Forgets the last reading's age, and ignores any answer still on its way. */
  reset() { this.#next = 0; this.#run += 1; this.#busy = false; }
  async refresh() {
    if (this.#busy || Date.now() < this.#next) return;
    const run = this.#run;
    this.#busy = true;
    const current = () => run === this.#run;
    let worked = false;
    try { worked = await this.load(current); } catch { /* The card already shows that it failed. */ }
    if (!current()) return;
    this.#busy = false;
    this.#next = Date.now() + (worked ? this.every : this.retry);
  }
}
