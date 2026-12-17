import test from 'node:test';
import assert from 'node:assert/strict';
import { buildGrillOperation, classifyPayment, monthlyFeeFor } from '../src/mentor/grill-operation.js';

const fakePool = routes => ({
  query: async sql => {
    const s = sql.replace(/\s+/g, ' ');
    for (const [needle, rows] of routes) {
      if (s.includes(needle)) {
        if (rows instanceof Error) throw rows;
        return { rows };
      }
    }
    return { rows: [] };
  },
});

const FUTURE = new Date(Date.now() + 10 * 864e5).toISOString();
const PAST = new Date(Date.now() - 10 * 864e5).toISOString();

test('classifyPayment: pago em dia, atrasado, teste e expirado', () => {
  assert.equal(classifyPayment({ jaPagou: true, paidUntil: FUTURE }), 'em_dia');
  assert.equal(classifyPayment({ jaPagou: true, paidUntil: PAST }), 'atrasado');
  assert.equal(classifyPayment({ jaPagou: false, paidUntil: FUTURE }), 'teste');
  assert.equal(classifyPayment({ jaPagou: false, paidUntil: PAST }), 'expirado');
  assert.equal(classifyPayment({ jaPagou: false, paidUntil: null }), 'expirado');
});

test('monthlyFeeFor usa a tabela de planos e cai no Básico', () => {
  assert.equal(monthlyFeeFor('GrillOsPlan.pdvOnly'), 70);
  assert.equal(monthlyFeeFor('GrillOsPlan.allAccess'), 99.9);
  assert.equal(monthlyFeeFor(null), 70);
});

test('MRR soma só restaurantes com plano pago em dia; teste e expirado ficam fora', async () => {
  const grillflow = fakePool([
    ['FROM organizations', [
      { name: 'Braga', slug: 'braga', created_at: '2026-01-01' },
      { name: 'Novo', slug: 'novo', created_at: '2026-12-01' },
      { name: 'Velho', slug: 'velho', created_at: '2025-01-01' },
    ]],
    ['FROM grill_sales', [{ slug: 'braga', vendas_30d: 4, receita_30d: 400, ultima_venda: '2026-12-10' }]],
  ]);
  const guardian = fakePool([
    ['FROM auth_users', [
      { slug: 'braga', grill_os_plan: 'GrillOsPlan.pdvOnly', paid_until: FUTURE, ja_pagou: true },
      { slug: 'novo', grill_os_plan: 'GrillOsPlan.pdvOnly', paid_until: FUTURE, ja_pagou: false },
      { slug: 'velho', grill_os_plan: 'GrillOsPlan.pdvOnly', paid_until: PAST, ja_pagou: true },
    ]],
  ]);
  const op = await buildGrillOperation({ grillflow, guardian });
  assert.equal(op.resumo.restaurantesTotal, 3);
  assert.equal(op.resumo.mrr, 70);
  assert.equal(op.resumo.restaurantesPagantes, 1);
  assert.equal(op.resumo.emTeste, 1);
  assert.equal(op.resumo.atrasados, 1);
  assert.equal(op.resumo.vendas30d, 4);
  assert.equal(op.resumo.semVender30d, 2);
  const braga = op.restaurantes.find(r => r.slug === 'braga');
  assert.equal(braga.ticketMedio, 100);
  assert.equal(braga.pagamento, 'em_dia');
});

test('pool que falha não derruba a operação', async () => {
  const boom = fakePool([['FROM', new Error('db fora')]]);
  const op = await buildGrillOperation({ grillflow: boom, guardian: boom });
  assert.equal(op.resumo.restaurantesTotal, 0);
  assert.equal(op.resumo.mrr, 0);
  const none = await buildGrillOperation({});
  assert.equal(none.resumo.restaurantesTotal, 0);
});
