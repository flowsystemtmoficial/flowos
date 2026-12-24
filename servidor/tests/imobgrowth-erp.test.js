import test from 'node:test';
import assert from 'node:assert/strict';
import {
  accumulate, buildDre, buildSchedule, chargeTotal, computePayout, lateCharges, nextAdjustment, parseOfx, splitByShares, splitPayout,
  terminationFine,
} from '../src/imobgrowth/erp/math.js';
import { cleanOwners, createImobContracts } from '../src/imobgrowth/erp/contracts.js';
import { cleanItems } from '../src/imobgrowth/erp/charges.js';
import { planLimits } from '../src/imobgrowth/team.js';

const item = (kind, amount, destination = 'owner') => ({ kind, amount, destination });

test('erp: contrato começando no meio do mês tem pro rata nas duas pontas, somando um aluguel', () => {
  const s = buildSchedule({ startDate: '2026-01-16', termMonths: 12, dueDay: 31 });
  assert.equal(s.length, 13);
  assert.equal(s[0].days + s.at(-1).days, 30);
  assert.deepEqual([s[0].competence, s[0].dueDate], ['2026-01', '2026-02-28']);
  assert.equal(s.at(-1).competence, '2027-01');
});

test('erp: começando no dia 1 não há pro rata, e o antecipado não vence antes do início', () => {
  const s = buildSchedule({ startDate: '2026-03-01', termMonths: 2, dueDay: 10, billingMode: 'advance' });
  assert.deepEqual(s.map((c) => [c.competence, c.dueDate, c.days]), [['2026-03', '2026-03-10', 30], ['2026-04', '2026-04-10', 30]]);
  assert.equal(buildSchedule({ startDate: '2026-03-20', termMonths: 1, dueDay: 5, billingMode: 'advance' })[0].dueDate, '2026-03-20');
});

test('erp: taxa só sobre o aluguel; condomínio fica com a imobiliária', () => {
  const items = [item('rent', 2000), item('condo', 500, 'agency'), item('iptu', 100), item('discount', 200)];
  assert.equal(chargeTotal(items), 240000);
  assert.deepEqual(computePayout({ items, adminFeePercent: 10 }), {
    gross: 190000, adminFee: 18000, intermediation: 0, irrf: 0, net: 172000,
  });
});

test('erp: intermediação que não cabe fica para a próxima parcela', () => {
  const p = computePayout({ items: [item('rent', 1000)], adminFeePercent: 10, intermediationRemaining: 200000, irrf: 5000 });
  assert.deepEqual([p.intermediation, p.net], [85000, 0]);
});

test('erp: divisão entre proprietários não perde centavo', () => {
  assert.deepEqual(splitByShares(100, [33.33, 33.33, 33.34]), [33, 33, 34]);
  const parts = splitPayout({ gross: 100001, adminFee: 10001, intermediation: 0, irrf: 0 }, [50, 50]);
  assert.equal(parts.reduce((s, p) => s + p.net, 0), 90000);
});

test('erp: participações somam 100 e parcela não fica zerada', () => {
  assert.throws(() => cleanOwners([{ personId: 'a', sharePercent: 60 }]), /100%/);
  assert.throws(() => cleanOwners([{ personId: 'a', sharePercent: 50 }, { personId: 'a', sharePercent: 50 }]), /repetido/);
  assert.throws(() => cleanItems([item('rent', 100), item('discount', 100)]), /maior que zero/);
});

test('erp: sem plano ou sem a linha ERP fica desligado', async () => {
  const catalog = { rows: [{ id: 'erp', label: 'ERP de aluguéis' }], plans: [{ id: 'com', items: { erp: true } }, { id: 'sem', items: {} }] };
  const db = { query: async () => ({ rows: [{ published: catalog }] }) };
  assert.equal((await planLimits(db, {})).erp, false);
  assert.equal((await planLimits(db, { plan_id: 'sem' })).erp, false);
  assert.equal((await planLimits(db, { plan_id: 'com' })).erp, true);
});

test('erp: corretor e plano sem ERP recebem 403; consultas filtram pelo cliente', async () => {
  const calls = [];
  const db = { query: async (sql, params) => (calls.push({ sql, params }), { rows: [] }) };
  const api = (ctx) => createImobContracts({ db, getImobTenant: async () => ({ tenant: { id: 't1' }, ...ctx }), toClient: (r) => r });
  await assert.rejects(api({ isManager: false }).queries['imob:erpListContracts']({}, {}), { statusCode: 403 });
  await assert.rejects(api({ isManager: true }).queries['imob:erpListContracts']({}, {}), { statusCode: 403 });
  assert.equal(calls.length, 0);
  await api({ isAdmin: true, isManager: true }).queries['imob:erpListPeople']({}, {});
  assert.deepEqual(calls[0].params, ['t1']);
});

test('erp: multa e juros no atraso, desconto só até o vencimento', () => {
  const terms = { total: 100000, rent: 80000, dueDate: '2026-03-10', finePercent: 10, interestMonthPercent: 1, discountPercent: 5 };
  assert.deepEqual(lateCharges({ ...terms, paidOn: '2026-03-25' }), { days: 15, fine: 10000, interest: 500, discount: 0 });
  assert.deepEqual(lateCharges({ ...terms, paidOn: '2026-03-10' }), { days: 0, fine: 0, interest: 0, discount: 4000 });
});

test('erp: reajuste composto, aniversário seguinte e multa rescisória proporcional', () => {
  assert.equal(Math.round(accumulate([10, 10]) * 100) / 100, 21);
  assert.equal(nextAdjustment('2025-03-15', null), '2026-03-15');
  assert.equal(nextAdjustment('2025-03-15', '2026-03-15'), '2027-03-15');
  const fine = terminationFine({ rent: 100000, fineMonths: 3, startDate: '2026-01-01', termMonths: 12, endDate: '2026-07-02' });
  assert.ok(Math.abs(fine - 150000) < 1000);
});

test('erp: lê OFX sem fechar as tags e ignora linha sem identificador', () => {
  const ofx = '<BANKTRANLIST><STMTTRN>\n<TRNTYPE>CREDIT\n<DTPOSTED>20260310120000[-3:BRT]\n<TRNAMT>1500,50\n<FITID>abc\n<MEMO>PIX aluguel\n</STMTTRN><STMTTRN>\n<TRNAMT>-10\n</STMTTRN></BANKTRANLIST>';
  assert.deepEqual(parseOfx(ofx), [{ fitid: 'abc', postedOn: '2026-03-10', amount: 150050, memo: 'PIX aluguel' }]);
});

test('erp: DRE deixa de fora o dinheiro de terceiros', () => {
  const d = buildDre([
    { name: 'Taxa de administração', kind: 'revenue', total: '200.00' },
    { name: 'Aluguéis de terceiros', kind: 'transfer', total: '2000.00' },
    { name: 'Marketing', kind: 'expense', total: '50.00' },
  ]);
  assert.deepEqual([d.revenue, d.expense, d.result], [20000, 5000, 15000]);
});
