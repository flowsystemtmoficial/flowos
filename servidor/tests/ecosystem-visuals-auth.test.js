import test from 'node:test';
import assert from 'node:assert/strict';
import jwt from 'jsonwebtoken';
import { pool } from '../src/db.js';
import { JWT_SECRET } from '../src/routes/convex_emu_core.js';
import { trackerMutations } from '../src/routes/tracker_routes.js';

const save = trackerMutations['system:updateEcosystemVisuals'];
const args = { ecosystem: 'barber_flow', logoUrl: 'https://exemplo.test/logo.png' };
const reqWith = token => ({ headers: token ? { authorization: `Bearer ${token}` } : {} });
const tokenFor = (role, secret = JWT_SECRET) => jwt.sign({ sub: '1', role }, secret);

test('updateEcosystemVisuals recusa com 401 e não grava', async (t) => {
  const query = t.mock.method(pool, 'query', async () => ({ rows: [] }));
  const refused = {
    'sem token': null,
    'token inválido': 'lixo',
    'assinado com outra chave': tokenFor('flowos_admin', 'outra-chave'),
  };
  for (const role of ['barber_admin', 'grill_admin', 'tracker_client', 'fitflow_admin', 'bioflow_admin', 'corretorlink_admin', 'imobgrowth_admin']) {
    refused[role] = tokenFor(role);
  }
  for (const [caso, token] of Object.entries(refused)) {
    await assert.rejects(() => save(reqWith(token), args), err => err.statusCode === 401, caso);
  }
  assert.equal(query.mock.callCount(), 0);
});

test('updateEcosystemVisuals grava para admin da plataforma', async (t) => {
  const query = t.mock.method(pool, 'query', async () => ({ rows: [] }));
  for (const role of ['flowos_admin', 'alinhamento_admin']) {
    assert.equal(await save(reqWith(tokenFor(role)), args), true, role);
  }
  assert.equal(query.mock.callCount(), 2);
});
