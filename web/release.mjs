// Lists the app's files in sw.js with a version made from their contents. Run it after any change: node web/release.mjs
import { createHash } from 'node:crypto';
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const here = new URL('./', import.meta.url);
const walk = folder => readdirSync(new URL(folder, here), { withFileTypes: true })
  .flatMap(entry => entry.isDirectory() ? walk(folder + entry.name + '/') : [folder + entry.name]);

export function stamped() {
  const files = [...walk('img/'), ...walk('js/'), ...walk('sound/'), 'app.css', 'index.html', 'manifest.webmanifest'].filter(name => !name.includes('/.')).sort();
  const worker = readFileSync(new URL('sw.js', here), 'utf8').replace(/^const VERSION = .*$/m, "const VERSION = '';").replace(/^const FILES = .*$/m, 'const FILES = [];');
  const hash = createHash('sha256').update(worker);
  for (const name of files) hash.update('\0' + name + '\0').update(readFileSync(new URL(name, here)));
  return worker.replace("const VERSION = '';", `const VERSION = '${hash.digest('hex').slice(0, 12)}';`)
    .replace('const FILES = [];', `const FILES = ${JSON.stringify(files)};`);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) writeFileSync(new URL('sw.js', here), stamped());
