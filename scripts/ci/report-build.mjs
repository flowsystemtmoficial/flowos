import fs from 'node:fs';
import path from 'node:path';
import { root } from './affected.mjs';

const files = [];
function walk(directory) {
  for (const entry of fs.readdirSync(directory, { withFileTypes: true })) {
    const file = path.join(directory, entry.name);
    if (entry.isDirectory()) walk(file);
    else if (entry.isFile()) files.push({ file: path.relative(path.join(root, 'frontend/build/web'), file).replaceAll('\\', '/'), bytes: fs.statSync(file).size });
  }
}
walk(path.join(root, 'frontend/build/web'));
files.sort((a, b) => b.bytes - a.bytes);
const total = files.reduce((sum, item) => sum + item.bytes, 0);
const report = `### Web build: ${process.argv[2]}\n\n${files.length} files; ${(total / 1024 / 1024).toFixed(2)} MiB on disk (not compressed transfer size).\n\n| File | MiB |\n|---|---:|\n` +
  files.slice(0, 10).map(item => `| ${item.file} | ${(item.bytes / 1024 / 1024).toFixed(2)} |`).join('\n') + '\n';
console.log(report);
if (process.env.GITHUB_STEP_SUMMARY) fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, report);
