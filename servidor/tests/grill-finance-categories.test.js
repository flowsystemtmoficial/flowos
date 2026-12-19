import test from 'node:test';
import assert from 'node:assert/strict';
import { DEFAULT_FINANCE_CATEGORIES, normalizeFinanceCategory, normalizeCategoryColor } from '../src/grill/finance_categories.js';

test('normaliza a cor da categoria', () => {
  assert.equal(normalizeCategoryColor('#FF0000'), '#ff0000');
  assert.equal(normalizeCategoryColor('  '), null);
  assert.equal(normalizeCategoryColor(undefined), null);
  assert.throws(() => normalizeCategoryColor('red'), /Cor inválida/);
  assert.throws(() => normalizeCategoryColor('#fff'), /Cor inválida/);
});

test('normaliza nome e tipo', () => {
  assert.deepEqual(normalizeFinanceCategory({ name: '  Gás   de cozinha ', type: 'Despesa' }), { name: 'Gás de cozinha', type: 'despesa', dreGroup: null });
  assert.equal(normalizeFinanceCategory({ name: 'Juros', type: 'despesa', dreGroup: 'financeiras' }).dreGroup, 'financeiras');
  assert.throws(() => normalizeFinanceCategory({ name: 'A', type: 'despesa', dreGroup: 'xyz' }), /DRE/);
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
    assert.deepEqual(normalizeFinanceCategory(c), { ...c, dreGroup: c.dreGroup ?? null });
    assert.equal(names.has(c.name.toLowerCase()), false);
    names.add(c.name.toLowerCase());
  }
});
