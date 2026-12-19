import test from 'node:test';
import assert from 'node:assert/strict';
import { accountOfPayment, buildCashFlow, normalizeAccount, normalizeYear } from '../src/grill/cash_flow.js';

const find = (report, key) => report.rows.find((r) => r.key === key);

test('normaliza conta e ano', () => {
  assert.equal(normalizeAccount(''), 'todas');
  assert.equal(normalizeAccount('Caixa'), 'caixa');
  assert.throws(() => normalizeAccount('poupanca'));
  assert.equal(normalizeYear(undefined, 2026), 2026);
  assert.equal(normalizeYear('2025', 2026), 2025);
  assert.throws(() => normalizeYear(1800, 2026));
});

test('dinheiro vai para o Caixa e o resto para o Banco', () => {
  assert.equal(accountOfPayment('cash'), 'caixa');
  assert.equal(accountOfPayment('pix'), 'banco');
  assert.equal(accountOfPayment(null), 'banco');
});

test('saldo anterior acumula anos passados e cada mês parte do saldo final do anterior', () => {
  const r = buildCashFlow({
    year: 2026,
    sales: [
      { ym: '2025-12', name: 'Dinheiro', type: 'cash', amount: 1000 },
      { ym: '2026-01', name: 'Dinheiro', type: 'cash', amount: 500 },
      { ym: '2026-02', name: 'PIX', type: 'pix', amount: 200 },
    ],
    expenses: [
      { ym: '2025-12', category: 'Aluguel', amount: 400 },
      { ym: '2026-01', category: 'Aluguel', amount: 100 },
    ],
  });
  const opening = find(r, 'opening');
  assert.equal(opening.values[0], 600); // 1000 - 400
  assert.equal(opening.values[1], 1000); // 600 + 500 - 100
  assert.equal(opening.values[2], 1200);
  assert.equal(find(r, 'closing').values[11], 1200);
  assert.equal(find(r, 'receitas-total').values[0], 500);
  assert.equal(find(r, 'despesas-total').values[0], 100);
  assert.equal(find(r, 'result').values[0], 400);
});

test('filtro de conta separa dinheiro de Pix/cartão e despesas ficam no Caixa', () => {
  const input = {
    year: 2026,
    sales: [
      { ym: '2026-03', name: 'Dinheiro', type: 'cash', amount: 300 },
      { ym: '2026-03', name: 'PIX', type: 'pix', amount: 700 },
    ],
    expenses: [{ ym: '2026-03', category: 'Gás', amount: 50 }],
  };
  assert.equal(find(buildCashFlow({ ...input, account: 'todas' }), 'receitas-total').values[2], 1000);
  const caixa = buildCashFlow({ ...input, account: 'caixa' });
  assert.equal(find(caixa, 'receitas-total').values[2], 300);
  assert.equal(find(caixa, 'despesas-total').values[2], 50);
  const banco = buildCashFlow({ ...input, account: 'banco' });
  assert.equal(find(banco, 'receitas-total').values[2], 700);
  assert.equal(find(banco, 'despesas-total').values[2], 0);
});

test('fiado recebido e contas a pagar aparecem; fornecedor vira filho do grupo', () => {
  const r = buildCashFlow({
    year: 2026,
    credit: [{ ym: '2026-04', amount: 80 }],
    payablesPaid: [
      { ym: '2026-04', name: 'Distribuidora', amount: 120 },
      { ym: '2026-04', name: 'Padaria', amount: 30 },
    ],
  });
  assert.equal(find(r, 'receitas||Fiado recebido').values[3], 80);
  const group = r.rows.find((x) => x.label === 'Contas a pagar');
  assert.equal(group.values[3], 150);
  assert.equal(group.group, true);
  const kids = r.rows.filter((x) => x.parent === group.key);
  assert.deepEqual(kids.map((k) => k.label), ['Distribuidora', 'Padaria']);
  assert.equal(find(r, 'despesas-total').values[3], 150); // filhos não contam em dobro
});

test('previsto só entra quando pedido e muda o saldo projetado', () => {
  const base = { year: 2026, sales: [{ ym: '2026-01', name: 'Dinheiro', type: 'cash', amount: 1000 }], payablesDue: [{ ym: '2026-02', name: 'x', amount: 300 }] };
  const off = buildCashFlow(base);
  assert.equal(find(off, 'forecast'), undefined);
  assert.equal(find(off, 'closing').values[11], 1000);
  const on = buildCashFlow({ ...base, includeForecast: true });
  assert.equal(find(on, 'forecast').values[1], 300);
  assert.equal(find(on, 'closing').values[1], 700);
  assert.equal(find(on, 'closing').values[11], 700);
});

test('arredonda centavos', () => {
  const r = buildCashFlow({
    year: 2026,
    sales: [
      { ym: '2026-05', name: 'Dinheiro', type: 'cash', amount: 0.1 },
      { ym: '2026-05', name: 'Dinheiro', type: 'cash', amount: 0.2 },
    ],
  });
  assert.equal(find(r, 'receitas-total').values[4], 0.3);
});
