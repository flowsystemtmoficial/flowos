import test from 'node:test';
import assert from 'node:assert/strict';
import {
  addMonths, agingReport, buildDueDateCascade, buildInstallmentDrafts, cashFlowReport,
  dashboardStats, deriveStatus, vehicleFinance,
} from '../src/autoflow/rules.js';

const installment = (id, installmentNumber, dueDate, status = 'pending') =>
  ({ id, installmentNumber, dueDate, status, expectedAmount: 1000, paidAmount: 0 });

test('soma meses usando o último dia quando o mês é mais curto', () => {
  assert.equal(addMonths('2026-01-15', 1), '2026-02-15');
  assert.equal(addMonths('2026-01-31', 1), '2026-02-28');
});

test('status derivado do vencimento', () => {
  assert.equal(deriveStatus({ status: 'pending', dueDate: '2026-05-01' }, '2026-06-01'), 'overdue');
  assert.equal(deriveStatus({ status: 'paid', dueDate: '2026-05-01' }, '2026-06-01'), 'paid');
});

test('entrada é a parcela 0 e a última parcela fecha a soma', () => {
  const drafts = buildInstallmentDrafts({
    totalAmount: 1100, downPayment: 100, installmentCount: 3, firstDueDate: '2026-07-10', saleDate: '2026-06-10',
  });
  assert.deepEqual(drafts.map((d) => d.installmentNumber), [0, 1, 2, 3]);
  assert.deepEqual(drafts.map((d) => d.expectedAmount), [100, 333.33, 333.33, 333.34]);
  assert.throws(() => buildInstallmentDrafts({
    totalAmount: 1000, installmentCount: 2, firstDueDate: '2026-07-10', installmentAmounts: [500, 400],
  }), /soma das parcelas/);
});

test('mudar vencimento arrasta as parcelas em aberto', () => {
  const all = [
    installment('i1', 1, '2026-07-10', 'paid'),
    installment('i2', 2, '2026-08-10'),
    installment('i3', 3, '2026-09-10', 'overdue'),
  ];
  const { updates, updateFirstDueDate } = buildDueDateCascade({
    target: all[0], newDueDate: '2026-07-20', installments: all, today: '2026-06-01',
  });
  assert.equal(updateFirstDueDate, true);
  assert.deepEqual(updates.map((u) => u.dueDate), ['2026-07-20', '2026-08-20', '2026-09-20']);
  assert.deepEqual(updates.map((u) => u.status), ['paid', 'pending', 'pending']);
  assert.throws(() => buildDueDateCascade({
    target: installment('c', 1, '2026-07-10', 'cancelled'), newDueDate: '2026-07-20', installments: [], today: '2026-06-01',
  }), /Não é possível editar/);
});

test('lucro e margem só para veículo vendido', () => {
  assert.deepEqual(vehicleFinance({ status: 'sold', salePrice: 12000 }, 9000), { totalCost: 9000, profit: 3000, marginPercent: 25 });
  assert.equal(vehicleFinance({ status: 'stock', salePrice: 12000 }, 9000).profit, null);
});

test('painel soma estoque e agrupa lucro por mês', () => {
  const stats = dashboardStats([
    { status: 'sold', salePrice: 10000, saleDate: '2026-05-10', totalCost: 7000 },
    { status: 'sold', salePrice: 8000, saleDate: '2026-06-05', totalCost: 6000 },
    { status: 'stock', fipeValue: 10000, totalCost: 1500 },
  ], '2026-06-15');
  assert.equal(stats.stockCost, 1500);
  assert.equal(stats.stockFipe, 10000);
  assert.equal(stats.monthlyProfit.history.length, 12);
  assert.equal(stats.monthlyProfit.totalInPeriod, 5000);
});

test('fluxo de caixa: só parcela paga entra, custo sai', () => {
  const report = cashFlowReport(
    [
      { status: 'paid', paidDate: '2026-05-15', paidAmount: 1000 },
      { status: 'paid', paidDate: '2026-06-10', paidAmount: 700 },
      { status: 'pending', paidDate: null, paidAmount: 999 },
    ],
    [{ amount: 300, createdDate: '2026-05-01' }, { amount: 150, createdDate: '2026-06-15' }],
    '2026-06-22'
  );
  assert.equal(report.totalInflows, 1700);
  assert.equal(report.totalOutflows, 450);
  assert.equal(report.totalNet, 1250);
});

test('inadimplência separa por faixa e ignora pagas e canceladas', () => {
  const report = agingReport([
    installment('i1', 1, '2026-06-01'),
    installment('i2', 1, '2026-05-01'),
    installment('i3', 1, '2026-04-01'),
    installment('i4', 1, '2026-01-01'),
    installment('i5', 1, '2026-01-01', 'paid'),
    installment('i6', 1, '2026-01-01', 'cancelled'),
  ], '2026-06-22');
  assert.equal(report.totalCount, 4);
  assert.equal(report.totalOverdue, 4000);
  assert.deepEqual(report.buckets.map((b) => b.count), [1, 1, 1, 1]);
  assert.equal(report.installments[0].id, 'i4');
});
