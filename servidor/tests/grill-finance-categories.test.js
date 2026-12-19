import test from 'node:test';
import assert from 'node:assert/strict';
import { DEFAULT_FINANCE_CATEGORIES, normalizeFinanceCategory } from '../src/grill/finance_categories.js';

test('normaliza nome e tipo', () => {
  assert.deepEqual(normalizeFinanceCategory({ name: '  Gás   de cozinha ', type: 'Despesa' }), { name: 'Gás de cozinha', type: 'despesa' });
});

test('rejeita nome vazio/longo e tipo inválido', () => {
  assert.throws(() => normalizeFinanceCategory({ name: ' ', type: 'despesa' }), /nome/);
  assert.throws(() => normalizeFinanceCategory({ name: 'x'.repeat(61), type: 'despesa' }), /até 60/);
  assert.throws(() => normalizeFinanceCategory({ name: 'A', type: 'outro' }), /Tipo/);
  assert.throws(() => normalizeFinanceCategory({ name: 'A' }), /Tipo/);
});

test('categorias padrão são válidas e sem repetição', () => {
  const names = new Set();
  for (const c of DEFAULT_FINANCE_CATEGORIES) {
    assert.deepEqual(normalizeFinanceCategory(c), c);
    assert.equal(names.has(c.name.toLowerCase()), false);
    names.add(c.name.toLowerCase());
  }
});
