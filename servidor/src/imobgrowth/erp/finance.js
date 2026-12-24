// ImobGrowth ERP — plano de contas, contas a pagar e a receber, fluxo de caixa e DRE.
// Os lançamentos de aluguel, repasse e comissão são derivados das baixas (sync), então um estorno some sozinho.

import crypto from 'node:crypto';
import { imobError } from '../core.js';
import { PAY_METHODS, TODAY_SQL, erpContext, integer, isoDate, money, monthOf, option, text, withTx } from './access.js';
import { addMonths, addMonthsToDate, buildDre, chargeTotal, computePayout, fromCents, toCents } from './math.js';

/** Plano de contas inicial de uma imobiliária. 'transfer' é dinheiro de terceiros: passa no caixa, fora da DRE. */
export const DEFAULT_ACCOUNTS = [
  ['admin_fee', 'Taxa de administração', 'revenue'],
  ['intermediation', 'Intermediação de locação', 'revenue'],
  ['sales_commission', 'Comissão de venda', 'revenue'],
  ['other_revenue', 'Outras receitas', 'revenue'],
  ['payroll', 'Salários e pró-labore', 'expense'],
  ['broker_commission', 'Comissão de corretores', 'expense'],
  ['office', 'Aluguel e despesas do escritório', 'expense'],
  ['marketing', 'Marketing e portais', 'expense'],
  ['taxes', 'Impostos e taxas', 'expense'],
  ['other_expense', 'Outras despesas', 'expense'],
  ['rent_received', 'Aluguéis de terceiros', 'transfer'],
  ['owner_payout', 'Repasses a proprietários', 'transfer'],
  ['third_party', 'Despesas de terceiros', 'transfer'],
];

const PAID_CHARGES = `FROM ig_rent_charges h JOIN ig_rent_contracts c ON c.id = h.contract_id
  WHERE h.tenant_id = $1 AND h.status = 'paid'`;

/** [sql que lista o que deve existir] por origem: id, conta, sentido, descrição, valor, competência, vencimento, pago em, caixa. */
const DERIVED = {
  rent: `SELECT h.id, 'rent_received' AS key, 'in' AS direction, 'Aluguel ' || h.competence || ' - ' || c.property_title AS description,
            h.paid_amount AS amount, (h.competence || '-01')::date AS competence_date, h.due_date, h.paid_on, TRUE AS cash
          ${PAID_CHARGES}`,
  admin_fee: `SELECT h.id, 'admin_fee' AS key, 'in' AS direction, 'Administração ' || h.competence || ' - ' || c.property_title,
            SUM(o.admin_fee), (h.competence || '-01')::date, h.paid_on, h.paid_on, FALSE
          FROM ig_rent_charges h JOIN ig_rent_contracts c ON c.id = h.contract_id JOIN ig_owner_payouts o ON o.charge_id = h.id
          WHERE h.tenant_id = $1 AND h.status = 'paid' GROUP BY h.id, c.property_title HAVING SUM(o.admin_fee) > 0`,
  intermediation: `SELECT h.id, 'intermediation' AS key, 'in' AS direction, 'Intermediação ' || h.competence || ' - ' || c.property_title,
            SUM(o.intermediation_fee), (h.competence || '-01')::date, h.paid_on, h.paid_on, FALSE
          FROM ig_rent_charges h JOIN ig_rent_contracts c ON c.id = h.contract_id JOIN ig_owner_payouts o ON o.charge_id = h.id
          WHERE h.tenant_id = $1 AND h.status = 'paid' GROUP BY h.id, c.property_title HAVING SUM(o.intermediation_fee) > 0`,
  payout: `SELECT o.id, 'owner_payout' AS key, 'out' AS direction, 'Repasse ' || h.competence || ' - ' || p.name,
            o.net, (h.competence || '-01')::date, o.paid_on, o.paid_on, TRUE
          FROM ig_owner_payouts o JOIN ig_rent_charges h ON h.id = o.charge_id JOIN ig_people p ON p.id = o.person_id
          WHERE o.tenant_id = $1 AND o.status = 'paid' AND o.net > 0`,
};

const SALES = `FROM ig_proposals o JOIN ig_properties p ON p.id = o.property_id AND p.purpose = 'sale'
  WHERE o.tenant_id = $1 AND o.status = 'accepted' AND o.commission_percent > 0`;
const SALE_DATE = `(COALESCE(o.decided_at, o.created_at) AT TIME ZONE 'America/Sao_Paulo')::date`;

/** Comissões ficam a receber (e a do corretor, a pagar) até o gestor dar baixa: a baixa nunca é sobrescrita. */
const SALE_DERIVED = {
  sale: `SELECT o.id, 'sales_commission' AS key, 'in' AS direction, 'Comissão de venda - ' || p.title AS description,
           ROUND(o.amount * o.commission_percent / 100, 2) AS amount, ${SALE_DATE} AS day ${SALES}`,
  broker: `SELECT o.id, 'broker_commission' AS key, 'out' AS direction, 'Comissão do corretor - ' || p.title AS description,
           ROUND(o.amount * o.commission_percent * o.broker_percent / 10000, 2) AS amount, ${SALE_DATE} AS day ${SALES} AND o.broker_percent > 0`,
};

export async function ensureAccounts(q, tenantId) {
  for (const [key, name, kind] of DEFAULT_ACCOUNTS) {
    await q.query(
      `INSERT INTO ig_accounts (tenant_id, system_key, name, kind) VALUES ($1, $2, $3, $4)
       ON CONFLICT (tenant_id, system_key) DO NOTHING`,
      [tenantId, key, name, kind],
    );
  }
}

/** Alinha os lançamentos derivados com as baixas, os repasses e as vendas. Pode rodar quantas vezes for. */
export async function syncEntries(db, tenantId) {
  await withTx(db, async (q) => {
    // Duas telas abertas não podem sincronizar o mesmo cliente ao mesmo tempo.
    await q.query('SELECT 1 FROM ig_tenants WHERE id = $1 FOR UPDATE', [tenantId]);
    await ensureAccounts(q, tenantId);
    for (const [source, select] of Object.entries(DERIVED)) {
      await q.query(
        `DELETE FROM ig_entries e WHERE e.tenant_id = $1 AND e.source = '${source}'
            AND e.source_id NOT IN (SELECT d.id FROM (${select}) d)`,
        [tenantId],
      );
      await q.query(
        `INSERT INTO ig_entries (tenant_id, account_id, direction, description, amount, competence_date, due_date, paid_on, cash, source, source_id)
         SELECT $1, a.id, d.direction, LEFT(d.description, 200), d.amount, d.competence_date, d.due_date, d.paid_on, d.cash, '${source}', d.id
           FROM (${select}) d(id, key, direction, description, amount, competence_date, due_date, paid_on, cash)
           JOIN ig_accounts a ON a.tenant_id = $1 AND a.system_key = d.key
         ON CONFLICT (tenant_id, source, source_id) DO UPDATE SET amount = EXCLUDED.amount, description = EXCLUDED.description,
           due_date = EXCLUDED.due_date, paid_on = EXCLUDED.paid_on`,
        [tenantId],
      );
    }
    for (const [source, select] of Object.entries(SALE_DERIVED)) {
      await q.query(
        `DELETE FROM ig_entries e WHERE e.tenant_id = $1 AND e.source = '${source}' AND e.paid_on IS NULL
            AND e.source_id NOT IN (SELECT d.id FROM (${select}) d)`,
        [tenantId],
      );
      await q.query(
        `INSERT INTO ig_entries (tenant_id, account_id, direction, description, amount, competence_date, due_date, source, source_id)
         SELECT $1, a.id, d.direction, LEFT(d.description, 200), d.amount, d.day, d.day, '${source}', d.id
           FROM (${select}) d JOIN ig_accounts a ON a.tenant_id = $1 AND a.system_key = d.key
         ON CONFLICT (tenant_id, source, source_id) DO NOTHING`,
        [tenantId],
      );
    }
  });
}

export function createImobFinance({ db, getImobTenant, toClient }) {
  const context = erpContext(db, getImobTenant);

  async function findAccount(q, tenantId, id) {
    const res = await q.query('SELECT * FROM ig_accounts WHERE id = $1 AND tenant_id = $2', [id, tenantId]);
    if (!res.rows[0]) throw imobError('Conta do plano não encontrada.', 404);
    return res.rows[0];
  }

  async function findBank(q, tenantId, id) {
    if (!id) return null;
    const res = await q.query('SELECT id FROM ig_bank_accounts WHERE id = $1 AND tenant_id = $2', [id, tenantId]);
    if (!res.rows[0]) throw imobError('Conta bancária não encontrada.', 404);
    return res.rows[0].id;
  }

  async function options(req, args = {}) {
    const { tenant } = await context(req, args);
    await ensureAccounts(db, tenant.id);
    const accounts = await db.query('SELECT * FROM ig_accounts WHERE tenant_id = $1 ORDER BY kind, name', [tenant.id]);
    const banks = await db.query(
      `SELECT b.*, b.opening_balance + COALESCE((SELECT SUM(CASE WHEN e.direction = 'in' THEN e.amount ELSE -e.amount END)
                  FROM ig_entries e WHERE e.bank_account_id = b.id AND e.cash AND e.paid_on IS NOT NULL), 0) AS balance
         FROM ig_bank_accounts b WHERE b.tenant_id = $1 ORDER BY b.name`,
      [tenant.id],
    );
    return { accounts: accounts.rows.map(toClient), banks: banks.rows.map(toClient) };
  }

  async function saveAccount(req, args = {}) {
    const { tenant } = await context(req, args);
    const name = text(args.name, 120);
    if (!name) throw imobError('Informe o nome da conta.');
    const res = args.id
      // Conta padrão muda de nome, não de tipo: os lançamentos automáticos dependem dela.
      ? await db.query('UPDATE ig_accounts SET name = $3, active = $4 WHERE id = $1 AND tenant_id = $2 RETURNING id', [args.id, tenant.id, name, args.active !== false])
      : await db.query('INSERT INTO ig_accounts (tenant_id, name, kind) VALUES ($1, $2, $3) RETURNING id',
        [tenant.id, name, option(args.kind, ['revenue', 'expense', 'transfer'], 'tipo da conta')]);
    if (!res.rows[0]) throw imobError('Conta do plano não encontrada.', 404);
    return true;
  }

  async function saveBank(req, args = {}) {
    const { tenant } = await context(req, args);
    const name = text(args.name, 120);
    if (!name) throw imobError('Informe o nome da conta bancária.');
    const balance = Number(args.openingBalance || 0);
    if (!Number.isFinite(balance) || Math.abs(balance) > 1e11) throw imobError('Saldo inicial inválido.');
    const res = args.id
      ? await db.query('UPDATE ig_bank_accounts SET name = $3, opening_balance = $4 WHERE id = $1 AND tenant_id = $2 RETURNING id', [args.id, tenant.id, name, balance])
      : await db.query('INSERT INTO ig_bank_accounts (tenant_id, name, opening_balance) VALUES ($1, $2, $3) RETURNING id', [tenant.id, name, balance]);
    if (!res.rows[0]) throw imobError('Conta bancária não encontrada.', 404);
    return true;
  }

  /** Contas a pagar e a receber do mês (por vencimento), mais as vencidas em aberto. */
  async function listEntries(req, args = {}) {
    const { tenant } = await context(req, args);
    const month = monthOf(args.month);
    await syncEntries(db, tenant.id);
    const res = await db.query(
      `SELECT e.*, to_char(e.competence_date, 'YYYY-MM-DD') AS competence_date, to_char(e.due_date, 'YYYY-MM-DD') AS due_date,
              to_char(e.paid_on, 'YYYY-MM-DD') AS paid_on, a.name AS account_name, a.kind AS account_kind
         FROM ig_entries e JOIN ig_accounts a ON a.id = e.account_id
        WHERE e.tenant_id = $1 AND e.cash
          AND (to_char(e.due_date, 'YYYY-MM') = $2 OR (e.paid_on IS NULL AND to_char(e.due_date, 'YYYY-MM') < $2 AND e.due_date < ${TODAY_SQL}))
        ORDER BY e.due_date, e.description LIMIT 1000`,
      [tenant.id, month],
    );
    return res.rows.map(toClient);
  }

  /** Lançamento manual; com `repeat`, cria um por mês. Editar muda só aquele mês. */
  async function saveEntry(req, args = {}) {
    const { tenant } = await context(req, args);
    const description = text(args.description, 200);
    if (!description) throw imobError('Informe a descrição.');
    const amount = money(args.amount, 'valor', { required: true });
    const dueDate = isoDate(args.dueDate, 'vencimento');
    const competence = isoDate(args.competenceDate || dueDate, 'competência');
    const account = await findAccount(db, tenant.id, args.accountId);
    const direction = account.kind === 'transfer' ? option(args.direction, ['in', 'out'], 'sentido') : account.kind === 'revenue' ? 'in' : 'out';
    const bank = await findBank(db, tenant.id, args.bankAccountId);
    if (args.id) {
      const res = await db.query(
        `UPDATE ig_entries SET account_id = $3, direction = $4, description = $5, amount = $6, due_date = $7, competence_date = $8,
                bank_account_id = $9 WHERE id = $1 AND tenant_id = $2 AND source = 'manual' RETURNING id`,
        [args.id, tenant.id, account.id, direction, description, amount, dueDate, competence, bank],
      );
      if (!res.rows[0]) throw imobError('Só lançamentos manuais podem ser editados.', 409);
      return true;
    }
    const repeat = integer(args.repeat ?? 1, 'A repetição em meses', 1, 60);
    const series = repeat > 1 ? crypto.randomUUID() : null;
    return withTx(db, async (q) => {
      for (let i = 0; i < repeat; i++) {
        await q.query(
          `INSERT INTO ig_entries (tenant_id, account_id, direction, description, amount, due_date, competence_date, bank_account_id, series_id)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
          [tenant.id, account.id, direction, description, amount, addMonthsToDate(dueDate, i), addMonthsToDate(competence, i), bank, series],
        );
      }
      return true;
    });
  }

  /** Baixa (ou reabre) um lançamento manual ou de comissão. Aluguel e repasse se baixam nas próprias telas. */
  async function setEntryPaid(req, args = {}) {
    const { tenant } = await context(req, args);
    const paidOn = args.paidOn ? isoDate(args.paidOn, 'data do pagamento') : null;
    if (paidOn && args.method) option(args.method, PAY_METHODS, 'forma de pagamento');
    const bank = await findBank(db, tenant.id, args.bankAccountId);
    const res = await db.query(
      `UPDATE ig_entries SET paid_on = $3, bank_account_id = COALESCE($4, bank_account_id)
        WHERE id = $1 AND tenant_id = $2 AND source IN ('manual', 'sale', 'broker') RETURNING id`,
      [args.id, tenant.id, paidOn, bank],
    );
    if (!res.rows[0]) throw imobError('Este lançamento se baixa em Cobranças ou Repasses.', 409);
    return true;
  }

  async function deleteEntry(req, args = {}) {
    const { tenant } = await context(req, args);
    const res = await db.query(
      `DELETE FROM ig_entries WHERE tenant_id = $2 AND source = 'manual'
          AND (id = $1 OR ($3 AND paid_on IS NULL AND series_id = (SELECT series_id FROM ig_entries WHERE id = $1 AND tenant_id = $2)
               AND due_date >= (SELECT due_date FROM ig_entries WHERE id = $1 AND tenant_id = $2)))`,
      [args.id, tenant.id, args.following === true],
    );
    if (!res.rowCount) throw imobError('Só lançamentos manuais podem ser excluídos.', 409);
    return true;
  }

  /** Seis meses a partir de `from`: realizado e previsto. */
  async function cashFlow(req, args = {}) {
    const { tenant } = await context(req, args);
    const from = monthOf(args.from);
    await syncEntries(db, tenant.id);
    const entries = (await db.query(
      `SELECT direction, amount, to_char(paid_on, 'YYYY-MM') AS paid_month,
              to_char(GREATEST(due_date, ${TODAY_SQL}), 'YYYY-MM') AS due_month
         FROM ig_entries WHERE tenant_id = $1 AND cash`,
      [tenant.id],
    )).rows;
    // Aluguéis ainda não recebidos e o repasse estimado de cada um.
    const open = (await db.query(
      `SELECT to_char(GREATEST(h.due_date, ${TODAY_SQL}), 'YYYY-MM') AS month, c.admin_fee_percent,
              json_agg(json_build_object('kind', i.kind, 'amount', i.amount, 'destination', i.destination)) AS items,
              EXISTS (SELECT 1 FROM ig_owner_payouts o WHERE o.charge_id = h.id) AS advanced
         FROM ig_rent_charges h JOIN ig_rent_contracts c ON c.id = h.contract_id JOIN ig_rent_charge_items i ON i.charge_id = h.id
        WHERE h.tenant_id = $1 AND h.status = 'open' GROUP BY h.id, c.admin_fee_percent`,
      [tenant.id],
    )).rows;
    const pending = (await db.query(
      `SELECT to_char(${TODAY_SQL}, 'YYYY-MM') AS month, COALESCE(SUM(net), 0) AS total
         FROM ig_owner_payouts WHERE tenant_id = $1 AND status = 'pending'`,
      [tenant.id],
    )).rows[0];

    const months = Array.from({ length: 6 }, (_, i) => ({ month: addMonths(from, i), in: 0, out: 0, forecastIn: 0, forecastOut: 0 }));
    const byMonth = new Map(months.map((m) => [m.month, m]));
    const add = (month, field, cents) => {
      const row = byMonth.get(month);
      if (row) row[field] += cents;
    };
    for (const e of entries) {
      const field = e.paid_month ? e.direction : e.direction === 'in' ? 'forecastIn' : 'forecastOut';
      add(e.paid_month ?? e.due_month, field, toCents(e.amount));
    }
    for (const h of open) {
      add(h.month, 'forecastIn', chargeTotal(h.items));
      if (!h.advanced) add(h.month, 'forecastOut', Math.max(0, computePayout({ items: h.items, adminFeePercent: h.admin_fee_percent }).net));
    }
    add(pending?.month, 'forecastOut', toCents(pending?.total));
    return months.map((m) => ({ month: m.month, in: fromCents(m.in), out: fromCents(m.out), forecastIn: fromCents(m.forecastIn), forecastOut: fromCents(m.forecastOut) }));
  }

  /** DRE de um intervalo de meses, por caixa (data do pagamento) ou competência. */
  async function dre(req, args = {}) {
    const { tenant } = await context(req, args);
    const from = monthOf(args.from);
    const to = monthOf(args.to || args.from);
    const column = args.basis === 'accrual' ? 'e.competence_date' : 'e.paid_on';
    await syncEntries(db, tenant.id);
    const res = await db.query(
      `SELECT a.name, a.kind, SUM(e.amount) AS total FROM ig_entries e JOIN ig_accounts a ON a.id = e.account_id
        WHERE e.tenant_id = $1 AND a.kind <> 'transfer' AND to_char(${column}, 'YYYY-MM') BETWEEN $2 AND $3
        GROUP BY a.id, a.name, a.kind ORDER BY SUM(e.amount) DESC`,
      [tenant.id, from, to],
    );
    const d = buildDre(res.rows);
    const list = (rows) => rows.map((r) => ({ name: r.name, total: fromCents(r.total) }));
    return { revenues: list(d.revenues), expenses: list(d.expenses), revenue: fromCents(d.revenue), expense: fromCents(d.expense), result: fromCents(d.result) };
  }

  return {
    queries: {
      'imob:erpFinanceOptions': options,
      'imob:erpListEntries': listEntries,
      'imob:erpCashFlow': cashFlow,
      'imob:erpDre': dre,
    },
    mutations: {
      'imob:erpSaveAccount': saveAccount,
      'imob:erpSaveBankAccount': saveBank,
      'imob:erpSaveEntry': saveEntry,
      'imob:erpSetEntryPaid': setEntryPaid,
      'imob:erpDeleteEntry': deleteEntry,
    },
  };
}
