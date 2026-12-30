import test from 'node:test';
import assert from 'node:assert/strict';
import {
  GRILL_PERMISSION_GROUPS,
  GRILL_PERMISSION_KEYS,
  isGrillOrgAdmin,
  normalizePermissions,
  parseStoredPermissions,
  validateNewPassword,
  restrictToOrgAdmin,
} from '../src/grill/employee_access.js';

test('null mantém o padrão do cargo', () => {
  assert.equal(normalizePermissions(null), null);
  assert.equal(normalizePermissions(undefined), null);
});

test('lista é deduplicada e só aceita chaves conhecidas', () => {
  assert.deepEqual(normalizePermissions(['Caixa', 'Mesas', 'Caixa']), ['Caixa', 'Mesas']);
  assert.deepEqual(normalizePermissions([]), []);
  assert.throws(() => normalizePermissions(['Caixa', 'Hackeado']), /desconhecida/);
  assert.throws(() => normalizePermissions('Caixa'), /inválidas/);
});

test('leitura do JSONB é tolerante', () => {
  assert.equal(parseStoredPermissions(null), null);
  assert.equal(parseStoredPermissions('lixo{'), null);
  assert.equal(parseStoredPermissions({ a: 1 }), null);
  assert.deepEqual(parseStoredPermissions('["Caixa","Nada"]'), ['Caixa']);
  assert.deepEqual(parseStoredPermissions(['Mesas']), ['Mesas']);
});

test('somente administradores da loja gerenciam usuários', () => {
  assert.equal(isGrillOrgAdmin('grill_admin'), true);
  assert.equal(isGrillOrgAdmin('grill_caixa'), false);
  assert.equal(isGrillOrgAdmin('grill_garcom'), false);
  assert.equal(isGrillOrgAdmin(null), false);
});

test('senha nova exige tamanho mínimo', () => {
  assert.equal(validateNewPassword('abc123'), 'abc123');
  assert.throws(() => validateNewPassword('123'), /6/);
  assert.throws(() => validateNewPassword(''), /6/);
});

test('chaves não se repetem entre grupos', () => {
  const all = Object.values(GRILL_PERMISSION_GROUPS).flat();
  assert.equal(all.length, GRILL_PERMISSION_KEYS.size);
});

test('gestão da loja só para administrador', async () => {
  const handlers = restrictToOrgAdmin(
    { 'grill:createMenuItem': async () => 'ok', 'grill:getEmployees': async () => 'ok' },
    async (req) => req.user,
  );
  const call = (path, role) => handlers[path]({ user: role && { role } }, {});
  assert.equal(await call('grill:createMenuItem', 'grill_admin'), 'ok');
  await assert.rejects(call('grill:createMenuItem', 'grill_garcom'), { statusCode: 403 });
  await assert.rejects(call('grill:createMenuItem', 'grill_caixa'), { statusCode: 403 });
  assert.equal(await call('grill:getEmployees', 'grill_garcom'), 'ok');
});
