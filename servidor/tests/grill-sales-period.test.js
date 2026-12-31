import test from 'node:test';
import assert from 'node:assert/strict';
import {
  cancelledOrderSale, cancelledTableSales, matchesShift, normalizeOrigins, normalizeTurn, originOf,
  orderNumberOf, shiftNameAt, summarizeSalesPeriod, turnOfHour,
} from '../src/grill/sales_period.js';

test('turno pela hora local', () => {
  assert.equal(turnOfHour(9), 'manha');
  assert.equal(turnOfHour(11), 'almoco');
  assert.equal(turnOfHour(15), 'almoco');
  assert.equal(turnOfHour(16), 'jantar');
  assert.equal(turnOfHour(23), 'jantar');
});

test('origem pela modalidade e tipo do pedido', () => {
  assert.equal(originOf({ modality: 'delivery' }), 'entrega');
  assert.equal(originOf({ modality: 'balcao' }), 'retirada');
  assert.equal(originOf({ modality: 'mesa' }), 'salao');
  assert.equal(originOf({ modality: 'comanda', order_type: 'ficha' }), 'ficha');
  assert.equal(originOf({ modality: 'comanda' }), 'salao');
});

test('filtros: origens e turno', () => {
  assert.deepEqual(normalizeOrigins('entrega, salao'), ['entrega', 'salao']);
  assert.deepEqual(normalizeOrigins(''), []);
  assert.throws(() => normalizeOrigins('xyz'), /Origem inválida/);
  assert.equal(normalizeTurn(''), '');
  assert.equal(normalizeTurn('Almoco'), 'almoco');
  assert.throws(() => normalizeTurn('madrugada'), /Turno inválido/);
});

test('número do pedido', () => {
  assert.equal(orderNumberOf({ modality: 'mesa', table_number: 18 }), 'Mesa: 18');
  assert.equal(orderNumberOf({ modality: 'comanda', order_type: 'ficha', order_number: 1 }), 'Ficha 1');
  assert.equal(orderNumberOf({ modality: 'delivery', order_number: 1213 }), '1213');
});

test('resume pedidos: totais, tickets, taxas e canais; cancelada fica fora dos totais', () => {
  const { orders, summary } = summarizeSalesPeriod([
    { id: 'a', modality: 'delivery', order_number: 1213, hour: 13, consumer: 'Anderson', payment: 'Dinheiro',
      items: 3, delivery_fee: 7, surcharge: 0, discount: 0.3, service_fee: 7, total: 115, status: 'closed', channel: 'Telefone' },
    { id: 'b', modality: 'comanda', order_type: 'ficha', order_number: 1, hour: 13, consumer: '', payment: 'Cartão',
      items: 2, discount: 0, service_fee: 0, total: 28.9, status: 'closed', channel: '' },
    { id: 'c', modality: 'mesa', table_number: 18, hour: 16, consumer: '', payment: 'Fiado',
      items: 4, discount: 0, service_fee: 4.88, total: 53.78, status: 'closed' },
    { id: 'd', modality: 'balcao', hour: 10, items: 1, service_fee: 0, total: 10, status: 'cancelled' },
  ], { couponsIssued: 2 });

  assert.equal(orders.length, 4);
  assert.equal(orders[0].consumer, 'Anderson');
  assert.equal(orders[1].consumer, 'Consumidor não identificado');
  assert.equal(orders[0].service, 0);
  assert.equal(orders[2].service, 4.88);
  assert.equal(orders[0].shift, 'Almoço');
  assert.equal(orders[2].shift, 'Fora de turno');
  assert.equal(summary.count, 3);
  assert.equal(summary.cancelledCount, 1);
  assert.equal(summary.cancelledTotal, 10);
  assert.equal(summary.total, 197.68);
  assert.equal(summary.items, 9);
  assert.equal(summary.deliveryFees, 7);
  assert.equal(summary.serviceFees, 4.88);
  assert.equal(summary.discounts, 0.3);
  assert.equal(summary.ticketDelivery, 115);
  assert.equal(summary.ticketCounter, 0);
  assert.equal(summary.tableOrders, 1);
  assert.equal(summary.couponsIssued, 2);
  assert.deepEqual(summary.channels, [{ channel: 'Telefone', count: 1, total: 115 }]);
});

test('lista vazia', () => {
  const { orders, summary } = summarizeSalesPeriod([]);
  assert.deepEqual(orders, []);
  assert.equal(summary.count, 0);
  assert.equal(summary.total, 0);
});

test('turnos cadastrados, inclusive atravessando a meia-noite', () => {
  const shifts = [{ name: 'Noite', startTime: '18:00', endTime: '02:00' }];
  assert.equal(shiftNameAt(shifts, 30), 'Noite');
  assert.equal(shiftNameAt(shifts, 18 * 60), 'Noite');
  assert.equal(shiftNameAt(shifts, 2 * 60), 'Fora de turno');
  assert.ok(matchesShift('Almoço', 'almoco'));
  assert.ok(!matchesShift('Almoço', 'Jantar'));
});

test('mesa e pedido cancelados entram como cancelados', () => {
  const items = [{ nome: 'X', preco: 10, qtd: 2 }];
  const tables = cancelledTableSales([
    { table_id: 't', table_number: 3, cancelled_at: 'a', sold_at: '2026-01-01T12:00:00', items },
    { table_id: 't', table_number: 3, cancelled_at: 'a', sold_at: '2026-01-01T12:00:00', items },
  ]);
  const order = cancelledOrderSale({ id: 'o', order_type: 'delivery', items, total: 25, delivery_fee: 5 }, 'delivery');
  const { summary } = summarizeSalesPeriod([...tables, order]);
  assert.equal(summary.cancelledCount, 2);
  assert.equal(summary.cancelledTotal, 65);
  assert.equal(summary.total, 0);
});
