import test from 'node:test';
import assert from 'node:assert/strict';
import { buildUnifiedVercelConfig } from '../unified-vercel.mjs';

test('painel do restaurante vai para a pagina/ no host do ChefGrowth', () => {
  const { rewrites } = buildUnifiedVercelConfig();
  const chef = rewrites.filter((r) => r.has?.[0]?.value === 'chefgrowth.fgaos.com.br');
  const index = (source) => chef.findIndex((r) => r.source === source);
  for (const source of ['/restaurante', '/restaurante/:path*']) {
    assert.match(chef[index(source)]?.destination ?? '', /^https:\/\/.+\/restaurante/);
    assert.ok(index(source) < index('/(.*)'), `${source} precisa vir antes do curinga do app`);
  }
});
