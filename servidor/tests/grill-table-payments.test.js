import test from 'node:test';
import assert from 'node:assert/strict';
import {
  assertPaymentFitsBalance,
  computeTableBalance,
  normalizeTablePayment,
  salePaymentLabel,
  settleTableClose,
  splitAmount,
} from '../src/grill/table_payment_rules.js';

const dinheiro = { paymentMethodName: 'Dinheiro', paymentType: 'cash' };
const cartao = { paymentMethodName: 'Mastercard Crédito', paymentType: 'credit' };

test('splitAmount: última parcela absorve a sobra dos centavos', () => {
  assert.deepEqual(splitAmount(8, 3), [2.66, 2.66, 2.68]);
  assert.deepEqual(splitAmount(100, 4), [25, 25, 25, 25]);
  assert.equal(splitAmount(87.34, 3).reduce((s, v) => s + Math.round(v * 100), 0), 8734);
  assert.throws(() => splitAmount(10, 0));
  assert.throws(() => splitAmount(10, 100));
});

test('computeTableBalance: itens + serviço − desconto − pago', () => {
  const r = computeTableBalance({
    subtotal: 79.4,
    serviceFee: 7.94,
    discount: 0,
    payments: [{ amount: 19.44 }, { amount: 18.67 }],
  });
  assert.equal(r.total, 87.34);
  assert.equal(r.paid, 38.11);
  assert.equal(r.balance, 49.23);
});

test('computeTableBalance: saldo nunca fica negativo', () => {
  const r = computeTableBalance({ subtotal: 10, payments: [{ amount: 12 }] });
  assert.equal(r.balance, 0);
});

test('normalizeTablePayment: valida valor e forma e limpa allocations', () => {
  const p = normalizeTablePayment({
    ...dinheiro,
    amount: '18.666',
    allocations: [{ lineId: 'a', name: 'Burger', amount: 10 }, { lineId: 'b', amount: 0 }, null],
  });
  assert.equal(p.amount, 18.67);
  assert.equal(p.isOnCredit, false);
  assert.equal(p.allocations.length, 1);
  assert.throws(() => normalizeTablePayment({ ...dinheiro, amount: 0 }));
  assert.throws(() => normalizeTablePayment({ amount: 5 }));
  assert.equal(normalizeTablePayment({ paymentType: 'credit_account', paymentMethodName: 'Fiado', amount: 5 }).isOnCredit, true);
});

test('assertPaymentFitsBalance: não aceita valor acima do saldo', () => {
  assert.doesNotThrow(() => assertPaymentFitsBalance(10, 10));
  assert.doesNotThrow(() => assertPaymentFitsBalance(10.004, 10));
  assert.throws(() => assertPaymentFitsBalance(10.5, 10), /maior que o saldo/);
});

test('settleTableClose: sem parciais mantém o pagamento único com o total', () => {
  const r = settleTableClose({ subtotal: 50, serviceFee: 5, discount: 0, finalPayment: dinheiro });
  assert.equal(r.total, 55);
  assert.equal(r.payments.length, 1);
  assert.equal(r.payments[0].amount, 55);
  assert.equal(r.payments[0].paymentMethodName, 'Dinheiro');
});

test('settleTableClose: parciais + pagamento final do saldo', () => {
  const r = settleTableClose({
    subtotal: 79.4,
    serviceFee: 7.94,
    partials: [{ ...cartao, amount: 19.44 }, { ...dinheiro, amount: 18.67 }],
    finalPayment: cartao,
  });
  assert.equal(r.total, 87.34);
  assert.equal(r.payments.length, 3);
  assert.equal(r.payments[2].amount, 49.23);
  assert.equal(r.payments.reduce((s, p) => s + Math.round(p.amount * 100), 0), 8734);
});

test('settleTableClose: parciais que zeram o saldo fecham sem forma final', () => {
  const r = settleTableClose({
    subtotal: 40,
    partials: [{ ...dinheiro, amount: 25 }, { ...cartao, amount: 15 }],
  });
  assert.equal(r.payments.length, 2);
  assert.equal(r.remaining, 0);
});

test('settleTableClose: saldo restante sem forma final é recusado', () => {
  assert.throws(
    () => settleTableClose({ subtotal: 40, partials: [{ ...dinheiro, amount: 10 }] }),
    /Saldo restante de R\$ 30,00/
  );
});

test('settleTableClose: parciais acima do total são recusados', () => {
  assert.throws(
    () => settleTableClose({ subtotal: 10, partials: [{ ...dinheiro, amount: 12 }], finalPayment: cartao }),
    /passam do total/
  );
});

test('salePaymentLabel: forma única, repetida ou Múltiplos', () => {
  assert.equal(salePaymentLabel([{ ...dinheiro, amount: 5 }]).name, 'Dinheiro');
  assert.equal(salePaymentLabel([{ ...dinheiro, amount: 5 }, { ...dinheiro, amount: 5 }]).name, 'Dinheiro');
  const m = salePaymentLabel([{ ...dinheiro, amount: 5 }, { ...cartao, amount: 5 }]);
  assert.equal(m.name, 'Múltiplos');
  assert.equal(m.type, 'multiple');
});
