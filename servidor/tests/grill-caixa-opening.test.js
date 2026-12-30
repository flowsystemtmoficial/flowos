import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeCaixaId, normalizeOpenedAt, openingComparison } from '../src/grill/caixa_opening.js';

test('diferença usa o dinheiro contado no último fechamento', () => {
  const last = { current_balance: '140.50', closing_counted: [{ method: 'Dinheiro', amount: 120 }] };
  assert.deepEqual(openingComparison(100, last), { previousBalance: 120, openingDifference: -20 });
});

test('sem contagem usa o saldo; sem histórico não registra', () => {
  assert.deepEqual(openingComparison(140.5, { current_balance: '140.50' }), { previousBalance: 140.5, openingDifference: 0 });
  assert.deepEqual(openingComparison(100, undefined), { previousBalance: null, openingDifference: null });
});

test('id e hora do PDV são validados', () => {
  const now = Date.parse('2026-12-31T03:00:00Z');
  assert.equal(normalizeCaixaId('abc'), null);
  assert.equal(normalizeCaixaId('0F8FAD5B-D9CB-469F-A165-70867728950E'), '0f8fad5b-d9cb-469f-a165-70867728950e');
  assert.equal(normalizeOpenedAt(now - 3600_000, now), now - 3600_000);
  assert.equal(normalizeOpenedAt(now + 3600_000, now), null);
  assert.equal(normalizeOpenedAt(now - 8 * 86_400_000, now), null);
});
