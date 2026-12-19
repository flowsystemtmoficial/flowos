import test from 'node:test';
import assert from 'node:assert/strict';
import { categoryTypeFor, ledgerTotals, normalizeLedgerEntry, normalizeLedgerFilter } from '../src/grill/ledger.js';

test('normaliza o lançamento', () => {
  const e = normalizeLedgerEntry({ type: 'Expense', amount: '45.5', description: '  Conta  de luz ', category: ' Energia e água ', date: '2026-12-10' });
  assert.deepEqual(e, { type: 'expense', amount: 45.5, description: 'Conta de luz', category: 'Energia e água', date: '2026-12-10' });
  assert.equal(normalizeLedgerEntry({ type: 'income', amount: 10, description: 'A' }).date, null);
});

test('rejeita descrição vazia, valor zero, tipo e data inválidos', () => {
  const ok = { type: 'expense', amount: 10, description: 'A' };
  assert.throws(() => normalizeLedgerEntry({ ...ok, description: ' ' }), /descrição/);
  assert.throws(() => normalizeLedgerEntry({ ...ok, amount: 0 }), /maior que zero/);
  assert.throws(() => normalizeLedgerEntry({ ...ok, type: 'despesa' }), /Tipo/);
  assert.throws(() => normalizeLedgerEntry({ ...ok, date: '10/12/2026' }), /Data/);
});

test('filtro: período obrigatório, tipo e categoria opcionais', () => {
  assert.deepEqual(normalizeLedgerFilter({ from: '2026-12-01', to: '2026-12-31' }), { from: '2026-12-01', to: '2026-12-31', type: null, category: null });
  assert.deepEqual(normalizeLedgerFilter({ from: '2026-12-01', to: '2026-12-31', type: 'income', category: ' Vendas ' }),
    { from: '2026-12-01', to: '2026-12-31', type: 'income', category: 'Vendas' });
  assert.throws(() => normalizeLedgerFilter({ from: '2026-12-31', to: '2026-12-01' }));
  assert.throws(() => normalizeLedgerFilter({ from: '2026-12-01', to: '2026-12-31', type: 'x' }));
});

test('totais e tipo da categoria', () => {
  assert.deepEqual(ledgerTotals([{ type: 'income', amount: '100.10' }, { type: 'expense', amount: 40 }, { type: 'expense', amount: '0.05' }, { type: 'outro', amount: 9 }]),
    { income: 100.1, expense: 40.05, balance: 60.05 });
  assert.equal(categoryTypeFor('income'), 'receita');
  assert.equal(categoryTypeFor('expense'), 'despesa');
});
