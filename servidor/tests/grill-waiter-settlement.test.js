import test from 'node:test';
import assert from 'node:assert/strict';
import { summarizeWaiter, waiterOfSale } from '../src/grill/waiter_settlement.js';

test('garçom da venda: coluna ou observação antiga', () => {
  assert.equal(waiterOfSale({ waiter_name: ' Ana ' }), 'Ana');
  assert.equal(waiterOfSale({ waiter_name: '', notes: 'Garçom: Carlos Silva' }), 'Carlos Silva');
  assert.equal(waiterOfSale({ notes: 'Sem cebola' }), '');
  assert.equal(waiterOfSale(null), '');
});

test('resumo do garçom soma taxa de serviço, pago e saldo', () => {
  const r = summarizeWaiter('Ana', [{ service_fee: '10.50' }, { service_fee: 4 }, { service_fee: 6, waiter_settlement_id: 's1' }]);
  assert.deepEqual([r.salesCount, r.total, r.paid, r.balance, r.status], [3, 20.5, 6, 14.5, 'pendente']);
});

test('resumo: tudo pago ou sem taxa', () => {
  assert.equal(summarizeWaiter('A', [{ service_fee: 5, waiter_settlement_id: 's' }]).status, 'pago');
  assert.equal(summarizeWaiter('A', [{ service_fee: 0 }]).status, 'vazio');
});
