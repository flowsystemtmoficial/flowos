import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { installerFileName, isValidVersion, readInstaller, pruneInstallers } from '../src/desktop/installer.js';

const tmp = () => fs.mkdtempSync(path.join(os.tmpdir(), 'inst-'));

test('nome e validação da versão', () => {
  assert.equal(installerFileName('braga', '1.0.8'), 'GrillFlow-braga-1.0.8-Setup.exe');
  assert.ok(isValidVersion('1.0.8'));
  assert.ok(!isValidVersion('1.0'));
  assert.ok(!isValidVersion('1.0.8; rm'));
  assert.ok(!isValidVersion(undefined));
});

test('readInstaller devolve o mais novo e ignora outros slugs e arquivos', () => {
  const d = tmp();
  fs.writeFileSync(path.join(d, 'GrillFlow-braga-1.0.5-Setup.exe'), 'a');
  fs.writeFileSync(path.join(d, 'GrillFlow-braga-1.0.10-Setup.exe'), 'abc');
  fs.writeFileSync(path.join(d, 'GrillFlow-outro-9.9.9-Setup.exe'), 'x');
  fs.writeFileSync(path.join(d, '.upload-1.part'), 'x');
  const r = readInstaller(d, 'braga');
  assert.equal(r.version, '1.0.10');
  assert.equal(r.name, 'GrillFlow-braga-1.0.10-Setup.exe');
  assert.equal(r.bytes, 3);
  assert.equal(readInstaller(d, 'nada'), null);
  assert.equal(readInstaller(path.join(d, 'nao-existe'), 'braga'), null);
});

test('pruneInstallers mantém só o escolhido e não mexe em outros slugs', () => {
  const d = tmp();
  for (const n of ['GrillFlow-braga-1.0.5-Setup.exe', 'GrillFlow-braga-1.0.6-Setup.exe', 'GrillFlow-outro-1.0.0-Setup.exe', 'leia-me.txt']) {
    fs.writeFileSync(path.join(d, n), 'x');
  }
  pruneInstallers(d, 'braga', 'GrillFlow-braga-1.0.6-Setup.exe');
  assert.deepEqual(fs.readdirSync(d).sort(), ['GrillFlow-braga-1.0.6-Setup.exe', 'GrillFlow-outro-1.0.0-Setup.exe', 'leia-me.txt']);
});
