// ImobGrowth ERP — parcelas do aluguel, baixa manual e repasse ao proprietário.

import { imobError } from '../core.js';
import { PAY_METHODS, isoDate, money, option, requireErp, text, withTx } from './access.js';
import { chargeTotal, computePayout, fromCents, splitPayout, toCents } from './math.js';

const ITEM_KINDS = ['rent', 'condo', 'iptu', 'discount', 'extra', 'fine', 'interest'];

const CHARGE_SELECT = `SELECT h.*, to_char(h.due_date, 'YYYY-MM-DD') AS due_date, to_char(h.paid_on, 'YYYY-MM-DD') AS paid_on,
    c.property_title, c.guaranteed_payout, r.name AS renter_name, r.phone AS renter_phone
  FROM ig_rent_charges h
  JOIN ig_rent_contracts c ON c.id = h.contract_id
  JOIN ig_people r ON r.id = c.renter_id`;

const PAYOUT_SELECT = `SELECT o.*, to_char(o.paid_on, 'YYYY-MM-DD') AS paid_on, h.competence, h.status AS charge_status,
    to_char(h.paid_on, 'YYYY-MM-DD') AS charge_paid_on, h.contract_id, c.property_title,
    p.name AS owner_name, p.document AS owner_document, p.pix_key AS owner_pix_key, r.name AS renter_name
  FROM ig_owner_payouts o
  JOIN ig_rent_charges h ON h.id = o.charge_id
  JOIN ig_rent_contracts c ON c.id = h.contract_id
  JOIN ig_people p ON p.id = o.person_id
  JOIN ig_people r ON r.id = c.renter_id`;

export function cleanItems(list) {
  const items = (Array.isArray(list) ? list : []).slice(0, 20).map((i) => {
    const kind = option(i?.kind, ITEM_KINDS, 'tipo do item');
    return {
      kind,
      description: text(i?.description, 160),
      amount: money(i?.amount, 'item', { required: true }),
      destination: i?.destination === 'agency' ? 'agency' : 'owner',
    };
  });
  if (!items.length) throw imobError('A parcela precisa de pelo menos um item.');
  if (chargeTotal(items) <= 0) throw imobError('O total da parcela precisa ser maior que zero.');
  return items;
}

export function createImobCharges({ db, getImobTenant, toClient }) {
  async function context(req, args) {
    const ctx = await getImobTenant(req, args);
    await requireErp(db, ctx);
    return ctx;
  }

  async function lockCharge(q, tenantId, id) {
    const res = await q.query('SELECT * FROM ig_rent_charges WHERE id = $1 AND tenant_id = $2 FOR UPDATE', [id, tenantId]);
    if (!res.rows[0]) throw imobError('Parcela não encontrada.', 404);
    return res.rows[0];
  }

  const itemsOf = async (q, chargeIds) =>
    (await q.query('SELECT * FROM ig_rent_charge_items WHERE charge_id = ANY($1::uuid[]) ORDER BY position', [chargeIds])).rows;

  async function withItems(rows) {
    if (!rows.length) return [];
    const items = await itemsOf(db, rows.map((r) => r.id));
    return rows.map((row) => {
      const own = items.filter((i) => i.charge_id === row.id);
      return { ...toClient(row), total: fromCents(chargeTotal(own)), items: own.map(toClient) };
    });
  }

  /** Cria os repasses que faltam para a parcela (quem já tem não muda). */
  async function createPayouts(q, tenantId, charge) {
    // Trava o contrato: duas baixas ao mesmo tempo não cobram a intermediação em dobro.
    const contract = (await q.query('SELECT * FROM ig_rent_contracts WHERE id = $1 AND tenant_id = $2 FOR UPDATE', [charge.contract_id, tenantId])).rows[0];
    const owners = (await q.query('SELECT person_id, share_percent FROM ig_rent_contract_owners WHERE contract_id = $1 ORDER BY share_percent DESC, person_id', [contract.id])).rows;
    const existing = await q.query('SELECT 1 FROM ig_owner_payouts WHERE charge_id = $1 LIMIT 1', [charge.id]);
    if (existing.rows.length) return;
    const taken = await q.query(
      `SELECT COALESCE(SUM(o.intermediation_fee), 0) AS total FROM ig_owner_payouts o
         JOIN ig_rent_charges h ON h.id = o.charge_id WHERE h.contract_id = $1`,
      [contract.id],
    );
    const fee = Math.round((toCents(contract.rent_amount) * Number(contract.intermediation_percent)) / 100);
    const payout = computePayout({
      items: await itemsOf(q, [charge.id]),
      adminFeePercent: contract.admin_fee_percent,
      intermediationRemaining: fee - toCents(taken.rows[0]?.total),
      irrf: toCents(charge.irrf_amount),
    });
    if (payout.gross <= 0) return;
    const parts = splitPayout(payout, owners.map((o) => o.share_percent));
    for (const [i, part] of parts.entries()) {
      await q.query(
        `INSERT INTO ig_owner_payouts (tenant_id, charge_id, person_id, share_percent, gross, admin_fee, intermediation_fee, irrf, net)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
        [tenantId, charge.id, owners[i].person_id, owners[i].share_percent, fromCents(part.gross), fromCents(part.adminFee),
          fromCents(part.intermediation), fromCents(part.irrf), fromCents(part.net)],
      );
    }
  }

  /** Parcelas de um contrato, ou do mês de vencimento (com as atrasadas de meses anteriores). */
  async function listCharges(req, args = {}) {
    const { tenant } = await context(req, args);
    if (args.contractId) {
      const res = await db.query(`${CHARGE_SELECT} WHERE h.tenant_id = $1 AND h.contract_id = $2 ORDER BY h.competence`, [tenant.id, args.contractId]);
      return withItems(res.rows);
    }
    const month = String(args.month || '');
    if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(month)) throw imobError('Mês inválido.');
    const res = await db.query(
      `${CHARGE_SELECT}
        WHERE h.tenant_id = $1 AND h.status <> 'canceled' AND (to_char(h.due_date, 'YYYY-MM') = $2
           OR (h.status = 'open' AND to_char(h.due_date, 'YYYY-MM') < $2
               AND h.due_date < (NOW() AT TIME ZONE 'America/Sao_Paulo')::date))
        ORDER BY h.due_date, r.name`,
      [tenant.id, month],
    );
    return withItems(res.rows);
  }

  async function saveChargeItems(req, args = {}) {
    const { tenant } = await context(req, args);
    const items = cleanItems(args.items);
    const dueDate = isoDate(args.dueDate, 'vencimento');
    return withTx(db, async (q) => {
      const charge = await lockCharge(q, tenant.id, args.id);
      if (charge.status !== 'open') throw imobError('Só parcela em aberto pode ser editada.', 409);
      const payouts = await q.query('SELECT 1 FROM ig_owner_payouts WHERE charge_id = $1 LIMIT 1', [charge.id]);
      if (payouts.rows.length) throw imobError('Esta parcela já tem repasse gerado.', 409);
      await q.query('UPDATE ig_rent_charges SET due_date = $3 WHERE id = $1 AND tenant_id = $2', [charge.id, tenant.id, dueDate]);
      await q.query('DELETE FROM ig_rent_charge_items WHERE charge_id = $1 AND tenant_id = $2', [charge.id, tenant.id]);
      for (const [position, i] of items.entries()) {
        await q.query(
          `INSERT INTO ig_rent_charge_items (tenant_id, charge_id, kind, description, amount, destination, position)
           VALUES ($1, $2, $3, $4, $5, $6, $7)`,
          [tenant.id, charge.id, i.kind, i.description, i.amount, i.destination, position],
        );
      }
      return true;
    });
  }

  /**
   * Baixa de uma parcela já travada, pela tela ou pelo aviso do gateway. Com [received] (centavos), a
   * diferença para o total vira juros ou desconto.
   */
  async function settleCharge(q, tenantId, charge, { paidOn, method, irrf = 0, fine = 0, interest = 0, discount = 0, received = null }) {
    const items = await itemsOf(q, [charge.id]);
    // Com repasse já adiantado, o acréscimo (ou o desconto) fica com a imobiliária.
    const advanced = await q.query('SELECT 1 FROM ig_owner_payouts WHERE charge_id = $1 LIMIT 1', [charge.id]);
    const destination = advanced.rows.length ? 'agency' : 'owner';
    const difference = received === null ? 0 : received - chargeTotal(items);
    const extras = (received === null
      ? [['fine', 'Multa por atraso', fine], ['interest', 'Juros de mora', interest], ['discount', 'Desconto de pontualidade', discount]]
      : [['interest', 'Multa e juros', fromCents(Math.max(0, difference))], ['discount', 'Desconto', fromCents(Math.max(0, -difference))]]
    ).filter(([, , amount]) => amount > 0);
    for (const [i, [kind, description, amount]] of extras.entries()) {
      await q.query(
        `INSERT INTO ig_rent_charge_items (tenant_id, charge_id, kind, description, amount, destination, position, auto)
         VALUES ($1, $2, $3, $4, $5, $6, $7, TRUE)`,
        [tenantId, charge.id, kind, description, amount, destination, 90 + i],
      );
      items.push({ kind, amount, destination });
    }
    const total = chargeTotal(items);
    if (toCents(irrf) >= total) throw imobError('O IRRF precisa ser menor que o total da parcela.');
    await q.query(
      `UPDATE ig_rent_charges SET status = 'paid', paid_on = $3, paid_amount = $4, paid_method = $5, irrf_amount = $6
        WHERE id = $1 AND tenant_id = $2`,
      [charge.id, tenantId, paidOn, fromCents(total - toCents(irrf)), method, irrf],
    );
    await createPayouts(q, tenantId, { ...charge, irrf_amount: irrf });
  }

  /** Baixa pelo total da parcela. Multa e acréscimos entram antes como itens. */
  async function payCharge(req, args = {}) {
    const { tenant } = await context(req, args);
    const paidOn = isoDate(args.paidOn, 'data do pagamento');
    const method = option(args.method, PAY_METHODS, 'forma de pagamento');
    const irrf = money(args.irrfAmount, 'IRRF retido');
    return withTx(db, async (q) => {
      const charge = await lockCharge(q, tenant.id, args.id);
      if (charge.status !== 'open') throw imobError('Esta parcela não está em aberto.', 409);
      await settleCharge(q, tenant.id, charge, {
        paidOn,
        method,
        irrf,
        fine: money(args.fine, 'multa'),
        interest: money(args.interest, 'juros'),
        discount: money(args.discount, 'desconto'),
      });
      return true;
    });
  }

  /** Estorno da baixa. Repasse pendente some; repasse já pago só permanece no contrato com garantia. */
  async function reopenCharge(req, args = {}) {
    const { tenant } = await context(req, args);
    return withTx(db, async (q) => {
      const charge = await lockCharge(q, tenant.id, args.id);
      if (charge.status !== 'paid') throw imobError('Esta parcela não está baixada.', 409);
      const contract = await q.query('SELECT guaranteed_payout FROM ig_rent_contracts WHERE id = $1 AND tenant_id = $2', [charge.contract_id, tenant.id]);
      if (!contract.rows[0]?.guaranteed_payout) {
        const paid = await q.query("SELECT 1 FROM ig_owner_payouts WHERE charge_id = $1 AND status = 'paid' LIMIT 1", [charge.id]);
        if (paid.rows.length) throw imobError('O repasse desta parcela já foi pago. Desfaça o repasse antes.', 409);
        await q.query('DELETE FROM ig_owner_payouts WHERE charge_id = $1 AND tenant_id = $2', [charge.id, tenant.id]);
      }
      await q.query('DELETE FROM ig_rent_charge_items WHERE charge_id = $1 AND tenant_id = $2 AND auto', [charge.id, tenant.id]);
      await q.query(
        `UPDATE ig_rent_charges SET status = 'open', paid_on = NULL, paid_amount = NULL, paid_method = NULL, irrf_amount = 0
          WHERE id = $1 AND tenant_id = $2`,
        [charge.id, tenant.id],
      );
      return true;
    });
  }

  /** Repasse garantido: gera o repasse antes de o inquilino pagar. */
  async function advancePayout(req, args = {}) {
    const { tenant } = await context(req, args);
    return withTx(db, async (q) => {
      const charge = await lockCharge(q, tenant.id, args.id);
      const contract = await q.query('SELECT guaranteed_payout FROM ig_rent_contracts WHERE id = $1 AND tenant_id = $2', [charge.contract_id, tenant.id]);
      if (!contract.rows[0]?.guaranteed_payout) throw imobError('Este contrato não tem repasse garantido.', 409);
      if (charge.status !== 'open') throw imobError('Esta parcela não está em aberto.', 409);
      await createPayouts(q, tenant.id, charge);
      return true;
    });
  }

  async function listPayouts(req, args = {}) {
    const { tenant } = await context(req, args);
    const params = [tenant.id];
    const clauses = ['o.tenant_id = $1'];
    if (args.contractId) {
      params.push(args.contractId);
      clauses.push(`h.contract_id = $${params.length}`);
    }
    if (args.status === 'pending' || args.status === 'paid') {
      params.push(args.status);
      clauses.push(`o.status = $${params.length}`);
    }
    const res = await db.query(`${PAYOUT_SELECT} WHERE ${clauses.join(' AND ')} ORDER BY o.created_at DESC, p.name LIMIT 500`, params);
    return res.rows.map(toClient);
  }

  async function updatePayout(req, args = {}) {
    const { tenant } = await context(req, args);
    const expenses = money(args.expenses, 'despesas');
    const res = await db.query(
      `UPDATE ig_owner_payouts SET expenses = $3, expenses_note = $4, net = gross - admin_fee - intermediation_fee - irrf - $3
        WHERE id = $1 AND tenant_id = $2 AND status = 'pending' AND gross - admin_fee - intermediation_fee - irrf >= $3
        RETURNING id`,
      [args.id, tenant.id, expenses, text(args.expensesNote, 500)],
    );
    if (!res.rows[0]) throw imobError('Repasse já pago, ou a despesa passa do valor a repassar.', 409);
    return true;
  }

  async function payPayout(req, args = {}) {
    const { tenant } = await context(req, args);
    const res = await db.query(
      `UPDATE ig_owner_payouts SET status = 'paid', paid_on = $3, paid_method = $4
        WHERE id = $1 AND tenant_id = $2 AND status = 'pending' RETURNING id`,
      [args.id, tenant.id, isoDate(args.paidOn, 'data do repasse'), option(args.method, PAY_METHODS, 'forma de pagamento')],
    );
    if (!res.rows[0]) throw imobError('Repasse não encontrado ou já pago.', 409);
    return true;
  }

  async function reopenPayout(req, args = {}) {
    const { tenant } = await context(req, args);
    const res = await db.query(
      `UPDATE ig_owner_payouts SET status = 'pending', paid_on = NULL, paid_method = NULL
        WHERE id = $1 AND tenant_id = $2 AND status = 'paid' RETURNING id`,
      [args.id, tenant.id],
    );
    if (!res.rows[0]) throw imobError('Repasse não encontrado ou ainda pendente.', 409);
    return true;
  }

  return {
    settleCharge,
    queries: {
      'imob:erpListCharges': listCharges,
      'imob:erpListPayouts': listPayouts,
    },
    mutations: {
      'imob:erpSaveChargeItems': saveChargeItems,
      'imob:erpPayCharge': payCharge,
      'imob:erpReopenCharge': reopenCharge,
      'imob:erpAdvancePayout': advancePayout,
      'imob:erpUpdatePayout': updatePayout,
      'imob:erpPayPayout': payPayout,
      'imob:erpReopenPayout': reopenPayout,
    },
  };
}
