import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeOrder, normalizePaymentMethod, summarizePayments } from '../src/grill/payment_methods.js';

test('normaliza a forma de pagamento', () => {
  assert.deepEqual(normalizePaymentMethod({ name: '  Vale  Refeição ', type: 'Voucher' }), { name: 'Vale Refeição', type: 'voucher', active: true });
  assert.deepEqual(normalizePaymentMethod({ name: 'X' }), { name: 'X', type: 'other', active: true });
  assert.equal(normalizePaymentMethod({ name: 'X', active: false }).active, false);
  assert.throws(() => normalizePaymentMethod({ name: ' ' }), /nome/);
  assert.throws(() => normalizePaymentMethod({ name: 'X', type: 'bitcoin' }), /Tipo/);
  assert.throws(() => normalizePaymentMethod({ name: 'x'.repeat(61) }), /60/);
});

test('ordem: sem vazios nem repetidos', () => {
  assert.deepEqual(normalizeOrder(['a', 'b']), ['a', 'b']);
  assert.throws(() => normalizeOrder([]));
  assert.throws(() => normalizeOrder(['a', 'a']));
  assert.throws(() => normalizeOrder(['a', '']));
});

test('resumo por forma junta nomes iguais e calcula percentuais', () => {
  const s = summarizePayments([
    { payment_method_name: 'PIX', payment_type: 'pix', count: 2, total: '60.10' },
    { payment_method_name: 'pix', payment_type: 'pix', count: 1, total: 20 },
    { payment_method_name: 'Dinheiro', payment_type: 'cash', count: 3, total: 19.9 },
    { payment_method_name: null, payment_type: null, count: 1, total: 0 },
  ]);
  assert.equal(s.total, 100);
  assert.equal(s.count, 7);
  assert.equal(s.rows[0].method, 'PIX');
  assert.equal(s.rows[0].total, 80.1);
  assert.equal(s.rows[0].percent, 80.1);
  assert.equal(s.rows.at(-1).method, 'Não informado');
  assert.deepEqual(summarizePayments([]), { total: 0, count: 0, rows: [] });
});

test('taxa, prazo, conta e troco: validados quando presentes, ausentes ficam undefined', () => {
  const m = normalizePaymentMethod({ name: 'Visa', type: 'debit', feePercent: '1,5'.replace(',', '.'), receiveDays: 1, bankAccountId: ' abc ', allowsChange: false });
  assert.equal(m.feePercent, 1.5);
  assert.equal(m.receiveDays, 1);
  assert.equal(m.bankAccountId, 'abc');
  assert.equal(m.allowsChange, false);
  assert.equal(normalizePaymentMethod({ name: 'X', bankAccountId: '' }).bankAccountId, null);
  assert.equal(normalizePaymentMethod({ name: 'X' }).feePercent, undefined);
  assert.throws(() => normalizePaymentMethod({ name: 'X', feePercent: 101 }), /taxa/);
  assert.throws(() => normalizePaymentMethod({ name: 'X', feePercent: -1 }), /taxa/);
  assert.throws(() => normalizePaymentMethod({ name: 'X', receiveDays: 1.5 }), /dias/);
  assert.throws(() => normalizePaymentMethod({ name: 'X', receiveDays: 400 }), /dias/);
});
