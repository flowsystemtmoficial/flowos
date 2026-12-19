import test from 'node:test';
import assert from 'node:assert/strict';
import {
  effectiveCommission, matchesStatusFilter, neighborhoodOf, normalizeMoney, normalizeRange, summarizeDriver,
} from '../src/grill/driver_settlement.js';

test('período: valida datas, ordem e limite', () => {
  assert.deepEqual(normalizeRange('2026-12-01', '2026-12-19'), { from: '2026-12-01', to: '2026-12-19' });
  assert.throws(() => normalizeRange('2026-12-19', '2026-12-01'), /anterior/);
  assert.throws(() => normalizeRange('2026-02-30', '2026-03-01'), /inicial/);
  assert.throws(() => normalizeRange('2026-01-01', '2026-12-31'), /máximo/);
  assert.throws(() => normalizeRange('x', '2026-12-31'), /inicial/);
});

test('dinheiro: aceita >= 0 e arredonda; rejeita lixo', () => {
  assert.equal(normalizeMoney('5.005', 'Comissão'), 5.01);
  assert.equal(normalizeMoney(0, 'Diária'), 0);
  assert.throws(() => normalizeMoney(-1, 'Diária'));
  assert.throws(() => normalizeMoney('', 'Diária'));
  assert.throws(() => normalizeMoney('abc', 'Diária'));
});

test('bairro vem do endereço formatado', () => {
  assert.equal(neighborhoodOf('Rua A, 10 - Centro - Itapipoca'), 'Centro');
  assert.equal(neighborhoodOf('Rua A, 10 - Ap 2 - Marechal Rondon - Itapipoca'), 'Marechal Rondon');
  assert.equal(neighborhoodOf('Rua A, 10 - Centro'), 'Centro');
  assert.equal(neighborhoodOf('Rua A'), '');
  assert.equal(neighborhoodOf(null), '');
});

test('comissão: do pedido, senão padrão do entregador', () => {
  const driver = { default_commission: '5.00' };
  assert.equal(effectiveCommission({ driver_commission: '8.00' }, driver), 8);
  assert.equal(effectiveCommission({ driver_commission: null }, driver), 5);
  assert.equal(effectiveCommission({}, {}), 0);
  assert.equal(effectiveCommission({ driver_commission: '0' }, driver), 0);
});

test('resumo do entregador: totais, pago e saldo', () => {
  const driver = { name: 'Bruno', default_commission: 5 };
  const orders = [{ driver_commission: null }, { driver_commission: 8 }];
  const dailies = [{ amount: 35 }];
  const r = summarizeDriver(driver, orders, dailies);
  assert.deepEqual(
    [r.deliveriesCount, r.deliveriesTotal, r.dailiesCount, r.dailiesTotal, r.total, r.paid, r.balance, r.status],
    [2, 13, 1, 35, 48, 0, 48, 'pendente'],
  );
});

test('resumo: itens já acertados contam como pagos', () => {
  const driver = { name: 'Bruno', default_commission: 5 };
  const r = summarizeDriver(driver, [{ driver_settlement_id: 's1', driver_commission: 8 }], [{ amount: 35, settlement_id: 's1' }]);
  assert.equal(r.paid, 43);
  assert.equal(r.balance, 0);
  assert.equal(r.status, 'pago');
  assert.equal(summarizeDriver(driver, [], []).status, 'vazio');
});

test('filtro de status', () => {
  assert.equal(matchesStatusFilter({ status: 'pago' }, 'todos'), true);
  assert.equal(matchesStatusFilter({ status: 'pago' }, 'pendente'), false);
  assert.equal(matchesStatusFilter({ status: 'pendente' }, 'pendente'), true);
  assert.throws(() => matchesStatusFilter({}, 'xpto'));
});
