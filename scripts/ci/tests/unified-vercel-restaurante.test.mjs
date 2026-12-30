import test from 'node:test';
import assert from 'node:assert/strict';
import { buildUnifiedVercelConfig } from '../unified-vercel.mjs';

const HOST = 'chefgrowth.fgaos.com.br';
const ofHost = (list) => list.filter((r) => r.has?.[0]?.value === HOST);

test('ChefGrowth: painel do dono em /app e app do garçom em /garcom', () => {
  const config = buildUnifiedVercelConfig();
  const rewrites = ofHost(config.rewrites);
  const index = (source) => rewrites.findIndex((r) => r.source === source);
  for (const source of ['/app', '/app/:path*']) {
    assert.match(rewrites[index(source)]?.destination ?? '', /^https:\/\/.+\/app/);
    assert.ok(index(source) < index('/(.*)'), `${source} precisa vir antes do curinga do app`);
  }
  assert.equal(rewrites[index('/garcom')]?.destination, '/grillflow/index.html');
  assert.deepEqual(
    ofHost(config.redirects).map((r) => [r.source, r.destination]),
    [['/restaurante', '/app'], ['/restaurante/:path*', '/app/:path*']],
  );
});
