import test from 'node:test';
import assert from 'node:assert/strict';
import { requireGrillPlatformAdmin, grillMutations, grillQueries } from '../src/routes/grill_routes.js';

const reqWith = token => ({ headers: token ? { authorization: `Bearer ${token}` } : {} });

test('handlers de plataforma recusam chamada sem autenticação', async () => {
  const anon = reqWith(null);
  for (const [map, name] of [
    [grillMutations, 'grill:removeOrganization'],
    [grillMutations, 'grill:createOrganization'],
    [grillMutations, 'grill:createUser'],
    [grillQueries, 'grill:listOrganizations'],
    [grillQueries, 'grill:adminListRestaurants'],
  ]) {
    await assert.rejects(() => map[name](anon, { id: 'x', name: 'x', slug: 'x', email: 'x' }), /administrador da plataforma/, name);
  }
});

test('requireGrillPlatformAdmin recusa token inválido com 403', async () => {
  await assert.rejects(
    () => requireGrillPlatformAdmin(reqWith('lixo')),
    err => err.statusCode === 403,
  );
});
