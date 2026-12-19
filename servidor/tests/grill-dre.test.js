import test from 'node:test';
import assert from 'node:assert/strict';
import { buildDre, monthsFrom, normalizeDreGroup, normalizeMonthsCount, normalizeStartMonth } from '../src/grill/dre.js';

const find = (r, key) => r.rows.find((x) => x.key === key);

test('normaliza grupo, meses e mês inicial', () => {
  assert.equal(normalizeDreGroup(''), null);
  assert.equal(normalizeDreGroup(' Impostos '), 'impostos');
  assert.throws(() => normalizeDreGroup('xyz'));
  assert.equal(normalizeMonthsCount(undefined), 3);
  assert.equal(normalizeMonthsCount('6'), 6);
  assert.throws(() => normalizeMonthsCount(13));
  assert.equal(normalizeStartMonth('', '2026-10'), '2026-10');
  assert.throws(() => normalizeStartMonth('2026-13', 'x'));
});

test('monthsFrom vira o ano', () => {
  assert.deepEqual(monthsFrom('2026-11', 3), ['2026-11', '2026-12', '2027-01']);
});

test('totais encadeados do DRE', () => {
  const r = buildDre({
    months: ['2026-08', '2026-09'],
    sales: [{ ym: '2026-08', amount: 1000 }, { ym: '2026-09', amount: 500 }],
    cmv: [{ ym: '2026-08', name: 'Carnes', amount: 300 }],
    ledger: [
      { ym: '2026-08', type: 'expense', category: 'Imposto Simples', amount: 60 },
      { ym: '2026-08', type: 'expense', category: 'Juros', amount: 10 },
      { ym: '2026-09', type: 'expense', category: 'Marketing', amount: 50 },
      { ym: '2026-09', type: 'income', category: 'Venda de equipamento', amount: 200 },
    ],
    payables: [{ ym: '2026-08', category: 'Aluguel', name: 'Imobiliária', amount: 100 }],
    settlements: [{ ym: '2026-08', name: 'Entregadores', amount: 40 }],
    groups: { 'imposto simples': 'impostos', juros: 'financeiras', 'venda de equipamento': 'nao_operacional' },
  });
  assert.deepEqual(find(r, 'operacional').values, [1000, 500]);
  assert.deepEqual(find(r, 'liquida').values, [940, 500]);
  assert.deepEqual(find(r, 'lucro-bruto').values, [600, 500]);
  assert.deepEqual(find(r, 'administrativas').values, [100, 50]);
  assert.deepEqual(find(r, 'lucro-operacional').values, [490, 450]);
  assert.deepEqual(find(r, 'lair').values, [490, 650]);
  assert.deepEqual(find(r, 'lucro-liquido').values, [490, 650]);
  assert.equal(find(r, 'lucro-liquido').total, 1140);
});

test('categoria sem grupo cai em administrativas; ignorar sai da conta', () => {
  const r = buildDre({
    months: ['2026-08'],
    ledger: [
      { ym: '2026-08', type: 'expense', category: 'Qualquer', amount: 30 },
      { ym: '2026-08', type: 'expense', category: 'Compra de insumo', amount: 999 },
    ],
    groups: { 'compra de insumo': 'ignorar' },
  });
  assert.deepEqual(find(r, 'administrativas').values, [30]);
  assert.deepEqual(find(r, 'lucro-liquido').values, [-30]);
});

test('grupos têm filhos e meses fora da janela são ignorados', () => {
  const r = buildDre({
    months: ['2026-08'],
    sales: [{ ym: '2026-07', amount: 500 }, { ym: '2026-08', amount: 100 }],
    payables: [{ ym: '2026-08', category: '', name: 'Fornecedor B', amount: 5 }, { ym: '2026-08', category: '', name: 'Fornecedor A', amount: 7 }],
  });
  assert.equal(find(r, 'operacional').total, 100);
  assert.equal(find(r, 'administrativas').group, true);
  assert.deepEqual(r.rows.filter((x) => x.parent === 'administrativas').map((x) => x.label), ['Fornecedor A', 'Fornecedor B']);
  assert.equal(find(r, 'impostos').group, false);
});
