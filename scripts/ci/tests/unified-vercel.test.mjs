import test from 'node:test';
import assert from 'node:assert/strict';
import { buildUnifiedVercelConfig } from '../unified-vercel.mjs';

const IMOB = 'imobgrowth.fgaos.com.br';
const byHost = (rewrites, host) => rewrites.filter(r => r.has?.[0]?.value === host);

test('imobgrowth: tudo na pagina (Next.js) e /app redireciona para /painel', () => {
  const { rewrites, redirects } = buildUnifiedVercelConfig();
  const imob = byHost(rewrites, IMOB);
  const idx = source => imob.findIndex(r => r.source === source);

  assert.equal(imob[idx('/')].destination, 'https://sites-three-beta.vercel.app/imobgrowth');
  assert.equal(imob[idx('/produtos')].destination, 'https://sites-three-beta.vercel.app/imobgrowth/produtos');
  assert.equal(imob[idx('/produtos/sites')].destination, 'https://sites-three-beta.vercel.app/imobgrowth/produtos/sites');
  for (const page of ['/produtos/app', '/planos', '/solucoes/imobiliaria', '/comparativo/portais', '/sobre', '/contato', '/comparativo', '/recursos/:slug', '/blog', '/blog/:slug', '/download']) {
    assert.equal(imob[idx(page)].destination, `https://sites-three-beta.vercel.app/imobgrowth${page}`);
  }
  assert.equal(imob[idx('/_next/:path*')].destination, 'https://sites-three-beta.vercel.app/_next/:path*');
  for (const path of ['/painel', '/painel/:path*', '/gestao', '/gestao/:path*', '/imoveis', '/imoveis/:path*']) {
    assert.equal(imob[idx(path)].destination, `https://sites-three-beta.vercel.app${path}`);
  }
  assert.deepEqual(
    byHost(redirects, IMOB).map(r => [r.source, r.destination]),
    [['/app', '/painel'], ['/app/:path*', '/painel']],
  );

  // O host se fecha antes do curinga do GrillFlow; arquivos e desconhecidos vêm da pagina.
  assert.equal(imob[idx('/(.*\\..*)')].destination, 'https://sites-three-beta.vercel.app/$1');
  assert.equal(imob[idx('/(.*)')].destination, 'https://sites-three-beta.vercel.app/imobgrowth');
  assert.equal(imob.at(-1).source, '/(.*)');

  // Sem Flutter web: nada aponta para a pasta do flavor e o service worker antigo é substituído.
  assert.ok(!imob.some(r => r.destination.startsWith('/imobgrowth/')));
  assert.equal(imob[idx('/flutter_service_worker.js')].destination, '/retired/flutter_service_worker.js');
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
