import test from 'node:test';
import assert from 'node:assert/strict';
import { phoneKey, recordReferralLead, runImobReferralRewards } from '../src/imobgrowth/referrals.js';

const fakeDb = (answer) => {
  const calls = [];
  return {
    calls,
    query: async (sql, params) => {
      calls.push({ sql, params });
      return { rows: answer(sql, params) || [] };
    },
  };
};

test('phoneKey: compara com ou sem o 55 e recusa número curto', () => {
  assert.equal(phoneKey('(88) 99999-0000'), phoneKey('5588999990000'));
  assert.equal(phoneKey('9999-0000'), null);
});

test('recordReferralLead: grava só com código conhecido e número novo', async () => {
  const lead = { leadId: 'l1', name: 'Ana', whatsapp: '88999990000' };
  const insert = (d) => d.calls.filter((c) => c.sql.includes('INSERT INTO ig_referrals'));

  const unknown = fakeDb(() => []);
  assert.equal(await recordReferralLead({ db: unknown, code: 'x', ...lead }), null);
  assert.equal(insert(unknown).length, 0);

  const taken = fakeDb((sql) => (sql.startsWith('SELECT id, name') ? [{ id: 't1', name: 'Bia' }] : [{}]));
  assert.equal(await recordReferralLead({ db: taken, code: 'bia', ...lead }), null);
  assert.equal(insert(taken).length, 0);

  const ok = fakeDb((sql) => (sql.startsWith('SELECT id, name') ? [{ id: 'p1', name: 'Foto' }] : []));
  assert.equal(await recordReferralLead({ db: ok, code: 'p.foto-ab12', ...lead }), 'Foto');
  assert.deepEqual(insert(ok)[0].params.slice(0, 3), [null, 'p1', 'l1']);
});

test('prêmio: cria fatura de R$ 0 quitada no mês seguinte ao último pago', async () => {
  const db = fakeDb((sql) => {
    if (sql.includes('FROM ig_referrals r')) return [{ id: 'r1' }];
    if (sql.includes('FOR UPDATE') && sql.includes('ig_referrals')) return [{ referrer_tenant_id: 't1' }];
    if (sql.startsWith('SELECT * FROM ig_tenants')) return [{ id: 't1', billing_day: 10 }];
    if (sql.startsWith('SELECT reference_month')) return [{ reference_month: '2027-03' }];
    return [];
  });
  assert.deepEqual(await runImobReferralRewards({ db, now: new Date('2027-03-20T12:00:00') }), { rewarded: 1 });
  const invoice = db.calls.find((c) => c.sql.includes('INSERT INTO ig_invoices'));
  assert.deepEqual(invoice.params, ['t1', '2027-04', '2027-04-10']);
  assert.ok(db.calls.some((c) => c.sql.startsWith('UPDATE ig_referrals SET rewarded_at')));
});

test('prêmio: espera enquanto há PIX recém-gerado no mês', async () => {
  const db = fakeDb((sql) => {
    if (sql.includes('FROM ig_referrals r')) return [{ id: 'r1' }];
    if (sql.includes('FOR UPDATE') && sql.includes('ig_referrals')) return [{ referrer_tenant_id: 't1' }];
    if (sql.startsWith('SELECT * FROM ig_tenants')) return [{ id: 't1', billing_day: 10 }];
    if (sql.includes('pix_created_at >')) return [{}];
    return [];
  });
  assert.deepEqual(await runImobReferralRewards({ db, now: new Date('2027-03-20T12:00:00') }), { rewarded: 0 });
  assert.ok(!db.calls.some((c) => c.sql.includes('INSERT INTO ig_invoices')));
});
