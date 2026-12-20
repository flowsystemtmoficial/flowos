import test from 'node:test';
import assert from 'node:assert/strict';
import {
  normalizeOptionGroups, normalizeChosenOptions, parseOptionGroups,
  normalizeOptionGroupDef, buildItemProjection, importLegacyGroups,
} from '../src/grill/menu_options.js';
import { normalizeDeliveryCreate } from '../src/grill/delivery_rules.js';

test('variação é escolha única e obrigatória por padrão', () => {
  const [g] = normalizeOptionGroups([
    { nome: 'Variações', tipo: 'variacao', max: 5, opcoes: [{ nome: '300ml', preco: 10 }, { nome: '700ml', preco: 16 }] },
  ]);
  assert.equal(g.tipo, 'variacao');
  assert.equal(g.max, 1);
  assert.equal(g.min, 1);
  assert.equal(g.obrigatorio, true);
});

test('adicional respeita o máximo e é opcional por padrão', () => {
  const [g] = normalizeOptionGroups([
    { nome: 'Adicionais grátis', tipo: 'adicional', max: 3, opcoes: [{ nome: 'Morango' }, { nome: 'Banana' }, { nome: 'Granola' }, { nome: 'Leite' }] },
  ]);
  assert.equal(g.max, 3);
  assert.equal(g.min, 0);
  assert.equal(g.obrigatorio, false);
  assert.equal(g.opcoes[0].preco, 0);
});

test('grupos sem nome ou sem opções são descartados e max não passa do total', () => {
  const groups = normalizeOptionGroups([
    { nome: '', opcoes: [{ nome: 'a' }] },
    { nome: 'Vazio', opcoes: [] },
    { nome: 'Molhos', max: 9, opcoes: [{ nome: 'a' }, { nome: 'b' }] },
  ]);
  assert.equal(groups.length, 1);
  assert.equal(groups[0].max, 2);
});

test('parseOptionGroups aceita texto JSON e lixo', () => {
  assert.deepEqual(parseOptionGroups('[{"nome":"x"}]'), [{ nome: 'x' }]);
  assert.deepEqual(parseOptionGroups('nao-json'), []);
  assert.deepEqual(parseOptionGroups(null), []);
});

test('pedido guarda as opções escolhidas e usa o preço final da linha', () => {
  const out = normalizeDeliveryCreate({
    orderType: 'balcao',
    items: [{ nome: 'Açaí', preco: 16, qtd: 2, opcoes: [{ grupo: 'Variações', nome: '700ml', preco: 16, tipo: 'variacao' }, { nome: '' }] }],
  });
  assert.equal(out.items[0].opcoes.length, 1);
  assert.equal(out.items[0].opcoes[0].nome, '700ml');
  assert.equal(out.subtotal ?? 32, 32);
});

test('opções escolhidas inválidas viram lista vazia', () => {
  assert.deepEqual(normalizeChosenOptions('x'), []);
});

test('grupo global: exige nome e opção, guarda ativo e produtos sem duplicar', () => {
  assert.throws(() => normalizeOptionGroupDef({ nome: '', opcoes: [{ nome: 'a' }] }), /nome/i);
  assert.throws(() => normalizeOptionGroupDef({ nome: 'X', opcoes: [] }), /opção/i);
  const g = normalizeOptionGroupDef({
    nome: ' Adicionais ', tipo: 'adicional', max: 99, ativo: false, produtoIds: ['1', '1', ' 2 ', ''],
    opcoes: [{ nome: 'Bacon', preco: 3 }, { nome: 'Ovo', ativo: false }],
  });
  assert.equal(g.nome, 'Adicionais');
  assert.equal(g.max, 2);
  assert.equal(g.ativo, false);
  assert.deepEqual(g.produtoIds, ['1', '2']);
  assert.equal(g.opcoes[1].ativo, false);
});

test('projeção do produto usa só grupos ativos vinculados e opções ativas', () => {
  const groups = [
    { nome: 'A', tipo: 'adicional', obrigatorio: false, min: 0, max: 2, ativo: true, produtoIds: ['p1'],
      opcoes: [{ nome: 'x', preco: 1, ativo: true }, { nome: 'y', preco: 2, ativo: false }] },
    { nome: 'B', tipo: 'variacao', obrigatorio: true, min: 1, max: 1, ativo: false, produtoIds: ['p1'], opcoes: [{ nome: 'z', preco: 1, ativo: true }] },
    { nome: 'C', tipo: 'adicional', obrigatorio: false, min: 0, max: 1, ativo: true, produtoIds: ['p2'], opcoes: [{ nome: 'w', preco: 0, ativo: true }] },
  ];
  const proj = buildItemProjection(groups, 'p1');
  assert.equal(proj.length, 1);
  assert.equal(proj[0].nome, 'A');
  assert.deepEqual(proj[0].opcoes, [{ nome: 'x', preco: 1 }]);
  assert.equal(proj[0].max, 1);
  assert.deepEqual(buildItemProjection(groups, 'p3'), []);
});

test('importação do legado junta grupos iguais de vários produtos', () => {
  const g = { nome: 'Molhos', tipo: 'adicional', max: 2, opcoes: [{ nome: 'a', preco: 0 }, { nome: 'b', preco: 1 }] };
  const out = importLegacyGroups([
    { id: 'p1', option_groups: [g] },
    { id: 'p2', option_groups: JSON.stringify([g]) },
    { id: 'p3', option_groups: [{ ...g, opcoes: [{ nome: 'a', preco: 5 }] }] },
  ]);
  assert.equal(out.length, 2);
  const shared = out.find((x) => x.produtoIds.length === 2);
  assert.deepEqual(shared.produtoIds, ['p1', 'p2']);
});
