// `make check`: a syntax check of every JavaScript file, with no dependencies.
// It is a floor, not a linter. When the project adds ESLint or TypeScript, point the "check"
// script in package.json at them (for example "eslint . && tsc --noEmit") and delete this file.
import { spawnSync } from 'node:child_process';
import { readdirSync } from 'node:fs';
import { join } from 'node:path';

const SKIP = new Set(['node_modules', '.git', 'dist', 'build', 'coverage']);
const files = [];
(function walk(dir) {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    if (SKIP.has(entry.name)) continue;
    const path = join(dir, entry.name);
    if (entry.isDirectory()) walk(path);
    else if (/\.(mjs|cjs|js)$/.test(entry.name)) files.push(path);
  }
})('.');

let failed = 0;
for (const file of files) {
  const result = spawnSync(process.execPath, ['--check', file], { encoding: 'utf8' });
  if (result.status !== 0) {
    failed += 1;
    process.stderr.write(result.stderr);
  }
}
console.log(`${files.length} file(s) checked, ${failed} with syntax errors`);
process.exit(failed ? 1 : 0);
