import assert from 'node:assert/strict';
import { test } from 'node:test';

import { assertCashier, canHandleMoney } from '../src/grill/cashier_rules.js';

test('garçom e cozinheiro não mexem em dinheiro', () => {
  for (const role of ['grill_garcom', 'grill_cozinheiro']) {
    assert.equal(canHandleMoney(role), false);
    assert.throws(() => assertCashier({ role }), { statusCode: 403 });
  }
});

test('caixa, gerente e admin continuam operando', () => {
  for (const role of ['grill_caixa', 'grill_admin', 'flowos_admin', 'admin']) {
    assert.doesNotThrow(() => assertCashier({ role }));
  }
});
