import test from 'node:test';
import assert from 'node:assert/strict';
import { matchesPayableFilter, normalizePayable, payableStatus, remaining, validatePayment } from '../src/grill/payables.js';

test('normaliza a conta a pagar', () => {
  const p = normalizePayable({ description: '  Gás  da cozinha ', amount: '120.5', dueDate: '2026-12-30', category: 'Gás', supplierId: 's1' });
  assert.deepEqual(p, { description: 'Gás da cozinha', amount: 120.5, dueDate: '2026-12-30', category: 'Gás', notes: '', supplierId: 's1' });
  assert.equal(normalizePayable({ description: 'A', amount: 1, dueDate: '2026-12-30' }).supplierId, null);
});

test('rejeita descrição vazia, valor zero e vencimento inválido', () => {
  const ok = { description: 'A', amount: 10, dueDate: '2026-12-30' };
  assert.throws(() => normalizePayable({ ...ok, description: ' ' }), /descrição/);
  assert.throws(() => normalizePayable({ ...ok, amount: 0 }), /maior que zero/);
  assert.throws(() => normalizePayable({ ...ok, amount: -5 }));
  assert.throws(() => normalizePayable({ ...ok, dueDate: '30/12/2026' }), /Vencimento/);
});

test('status: pago, vencido ou aberto', () => {
  const today = '2026-12-19';
  assert.equal(payableStatus({ amount: 100, amount_paid: 100, due_date: '2026-01-01' }, today), 'pago');
  assert.equal(payableStatus({ amount: 100, amount_paid: 40, due_date: '2026-12-18' }, today), 'vencido');
  assert.equal(payableStatus({ amount: 100, amount_paid: 0, due_date: '2026-12-19' }, today), 'aberto');
  assert.equal(remaining({ amount: '100.00', amount_paid: '40.10' }), 59.9);
});

test('filtro "aberto" inclui vencidas; "vencido" só as vencidas', () => {
  const today = '2026-12-19';
  const late = { amount: 10, amount_paid: 0, due_date: '2026-12-01' };
  const ok = { amount: 10, amount_paid: 0, due_date: '2026-12-31' };
  const paid = { amount: 10, amount_paid: 10, due_date: '2026-12-01' };
  assert.deepEqual([late, ok, paid].map((r) => matchesPayableFilter(r, 'aberto', today)), [true, true, false]);
  assert.deepEqual([late, ok, paid].map((r) => matchesPayableFilter(r, 'vencido', today)), [true, false, false]);
  assert.deepEqual([late, ok, paid].map((r) => matchesPayableFilter(r, 'pago', today)), [false, false, true]);
  assert.equal(matchesPayableFilter(paid, undefined, today), true);
  assert.throws(() => matchesPayableFilter(paid, 'xpto', today));
});

test('pagamento: positivo e até o saldo', () => {
  const row = { amount: 100, amount_paid: 30 };
  assert.equal(validatePayment(row, 70), 70);
  assert.equal(validatePayment(row, '20.5'), 20.5);
  assert.throws(() => validatePayment(row, 70.01), /saldo/);
  assert.throws(() => validatePayment(row, 0), /Informe/);
  assert.throws(() => validatePayment({ amount: 10, amount_paid: 10 }, 1), /já está paga/);
});
