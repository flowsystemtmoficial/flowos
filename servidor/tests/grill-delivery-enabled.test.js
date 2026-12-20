import test from 'node:test';
import assert from 'node:assert/strict';
import { assertDeliveryAllowed, normalizeTableNumbers } from '../src/grill/delivery_rules.js';

test('delivery desligado recusa só pedidos do tipo delivery', () => {
  assert.throws(() => assertDeliveryAllowed('delivery', false), /Delivery desativado/);
  assert.doesNotThrow(() => assertDeliveryAllowed('balcao', false));
  assert.doesNotThrow(() => assertDeliveryAllowed('ficha', false));
});

test('delivery ligado ou sem configuração segue permitido', () => {
  assert.doesNotThrow(() => assertDeliveryAllowed('delivery', true));
  assert.doesNotThrow(() => assertDeliveryAllowed('delivery', undefined));
  assert.doesNotThrow(() => assertDeliveryAllowed('delivery', null));
});

test('números de mesa: filtra inválidos e repetidos, vazio vira null', () => {
  assert.deepEqual(normalizeTableNumbers([3, 1, 3, 0, 1000, 'x', 7]), [3, 1, 7]);
  assert.equal(normalizeTableNumbers([]), null);
  assert.equal(normalizeTableNumbers(undefined), null);
});
