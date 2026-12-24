// ImobGrowth ERP — registro das notas emitidas por fora e dados para a DIMOB.

import { imobError } from '../core.js';
import { erpContext, integer, isoDate, monthOf, text } from './access.js';
import { syncEntries } from './finance.js';

/** Identifica a receita mesmo que o lançamento seja recriado por um estorno seguido de nova baixa. */
const NOTE_REF = `CASE WHEN e.source_id IS NULL THEN 'manual:' || e.id ELSE e.source || ':' || e.source_id END`;

const cleanDocument = (value) => {
  const d = String(value ?? '').replace(/\D/g, '');
  if (d && d.length !== 11 && d.length !== 14) throw imobError('CPF tem 11 dígitos e CNPJ, 14.');
  return d || null;
};

export function createImobFiscal({ db, getImobTenant, toClient }) {
  const context = erpContext(db, getImobTenant);

  /** Receitas do mês e a nota de cada uma. */
  async function listNotes(req, args = {}) {
    const { tenant } = await context(req, args);
    const month = monthOf(args.month);
    await syncEntries(db, tenant.id);
    const res = await db.query(
      `SELECT ${NOTE_REF} AS ref, e.description, e.amount, to_char(e.competence_date, 'YYYY-MM-DD') AS competence_date,
              n.number, to_char(n.issued_on, 'YYYY-MM-DD') AS issued_on, n.url
         FROM ig_entries e JOIN ig_accounts a ON a.id = e.account_id AND a.kind = 'revenue'
         LEFT JOIN ig_service_notes n ON n.tenant_id = e.tenant_id AND n.ref = ${NOTE_REF}
        WHERE e.tenant_id = $1 AND to_char(e.competence_date, 'YYYY-MM') = $2
        ORDER BY (n.number IS NOT NULL), e.competence_date, e.description`,
      [tenant.id, month],
    );
    return res.rows.map(toClient);
  }

  /** Número vazio apaga o registro. */
  async function saveNote(req, args = {}) {
    const { tenant } = await context(req, args);
    const ref = text(args.ref, 60);
    if (!ref) throw imobError('Receita não informada.');
    const number = text(args.number, 40);
    if (!number) {
      await db.query('DELETE FROM ig_service_notes WHERE tenant_id = $1 AND ref = $2', [tenant.id, ref]);
      return true;
    }
    const url = text(args.url, 500);
    if (url && !/^https?:\/\//i.test(url)) throw imobError('O link precisa começar com http.');
    await db.query(
      `INSERT INTO ig_service_notes (tenant_id, ref, number, issued_on, url) VALUES ($1, $2, $3, $4, $5)
       ON CONFLICT (tenant_id, ref) DO UPDATE SET number = EXCLUDED.number, issued_on = EXCLUDED.issued_on, url = EXCLUDED.url`,
      [tenant.id, ref, number, isoDate(args.issuedOn, 'data da nota'), url],
    );
    return true;
  }

  /** Locações recebidas no ano (por proprietário e mês) e vendas aceitas. */
  async function dimob(req, args = {}) {
    const { tenant } = await context(req, args);
    const year = integer(args.year, 'O ano', 2020, 2100);
    const rentals = await db.query(
      `SELECT to_char(h.paid_on, 'MM') AS month, p.name AS owner_name, p.document AS owner_document,
              r.name AS renter_name, r.document AS renter_document, c.property_title,
              to_char(c.start_date, 'YYYY-MM-DD') AS start_date,
              ROUND(SUM(s.base * o.share_percent / 100), 2) AS rent,
              SUM(o.admin_fee + o.intermediation_fee) AS commission, SUM(o.irrf) AS irrf
         FROM ig_owner_payouts o
         JOIN ig_rent_charges h ON h.id = o.charge_id AND h.status = 'paid'
         JOIN ig_rent_contracts c ON c.id = h.contract_id
         JOIN ig_people p ON p.id = o.person_id
         JOIN ig_people r ON r.id = c.renter_id
         CROSS JOIN LATERAL (SELECT COALESCE(SUM(CASE WHEN i.kind = 'discount' THEN -i.amount ELSE i.amount END), 0) AS base
                               FROM ig_rent_charge_items i
                              WHERE i.charge_id = h.id AND i.destination = 'owner' AND i.kind IN ('rent', 'discount', 'fine', 'interest')) s
        WHERE o.tenant_id = $1 AND EXTRACT(YEAR FROM h.paid_on) = $2
        GROUP BY 1, p.id, r.id, c.id ORDER BY p.name, c.property_title, 1`,
      [tenant.id, year],
    );
    const sales = await db.query(
      `SELECT o.id AS proposal_id, to_char(COALESCE(o.decided_at, o.created_at) AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD') AS date,
              pr.title AS property_title, o.amount, ROUND(o.amount * o.commission_percent / 100, 2) AS commission,
              w.owner_name AS seller_name, d.seller_document, l.name AS buyer_name, d.buyer_document
         FROM ig_proposals o
         JOIN ig_properties pr ON pr.id = o.property_id AND pr.purpose = 'sale'
         JOIN ig_leads l ON l.id = o.lead_id
         LEFT JOIN ig_property_owners w ON w.property_id = pr.id
         LEFT JOIN ig_sale_documents d ON d.proposal_id = o.id
        WHERE o.tenant_id = $1 AND o.status = 'accepted'
          AND EXTRACT(YEAR FROM COALESCE(o.decided_at, o.created_at) AT TIME ZONE 'America/Sao_Paulo') = $2
        ORDER BY 2`,
      [tenant.id, year],
    );
    return { rentals: rentals.rows.map(toClient), sales: sales.rows.map(toClient) };
  }

  async function saveSaleDocuments(req, args = {}) {
    const { tenant } = await context(req, args);
    const res = await db.query(
      `INSERT INTO ig_sale_documents (proposal_id, tenant_id, seller_document, buyer_document)
       SELECT id, $1, $3, $4 FROM ig_proposals WHERE id = $2 AND tenant_id = $1
       ON CONFLICT (proposal_id) DO UPDATE SET seller_document = EXCLUDED.seller_document, buyer_document = EXCLUDED.buyer_document
       RETURNING proposal_id`,
      [tenant.id, args.proposalId, cleanDocument(args.sellerDocument), cleanDocument(args.buyerDocument)],
    );
    if (!res.rows[0]) throw imobError('Venda não encontrada.', 404);
    return true;
  }

  return {
    queries: { 'imob:erpListNotes': listNotes, 'imob:erpDimob': dimob },
    mutations: { 'imob:erpSaveNote': saveNote, 'imob:erpSaveSaleDocuments': saveSaleDocuments },
  };
}
