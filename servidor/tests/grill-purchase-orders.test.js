import test from 'node:test';
import assert from 'node:assert/strict';
import { assertTransition, canTransition, entryFromOrder, normalizePurchaseOrder } from '../src/grill/purchase_orders.js';

const item = { ingredientId: 'a', quantity: 3, unitCost: 5 };

test('normaliza a ordem e calcula o total', () => {
  const o = normalizePurchaseOrder({ supplierId: 's1', expectedDate: '2026-12-20', notes: ' urgente ', items: [item] });
  assert.deepEqual(o, { supplierId: 's1', notes: 'urgente', expectedDate: '2026-12-20', items: [item], total: 15 });
  assert.equal(normalizePurchaseOrder({ supplierId: 's1', items: [item] }).expectedDate, null);
});

test('rejeita ordem inválida', () => {
  assert.throws(() => normalizePurchaseOrder({ items: [item] }), /fornecedor/);
  assert.throws(() => normalizePurchaseOrder({ supplierId: 's1', items: [] }), /ao menos um/);
  assert.throws(() => normalizePurchaseOrder({ supplierId: 's1', items: [item, item] }), /repetido/);
  assert.throws(() => normalizePurchaseOrder({ supplierId: 's1', items: [item], expectedDate: '20/12/2026' }), /Previsão/);
});

test('transições de status', () => {
  assert.equal(canTransition('rascunho', 'enviada'), true);
  assert.equal(canTransition('enviada', 'recebida'), true);
  assert.equal(canTransition('rascunho', 'recebida'), false);
  assert.equal(canTransition('recebida', 'cancelada'), false);
  assert.throws(() => assertTransition('cancelada', 'enviada'), /Não é possível/);
});

test('ordem recebida vira nota de entrada', () => {
  const e = entryFromOrder({ order_number: 7, supplier_id: 'sup' },
    [{ ingredient_id: 'a', quantity: '3.000', unit_cost: '5.000' }], '2026-12-19');
  assert.deepEqual(e, { number: 'OC-7', notes: 'Recebimento da ordem de compra 7', supplierId: 'sup', issueDate: '2026-12-19',
    items: [{ ingredientId: 'a', quantity: 3, unitCost: 5 }] });
});
