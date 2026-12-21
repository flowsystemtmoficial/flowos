import test from 'node:test';
import assert from 'node:assert/strict';
import { buildFitflowOperation } from '../src/mentor/fitflow-operation.js';
import { normalizeOperation } from '../src/business/bu-metrics.js';

const org = (id, extra = {}) => ({ id, slug: id, name: id, status: 'active', lifecycle_status: 'active', contracted_monthly_cents: 9700, ...extra });

const fakePool = ({ orgs = [], late = [], members = [] }) => ({
    query: async sql => ({ rows: sql.includes('FROM fit_invoices') ? late : sql.includes('FROM members') ? members : orgs }),
});

test('resumo do FitFlow: MRR só de contas vigentes, sem contas internas e de evento', async () => {
    const op = await buildFitflowOperation({
        fitflow: fakePool({
            orgs: [
                org('a'),
                org('b', { lifecycle_status: 'pilot', contracted_monthly_cents: 5000 }),
                org('c', { lifecycle_status: 'paused' }),
                org('d', { lifecycle_status: 'partnership', contracted_monthly_cents: 0 }),
                org('padrao'),
                org('evento', { business_type: 'event' }),
            ],
            late: [{ id: 'a' }, { id: 'c' }],
            members: [{ id: 'a', total: 30 }, { id: 'b', total: 12 }],
        }),
    });
    assert.deepEqual(op.resumo, { academiasTotal: 4, academiasPagantes: 2, emTeste: 1, inadimplentes: 1, mrr: 147, alunos: 42 });
    assert.deepEqual(normalizeOperation('fightgrowth', op.resumo), {
        mrr: 147, clientesAtivos: 2, clientesTotal: 4, emTeste: 1, inadimplentes: 1, leads30d: null,
    });
});

test('sem banco do FitFlow o resumo vem zerado', async () => {
    const op = await buildFitflowOperation({});
    assert.equal(op.resumo.academiasTotal, 0);
    assert.equal(op.resumo.mrr, 0);
});
