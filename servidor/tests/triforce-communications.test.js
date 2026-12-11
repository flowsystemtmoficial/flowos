import test from 'node:test';
import assert from 'node:assert/strict';
import { getBusinessAdapter, triforceAdapter } from '../src/communications/adapters.js';
import { runChannelSchedule } from '../src/communications/scheduler.js';

test('triforceAdapter é isolado do FitFlow e não contém Lia ou regras de CT', () => {
  const adapter = getBusinessAdapter('triforce');
  assert.equal(adapter.autonomous, false);
  assert.equal(adapter.hasAutomatedRules, false);
  assert.equal(adapter.introduction, null);
  assert.equal(adapter.publicReply, null);
  assert.equal(adapter.leadReply, null);
  assert.equal(adapter.scheduleReply, null);
  assert.equal(adapter.adminReply, null);
  assert.equal(adapter.billingReminder, null);
  assert.equal(adapter.dailyReport, null);
  assert.equal(adapter.notifyDailyReport, null);
  assert.equal(adapter.handleAdminMembers, null);
  assert.equal(adapter.handlePaymentPromise, null);
  assert.equal(adapter.handlePaymentReview, null);
  assert.equal(adapter.handleDeparture, null);
  assert.equal(adapter.handleAppAccess, null);
});

test('runChannelSchedule ignora canais que não são FitFlow', async () => {
  const fakeChannel = {
    app: 'triforce',
    enabled: true,
    timezone: 'America/Sao_Paulo',
    billing_enabled: true,
  };
  // Se tentasse rodar agentes de CT ou banco, daria erro de conexão ou de query
  const result = await runChannelSchedule(fakeChannel);
  assert.equal(result, undefined);
});
