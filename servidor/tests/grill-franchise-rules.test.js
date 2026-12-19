import test from 'node:test';
import assert from 'node:assert/strict';
import { allowedStores, groupByChannel, modalityLabel, resolveStoreFilter, summarizeUnits } from '../src/grill/franchise_rules.js';

const stores = allowedStores('matriz', 'Matriz Centro', [
  { slug: 'u1', name: 'Unidade 1' },
  { slug: 'u2', name: 'Unidade 2' },
  { slug: 'u1', name: 'Repetida' },
  { slug: 'matriz', name: 'Repetida da matriz' },
  { name: 'sem slug' },
]);

test('lojas permitidas: matriz primeiro, sem repetidos', () => {
  assert.deepEqual(stores.map((s) => s.slug), ['matriz', 'u1', 'u2']);
  assert.equal(allowedStores('m', '', []).at(0).name, 'Matriz');
});

test('filtro de unidade só aceita slug da franquia', () => {
  assert.deepEqual(resolveStoreFilter('', stores), ['matriz', 'u1', 'u2']);
  assert.deepEqual(resolveStoreFilter(' u2 ', stores), ['u2']);
  assert.throws(() => resolveStoreFilter('outra-loja', stores), /não pertence/);
});

test('faturamento por unidade com participação e unidade sem venda', () => {
  const rows = summarizeUnits(stores, [
    { slug: 'u1', total: '300', count: 6 },
    { slug: 'matriz', total: '100', count: 2 },
  ]);
  assert.deepEqual(rows.map((r) => r.slug), ['u1', 'matriz', 'u2']);
  assert.equal(rows[0].sharePercent, 75);
  assert.equal(rows[0].avgTicket, 50);
  assert.deepEqual(rows[2], { slug: 'u2', name: 'Unidade 2', count: 0, total: 0, avgTicket: 0, sharePercent: 0 });
});

test('canais: usa o canal do pedido ou a modalidade', () => {
  assert.equal(modalityLabel('balcao'), 'Balcão');
  assert.equal(modalityLabel(null), 'Outros');
  const rows = groupByChannel([
    { channel: 'iFood', modality: 'delivery', count: 2, total: 80 },
    { channel: null, modality: 'mesa', count: 5, total: 150 },
    { channel: '', modality: 'mesa', count: 1, total: 20 },
    { channel: 'iFood', modality: 'balcao', count: 1, total: 20 },
  ]);
  assert.deepEqual(rows.map((r) => r.channel), ['Mesa', 'iFood']);
  assert.equal(rows[0].total, 170);
  assert.equal(rows[0].isChannel, false);
  assert.equal(rows[1].count, 3);
  assert.equal(rows[1].isChannel, true);
  assert.equal(rows[0].sharePercent + rows[1].sharePercent, 100);
  assert.deepEqual(groupByChannel([]), []);
});
