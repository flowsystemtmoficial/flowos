import test from 'node:test';
import assert from 'node:assert/strict';
import { applyOptionPriceChanges, canBulkEditPrices, normalizeBulkPrices } from '../src/grill/price_adjust.js';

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

test('aceita preço de variação de grupo e o último valor vale', () => {
  const out = normalizeBulkPrices([
    { id: 'a', preco: 5 },
    { groupId: 'g1', optionNome: '700ml', preco: 16.004 },
    { groupId: 'g1', optionNome: ' 700ML ', preco: 17 },
  ]);
  assert.deepEqual(out, [{ id: 'a', preco: 5 }, { groupId: 'g1', optionNome: '700ML', preco: 17 }]);
  assert.throws(() => normalizeBulkPrices([{ groupId: 'g1', optionNome: '', preco: 1 }]));
  assert.throws(() => normalizeBulkPrices([{ groupId: 'g1', optionNome: 'x', preco: -2 }]));
});

test('applyOptionPriceChanges altera só a opção pedida e devolve os produtos do grupo', () => {
  const groups = [{ id: 'g1', opcoes: [{ nome: '300ml', preco: 15 }, { nome: '700ml', preco: 16 }], produtoIds: [1, 2] }];
  const out = applyOptionPriceChanges(groups, [{ groupId: 'g1', optionNome: '700ml', preco: 20 }]);
  assert.deepEqual(out, [{ id: 'g1', opcoes: [{ nome: '300ml', preco: 15 }, { nome: '700ml', preco: 20 }], produtoIds: ['1', '2'] }]);
  assert.equal(groups[0].opcoes[1].preco, 16);
  assert.throws(() => applyOptionPriceChanges(groups, [{ groupId: 'zz', optionNome: 'x', preco: 1 }]));
  assert.throws(() => applyOptionPriceChanges(groups, [{ groupId: 'g1', optionNome: '1l', preco: 1 }]));
});

test('só administradores alteram preços', () => {
  assert.equal(canBulkEditPrices('grill_admin'), true);
  assert.equal(canBulkEditPrices('grill_caixa'), false);
  assert.equal(canBulkEditPrices(undefined), false);
});
