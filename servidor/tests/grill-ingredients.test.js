import test from 'node:test';
import assert from 'node:assert/strict';
import { estimatedStock } from '../src/grill/recipes.js';
import { assertValidParent, normalizeIngredient, normalizeIngredientGroup, normalizeQty, stockDelta, stockLevel } from '../src/grill/ingredients.js';

test('árvore de grupos: pai, CMV e ciclos', () => {
  assert.deepEqual(normalizeIngredientGroup({ name: 'Gado', parentId: 'a', composesCmv: false }),
    { name: 'Gado', parentId: 'a', composesCmv: false });
  const groups = [{ id: 'a', parentId: null }, { id: 'b', parentId: 'a' }, { id: 'c', parentId: 'b' }];
  assert.doesNotThrow(() => assertValidParent(groups, 'c', 'a'));
  assert.doesNotThrow(() => assertValidParent(groups, 'x', null));
  assert.throws(() => assertValidParent(groups, 'a', 'a'), /dele mesmo/);
  assert.throws(() => assertValidParent(groups, 'a', 'c'), /descendente/);
  assert.throws(() => assertValidParent(groups, 'x', 'zzz'), /pai/);
});

test('grupo e ingrediente normalizados', () => {
  assert.deepEqual(normalizeIngredientGroup({ name: '  Carnes  e  aves ' }), { name: 'Carnes e aves', parentId: null, composesCmv: true });
  assert.throws(() => normalizeIngredientGroup({ name: ' ' }), /nome/);
  assert.deepEqual(normalizeIngredient({ name: ' Picanha ', unit: 'KG', groupId: 'g1', minStock: '2,5', cost: 45.9 }),
    { name: 'Picanha', unit: 'kg', groupId: 'g1', supplierId: null, minStock: 2.5, cost: 45.9 });
  assert.deepEqual(normalizeIngredient({ name: 'Sal' }), { name: 'Sal', unit: 'un', groupId: null, supplierId: null, minStock: 0, cost: 0 });
  assert.throws(() => normalizeIngredient({ name: 'X', unit: 'galão' }), /Unidade/);
  assert.throws(() => normalizeIngredient({ name: 'X', minStock: -1 }), /mínimo/);
  assert.throws(() => normalizeIngredient({ name: '' }), /nome/);
});

test('fornecedor do ingrediente é opcional', () => {
  assert.equal(normalizeIngredient({ name: 'Sal', supplierId: 's1' }).supplierId, 's1');
  assert.equal(normalizeIngredient({ name: 'Sal', supplierId: '' }).supplierId, null);
});

test('estoque estimado da ficha', () => {
  assert.deepEqual(estimatedStock(0, null), { stockControlled: false, stock: 0 });
  assert.deepEqual(estimatedStock(2, 12.9999), { stockControlled: true, stock: 12.999 });
  assert.deepEqual(estimatedStock(1, -54.55), { stockControlled: true, stock: -54.55 });
});

test('quantidade com 3 casas', () => {
  assert.equal(normalizeQty('1,2345', 'Q'), 1.235);
  assert.throws(() => normalizeQty('abc', 'Q'));
  assert.throws(() => normalizeQty(-1, 'Q'));
});

test('nível do estoque', () => {
  assert.equal(stockLevel({ current_stock: 0, min_stock: 0 }), 'zerado');
  assert.equal(stockLevel({ current_stock: 2, min_stock: 2 }), 'baixo');
  assert.equal(stockLevel({ current_stock: 3, min_stock: 2 }), 'ok');
  assert.equal(stockLevel({ current_stock: 3, min_stock: 0 }), 'ok');
});

test('movimentação: entrada, saída e ajuste', () => {
  assert.deepEqual(stockDelta(5, { mode: 'entrada', quantity: 2.5 }), { mode: 'entrada', delta: 2.5, balance: 7.5, notes: '' });
  assert.deepEqual(stockDelta(5, { mode: 'saida', quantity: 5, notes: ' perda ' }), { mode: 'saida', delta: -5, balance: 0, notes: 'perda' });
  assert.deepEqual(stockDelta(5, { mode: 'ajuste', quantity: 3 }), { mode: 'ajuste', delta: -2, balance: 3, notes: '' });
  assert.throws(() => stockDelta(5, { mode: 'saida', quantity: 6 }), /insuficiente/);
  assert.throws(() => stockDelta(5, { mode: 'entrada', quantity: 0 }), /quantidade/);
  assert.throws(() => stockDelta(5, { mode: 'ajuste', quantity: 5 }), /não altera/);
  assert.throws(() => stockDelta(5, { mode: 'x', quantity: 1 }), /inválido/);
});
