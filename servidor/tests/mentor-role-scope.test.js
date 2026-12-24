import test from 'node:test';
import assert from 'node:assert/strict';
import { parseRole, isPositioning, rolePrefix } from '../src/mentor/role-scope.js';
import { buildMentorContext } from '../src/mentor/context.js';
import { createMentorService } from '../src/mentor/service.js';

const full = 'Faça um raio-X do meu posicionamento.';
const prompt = `${rolePrefix('Jarvis · Posicionamento')}Empresa · Posicionamento)]\nPara precificação, financeiro ou tarefas...\n\nSOLICITAÇÃO:\n${full}`;

test('separa o papel da pergunta real; sem prefixo é o Jarvis Supremo', () => {
    assert.deepEqual(parseRole(prompt), { role: 'Jarvis · Posicionamento', question: full });
    assert.equal(isPositioning(parseRole(prompt).role), true);
    assert.deepEqual(parseRole('Como estão minhas contas?'), { role: null, question: 'Como estão minhas contas?' });
});

test('contexto de posicionamento não carrega financeiro, operação nem extras, e traz as duas infras', async () => {
    const sqls = [];
    const infras = [
        { raw: { id: '1', name: 'ImobGrowth', system_key: 'imobgrowth' } },
        { raw: { id: '2', name: 'ChefGrowth', system_key: 'growth-restaurante' } },
    ];
    const pool = { query: async sql => { sqls.push(sql); return { rows: sql.includes('to_jsonb(i) AS raw FROM aln_business_infrastructures') ? infras : [] }; } };
    const result = await buildMentorContext({ alinhamento: pool, financeiro: pool, guardian: pool }, 'a@b.c', prompt, 'business', [{ source: 'financeiro:resumo', data: {} }]);
    const sources = result.records.map(r => r.source);
    assert.ok(!sources.some(s => /financeiro|infra_ia|plataformas|iptv/.test(s)), sources.join(','));
    assert.ok(!sqls.some(s => /fin_|ig_tenants|cl_property/.test(s)));
    const marcas = result.records.find(r => r.source === 'triforce:posicionamento_marcas').data;
    assert.deepEqual(marcas.infraestruturas.map(i => i.nome), ['ImobGrowth', 'ChefGrowth']);
});

const askWith = async question => {
    let history, extrasCalled = false;
    const stop = new Error('chegou no contexto');
    const service = createMentorService({
        db: { query: async (sql, params) => { if (sql.startsWith('SELECT role,body')) history = { sql, params }; return { rows: [] }; } },
        storage: { session: async () => ({ id: 's', focus: 'business' }) },
        budget: { reserve: async () => ({}) },
        context: async () => { throw stop; },
        provider: {},
    });
    await assert.rejects(service.ask('a@b.c', { question, requestId: 'r' }, async () => { extrasCalled = true; return []; }));
    return { history, extrasCalled };
};

test('especialista vê só o histórico do próprio papel; Posicionamento não carrega extras', async () => {
    const { history, extrasCalled } = await askWith(prompt);
    assert.match(history.sql, /starts_with\(body,\$3\)/);
    assert.equal(history.params[2], '[PAPEL ATIVO: Jarvis · Posicionamento (');
    assert.equal(extrasCalled, false);
});

test('Jarvis Supremo continua com o histórico da conta toda e com os extras', async () => {
    const { history, extrasCalled } = await askWith('Meu briefing de hoje');
    assert.doesNotMatch(history.sql, /starts_with/);
    assert.equal(history.params.length, 2);
    assert.equal(extrasCalled, true);
});
