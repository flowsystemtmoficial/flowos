import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { createRequire } from 'node:module';
import { root } from '../affected.mjs';

function fixture(t) {
  const fixtureRoot = path.join(root, 'scripts/ci');
  const directory = fs.mkdtempSync(path.join(fixtureRoot, '.tmp-assets-'));
  t.after(() => {
    assert.ok(path.resolve(directory).startsWith(path.resolve(fixtureRoot) + path.sep + '.tmp-assets-'));
    fs.rmSync(directory, { recursive: true, force: true });
  });
  const files = {
    'scripts/filter_assets.js': fs.readFileSync(path.join(root, 'frontend/scripts/filter_assets.js')),
    'pubspec.yaml': 'name: fixture\nflutter:\n  assets:\n    - assets/capas/\n    - assets/capas/grillflow/\n    - assets/capas/fitflow/\n    - assets/images/\n    - assets/fonts/\n',
    'assets/capas/fitflow/ct.png': 'fitflow',
    'assets/capas/grillflow/menu.png': 'grillflow',
    'assets/images/logo.png': 'logo',
    'assets/fonts/brand.ttf': 'font',
  };
  for (const [name, content] of Object.entries(files)) {
    fs.mkdirSync(path.dirname(path.join(directory, name)), { recursive: true });
    fs.writeFileSync(path.join(directory, name), content);
  }
  const run = flavor => {
    const script = path.join(directory, 'scripts/filter_assets.js');
    class Exit extends Error { constructor(status) { super('Script exit'); this.status = status; } }
    try {
      vm.runInNewContext(fs.readFileSync(script, 'utf8'), {
        require: createRequire(script), __dirname: path.dirname(script),
        process: { argv: [process.execPath, script, flavor], env: {}, pid: process.pid, kill: process.kill, exit: status => { throw new Exit(status); } },
        console: { log() {}, warn() {}, error() {} },
      }, { filename: script });
      return { status: 0 };
    } catch (error) {
      return error instanceof Exit ? { status: error.status } : { status: 1, stderr: error.stack };
    }
  };
  return { directory, files, run };
}

test('FitFlow asset filtering and restore preserve original files and pubspec', t => {
  const { directory, files, run } = fixture(t);
  const filtered = run('fitflow');
  assert.equal(filtered.status, 0, filtered.stderr);
  assert.equal(fs.existsSync(path.join(directory, 'assets/capas/grillflow/menu.png')), false);
  assert.equal(fs.existsSync(path.join(directory, 'assets/capas/fitflow/ct.png')), true);
  assert.equal(fs.existsSync(path.join(directory, 'assets/fonts/brand.ttf')), true);
  const restored = run('restore');
  assert.equal(restored.status, 0, restored.stderr);
  for (const [name, content] of Object.entries(files)) {
    assert.deepEqual(fs.readFileSync(path.join(directory, name)), Buffer.from(content));
  }
  assert.equal(fs.existsSync(path.join(directory, '.asset_filter.lock')), false);
  assert.equal(fs.existsSync(path.join(directory, 'pubspec.yaml.bak')), false);
});

test('unknown asset flavor fails without changing the source tree', t => {
  const { directory, files, run } = fixture(t);
  assert.equal(run('typo').status, 1);
  for (const [name, content] of Object.entries(files)) {
    assert.deepEqual(fs.readFileSync(path.join(directory, name)), Buffer.from(content));
  }
  assert.equal(fs.existsSync(path.join(directory, '.asset_filter_stash')), false);
});
