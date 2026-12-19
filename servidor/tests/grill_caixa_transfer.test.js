import test from 'node:test';
import assert from 'node:assert/strict';
import { assertTransferAllowed, normalizeTransferAmount } from '../src/grill/caixa_transfer.js';

const open = (id, balance, org = 'loja') => ({ id, status: 'aberto', current_balance: balance, organization_slug: org });

test('transferência válida devolve o valor arredondado em centavos', () => {
  assert.equal(assertTransferAllowed({ amount: '50.456', from: open('a', 100), to: open('b', 0), orgSlug: 'loja' }), 50.46);
});

test('valor zero, negativo ou inválido é recusado', () => {
  for (const v of [0, -5, 'x', null, undefined]) assert.throws(() => normalizeTransferAmount(v), /maior que zero/);
});

test('não transfere mais que o saldo da origem', () => {
  assert.throws(
    () => assertTransferAllowed({ amount: 150, from: open('a', 100), to: open('b', 0), orgSlug: 'loja' }),
    /Saldo insuficiente/
  );
});

test('origem e destino precisam ser frentes diferentes e abertas', () => {
  assert.throws(() => assertTransferAllowed({ amount: 10, from: open('a', 100), to: open('a', 100), orgSlug: 'loja' }), /outra frente/);
  assert.throws(
    () => assertTransferAllowed({ amount: 10, from: open('a', 100), to: { ...open('b', 0), status: 'fechado' }, orgSlug: 'loja' }),
    /fechada/
  );
  assert.throws(() => assertTransferAllowed({ amount: 10, from: open('a', 100), to: null, orgSlug: 'loja' }), /não encontrada/);
});

test('destino de outra loja é tratado como inexistente', () => {
  assert.throws(
    () => assertTransferAllowed({ amount: 10, from: open('a', 100), to: open('b', 0, 'outra'), orgSlug: 'loja' }),
    /não encontrada/
  );
});
