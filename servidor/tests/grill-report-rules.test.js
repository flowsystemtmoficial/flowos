import test from 'node:test';
import assert from 'node:assert/strict';
import { couponSalesStatusSql, foldText, groupDeliveryByArea, mergeCouponUsage, normalizeCouponSales } from '../src/grill/report_rules.js';

test('status da venda dos cupons: válidas por padrão, com opção de canceladas e todas', () => {
  assert.equal(normalizeCouponSales(undefined), 'valid');
  assert.equal(normalizeCouponSales("x'; DROP"), 'valid');
  assert.equal(couponSalesStatusSql('valid'), "AND status <> 'cancelado'");
  assert.equal(couponSalesStatusSql('cancelled'), "AND status = 'cancelado'");
  assert.equal(couponSalesStatusSql('ALL'), '');
});

test('foldText ignora acento e caixa', () => {
  assert.equal(foldText('  São JOSÉ '), 'sao jose');
  assert.equal(foldText(null), '');
});

test('agrupa delivery por área pelo bairro do endereço', () => {
  const areas = [{ name: 'Centro' }, { name: 'São José' }];
  const orders = [
    { address: 'Rua A, 10 - Apto 2 - Centro - Itapipoca', delivery_fee: 5, subtotal: 40, total: 45 },
    { address: 'Rua B, 20 - sao jose - Itapipoca', delivery_fee: 8, subtotal: 30, total: 38 },
    { address: 'Rua C, 30 - Centro - Itapipoca', delivery_fee: 5, subtotal: 20, total: 25 },
    { address: 'Rua D, 40 - Lugar Novo - Itapipoca', delivery_fee: 10, subtotal: 10, total: 20 },
  ];
  const rows = groupDeliveryByArea(orders, areas);
  assert.deepEqual(rows.map((r) => r.area), ['Centro', 'São José', 'Sem área cadastrada']);
  assert.deepEqual(rows[0], { area: 'Centro', orders: 2, subtotal: 60, deliveryFees: 10, total: 70, avgTicket: 35, percent: 54.69 });
  assert.equal(rows[2].orders, 1);
  assert.deepEqual(groupDeliveryByArea([], areas), []);
});

test('junta cupons com o uso do período', () => {
  const coupons = [
    { code: 'PROMO10', type: 'percent', value: '10', active: true, used_count: 7, max_uses: 50, valid_until: '2027-01-31' },
    { code: 'NOVO', type: 'fixed', value: '5', active: false, used_count: 0, max_uses: null, valid_until: null },
  ];
  const rows = mergeCouponUsage(coupons, [{ code: 'promo10', uses: '3', discount: '12.5' }]);
  assert.equal(rows[0].periodUses, 3);
  assert.equal(rows[0].periodDiscount, 12.5);
  assert.equal(rows[0].usedCount, 7);
  assert.equal(rows[1].periodUses, 0);
  assert.equal(rows[1].maxUses, null);
});

test('retirada vira "Delivery - Retirada" e cada área recebe o percentual do total', () => {
  const areas = [{ name: 'Centro' }];
  const orders = [
    { address: 'Rua A, 1 - Centro - Itapipoca', order_type: 'delivery', delivery_fee: 5, subtotal: 75, total: 80 },
    { address: null, order_type: 'balcao', delivery_fee: 0, subtotal: 20, total: 20 },
  ];
  const rows = groupDeliveryByArea(orders, areas);
  assert.deepEqual(rows.map((r) => [r.area, r.percent]), [['Centro', 80], ['Delivery - Retirada', 20]]);
});
