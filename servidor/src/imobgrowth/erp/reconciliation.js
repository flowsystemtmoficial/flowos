// ImobGrowth ERP — conciliação bancária por arquivo OFX.

import { imobError } from '../core.js';
import { erpContext, withTx } from './access.js';
import { syncEntries } from './finance.js';
import { fromCents, parseOfx } from './math.js';

const MAX_FILE = 2_000_000;

export function createImobReconciliation({ db, getImobTenant, toClient }) {
  const context = erpContext(db, getImobTenant);

  async function findTransaction(q, tenantId, id) {
    const res = await q.query(
      `SELECT *, to_char(posted_on, 'YYYY-MM-DD') AS posted_on FROM ig_bank_transactions WHERE id = $1 AND tenant_id = $2 FOR UPDATE`,
      [id, tenantId],
    );
    if (!res.rows[0]) throw imobError('Transação não encontrada.', 404);
    return res.rows[0];
  }

  /** Importar o mesmo arquivo de novo não duplica: a chave é o FITID dentro da conta. */
  async function importOfx(req, args = {}) {
    const { tenant } = await context(req, args);
    const content = String(args.content || '');
    if (content.length > MAX_FILE) throw imobError('Arquivo grande demais. Exporte um período menor.');
    const rows = parseOfx(content);
    if (!rows.length) throw imobError('Não encontrei transações neste arquivo. Envie o extrato em OFX.');
    const bank = await db.query('SELECT id FROM ig_bank_accounts WHERE id = $1 AND tenant_id = $2', [args.bankAccountId, tenant.id]);
    if (!bank.rows[0]) throw imobError('Escolha a conta bancária.', 404);
    return withTx(db, async (q) => {
      let imported = 0;
      for (const t of rows) {
        const res = await q.query(
          `INSERT INTO ig_bank_transactions (tenant_id, bank_account_id, fitid, posted_on, amount, memo)
           VALUES ($1, $2, $3, $4, $5, $6) ON CONFLICT (bank_account_id, fitid) DO NOTHING RETURNING id`,
          [tenant.id, bank.rows[0].id, t.fitid, t.postedOn, fromCents(t.amount), t.memo],
        );
        imported += res.rows.length;
      }
      return { imported, repeated: rows.length - imported };
    });
  }

  /** Transações de uma conta, com os lançamentos de mesmo valor e data próxima (até 5 dias). */
  async function list(req, args = {}) {
    const { tenant } = await context(req, args);
    await syncEntries(db, tenant.id);
    const pending = args.status !== 'done';
    const res = await db.query(
      `SELECT t.id, to_char(t.posted_on, 'YYYY-MM-DD') AS posted_on, t.amount, t.memo, t.entry_id, e.description AS entry_description
         FROM ig_bank_transactions t LEFT JOIN ig_entries e ON e.id = t.entry_id
        WHERE t.tenant_id = $1 AND t.bank_account_id = $2 AND (t.entry_id IS NULL) = $3
        ORDER BY t.posted_on DESC LIMIT 200`,
      [tenant.id, args.bankAccountId, pending],
    );
    if (!pending) return res.rows.map((r) => ({ ...toClient(r), suggestions: [] }));
    const matches = await db.query(
      `SELECT t.id AS transaction_id, e.id, e.description, to_char(COALESCE(e.paid_on, e.due_date), 'YYYY-MM-DD') AS day
         FROM ig_bank_transactions t
         JOIN ig_entries e ON e.tenant_id = t.tenant_id AND e.cash AND e.amount = ABS(t.amount)
              AND e.direction = CASE WHEN t.amount > 0 THEN 'in' ELSE 'out' END
              AND ABS(COALESCE(e.paid_on, e.due_date) - t.posted_on) <= 5
              AND (e.bank_account_id IS NULL OR e.bank_account_id = t.bank_account_id)
        WHERE t.tenant_id = $1 AND t.bank_account_id = $2 AND t.entry_id IS NULL
          AND NOT EXISTS (SELECT 1 FROM ig_bank_transactions x WHERE x.entry_id = e.id)
        ORDER BY ABS(COALESCE(e.paid_on, e.due_date) - t.posted_on)`,
      [tenant.id, args.bankAccountId],
    );
    return res.rows.map((r) => ({
      ...toClient(r),
      suggestions: matches.rows.filter((m) => m.transaction_id === r.id).slice(0, 3).map(toClient),
    }));
  }

  async function link(q, tenantId, transaction, entryId) {
    const amount = Math.abs(Number(transaction.amount));
    const used = await q.query('SELECT 1 FROM ig_bank_transactions WHERE entry_id = $1 LIMIT 1', [entryId]);
    if (used.rows.length) throw imobError('Este lançamento já está conciliado.', 409);
    const entry = await q.query(
      `UPDATE ig_entries SET bank_account_id = $3, paid_on = COALESCE(paid_on, $4::date)
        WHERE id = $1 AND tenant_id = $2 AND cash AND amount = $5 AND direction = $6 RETURNING id`,
      [entryId, tenantId, transaction.bank_account_id, transaction.posted_on, amount, Number(transaction.amount) > 0 ? 'in' : 'out'],
    );
    if (!entry.rows[0]) throw imobError('O lançamento não tem o mesmo valor desta transação.', 409);
    await q.query('UPDATE ig_bank_transactions SET entry_id = $2 WHERE id = $1', [transaction.id, entryId]);
  }

  async function reconcile(req, args = {}) {
    const { tenant } = await context(req, args);
    return withTx(db, async (q) => {
      const t = await findTransaction(q, tenant.id, args.id);
      if (t.entry_id) throw imobError('Transação já conciliada.', 409);
      await link(q, tenant.id, t, args.entryId);
      return true;
    });
  }

  /** Cria o lançamento a partir da transação (tarifa, despesa que não estava cadastrada). */
  async function createFromTransaction(req, args = {}) {
    const { tenant } = await context(req, args);
    return withTx(db, async (q) => {
      const t = await findTransaction(q, tenant.id, args.id);
      if (t.entry_id) throw imobError('Transação já conciliada.', 409);
      const account = (await q.query('SELECT id, kind FROM ig_accounts WHERE id = $1 AND tenant_id = $2', [args.accountId, tenant.id])).rows[0];
      if (!account) throw imobError('Escolha a conta do plano.', 404);
      const direction = Number(t.amount) > 0 ? 'in' : 'out';
      if ((account.kind === 'revenue' && direction === 'out') || (account.kind === 'expense' && direction === 'in')) {
        throw imobError('A conta escolhida não combina com a entrada ou saída da transação.');
      }
      const entry = await q.query(
        `INSERT INTO ig_entries (tenant_id, account_id, direction, description, amount, competence_date, due_date)
         VALUES ($1, $2, $3, $4, $5, $6, $6) RETURNING id`,
        [tenant.id, account.id, direction, t.memo || 'Lançamento do extrato', Math.abs(Number(t.amount)), t.posted_on],
      );
      await link(q, tenant.id, t, entry.rows[0].id);
      return true;
    });
  }

  async function unlink(req, args = {}) {
    const { tenant } = await context(req, args);
    const res = await db.query('UPDATE ig_bank_transactions SET entry_id = NULL WHERE id = $1 AND tenant_id = $2 RETURNING id', [args.id, tenant.id]);
    if (!res.rows[0]) throw imobError('Transação não encontrada.', 404);
    return true;
  }

  return {
    queries: { 'imob:erpListTransactions': list },
    mutations: {
      'imob:erpImportOfx': importOfx,
      'imob:erpReconcile': reconcile,
      'imob:erpCreateFromTransaction': createFromTransaction,
      'imob:erpUnreconcile': unlink,
    },
  };
}
