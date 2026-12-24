import test from 'node:test';
import assert from 'node:assert/strict';
import { buildUnifiedVercelConfig } from '../unified-vercel.mjs';

const IMOB = 'imobgrowth.fgaos.com.br';
const byHost = (rewrites, host) => rewrites.filter(r => r.has?.[0]?.value === host);

test('imobgrowth: landing da pagina na raiz e app Flutter em /app, antes do catch-all', () => {
  const { rewrites } = buildUnifiedVercelConfig();
  const imob = byHost(rewrites, IMOB);
  const idx = source => imob.findIndex(r => r.source === source);

  assert.equal(imob[idx('/')].destination, 'https://sites-three-beta.vercel.app/imobgrowth');
  assert.equal(imob[idx('/produtos')].destination, 'https://sites-three-beta.vercel.app/imobgrowth/produtos');
  assert.equal(imob[idx('/produtos/sites')].destination, 'https://sites-three-beta.vercel.app/imobgrowth/produtos/sites');
  for (const page of ['/produtos/app', '/planos', '/solucoes/imobiliaria', '/comparativo/portais', '/sobre', '/contato', '/comparativo', '/recursos/:slug', '/blog', '/blog/:slug']) {
    assert.equal(imob[idx(page)].destination, `https://sites-three-beta.vercel.app/imobgrowth${page}`);
  }
  assert.equal(imob[idx('/_next/:path*')].destination, 'https://sites-three-beta.vercel.app/_next/:path*');
  assert.equal(imob[idx('/app')].destination, '/imobgrowth/index.html');
  assert.equal(imob[idx('/app/')].destination, '/imobgrowth/index.html');

  // O primeiro match vence: as rotas da landing precisam vir antes das genéricas do Flutter.
  const catchAll = idx('/(.*)');
  const assets = idx('/(.*\\..*)');
  for (const source of ['/', '/produtos', '/produtos/sites', '/produtos/app', '/planos', '/_next/:path*', '/app', '/app/']) {
    assert.ok(idx(source) < assets && idx(source) < catchAll, `${source} deve vir antes do catch-all`);
  }
  // Assets do Flutter (main.dart.js etc.) continuam vindo da pasta do flavor.
  assert.equal(imob[assets].destination, '/imobgrowth/$1');
});

test('outros subdomínios continuam abrindo o Flutter na raiz', () => {
  const { rewrites } = buildUnifiedVercelConfig();
  const fit = byHost(rewrites, 'fitflow.fgaos.com.br');
  assert.deepEqual(
    fit.map(r => [r.source, r.destination]),
    [
      ['/', '/fitflow/index.html'],
      ['/(.*\\..*)', '/fitflow/$1'],
      ['/(.*)', '/fitflow/index.html'],
    ],
  );
});

test('grillflow white-label: curinga <slug>.fgaos.com.br vem depois dos hosts explícitos', () => {
  const { rewrites } = buildUnifiedVercelConfig();
  const wildcard = '^[a-z0-9-]+\\.fgaos\\.com\\.br$';
  const wl = byHost(rewrites, wildcard);
  assert.equal(wl.length, 3);
  assert.equal(wl[0].destination, '/grillflow/index.html');
  const re = new RegExp(wildcard);
  assert.ok(re.test('bragas.fgaos.com.br'));
  assert.ok(!re.test('x.fitflow.fgaos.com.br'));
  assert.ok(!re.test('fgaos.com.br'));
  const first = rewrites.findIndex(r => r.has?.[0]?.value === wildcard);
  for (const host of ['triforce.fgaos.com.br', 'grillflow.fgaos.com.br', 'imobgrowth.fgaos.com.br']) {
    assert.ok(rewrites.findIndex(r => r.has?.[0]?.value === host) < first, `${host} antes do curinga`);
  }
});
