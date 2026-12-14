import test from 'node:test';
import assert from 'node:assert/strict';
import { buildImobGrowthSnapshot } from '../src/mentor/imobgrowth-context.js';

const OWNER = 'dono@teste.com';
const INFRA = '11111111-1111-4111-8111-111111111111';
const OTHER = '22222222-2222-4222-8222-222222222222';
const MARKET = '33333333-3333-4333-8333-333333333333';

// Pool falso: responde pelo trecho da SQL; o resto volta vazio.
const fakePool = routes => ({
  query: async (sql) => {
    const s = sql.replace(/\s+/g, ' ');
    for (const [needle, rows] of routes) if (s.includes(needle)) return { rows: typeof rows === 'function' ? rows(s) : rows };
    return { rows: [] };
  },
});

const alinhamento = fakePool([
  ['FROM aln_business_infrastructures i WHERE owner_email=$1 AND system_key', [{ raw: { id: INFRA, owner_email: OWNER, name: 'ImobGrowth', niche: 'Corretores' } }]],
  ['FROM aln_business_markets m WHERE owner_email=$1 AND system_key', [{ raw: { id: MARKET, owner_email: OWNER, name: 'Imobiliário', details: { niches_json: '[{"name":"Lançamentos"}]' } } }]],
  ['FROM aln_business_personas', [
    { id: 'p1', owner_email: OWNER, infrastructure_id: INFRA, name: 'Corretor autônomo' },
    { id: 'p2', owner_email: OWNER, infrastructure_id: OTHER, name: 'Outra infra' },
  ]],
  ['FROM aln_business_leads', [{ raw: { id: 'l1', owner_email: OWNER, market_id: MARKET, name: 'Imob X' } }]],
  ['FROM aln_tasks', [{ id: 't1', titulo: 'Publicar #imobgrowth' }]],
]);

const guardian = fakePool([
  ['FROM ig_tenants t ORDER BY', [
    { id: 'a', name: 'Cliente A', status: 'active', monthly_fee: 297, payment_status: 'em_dia', logo_url: 'x.png' },
    { id: 'b', name: 'Cliente B', status: 'active', monthly_fee: 197, payment_status: 'atrasado' },
  ]],
  ['FROM ig_properties GROUP BY', [{ status: 'available', purpose: 'sale', total: 12, valor_total: 100 }]],
  ['FROM ig_leads GROUP BY', [{ status: 'novo', source: 'form', total: 5, ultimos_30d: 3 }]],
]);

test('camada ImobGrowth traz infra, mercado, personas da infra e operação real', async () => {
  const snap = await buildImobGrowthSnapshot({ alinhamento, guardian }, OWNER);
  assert.equal(snap.infraestrutura.name, 'ImobGrowth');
  assert.deepEqual(snap.mercado.details.niches_json, [{ name: 'Lançamentos' }]);
  assert.deepEqual(snap.personas.map(p => p.name), ['Corretor autônomo']);
  assert.equal(snap.leadsComerciais.length, 1);
  assert.equal(snap.tarefasAbertas.length, 1);
  assert.equal(snap.operacaoProduto.resumo.clientesAtivos, 2);
  assert.equal(snap.operacaoProduto.resumo.mrr, 494);
  assert.equal(snap.operacaoProduto.resumo.inadimplentes, 1);
  assert.equal(snap.operacaoProduto.resumo.imoveis, 12);
  assert.equal(snap.operacaoProduto.resumo.leads30d, 3);
  assert.equal(snap.operacaoProduto.clientesWhiteLabel[0].logo_url, undefined);
});

test('sem pools a camada não quebra', async () => {
  const snap = await buildImobGrowthSnapshot({}, OWNER);
  assert.equal(snap.infraestrutura, null);
  assert.equal(snap.operacaoProduto.resumo.clientesTotal, 0);
});
