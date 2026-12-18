import test from 'node:test';
import assert from 'node:assert/strict';
import {
  compareVersions,
  parseReleasesJson,
  parseLegacyReleases,
  summarizeFeed,
  versionFromPackageName,
} from '../src/desktop/feed.js';

const json = (...versions) =>
  JSON.stringify({
    Assets: versions.map(v => ({
      PackageId: 'com.fgaos.grillflow.braga',
      Version: v,
      Type: 'Full',
      FileName: `com.fgaos.grillflow.braga-${v}-full.nupkg`,
      Size: 100,
    })),
  });

test('compareVersions ordena numericamente, não por texto', () => {
  assert.equal(compareVersions('1.0.10', '1.0.9'), 1);
  assert.equal(compareVersions('1.0.5', '1.0.5'), 0);
  assert.equal(compareVersions('1.2.0', '1.10.0'), -1);
});

test('parseReleasesJson aceita BOM e descarta versões inválidas', () => {
  const text = '\uFEFF' + json('1.0.5', 'x.y');
  const pkgs = parseReleasesJson(text);
  assert.equal(pkgs.length, 1);
  assert.equal(pkgs[0].version, '1.0.5');
});

test('parseReleasesJson com texto inválido devolve vazio', () => {
  assert.deepEqual(parseReleasesJson('não é json'), []);
  assert.deepEqual(parseReleasesJson('{}'), []);
});

test('parseLegacyReleases lê o arquivo RELEASES antigo', () => {
  const text = '\uFEFFCA158E com.fgaos.grillflow.braga-1.0.5-full.nupkg 77030206';
  const [p] = parseLegacyReleases(text);
  assert.equal(p.version, '1.0.5');
  assert.equal(p.type, 'full');
  assert.equal(p.bytes, 77030206);
});

test('summarizeFeed escolhe a maior versão e marca datas pelos arquivos', () => {
  const files = [
    { name: 'com.fgaos.grillflow.braga-1.0.5-full.nupkg', bytes: 1, mtime: '2026-09-05T00:00:00.000Z' },
    { name: 'com.fgaos.grillflow.braga-1.0.6-full.nupkg', bytes: 1, mtime: '2026-12-18T00:00:00.000Z' },
  ];
  const s = summarizeFeed({ releasesJson: json('1.0.5', '1.0.6'), files });
  assert.equal(s.version, '1.0.6');
  assert.equal(s.publishedAt, '2026-12-18T00:00:00.000Z');
  assert.equal(s.broken, false);
  assert.deepEqual(s.history.map(h => h.version), ['1.0.6', '1.0.5']);
});

test('summarizeFeed marca feed quebrado quando o pacote não está na pasta', () => {
  const s = summarizeFeed({ releasesJson: json('1.0.6'), files: [{ name: 'RELEASES', bytes: 1, mtime: 'x' }] });
  assert.equal(s.version, '1.0.6');
  assert.equal(s.broken, true);
});

test('summarizeFeed sem nada publicado', () => {
  const s = summarizeFeed({ files: [] });
  assert.equal(s.version, null);
  assert.equal(s.broken, false);
  assert.deepEqual(s.history, []);
});

test('versionFromPackageName', () => {
  assert.equal(versionFromPackageName('com.fgaos.grillflow.braga-1.0.6-full.nupkg'), '1.0.6');
  assert.equal(versionFromPackageName('GrillFlow-braga-Setup.exe'), null);
});

test('isFeedFileName aceita feed Velopack e recusa instalador', async () => {
  const { isFeedFileName } = await import('../src/desktop/feed.js');
  for (const ok of ['x-1.0.6-full.nupkg', 'x-1.0.6-delta.nupkg', 'RELEASES', 'releases.win.json', 'assets.win.json']) {
    assert.equal(isFeedFileName(ok), true, ok);
  }
  for (const bad of ['GrillFlow-braga-Setup.exe', 'a.pdb', 'Portable.zip', '../../etc/passwd']) {
    assert.equal(isFeedFileName(bad), false, bad);
  }
});
