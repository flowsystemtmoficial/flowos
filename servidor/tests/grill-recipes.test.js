import test from 'node:test';
import assert from 'node:assert/strict';
import { marginOf, normalizeRecipe, recipeCost } from '../src/grill/recipes.js';

test('normaliza a ficha técnica', () => {
  assert.deepEqual(normalizeRecipe({ menuItemId: 'm1', items: [{ ingredientId: 'a', quantity: '0,25' }, { ingredientId: 'b', quantity: 2 }] }),
    { menuItemId: 'm1', items: [{ ingredientId: 'a', quantity: 0.25 }, { ingredientId: 'b', quantity: 2 }] });
  assert.deepEqual(normalizeRecipe({ menuItemId: 'm1' }), { menuItemId: 'm1', items: [] });
});

test('rejeita ficha inválida', () => {
  const ok = { ingredientId: 'a', quantity: 1 };
  assert.throws(() => normalizeRecipe({ items: [ok] }), /Produto/);
  assert.throws(() => normalizeRecipe({ menuItemId: 'm', items: [ok, ok] }), /repetido/);
  assert.throws(() => normalizeRecipe({ menuItemId: 'm', items: [{ ingredientId: 'a', quantity: 0 }] }), /maior que zero/);
  assert.throws(() => normalizeRecipe({ menuItemId: 'm', items: [{ ingredientId: '', quantity: 1 }] }), /Ingrediente/);
  assert.throws(() => normalizeRecipe({ menuItemId: 'm', items: Array.from({ length: 61 }, (_, i) => ({ ingredientId: `i${i}`, quantity: 1 })) }), /até 60/);
});

test('custo e margem', () => {
  assert.equal(recipeCost([{ quantity: 0.25, unit_cost: 40 }, { quantity: 2, unitCost: 1.5 }]), 13);
  assert.equal(recipeCost([]), 0);
  assert.deepEqual(marginOf(40, 13), { profit: 27, marginPercent: 67.5 });
  assert.deepEqual(marginOf(0, 5), { profit: -5, marginPercent: 0 });
});
