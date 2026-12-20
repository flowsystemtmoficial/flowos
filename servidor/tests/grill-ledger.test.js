import test from 'node:test';
import assert from 'node:assert/strict';
import {
  categoryTypeFor, ledgerTotals, normalizeLedgerEntry, normalizeLedgerFilter, normalizeLedgerPayment, normalizeLedgerTransfer, withRunningBalance, bankAccountBalance,
} from '../src/grill/ledger.js';

test('normaliza o lançamento', () => {
  const e = normalizeLedgerEntry({ type: 'Expense', amount: '45.5', description: '  Conta  de luz ', category: ' Energia e água ', date: '2026-12-10' });
  assert.deepEqual(e, {
    type: 'expense', amount: 45.5, description: 'Conta de luz', category: 'Energia e água', date: '2026-12-10',
    dueDate: '2026-12-10', paid: false, paidDate: null, bankAccountId: null, paymentMethod: '', supplierName: '',
  });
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
  assert.deepEqual(normalizeLedgerFilter({ from: '2026-12-01', to: '2026-12-31' }), { from: '2026-12-01', to: '2026-12-31', type: null, category: null, status: null, dateBasis: 'due' });
  assert.deepEqual(normalizeLedgerFilter({ from: '2026-12-01', to: '2026-12-31', type: 'income', category: ' Vendas ' }),
    { from: '2026-12-01', to: '2026-12-31', type: 'income', category: 'Vendas', status: null, dateBasis: 'due' });
  assert.throws(() => normalizeLedgerFilter({ from: '2026-12-31', to: '2026-12-01' }));
  assert.throws(() => normalizeLedgerFilter({ from: '2026-12-01', to: '2026-12-31', type: 'x' }));
});

test('totais e tipo da categoria', () => {
  assert.deepEqual(ledgerTotals([{ type: 'income', amount: '100.10' }, { type: 'expense', amount: 40 }, { type: 'expense', amount: '0.05' }, { type: 'outro', amount: 9 }]),
    { income: 100.1, expense: 40.05, balance: 60.05 });
  assert.equal(categoryTypeFor('income'), 'receita');
  assert.equal(categoryTypeFor('expense'), 'despesa');
});

test('vencimento, pagamento e conta', () => {
  const base = { type: 'expense', amount: 10, description: 'Aluguel' };
  const e = normalizeLedgerEntry({ ...base, date: '2026-12-01', dueDate: '2026-12-10', paid: true, bankAccountId: ' c1 ', paymentMethod: ' Boleto ' });
  assert.equal(e.dueDate, '2026-12-10');
  assert.equal(e.paid, true);
  assert.equal(e.bankAccountId, 'c1');
  assert.equal(e.paymentMethod, 'Boleto');
  assert.throws(() => normalizeLedgerEntry({ ...base, paid: true }), /conta/);
  assert.throws(() => normalizeLedgerEntry({ ...base, dueDate: '10/12' }), /Vencimento/);
});

test('marcar como pago exige conta; desfazer limpa os dados', () => {
  assert.deepEqual(normalizeLedgerPayment({ id: 'x', paid: true, bankAccountId: 'c1', paidDate: '2026-12-15', paymentMethod: 'PIX' }),
    { id: 'x', paid: true, paidDate: '2026-12-15', bankAccountId: 'c1', paymentMethod: 'PIX' });
  assert.deepEqual(normalizeLedgerPayment({ id: 'x', paid: false, bankAccountId: 'c1' }),
    { id: 'x', paid: false, paidDate: null, bankAccountId: null, paymentMethod: '' });
  assert.throws(() => normalizeLedgerPayment({ id: 'x', paid: true }), /conta/);
  assert.throws(() => normalizeLedgerPayment({ paid: false }), /inválido/);
});

test('filtro: situação e base da data', () => {
  const f = normalizeLedgerFilter({ from: '2026-12-01', to: '2026-12-31', status: 'Unpaid', dateBasis: 'paid' });
  assert.equal(f.status, 'unpaid');
  assert.equal(f.dateBasis, 'paid');
  assert.throws(() => normalizeLedgerFilter({ from: '2026-12-01', to: '2026-12-31', status: 'x' }), /Situação/);
  assert.throws(() => normalizeLedgerFilter({ from: '2026-12-01', to: '2026-12-31', dateBasis: 'x' }), /Base/);
});

test('saldo acumulado e saldo da conta', () => {
  const rows = [{ type: 'income', amount: 100 }, { type: 'expense', amount: 30.5 }, { type: 'expense', amount: 9.5 }];
  assert.deepEqual(withRunningBalance(rows).map((r) => r.balance), [100, 69.5, 60]);
  assert.equal(bankAccountBalance(rows), 60);
  assert.equal(bankAccountBalance([]), 0);
});

test('fornecedor é opcional e limitado', () => {
  const base = { type: 'expense', amount: 10, description: 'A' };
  assert.equal(normalizeLedgerEntry({ ...base, supplierName: ' Ambev  S/A ' }).supplierName, 'Ambev S/A');
  assert.throws(() => normalizeLedgerEntry({ ...base, supplierName: 'x'.repeat(101) }), /fornecedor/);
});

test('transferência exige contas diferentes e valor positivo', () => {
  const ok = normalizeLedgerTransfer({ fromAccountId: 'a', toAccountId: 'b', amount: '25,50'.replace(',', '.'), date: '2026-12-10' });
  assert.deepEqual(ok, { fromAccountId: 'a', toAccountId: 'b', amount: 25.5, date: '2026-12-10', description: '' });
  assert.throws(() => normalizeLedgerTransfer({ fromAccountId: 'a', toAccountId: 'a', amount: 5 }), /diferentes/);
  assert.throws(() => normalizeLedgerTransfer({ fromAccountId: '', toAccountId: 'b', amount: 5 }), /origem/);
  assert.throws(() => normalizeLedgerTransfer({ fromAccountId: 'a', toAccountId: 'b', amount: 0 }), /maior que zero/);
});

test('saldo acumulado ignora transferências', () => {
  const rows = [{ type: 'income', amount: 100 }, { type: 'expense', amount: 40, is_transfer: true }, { type: 'income', amount: 40, is_transfer: true }];
  assert.deepEqual(withRunningBalance(rows).map((r) => r.balance), [100, 100, 100]);
});
