import test from 'node:test';
import assert from 'node:assert/strict';
import { requireGrillPlatformAdmin, GRILL_PLATFORM_ADMIN_ROLES, grillMutations, grillQueries } from '../src/routes/grill_routes.js';

const reqWith = token => ({ headers: token ? { authorization: `Bearer ${token}` } : {} });

test('handlers de plataforma recusam chamada sem autenticação', async () => {
  const anon = reqWith(null);
  for (const [map, name] of [
    [grillMutations, 'grill:removeOrganization'],
    [grillMutations, 'grill:createOrganization'],
    [grillMutations, 'grill:createUser'],
    [grillMutations, 'grill:adminResetPassword'],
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

test('papéis de plataforma: alinhamento_admin (Triforce) entra; admin de restaurante não', () => {
  for (const role of ['admin', 'flowos_admin', 'alinhamento_admin']) assert.ok(GRILL_PLATFORM_ADMIN_ROLES.has(role), role);
  for (const role of ['grill_admin', 'owner', 'employee', 'imobgrowth_admin', null]) assert.ok(!GRILL_PLATFORM_ADMIN_ROLES.has(role), String(role));
});
