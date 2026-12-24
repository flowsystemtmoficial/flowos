import test from 'node:test';
import assert from 'node:assert/strict';
import { validarFunil } from '../src/business/sales-funnels.js';

test('funil exige nome, etapa com nome e infra conhecida', () => {
    assert.throws(() => validarFunil({}));
    assert.throws(() => validarFunil({ nome: 'X', etapas: [{}] }));
    assert.throws(() => validarFunil({ nome: 'X', infra: 'outra' }));
});

test('real vazio fica nulo e modelo não prende infra', () => {
    const f = validarFunil({ nome: 'X', infra: 'imobgrowth', etapas: [{ nome: 'LP', real: '', taxa: 250 }] });
    assert.equal(f.infra, 'imobgrowth');
    assert.equal(f.dados.etapas[0].real, null);
    assert.equal(f.dados.etapas[0].taxa, 100);
    assert.equal(validarFunil({ nome: 'M', kind: 'modelo', infra: 'imobgrowth' }).infra, '');
});
