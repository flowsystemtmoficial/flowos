// ImobGrowth ERP — régua de cobrança, multa e juros na baixa e reajuste anual.

import { imobError } from '../core.js';
import { TODAY_SQL, erpContext, isoDate, monthOf, text, withTx } from './access.js';
import { accumulate, chargeTotal, fromCents, lateCharges, nextAdjustment, toCents } from './math.js';

/** Séries mensais do SGS (Banco Central). */
const BCB_SERIES = { igpm: 189, ipca: 433 };

export async function fetchIndex(index, fetcher = fetch) {
  const series = BCB_SERIES[index];
  if (!series) return null;
  try {
    const res = await fetcher(`https://api.bcb.gov.br/dados/serie/bcdata.sgs.${series}/dados/ultimos/12?formato=json`, {
      signal: AbortSignal.timeout(8000),
    });
    if (!res.ok) return null;
    const rows = await res.json();
    if (!Array.isArray(rows) || rows.length !== 12) return null;
    const percent = accumulate(rows.map((r) => r.valor));
    return Number.isFinite(percent) ? { percent: Math.round(percent * 10000) / 10000, until: rows.at(-1).data } : null;
  } catch (err) {
    console.error('[ImobGrowth] índice do Banco Central:', err.message);
    return null;
  }
}

function adjustmentPercent(value) {
  const n = Number(value);
  if (!Number.isFinite(n) || n < -50 || n > 100 || n === 0) throw imobError('Informe o percentual do reajuste.');
  return Math.round(n * 10000) / 10000;
}

export function createImobCollections({ db, getImobTenant, toClient, fetcher = fetch }) {
  const context = erpContext(db, getImobTenant);

  async function quote(req, args = {}) {
    const { tenant } = await context(req, args);
    const paidOn = isoDate(args.paidOn, 'data do pagamento');
    const charge = (await db.query(
      `SELECT h.id, to_char(h.due_date, 'YYYY-MM-DD') AS due_date, c.late_fine_percent, c.interest_month_percent, c.early_discount_percent
         FROM ig_rent_charges h JOIN ig_rent_contracts c ON c.id = h.contract_id WHERE h.id = $1 AND h.tenant_id = $2`,
      [args.id, tenant.id],
    )).rows[0];
    if (!charge) throw imobError('Parcela não encontrada.', 404);
    const items = (await db.query('SELECT kind, amount FROM ig_rent_charge_items WHERE charge_id = $1', [charge.id])).rows;
    const q = lateCharges({
      total: chargeTotal(items),
      rent: chargeTotal(items.filter((i) => i.kind === 'rent')),
      dueDate: charge.due_date,
      paidOn,
      finePercent: charge.late_fine_percent,
      interestMonthPercent: charge.interest_month_percent,
      discountPercent: charge.early_discount_percent,
    });
    return { days: q.days, fine: fromCents(q.fine), interest: fromCents(q.interest), discount: fromCents(q.discount) };
  }

  /** A cobrar: vencendo nos próximos 5 dias, hoje e atrasadas, com o último contato. */
  async function listCollections(req, args = {}) {
    const { tenant } = await context(req, args);
    const res = await db.query(
      `SELECT h.id, h.contract_id, h.competence, h.gateway_url, to_char(h.due_date, 'YYYY-MM-DD') AS due_date,
              (h.due_date - ${TODAY_SQL})::int AS days_to_due, c.property_title, r.name AS renter_name, r.phone AS renter_phone,
              (SELECT COALESCE(SUM(CASE WHEN i.kind = 'discount' THEN -i.amount ELSE i.amount END), 0)
                 FROM ig_rent_charge_items i WHERE i.charge_id = h.id) AS total,
              last.note AS last_note, last.created_at AS last_contact_at
         FROM ig_rent_charges h
         JOIN ig_rent_contracts c ON c.id = h.contract_id
         JOIN ig_people r ON r.id = c.renter_id
         LEFT JOIN LATERAL (SELECT note, created_at FROM ig_rent_contacts k WHERE k.charge_id = h.id
                             ORDER BY k.created_at DESC LIMIT 1) last ON TRUE
        WHERE h.tenant_id = $1 AND h.status = 'open' AND h.due_date <= ${TODAY_SQL} + 5
        ORDER BY h.due_date, r.name LIMIT 500`,
      [tenant.id],
    );
    return res.rows.map(toClient);
  }

  async function logContact(req, args = {}) {
    const { tenant, user } = await context(req, args);
    const note = text(args.note, 500);
    if (!note) throw imobError('Escreva o que foi combinado.');
    const res = await db.query(
      `INSERT INTO ig_rent_contacts (tenant_id, charge_id, note, created_by)
       SELECT $1, id, $3, $4 FROM ig_rent_charges WHERE id = $2 AND tenant_id = $1 RETURNING id`,
      [tenant.id, args.chargeId, note, user.email],
    );
    if (!res.rows[0]) throw imobError('Parcela não encontrada.', 404);
    return true;
  }

  async function activeContracts(q, tenantId, id = null) {
    const res = await q.query(
      `SELECT c.id, c.property_title, c.rent_amount, c.adjust_index, c.term_months, to_char(c.start_date, 'YYYY-MM-DD') AS start_date,
              to_char(c.last_adjusted_on, 'YYYY-MM-DD') AS last_adjusted_on, r.name AS renter_name,
              to_char(${TODAY_SQL}, 'YYYY-MM-DD') AS today
         FROM ig_rent_contracts c JOIN ig_people r ON r.id = c.renter_id
        WHERE c.tenant_id = $1 AND c.status = 'active' AND ($2::uuid IS NULL OR c.id = $2::uuid)`,
      [tenantId, id],
    );
    return res.rows;
  }

  /** Aniversários vencidos ou nos próximos 30 dias. */
  async function adjustmentsDue(req, args = {}) {
    const { tenant } = await context(req, args);
    const rows = await activeContracts(db, tenant.id);
    return rows
      .map((c) => ({ ...c, due_on: nextAdjustment(c.start_date, c.last_adjusted_on) }))
      .filter((c) => Date.parse(c.due_on) - Date.parse(c.today) <= 30 * 86400000)
      .sort((a, b) => a.due_on.localeCompare(b.due_on))
      .map(toClient);
  }

  async function adjustmentIndex(req, args = {}) {
    await context(req, args);
    return (await fetchIndex(String(args.index || ''), fetcher)) ?? { percent: null, until: null };
  }

  /** Reajusta o contrato e as parcelas em aberto a partir da competência escolhida. */
  async function applyAdjustment(req, args = {}) {
    const { tenant } = await context(req, args);
    const percent = adjustmentPercent(args.percent);
    const from = monthOf(args.fromCompetence);
    return withTx(db, async (q) => {
      // Trava o contrato para o reajuste não ser aplicado duas vezes.
      await q.query('SELECT 1 FROM ig_rent_contracts WHERE id = $1 AND tenant_id = $2 FOR UPDATE', [args.contractId, tenant.id]);
      const [contract] = await activeContracts(q, tenant.id, args.contractId);
      if (!contract) throw imobError('Contrato não encontrado.', 404);
      const anniversary = nextAdjustment(contract.start_date, contract.last_adjusted_on);
      if (Date.parse(anniversary) - Date.parse(contract.today) > 30 * 86400000) throw imobError('Este contrato ainda não está na época do reajuste.', 409);
      const newAmount = fromCents(Math.round(toCents(contract.rent_amount) * (1 + percent / 100)));
      await q.query(
        'UPDATE ig_rent_contracts SET rent_amount = $3, last_adjusted_on = $4, updated_at = NOW() WHERE id = $1 AND tenant_id = $2',
        [contract.id, tenant.id, newAmount, anniversary],
      );
      await q.query(
        `UPDATE ig_rent_charge_items i SET amount = ROUND(i.amount * (1 + $3::numeric / 100), 2)
           FROM ig_rent_charges h WHERE h.id = i.charge_id AND h.contract_id = $1 AND h.tenant_id = $2 AND h.status = 'open'
            AND h.competence >= $4 AND i.kind = 'rent' AND NOT EXISTS (SELECT 1 FROM ig_owner_payouts o WHERE o.charge_id = h.id)`,
        [contract.id, tenant.id, percent, from],
      );
      await q.query(
        `INSERT INTO ig_rent_adjustments (tenant_id, contract_id, percent, old_amount, new_amount, from_competence)
         VALUES ($1, $2, $3, $4, $5, $6)`,
        [tenant.id, contract.id, percent, contract.rent_amount, newAmount, from],
      );
      return true;
    });
  }

  return {
    queries: {
      'imob:erpChargeQuote': quote,
      'imob:erpListCollections': listCollections,
      'imob:erpAdjustmentsDue': adjustmentsDue,
      'imob:erpAdjustmentIndex': adjustmentIndex,
    },
    mutations: {
      'imob:erpLogContact': logContact,
      'imob:erpApplyAdjustment': applyAdjustment,
    },
  };
}
