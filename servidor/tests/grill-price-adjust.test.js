import test from 'node:test';
import assert from 'node:assert/strict';
import { canBulkEditPrices, normalizeBulkPrices } from '../src/grill/price_adjust.js';

test('arredonda para centavos e remove ids repetidos (vale o último)', () => {
  const out = normalizeBulkPrices([
    { id: 'a', preco: 10.256 },
    { id: 'b', preco: '7' },
    { id: 'a', preco: 12 },
  ]);
  assert.deepEqual(out, [{ id: 'a', preco: 12 }, { id: 'b', preco: 7 }]);
});

test('rejeita lista vazia, preço negativo e não numérico', () => {
  assert.throws(() => normalizeBulkPrices([]));
  assert.throws(() => normalizeBulkPrices(null));
  assert.throws(() => normalizeBulkPrices([{ id: 'a', preco: -1 }]));
  assert.throws(() => normalizeBulkPrices([{ id: 'a', preco: 'abc' }]));
  assert.throws(() => normalizeBulkPrices([{ id: '', preco: 1 }]));
});

test('limita o tamanho do lote', () => {
  const big = Array.from({ length: 501 }, (_, i) => ({ id: `i${i}`, preco: 1 }));
  assert.throws(() => normalizeBulkPrices(big));
});

test('só administradores alteram preços', () => {
  assert.equal(canBulkEditPrices('grill_admin'), true);
  assert.equal(canBulkEditPrices('grill_caixa'), false);
  assert.equal(canBulkEditPrices(undefined), false);
});
