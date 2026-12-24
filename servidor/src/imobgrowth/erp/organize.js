// ImobGrowth ERP — checklists dos contratos e painel.

import { imobError } from '../core.js';
import { TODAY_SQL, erpContext, text, withTx } from './access.js';
import { addMonthsToDate, fromCents, nextAdjustment, toCents } from './math.js';

/** Modelos prontos, usados enquanto o cliente não cria os dele. */
export const DEFAULT_CHECKLISTS = [
  { id: 'entrada', name: 'Entrada do inquilino', items: ['Contrato assinado', 'Vistoria de entrada', 'Entrega das chaves', 'Transferência de água e energia', 'Garantia conferida'] },
  { id: 'saida', name: 'Saída do inquilino', items: ['Aviso de saída recebido', 'Vistoria de saída', 'Devolução das chaves', 'Contas de consumo quitadas', 'Acerto da caução'] },
  { id: 'documentos', name: 'Documentação', items: ['Documento do inquilino', 'Comprovante de renda', 'Documento do proprietário', 'Matrícula do imóvel'] },
];

const cleanItems = (list) => (Array.isArray(list) ? list : []).map((i) => text(i, 200)).filter(Boolean).slice(0, 50);

export function createImobOrganize({ db, getImobTenant, toClient }) {
  const context = erpContext(db, getImobTenant);

  async function templates(q, tenantId) {
    const res = await q.query('SELECT id, name, items FROM ig_checklist_templates WHERE tenant_id = $1 ORDER BY name', [tenantId]);
    return res.rows.length ? res.rows : DEFAULT_CHECKLISTS;
  }

  async function listTemplates(req, args = {}) {
    const { tenant } = await context(req, args);
    return (await templates(db, tenant.id)).map(toClient);
  }

  /** Na primeira edição os modelos prontos são copiados para o cliente. */
  async function saveTemplate(req, args = {}) {
    const { tenant } = await context(req, args);
    const name = text(args.name, 120);
    const items = cleanItems(args.items);
    if (!args.remove && (!name || !items.length)) throw imobError('Informe o nome e ao menos um item.');
    return withTx(db, async (q) => {
      const own = await q.query('SELECT 1 FROM ig_checklist_templates WHERE tenant_id = $1 LIMIT 1', [tenant.id]);
      let id = args.id || null;
      if (!own.rows.length) {
        for (const d of DEFAULT_CHECKLISTS) {
          const res = await q.query('INSERT INTO ig_checklist_templates (tenant_id, name, items) VALUES ($1, $2, $3) RETURNING id', [tenant.id, d.name, JSON.stringify(d.items)]);
          if (d.id === id) id = res.rows[0].id;
        }
      }
      if (args.remove) await q.query('DELETE FROM ig_checklist_templates WHERE id = $1 AND tenant_id = $2', [id, tenant.id]);
      else if (id) await q.query('UPDATE ig_checklist_templates SET name = $3, items = $4 WHERE id = $1 AND tenant_id = $2', [id, tenant.id, name, JSON.stringify(items)]);
      else await q.query('INSERT INTO ig_checklist_templates (tenant_id, name, items) VALUES ($1, $2, $3)', [tenant.id, name, JSON.stringify(items)]);
      return true;
    });
  }

  async function contractChecklist(req, args = {}) {
    const { tenant } = await context(req, args);
    const res = await db.query(
      'SELECT * FROM ig_contract_checklist WHERE contract_id = $1 AND tenant_id = $2 ORDER BY checklist, position',
      [args.contractId, tenant.id],
    );
    return res.rows.map(toClient);
  }

  async function applyTemplate(req, args = {}) {
    const { tenant } = await context(req, args);
    return withTx(db, async (q) => {
      const contract = await q.query('SELECT id FROM ig_rent_contracts WHERE id = $1 AND tenant_id = $2 FOR UPDATE', [args.contractId, tenant.id]);
      if (!contract.rows[0]) throw imobError('Contrato não encontrado.', 404);
      const template = (await templates(q, tenant.id)).find((t) => String(t.id) === String(args.templateId));
      if (!template) throw imobError('Modelo não encontrado.', 404);
      const used = await q.query('SELECT 1 FROM ig_contract_checklist WHERE contract_id = $1 AND checklist = $2 LIMIT 1', [contract.rows[0].id, template.name]);
      if (used.rows.length) throw imobError('Este checklist já está no contrato.', 409);
      for (const [position, label] of template.items.entries()) {
        await q.query(
          'INSERT INTO ig_contract_checklist (tenant_id, contract_id, checklist, label, position) VALUES ($1, $2, $3, $4, $5)',
          [tenant.id, contract.rows[0].id, template.name, label, position],
        );
      }
      return true;
    });
  }

  async function updateItem(req, args = {}) {
    const { tenant } = await context(req, args);
    const url = text(args.url, 500);
    if (url && !/^https?:\/\//i.test(url)) throw imobError('O link precisa começar com http.');
    const res = await db.query(
      'UPDATE ig_contract_checklist SET done = $3, url = $4 WHERE id = $1 AND tenant_id = $2 RETURNING id',
      [args.id, tenant.id, args.done === true, url],
    );
    if (!res.rows[0]) throw imobError('Item não encontrado.', 404);
    return true;
  }

  async function dashboard(req, args = {}) {
    const { tenant } = await context(req, args);
    const total = `(SELECT COALESCE(SUM(CASE WHEN i.kind = 'discount' THEN -i.amount ELSE i.amount END), 0) FROM ig_rent_charge_items i WHERE i.charge_id = h.id)`;
    const charges = (await db.query(
      `SELECT COALESCE(SUM(h.paid_amount) FILTER (WHERE h.status = 'paid' AND to_char(h.paid_on, 'YYYY-MM') = to_char(${TODAY_SQL}, 'YYYY-MM')), 0) AS received,
              COALESCE(SUM(${total}) FILTER (WHERE h.status = 'open' AND to_char(h.due_date, 'YYYY-MM') = to_char(${TODAY_SQL}, 'YYYY-MM') AND h.due_date >= ${TODAY_SQL}), 0) AS to_receive,
              COALESCE(SUM(${total}) FILTER (WHERE h.status = 'open' AND h.due_date < ${TODAY_SQL}), 0) AS overdue,
              COUNT(*) FILTER (WHERE h.status = 'open' AND h.due_date < ${TODAY_SQL})::int AS overdue_count
         FROM ig_rent_charges h WHERE h.tenant_id = $1`,
      [tenant.id],
    )).rows[0] ?? {};
    const payouts = (await db.query(
      "SELECT COALESCE(SUM(net), 0) AS total, COUNT(*)::int AS n FROM ig_owner_payouts WHERE tenant_id = $1 AND status = 'pending'",
      [tenant.id],
    )).rows[0] ?? {};
    const contracts = (await db.query(
      `SELECT c.id, c.property_title, c.term_months, r.name AS renter_name, to_char(c.start_date, 'YYYY-MM-DD') AS start_date,
              to_char(c.last_adjusted_on, 'YYYY-MM-DD') AS last_adjusted_on, to_char(${TODAY_SQL}, 'YYYY-MM-DD') AS today
         FROM ig_rent_contracts c JOIN ig_people r ON r.id = c.renter_id WHERE c.tenant_id = $1 AND c.status = 'active'`,
      [tenant.id],
    )).rows;
    const within = (date, today, days) => Date.parse(date) - Date.parse(today) <= days * 86400000;
    const ending = contracts
      .map((c) => ({ id: c.id, property_title: c.property_title, renter_name: c.renter_name, ends_on: addMonthsToDate(c.start_date, c.term_months), today: c.today }))
      .filter((c) => within(c.ends_on, c.today, 60))
      .sort((a, b) => a.ends_on.localeCompare(b.ends_on));
    return {
      received: fromCents(toCents(charges.received)),
      toReceive: fromCents(toCents(charges.to_receive)),
      overdue: fromCents(toCents(charges.overdue)),
      overdueCount: charges.overdue_count ?? 0,
      pendingPayouts: fromCents(toCents(payouts.total)),
      pendingPayoutCount: payouts.n ?? 0,
      activeContracts: contracts.length,
      adjustmentsDue: contracts.filter((c) => within(nextAdjustment(c.start_date, c.last_adjusted_on), c.today, 30)).length,
      ending: ending.map(toClient),
    };
  }

  return {
    queries: {
      'imob:erpListChecklistTemplates': listTemplates,
      'imob:erpContractChecklist': contractChecklist,
      'imob:erpDashboard': dashboard,
    },
    mutations: {
      'imob:erpSaveChecklistTemplate': saveTemplate,
      'imob:erpApplyChecklist': applyTemplate,
      'imob:erpUpdateChecklistItem': updateItem,
    },
  };
}
