import test from 'node:test';
import assert from 'node:assert/strict';
import {
  applyCouponToOrder,
  brazilToday,
  couponDiscount,
  normalizeCoupon,
  normalizeCouponCode,
} from '../src/grill/coupon_rules.js';

const base = { code: 'promo10', type: 'percent', value: 10 };

test('código vira maiúsculo e rejeita formato inválido', () => {
  assert.equal(normalizeCouponCode(' promo10 '), 'PROMO10');
  assert.throws(() => normalizeCouponCode('ab'));
  assert.throws(() => normalizeCouponCode('com espaço'));
  assert.throws(() => normalizeCouponCode(null));
});

test('normaliza cupom percentual com padrões', () => {
  const c = normalizeCoupon(base);
  assert.deepEqual(c, {
    code: 'PROMO10', type: 'percent', value: 10, minOrder: 0,
    validFrom: null, validUntil: null, maxUses: null, active: true,
  });
});

test('valida tipo, valor, datas e limite de usos', () => {
  assert.throws(() => normalizeCoupon({ ...base, type: 'x' }));
  assert.throws(() => normalizeCoupon({ ...base, value: 0 }));
  assert.throws(() => normalizeCoupon({ ...base, value: 101 }));
  assert.throws(() => normalizeCoupon({ ...base, minOrder: -1 }));
  assert.throws(() => normalizeCoupon({ ...base, validFrom: '2026-13-40' }));
  assert.throws(() => normalizeCoupon({ ...base, validFrom: '2026-02-01', validUntil: '2026-01-01' }));
  assert.throws(() => normalizeCoupon({ ...base, maxUses: 0 }));
  assert.equal(normalizeCoupon({ code: 'FIXO5', type: 'fixed', value: 500, maxUses: 3 }).value, 500);
});

const row = (extra = {}) => ({
  active: true, type: 'percent', value: 10, min_order: 0, valid_from: null, valid_until: null,
  max_uses: null, used_count: 0, ...extra,
});

test('calcula desconto percentual e fixo (fixo limitado ao subtotal)', () => {
  assert.equal(couponDiscount(row(), 50), 5);
  assert.equal(couponDiscount(row({ type: 'fixed', value: 8 }), 50), 8);
  assert.equal(couponDiscount(row({ type: 'fixed', value: 80 }), 50), 50);
});

test('recusa cupom inativo, fora da data, sem mínimo ou esgotado', () => {
  const now = new Date('2026-06-15T15:00:00Z');
  assert.throws(() => couponDiscount(null, 50, now));
  assert.throws(() => couponDiscount(row({ active: false }), 50, now), /inativo/);
  assert.throws(() => couponDiscount(row({ valid_from: '2026-06-16' }), 50, now), /ainda não/);
  assert.throws(() => couponDiscount(row({ valid_until: '2026-06-14' }), 50, now), /expirou/);
  assert.throws(() => couponDiscount(row({ min_order: 60 }), 50, now), /mínimo/);
  assert.throws(() => couponDiscount(row({ max_uses: 2, used_count: 2 }), 50, now), /limite/);
  assert.equal(couponDiscount(row({ valid_until: '2026-06-15', max_uses: 2, used_count: 1 }), 50, now), 5);
});

test('data final vale o dia inteiro no horário de Brasília', () => {
  // 01:30 UTC de 16/06 ainda é 22:30 de 15/06 em Brasília.
  assert.equal(brazilToday(new Date('2026-06-16T01:30:00Z')), '2026-06-15');
  assert.equal(couponDiscount(row({ valid_until: '2026-06-15' }), 100, new Date('2026-06-16T01:30:00Z')), 10);
});

test('aplica cupom somando ao desconto e sem deixar o total negativo', () => {
  const order = { subtotal: 40, deliveryFee: 5, surcharge: 0, discount: 3, total: 42 };
  const a = applyCouponToOrder(order, 'PROMO10', 4);
  assert.deepEqual([a.discount, a.total, a.couponCode], [7, 38, 'PROMO10']);
  const b = applyCouponToOrder(order, 'GRANDE', 100);
  assert.deepEqual([b.discount, b.total], [45, 0]);
});
