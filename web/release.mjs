// Lists the app's files in sw.js with a version made from their contents. Run it after any change: node web/release.mjs
import { createHash } from 'node:crypto';
import { readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const here = new URL('./', import.meta.url);
const walk = folder => readdirSync(new URL(folder, here), { withFileTypes: true })
  .flatMap(entry => entry.isDirectory() ? walk(folder + entry.name + '/') : [folder + entry.name]);

/** The files that download later, with their sizes, for Use offline. */
export const listed = () => `// The files that aren't downloaded with the app, and their sizes. Written by release.mjs.
export const files = ${JSON.stringify(['extras/', 'materials/', 'stems/'].flatMap(walk).filter(name => !name.includes('/.')).sort().map(name => [name, statSync(new URL(name, here)).size]))};
`;

export function stamped() {
  const files = [...walk('fonts/').filter(name => name.endsWith('.woff2')), ...walk('img/'), ...walk('js/'), ...walk('sound/'), 'app.css', 'index.html', 'manifest.webmanifest'].filter(name => !name.includes('/.')).sort();
  const worker = readFileSync(new URL('sw.js', here), 'utf8').replace(/^const VERSION = .*$/m, "const VERSION = '';").replace(/^const FILES = .*$/m, 'const FILES = [];').replace(/^const STEMS = .*$/m, "const STEMS = '';").replace(/^const MATERIALS = .*$/m, "const MATERIALS = '';").replace(/^const EXTRAS = .*$/m, "const EXTRAS = '';");
  const digest = (hash, names) => {
    for (const name of names) hash.update('\0' + name + '\0').update(readFileSync(new URL(name, here)));
    return hash.digest('hex').slice(0, 12);
  };
  return worker.replace("const VERSION = '';", `const VERSION = '${digest(createHash('sha256').update(worker), files)}';`)
    .replace('const FILES = [];', `const FILES = ${JSON.stringify(files)};`)
    // The music, theme materials and some cards' files are too big to download with the app, so each has a version of its own.
    .replace("const STEMS = '';", `const STEMS = '${digest(createHash('sha256'), walk('stems/').sort())}';`)
    .replace("const MATERIALS = '';", `const MATERIALS = '${digest(createHash('sha256'), walk('materials/').sort())}';`)
    .replace("const EXTRAS = '';", `const EXTRAS = '${digest(createHash('sha256'), walk('extras/').sort())}';`);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  // The list is one of the app's files, so it comes first.
  writeFileSync(new URL('js/offlinefiles.js', here), listed());
  writeFileSync(new URL('sw.js', here), stamped());
}
