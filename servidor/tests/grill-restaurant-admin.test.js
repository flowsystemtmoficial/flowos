import test from 'node:test';
import assert from 'node:assert/strict';
import { parseRestaurantPatch } from '../src/grill/platform_admin.js';
import { applyBillingOverrides } from '../src/mentor/grill-operation.js';
import { grillMutations, grillQueries } from '../src/routes/grill_routes.js';

test('gerenciar restaurante: handlers recusam quem não é admin da plataforma', async () => {
  const anon = { headers: {} };
  await assert.rejects(() => grillQueries['grill:adminGetRestaurant'](anon, { slug: 'braga' }), /administrador da plataforma/);
  await assert.rejects(() => grillMutations['grill:adminUpdateRestaurant'](anon, { slug: 'braga' }), /administrador da plataforma/);
});

test('parseRestaurantPatch: só traduz o que veio no payload', () => {
  const { org, owner } = parseRestaurantPatch({ appName: ' Braga ', primaryColor: '#ff4500', billingDay: 10 });
  assert.deepEqual(org, { app_name: 'Braga', primary_color: '#ff4500', billing_day: 10 });
  assert.deepEqual(owner, {});
});

test('parseRestaurantPatch: plano e validade vão para o dono; null limpa ajustes', () => {
  const { org, owner } = parseRestaurantPatch({
    plan: 'GrillOsPlan.allAccess',
    accessUntil: '2027-01-31',
    monthlyFee: null,
    paymentStatus: 'auto',
    status: 'suspended',
  });
  assert.equal(owner.grill_os_plan, 'GrillOsPlan.allAccess');
  assert.match(owner.grill_os_paid_until, /^2027-01-31/);
  assert.equal(org.billing_monthly_fee, null);
  assert.equal(org.payment_override, null);
  assert.equal(org.status, 'suspended');
});

test('parseRestaurantPatch: valores inválidos são recusados', () => {
  assert.throws(() => parseRestaurantPatch({ plan: 'GrillOsPlan.x' }), /Plano inválido/);
  assert.throws(() => parseRestaurantPatch({ primaryColor: 'vermelho' }), /Cor inválida/);
  assert.throws(() => parseRestaurantPatch({ billingDay: 40 }), /entre 1 e 31/);
  assert.throws(() => parseRestaurantPatch({ status: 'banido' }), /Status inválido/);
  assert.throws(() => parseRestaurantPatch({ paymentStatus: 'pago' }), /pagamento inválida/);
  assert.throws(() => parseRestaurantPatch({ name: '  ' }), /obrigatório/);
  assert.throws(() => parseRestaurantPatch({ monthlyFee: -5 }), /inválido/);
  assert.throws(() => parseRestaurantPatch({ accessUntil: 'ontem' }), /inválida/);
});

test('applyBillingOverrides: ajuste manual vence o cálculo automático', () => {
  const base = { pagamento: 'expirado', mensalidade: 70 };
  assert.deepEqual(applyBillingOverrides(base, {}), base);
  assert.deepEqual(applyBillingOverrides(base, { payment_override: 'em_dia', billing_monthly_fee: 55.5 }), {
    pagamento: 'em_dia',
    mensalidade: 55.5,
  });
  assert.equal(applyBillingOverrides(base, { billing_monthly_fee: 0 }).mensalidade, 0);
});
