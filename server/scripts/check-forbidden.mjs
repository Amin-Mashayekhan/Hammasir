// Fails if the host-agnostic core or the Durable Object reads the clock, uses Math.random, or sets
// timers. Plain Node, no grep, works on Windows and Unix. Matches are literal, comments included.

import { readdirSync, readFileSync, statSync } from 'node:fs';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const FORBIDDEN = ['Date.now', 'new Date(', 'Math.random', 'setTimeout', 'setInterval'];
const TARGETS = [join(root, 'src', 'core'), join(root, 'src', 'cloudflare', 'relay_object.ts')];

function walk(path, out) {
  const st = statSync(path);
  if (st.isDirectory()) {
    for (const name of readdirSync(path)) walk(join(path, name), out);
  } else if (/\.(ts|mts|cts|js|mjs|cjs)$/.test(path)) {
    out.push(path);
  }
  return out;
}

const files = TARGETS.flatMap((t) => walk(t, []));
if (files.length === 0) {
  console.error('check:forbidden: no files found (wrong directory?)');
  process.exit(1);
}

const problems = [];
for (const file of files) {
  const lines = readFileSync(file, 'utf8').split(/\r?\n/);
  lines.forEach((line, i) => {
    for (const word of FORBIDDEN) {
      if (line.includes(word)) problems.push(`${relative(root, file)}:${i + 1}: ${word}`);
    }
  });
}

if (problems.length > 0) {
  console.error('check:forbidden: forbidden calls found:');
  for (const p of problems) console.error('  ' + p);
  process.exit(1);
}
console.log(`check:forbidden: ok (${files.length} files)`);
