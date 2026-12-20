import test from 'node:test';
process.env.MENTOR_SITE_FETCH = 'off';
import assert from 'node:assert/strict';
import { normalizeOperation, monthlyCostFrom, buildDre, marginOf, buildBuMetrics, evaluateTargets, consolidate } from '../src/business/bu-metrics.js';
import { createBuTargetsService } from '../src/business/bu-targets.js';

test('KPIs padrão: Growth Restaurante soma atrasados e expirados como inadimplência', () => {
    const k = normalizeOperation('growth-restaurante', { mrr: 140.5, restaurantesPagantes: 2, restaurantesTotal: 5, emTeste: 1, atrasados: 1, expirados: 1 });
    assert.deepEqual(k, { mrr: 140.5, clientesAtivos: 2, clientesTotal: 5, emTeste: 1, inadimplentes: 2, leads30d: null });
});

test('KPIs padrão: ImobGrowth usa o resumo dos tenants e leads 30d', () => {
    const k = normalizeOperation('imobgrowth', { mrr: 300, clientesAtivos: 3, clientesTotal: 4, inadimplentes: 1, leads30d: 12 });
    assert.equal(k.leads30d, 12);
    assert.equal(k.clientesAtivos, 3);
    assert.equal(normalizeOperation('imobgrowth', undefined).mrr, 0);
});

test('custo mensal: mensal soma, anual divide por 12, único e inativo ficam fora', () => {
    assert.equal(monthlyCostFrom([
        { valor: '100', recorrencia: 'mensal', ativo: true },
        { valor: '120', recorrencia: 'anual', ativo: true },
        { valor: '500', recorrencia: 'unico', ativo: true },
        { valor: '999', recorrencia: 'mensal', ativo: false },
    ]), 110);
});

test('DRE: 6 meses em ordem, meses sem lançamento zerados', () => {
    const dre = buildDre([{ mes: '2026-12', receita: 300, custo: 120.5 }, { mes: '2026-10', receita: 50, custo: 80 }], new Date('2026-12-20T12:00:00Z'));
    assert.deepEqual(dre.map(m => m.mes), ['2026-07', '2026-08', '2026-09', '2026-10', '2026-11', '2026-12']);
    assert.deepEqual(dre[5], { mes: '2026-12', receita: 300, custo: 120.5, resultado: 179.5 });
    assert.equal(dre[3].resultado, -30);
    assert.equal(dre[4].receita, 0);
});

test('margem: sem receita não há percentual', () => {
    assert.deepEqual(marginOf(200, 50), { margemMensal: 150, margemPct: 75 });
    assert.deepEqual(marginOf(0, 50), { margemMensal: -50, margemPct: null });
});

test('buildBuMetrics: chave desconhecida é recusada e BU sem dados devolve zeros', async () => {
    assert.equal(await buildBuMetrics({}, 'a@b.c', 'outra'), null);
    const m = await buildBuMetrics({}, 'a@b.c', 'growth-restaurante', new Date('2026-12-20T12:00:00Z'));
    assert.equal(m.kpis.mrr, 0);
    assert.equal(m.kpis.margemPct, null);
    assert.equal(m.dre.length, 6);
    assert.equal(m.temOperacao, true);
});

test('rateio: custo ligado a várias plataformas é dividido em partes iguais', () => {
    const shared = { platform: 'growth-restaurante', platforms: ['growth-restaurante', 'imobgrowth'], valor: '100', recorrencia: 'mensal', ativo: true };
    assert.equal(monthlyCostFrom([shared]), 50);
    assert.equal(monthlyCostFrom([{ ...shared, platforms: ['growth-restaurante'] }]), 100);
    assert.equal(monthlyCostFrom([{ ...shared, platforms: ['GROWTH-RESTAURANTE', 'imobgrowth', 'fitflow'], valor: '300' }]), 100);
});

test('metas: progresso, atingida e atrasada', () => {
    const kpis = { mrr: 200, clientesAtivos: 4, leads30d: null, margemMensal: -10 };
    const [a, b, c, d] = evaluateTargets([
        { id: '1', metric: 'mrr', target: 400, due_on: '2026-12-01' },
        { id: '2', metric: 'clientesAtivos', target: 3, due_on: '2026-12-01' },
        { id: '3', metric: 'leads30d', target: 20, due_on: '2027-03-01' },
        { id: '4', metric: 'margemMensal', target: 100, due_on: '2027-03-01' },
    ], kpis, '2026-12-20');
    assert.deepEqual([a.progressoPct, a.atingida, a.atrasada], [50, false, true]);
    assert.deepEqual([b.progressoPct, b.atingida, b.atrasada], [133.33, true, false]);
    assert.deepEqual([c.progressoPct, c.realizado, c.atrasada], [null, null, false]);
    assert.equal(d.progressoPct, 0);
});

test('consolidado soma as BUs e conta metas atrasadas', () => {
    const bu = (mrr, custo, atras) => ({ kpis: { mrr, custoMensal: custo, margemMensal: mrr - custo, clientesAtivos: 1, inadimplentes: 0, tarefasAtrasadas: atras }, metas: [{ atrasada: atras > 0 }] });
    assert.deepEqual(consolidate([bu(300, 100, 0), bu(70, 90, 2), null]), { bus: 2, mrr: 370, custoMensal: 190, margemMensal: 180, clientesAtivos: 2, inadimplentes: 0, tarefasAtrasadas: 2, metasAtrasadas: 1 });
});

test('metas e perfil: valida entrada antes de gravar', async () => {
    const calls = [];
    const pool = { query: async (sql, p) => { calls.push({ sql, p }); return sql.includes('SELECT id FROM aln_business_infrastructures') ? { rows: [{ id: 'infra-1' }] } : { rows: [{ id: 'novo' }], rowCount: 1 }; } };
    const svc = createBuTargetsService(pool);
    await assert.rejects(() => svc.saveTarget('o@x', 'outra', {}), /BU desconhecida/);
    await assert.rejects(() => svc.saveTarget('o@x', 'imobgrowth', { metric: 'inventada', target: 1, dueOn: '2027-01-01' }), /Métrica/);
    await assert.rejects(() => svc.saveTarget('o@x', 'imobgrowth', { metric: 'mrr', target: 0, dueOn: '2027-01-01' }), /meta válido/);
    await assert.rejects(() => svc.saveTarget('o@x', 'imobgrowth', { metric: 'mrr', target: 10, dueOn: '01/01/2027' }), /prazo/);
    await assert.rejects(() => svc.saveProfile('o@x', 'imobgrowth', { stage: 'voando' }), /Estágio/);
    assert.equal(calls.filter(c => c.sql.includes('INSERT INTO aln_business_targets')).length, 0);
    assert.deepEqual(await svc.saveTarget('o@x', 'imobgrowth', { metric: 'mrr', target: 500, dueOn: '2027-03-31' }), { id: 'novo' });
    assert.deepEqual(await svc.saveProfile('o@x', 'growth-restaurante', { stage: 'validacao', responsible: ' Gabriel ' }), { responsible: 'Gabriel', stage: 'validacao' });
    const ins = calls.find(c => c.sql.includes('INSERT INTO aln_business_targets'));
    assert.deepEqual(ins.p, ['o@x', 'infra-1', 'mrr', 500, '2027-03-31', '']);
});
