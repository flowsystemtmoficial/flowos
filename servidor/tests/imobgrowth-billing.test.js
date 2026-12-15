import test from 'node:test';
import assert from 'node:assert/strict';
import { nextCharge, getOrCreatePix, settleImobPayment, ymd } from '../src/imobgrowth/billing.js';

test('nextCharge: teste grátis vence no fim do teste; sem teste vence hoje', () => {
  const t = nextCharge({ billingDay: null, trialEndsAt: '2026-12-20', lastPaidRef: null, today: '2026-12-15' });
  assert.deepEqual(t, { referenceMonth: '2026-12', dueDate: '2026-12-20', payable: true });
  const far = nextCharge({ billingDay: null, trialEndsAt: '2026-12-30', lastPaidRef: null, today: '2026-12-15' });
  assert.equal(far.payable, false);
  const none = nextCharge({ billingDay: 5, trialEndsAt: null, lastPaidRef: null, today: '2026-12-15' });
  assert.equal(none.dueDate, '2026-12-15');
  assert.equal(none.payable, true);
});

test('nextCharge: após pagar, vai para o mês seguinte no dia de vencimento (ajusta fevereiro e virada de ano)', () => {
  assert.deepEqual(nextCharge({ billingDay: 31, trialEndsAt: null, lastPaidRef: '2027-01', today: '2027-02-25' }), {
    referenceMonth: '2027-02', dueDate: '2027-02-28', payable: true,
  });
  const y = nextCharge({ billingDay: 10, trialEndsAt: null, lastPaidRef: '2026-12', today: '2026-12-20' });
  assert.equal(y.referenceMonth, '2027-01');
  assert.equal(y.payable, false);
});

test('ymd: aceita Date local e string', () => {
  assert.equal(ymd(new Date(2026, 11, 5)), '2026-12-05');
  assert.equal(ymd('2026-12-05T00:00:00.000Z'), '2026-12-05');
  assert.equal(ymd(null), null);
});

function fakeDb(state) {
  return {
    async query(sql, params) {
      if (/SELECT reference_month FROM ig_invoices/.test(sql)) return { rows: state.paidRef ? [{ reference_month: state.paidRef }] : [] };
      if (/INSERT INTO ig_invoices/.test(sql)) {
        state.inv ??= { id: 'i1', tenant_id: params[0], reference_month: params[1], amount: params[2], due_date: params[3], status: 'pending', pix_code: null, pix_created_at: null, payment_id: null, old_payment_ids: [] };
        return { rows: [state.inv] };
      }
      if (/UPDATE ig_invoices\s+SET payment_id/.test(sql)) {
        Object.assign(state.inv, { payment_id: params[1], pix_code: params[2], pix_qr_base64: params[3], pix_created_at: new Date(), mp_account: params[4] });
        return { rows: [state.inv] };
      }
      if (/FROM ig_invoices WHERE payment_id/.test(sql)) return { rows: state.inv && (state.inv.payment_id === params[0]) ? [state.inv] : [] };
      if (/UPDATE ig_invoices SET status = 'paid'/.test(sql)) {
        if (state.inv.status === 'paid') return { rows: [] };
        state.inv.status = 'paid';
        return { rows: [{ tenant_id: state.inv.tenant_id }] };
      }
      if (/UPDATE ig_tenants/.test(sql)) { state.tenantUpdated = (state.tenantUpdated || 0) + 1; return { rows: [] }; }
      throw new Error('SQL inesperado: ' + sql);
    },
  };
}

const tenant = { id: 't1', name: 'Assis', owner_name: 'Assis', email: 'a@x.com', monthly_fee: 197, billing_day: null, trial_ends_at: null };
const now = new Date(2026, 11, 15, 10);

test('getOrCreatePix: cria fatura + PIX uma vez e reaproveita enquanto fresco', async () => {
  const state = {};
  let calls = 0;
  const createPix = async (a) => { calls++; assert.equal(a.amount, 197); return { paymentId: 'mp1', qrCode: 'COPIAECOLA', qrCodeBase64: 'b64', mpAccountUsed: 2 }; };
  const a = await getOrCreatePix({ db: fakeDb(state), tenant, createPix, now });
  assert.equal(a.payable, true);
  assert.equal(a.invoice.pix_code, 'COPIAECOLA');
  const b = await getOrCreatePix({ db: fakeDb(state), tenant, createPix, now: new Date(now.getTime() + 3600e3) });
  assert.equal(calls, 1);
  assert.equal(b.invoice.id, 'i1');
});

test('getOrCreatePix: recusa plano sem valor, sem e-mail e sem provedor', async () => {
  const mk = (t, cp = async () => ({})) => getOrCreatePix({ db: fakeDb({}), tenant: { ...tenant, ...t }, createPix: cp, now });
  await assert.rejects(mk({ monthly_fee: 0 }), (e) => e.statusCode === 409);
  await assert.rejects(mk({ email: null }), (e) => e.statusCode === 409);
  await assert.rejects(mk({}, null), (e) => e.statusCode === 503);
});

test('settleImobPayment: baixa fatura aprovada uma vez; ignora pagamento de outro produto e valor menor', async () => {
  const state = {};
  await getOrCreatePix({ db: fakeDb(state), tenant, createPix: async () => ({ paymentId: 'mp1', qrCode: 'c', qrCodeBase64: 'b' }), now });
  const db = fakeDb(state);

  assert.deepEqual(await settleImobPayment({ db, paymentId: 'outro', getPayment: async () => assert.fail() }), { handled: false });

  const low = await settleImobPayment({ db, paymentId: 'mp1', getPayment: async () => ({ payment: { status: 'approved', transaction_amount: 10 } }) });
  assert.equal(low.status, 'amount_mismatch');
  assert.equal(state.inv.status, 'pending');

  const ok = await settleImobPayment({ db, paymentId: 'mp1', getPayment: async () => ({ payment: { status: 'approved', transaction_amount: 197 } }) });
  assert.equal(ok.status, 'paid');
  assert.equal(state.tenantUpdated, 1);

  const again = await settleImobPayment({ db, paymentId: 'mp1', getPayment: async () => assert.fail() });
  assert.equal(again.status, 'paid');
  assert.equal(state.tenantUpdated, 1);
});

test('settleImobPayment: erro de banco na busca não quebra o webhook dos outros produtos', async () => {
  const db = { query: async () => { throw new Error('relation "ig_invoices" does not exist'); } };
  assert.deepEqual(await settleImobPayment({ db, paymentId: '1', getPayment: async () => ({}) }), { handled: false });
});
