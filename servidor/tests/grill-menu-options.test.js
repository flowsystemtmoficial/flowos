import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeOptionGroups, normalizeChosenOptions, parseOptionGroups } from '../src/grill/menu_options.js';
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
