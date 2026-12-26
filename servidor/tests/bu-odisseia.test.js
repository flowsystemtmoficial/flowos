import test from 'node:test';
import assert from 'node:assert/strict';
import { validarEscopo, montarAlteracao, formatarAno, createBuOdisseiaService, ODISSEIA_ANOS } from '../src/business/bu-odisseia.js';

test('anos fixos de 2027 a 2031', () => {
    assert.deepEqual(ODISSEIA_ANOS, [2027, 2028, 2029, 2030, 2031]);
    assert.throws(() => validarEscopo({ key: 'imobgrowth', ano: 2026 }), /2027 a 2031/);
    assert.throws(() => validarEscopo({ key: 'imobgrowth', ano: 2032 }), /2027 a 2031/);
    assert.deepEqual(validarEscopo({ key: 'imobgrowth', ano: '2029' }), { key: 'imobgrowth', produto: '', ano: 2029 });
});

test('escopo: BU e produto precisam existir', () => {
    assert.throws(() => validarEscopo({ key: 'outra', ano: 2027 }), /BU desconhecida/);
    assert.throws(() => validarEscopo({ key: 'imobgrowth', produto: 'pdv', ano: 2027 }), /Produto desconhecido/);
    assert.equal(validarEscopo({ key: 'growth-restaurante', produto: 'pdv', ano: 2027 }).produto, 'pdv');
});

test('escopo da empresa: sem produtos, mesmos anos', () => {
    assert.deepEqual(validarEscopo({ key: 'empresa', ano: 2027 }), { key: 'empresa', produto: '', ano: 2027 });
    assert.throws(() => validarEscopo({ key: 'empresa', produto: 'app', ano: 2027 }), /Produto desconhecido/);
    assert.throws(() => validarEscopo({ key: 'empresa', ano: 2026 }), /2027 a 2031/);
});

test('ações da Odisseia viram campos com limites e validação', () => {
    assert.deepEqual(montarAlteracao('salvarAnoRegistro', { palavra: ' Tração ', direcionamentoCentral: 'Dobrar MRR' }), { palavra: 'Tração', campos: { dir_ano: 'Dobrar MRR' } });
    assert.deepEqual(montarAlteracao('salvarTemaTrimestre', { trimestre: 2, tema: 'Vendas', papelEstrategico: 'P', focoDominante: 'F' }).campos, { 2: 'Vendas', papel_2: 'P', foco_2: 'F' });
    assert.throws(() => montarAlteracao('salvarTemaTrimestre', { trimestre: 5, tema: 'x' }), /Trimestre/);
    assert.throws(() => montarAlteracao('salvarTemaTrimestre', { trimestre: 1, tema: '  ' }), /tema/);
    assert.deepEqual(montarAlteracao('salvarMesOdisseia', { mes: 3, tema: 'T', marco: 'M', revisao: 'R' }).campos, { mes_3_tema: 'T', mes_3_marco: 'M', mes_3_revisao: 'R' });
    assert.throws(() => montarAlteracao('salvarMesOdisseia', { mes: 13 }), /Mês/);
    assert.deepEqual(montarAlteracao('salvarSemanaOdisseia', { semana: 10, alvo: 'A' }).campos, { sem_10_alvo: 'A' });
    assert.throws(() => montarAlteracao('salvarMetaTrimestre', { trimestre: 1, metaId: "x'; DROP" }), /Meta/);
    assert.throws(() => montarAlteracao('apagarTudo', {}), /desconhecida/);
    assert.equal(montarAlteracao('salvarTemaTrimestre', { trimestre: 1, tema: 'a'.repeat(200) }).campos['1'].length, 80);
});

test('importar: um upsert por ano, valida tudo antes e respeita replace', async () => {
    const calls = [];
    const svc = createBuOdisseiaService({ query: async (sql, p) => { calls.push({ sql, p }); return { rows: [] }; } });
    const anos = [
        { ano: 2027, tema: 'Forja', direcao: 'Base', trimestres: [{ tema: 'Q1', papel: 'P' }, {}, { tema: 'Q3' }], meses: [{ mes: 1, tema: 'T', marco: 'M', revisao: 'R' }], semanas: [{ semana: 1, alvo: 'A' }] },
        { ano: 2028, tema: 'x'.repeat(200) },
    ];
    assert.deepEqual(await svc.importar('o@x', { key: 'empresa', anos }), { success: true, anos: 2 });
    assert.equal(calls.length, 2);
    assert.deepEqual(calls[0].p.slice(0, 5), ['o@x', 'empresa', '', 2027, 'Forja']);
    const dados = JSON.parse(calls[0].p[5]);
    assert.equal(dados.dir_ano, 'Base');
    assert.equal(dados['1'], 'Q1');
    assert.equal(dados.papel_1, 'P');
    assert.equal(dados['2'], undefined);
    assert.equal(dados['3'], 'Q3');
    assert.equal(dados.mes_1_marco, 'M');
    assert.equal(dados.sem_1_alvo, 'A');
    assert.equal(calls[0].p[7], false);
    assert.equal(calls[1].p[4].length, 80);
    await svc.importar('o@x', { key: 'empresa', anos: [anos[0]], replace: true });
    assert.equal(calls[2].p[7], true);
    const antes = calls.length;
    await assert.rejects(() => svc.importar('o@x', { key: 'empresa', anos: [{ ano: 2027, tema: 'a' }, { ano: 2035, tema: 'b' }] }), /2027 a 2031/);
    await assert.rejects(() => svc.importar('o@x', { key: 'empresa', anos: [{ ano: 2027 }, { ano: 2027 }] }), /repetido/);
    await assert.rejects(() => svc.importar('o@x', { key: 'empresa', anos: [] }), /Nada/);
    await assert.rejects(() => svc.importar('o@x', { key: 'imobgrowth', produto: 'pdv', anos }), /Produto desconhecido/);
    assert.equal(calls.length, antes, 'nada gravado quando algum ano é inválido');
});

test('formato do ano é compatível com getAno e vazio quando não há registro', () => {
    const a = formatarAno(2028, null, new Date('2027-05-01T00:00:00Z'));
    assert.equal(a.ano, 2028);
    assert.equal(a.atual, false);
    assert.deepEqual(a.temasTrimestres, {});
    assert.equal(formatarAno(2027, { palavra: 'Base', dados: { 1: 'x' } }, new Date('2027-05-01T00:00:00Z')).atual, true);
});

test('salvar grava no escopo certo e só altera a palavra quando enviada', async () => {
    const calls = [];
    const svc = createBuOdisseiaService({ query: async (sql, p) => { calls.push({ sql, p }); return { rows: [] }; } });
    await svc.save('o@x', { key: 'imobgrowth', produto: 'app', ano: 2028, acao: 'salvarTemaTrimestre', trimestre: 1, tema: 'Base' });
    assert.deepEqual(calls[0].p.slice(0, 5), ['o@x', 'imobgrowth', 'app', 2028, null]);
    assert.equal(calls[0].p[6], false);
    assert.equal(JSON.parse(calls[0].p[5])['1'], 'Base');
    await svc.save('o@x', { key: 'imobgrowth', ano: 2027, acao: 'salvarAnoRegistro', palavra: 'Forja' });
    assert.equal(calls[1].p[4], 'Forja');
    assert.equal(calls[1].p[6], true);
    await assert.rejects(() => svc.save('o@x', { key: 'imobgrowth', ano: 2035, acao: 'salvarAnoRegistro', palavra: 'x' }), /2027 a 2031/);
    assert.equal(calls.length, 2);
    assert.deepEqual((await svc.get('o@x', { key: 'imobgrowth', ano: 2027 })).temasTrimestres, {});
});

test('revisão de ciclo: chave por período, só valores aceitos', () => {
    const { campos } = montarAlteracao('salvarRevisaoCiclo', {
        ciclo: 'trimestre', numero: 2,
        revisao: { veredito: 'ajustar', itens: [{ tipo: 'metas', texto: ' 8 clientes ', status: 'feito' }, { tipo: 'metas', texto: 'x', status: 'talvez' }], notas: { aprendizado: 'A', outra: 'B' } },
    });
    assert.deepEqual(campos.rev_q2.itens, [{ tipo: 'metas', texto: '8 clientes', status: 'feito' }]);
    assert.deepEqual(campos.rev_q2.notas, { aprendizado: 'A' });
    assert.equal(campos.rev_q2.veredito, 'ajustar');
    assert.equal(typeof campos.rev_q2.em, 'string');
    assert.ok(montarAlteracao('salvarRevisaoCiclo', { ciclo: 'ano' }).campos.rev_ano);
    assert.ok(montarAlteracao('salvarRevisaoCiclo', { ciclo: 'semana', numero: 52, revisao: { veredito: 'feito' } }).campos.rev_s52);
    assert.throws(() => montarAlteracao('salvarRevisaoCiclo', { ciclo: 'dia' }), /Ciclo/);
    assert.throws(() => montarAlteracao('salvarRevisaoCiclo', { ciclo: 'mes', numero: 13 }), /Mês/);
    assert.throws(() => montarAlteracao('salvarRevisaoCiclo', { ciclo: 'mes', numero: 1, revisao: { veredito: 'manter' } }), /Veredito/);
});
