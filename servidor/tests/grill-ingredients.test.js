import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeIngredient, normalizeIngredientGroup, normalizeQty, stockDelta, stockLevel } from '../src/grill/ingredients.js';

test('grupo e ingrediente normalizados', () => {
  assert.deepEqual(normalizeIngredientGroup({ name: '  Carnes  e  aves ' }), { name: 'Carnes e aves' });
  assert.throws(() => normalizeIngredientGroup({ name: ' ' }), /nome/);
  assert.deepEqual(normalizeIngredient({ name: ' Picanha ', unit: 'KG', groupId: 'g1', minStock: '2,5', cost: 45.9 }),
    { name: 'Picanha', unit: 'kg', groupId: 'g1', minStock: 2.5, cost: 45.9 });
  assert.deepEqual(normalizeIngredient({ name: 'Sal' }), { name: 'Sal', unit: 'un', groupId: null, minStock: 0, cost: 0 });
  assert.throws(() => normalizeIngredient({ name: 'X', unit: 'galão' }), /Unidade/);
  assert.throws(() => normalizeIngredient({ name: 'X', minStock: -1 }), /mínimo/);
  assert.throws(() => normalizeIngredient({ name: '' }), /nome/);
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
