import test from 'node:test';
import assert from 'node:assert/strict';
import { entryTotal, normalizeEntry, weightedCost } from '../src/grill/stock_entries.js';

const item = { ingredientId: 'a', quantity: 2, unitCost: 10 };

test('normaliza a nota e calcula o total', () => {
  const e = normalizeEntry({ number: ' 123 ', supplierId: 's1', issueDate: '2026-12-10', items: [item, { ingredientId: 'b', quantity: '0,5', unitCost: '4' }] });
  assert.equal(e.number, '123');
  assert.equal(e.total, 22);
  assert.equal(e.issueDate, '2026-12-10');
  assert.equal(e.supplierId, 's1');
  assert.match(normalizeEntry({ items: [item] }).issueDate, /^\d{4}-\d{2}-\d{2}$/);
  assert.equal(normalizeEntry({ items: [{ ingredientId: 'a', quantity: 1 }] }).items[0].unitCost, 0);
});

test('rejeita nota inválida', () => {
  assert.throws(() => normalizeEntry({ items: [] }), /ao menos um/);
  assert.throws(() => normalizeEntry({ items: [item, item] }), /repetido/);
  assert.throws(() => normalizeEntry({ items: [{ ingredientId: 'a', quantity: 0 }] }), /maior que zero/);
  assert.throws(() => normalizeEntry({ items: [{ ingredientId: '', quantity: 1 }] }), /Ingrediente/);
  assert.throws(() => normalizeEntry({ items: [{ ingredientId: 'a', quantity: 1, unitCost: -1 }] }), /Custo/);
  assert.throws(() => normalizeEntry({ items: [item], issueDate: '10/12/2026' }), /Data/);
  assert.throws(() => normalizeEntry({ items: [item], number: 'x'.repeat(31) }), /30/);
});

test('custo médio ponderado', () => {
  assert.equal(weightedCost(10, 5, 10, 7), 6);
  assert.equal(weightedCost(0, 5, 4, 8), 8);
  assert.equal(weightedCost(-3, 5, 4, 8), 8);
  assert.equal(weightedCost(1, 10, 2, 4), 6);
  assert.equal(entryTotal([{ quantity: 1.5, unitCost: 3.33 }]), 5);
});
