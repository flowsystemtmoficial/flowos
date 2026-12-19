import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeDeliveryArea } from '../src/grill/delivery_areas.js';
import { isStoreAdminRole } from '../src/grill/store_admin.js';

test('normaliza nome, taxa e pedido mínimo', () => {
  const a = normalizeDeliveryArea({ name: '  Centro   Velho ', fee: '5,00'.replace(',', '.'), minOrder: 20.256, etaMinutes: 40 });
  assert.deepEqual(a, { name: 'Centro Velho', fee: 5, minOrder: 20.26, etaMinutes: 40 });
});

test('taxa, mínimo e tempo são opcionais', () => {
  const a = normalizeDeliveryArea({ name: 'Cruzeiro' });
  assert.deepEqual(a, { name: 'Cruzeiro', fee: 0, minOrder: 0, etaMinutes: null });
});

test('rejeita nome vazio/longo e valores inválidos', () => {
  assert.throws(() => normalizeDeliveryArea({ name: '  ' }));
  assert.throws(() => normalizeDeliveryArea({ name: 'x'.repeat(81) }));
  assert.throws(() => normalizeDeliveryArea({ name: 'A', fee: -1 }));
  assert.throws(() => normalizeDeliveryArea({ name: 'A', minOrder: 'abc' }));
  assert.throws(() => normalizeDeliveryArea({ name: 'A', etaMinutes: 1.5 }));
  assert.throws(() => normalizeDeliveryArea({ name: 'A', etaMinutes: 9999 }));
});

test('só administradores gerenciam a loja', () => {
  assert.equal(isStoreAdminRole('grill_admin'), true);
  assert.equal(isStoreAdminRole('grill_caixa'), false);
});
