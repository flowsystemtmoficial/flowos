import fs from 'node:fs';
import { spawnSync } from 'node:child_process';

// Integration suites require isolated databases and are deliberately separate.
const files = fs.readdirSync(new URL('../../tests/', import.meta.url))
  .filter(name => name.endsWith('.test.js') && !name.endsWith('.integration.test.js'))
  .sort().map(name => `tests/${name}`);
if (!files.length) throw new Error('No unit tests discovered');
const result = spawnSync(process.execPath, ['--test', ...files], { stdio: 'inherit', cwd: new URL('../../', import.meta.url) });
if (result.error) throw result.error;
process.exit(result.status ?? 1);
