import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeCategories, summarizeSoldItems } from '../src/grill/sold_items.js';

const row = (over) => ({
  product_name: 'Burger', quantity: 1, unit_price: 10, category: 'Burgers', options: [],
  modality: 'mesa', order_type: null, hour: 12, ...over,
});

const rows = [
  row({ product_name: 'Burger Bacon', quantity: 2, unit_price: 30, options: [{ grupo: 'Borda', nome: 'Cheddar', preco: 5, tipo: 'adicional' }] }),
  row({ product_name: 'Burger Bacon', quantity: 1, unit_price: 30 }),
  row({ product_name: 'Água', quantity: 3, unit_price: 5, category: 'Bebidas' }),
  row({ product_name: 'Sorvete', quantity: 1, unit_price: 10, category: '' , hour: 20, modality: 'delivery' }),
];

test('soma quantidade e receita por item, do maior para o menor, com percentual', () => {
  const r = summarizeSoldItems(rows);
  assert.deepEqual(r.items.map((i) => i.name), ['Burger Bacon', 'Água', 'Sorvete']);
  assert.equal(r.items[0].qty, 3);
  assert.equal(r.items[0].revenue, 90);
  assert.equal(r.totals.revenue, 115);
  assert.equal(r.items[0].percent, 78.261);
  assert.deepEqual(r.categories, []);
});

test('agrupa por categoria e usa "Sem categoria" quando falta', () => {
  const r = summarizeSoldItems(rows, { groupByCategory: true });
  assert.deepEqual(r.categories.map((c) => c.name), ['Burgers', 'Bebidas', 'Sem categoria']);
  assert.equal(r.categories[0].items.length, 1);
  assert.equal(r.categories[0].revenue, 90);
});

test('filtra por categoria, turno e origem', () => {
  assert.deepEqual(summarizeSoldItems(rows, { categories: ['Bebidas'] }).items.map((i) => i.name), ['Água']);
  assert.deepEqual(summarizeSoldItems(rows, { turn: 'jantar' }).items.map((i) => i.name), ['Sorvete']);
  assert.deepEqual(summarizeSoldItems(rows, { origins: 'entrega' }).items.map((i) => i.name), ['Sorvete']);
  assert.throws(() => summarizeSoldItems(rows, { turn: 'madrugada' }));
});

test('painel Opções: por grupo de opção ou, agrupado, por produto', () => {
  const byGroup = summarizeSoldItems(rows).options;
  assert.equal(byGroup.length, 1);
  assert.equal(byGroup[0].name, 'Borda');
  assert.equal(byGroup[0].children[0].name, 'Cheddar');
  assert.equal(byGroup[0].children[0].qty, 2);
  assert.equal(byGroup[0].children[0].revenue, 10);

  const byProduct = summarizeSoldItems(rows, { groupByOptions: true }).options;
  assert.equal(byProduct[0].name, 'Burger Bacon');
  assert.equal(byProduct[0].children[0].name, 'Borda: Cheddar');
});

test('sem vendas: listas vazias e totais zerados', () => {
  const r = summarizeSoldItems([]);
  assert.deepEqual(r.items, []);
  assert.deepEqual(r.options, []);
  assert.deepEqual(r.totals, { qty: 0, revenue: 0, count: 0 });
});

test('opções gravadas como texto JSON também são lidas', () => {
  const r = summarizeSoldItems([row({ options: JSON.stringify([{ grupo: 'Pão', nome: 'Brioche', preco: 0 }]) })]);
  assert.equal(r.options[0].name, 'Pão');
});

test('normalizeCategories aceita texto separado por vírgula', () => {
  assert.deepEqual(normalizeCategories('a, b,,a'), ['a', 'b']);
  assert.deepEqual(normalizeCategories(undefined), []);
});
