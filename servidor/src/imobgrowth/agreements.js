// ImobGrowth — contratos digitais: a imobiliária envia um link por signatário e cada um confirma.
// (Os contratos de aluguel do ERP, sem texto, ficam em erp/contracts.js.)
// Os handlers do corretor resolvem o tenant com getImobTenant; os públicos exigem slug + token.

import crypto from 'node:crypto';
import { imobError, toPublic } from './core.js';
import { logLeadEvent } from './crm.js';
import { brokerScope, requireManager } from './team.js';
import { requireErp, withTx } from './erp/access.js';
import { cleanSignature, maskDocument, proofOf, sha256 } from './acceptance.js';
import { AGREEMENT_KINDS, DEFAULT_TEMPLATES, fillTemplate, missingFields } from './agreement_templates.js';

/** Aditivo. Espelhado em scripts/migrations/imobgrowth.sql. */
export const IMOB_AGREEMENTS_SQL = `
CREATE TABLE IF NOT EXISTS ig_agreements (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  broker_id VARCHAR(64),
  kind VARCHAR(16) NOT NULL DEFAULT 'custom',
  title VARCHAR(200) NOT NULL,
  body TEXT NOT NULL,
  body_hash CHAR(64),
  status VARCHAR(10) NOT NULL DEFAULT 'draft',
  property_id UUID REFERENCES ig_properties(id) ON DELETE SET NULL,
  lead_id UUID REFERENCES ig_leads(id) ON DELETE SET NULL,
  rent_contract_id UUID,
  proposal_id UUID,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  sent_at TIMESTAMPTZ,
  completed_at TIMESTAMPTZ,
  canceled_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_ig_agreements_tenant ON ig_agreements(tenant_id, created_at DESC);
CREATE TABLE IF NOT EXISTS ig_agreement_signers (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  agreement_id UUID NOT NULL REFERENCES ig_agreements(id) ON DELETE CASCADE,
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  position SMALLINT NOT NULL DEFAULT 0,
  role VARCHAR(40),
  name VARCHAR(160) NOT NULL,
  document VARCHAR(14),
  phone VARCHAR(40),
  email VARCHAR(255),
  token VARCHAR(64) NOT NULL UNIQUE,
  viewed_at TIMESTAMPTZ,
  accepted_at TIMESTAMPTZ,
  accepted_name VARCHAR(160),
  accepted_document VARCHAR(14),
  ip VARCHAR(64),
  user_agent VARCHAR(400),
  accepted_hash CHAR(64)
);
CREATE INDEX IF NOT EXISTS idx_ig_agreement_signers ON ig_agreement_signers(agreement_id, position);
CREATE TABLE IF NOT EXISTS ig_agreement_templates (
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  kind VARCHAR(16) NOT NULL,
  title VARCHAR(200) NOT NULL,
  body TEXT NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (tenant_id, kind)
);
`;

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const TOKEN_RE = /^[A-Za-z0-9_-]{16,64}$/;
const MAX_SIGNERS = 10;
const MAX_BODY = 60000;

const clip = (value, max) => String(value ?? '').trim().slice(0, max) || null;
const brl = (value) => (Number(value) > 0 ? Number(value).toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' }) : null);
/** 'YYYY-MM-DD' → 'dd/mm/aaaa'. */
const brDate = (iso) => (iso ? String(iso).slice(0, 10).split('-').reverse().join('/') : null);
const percentText = (value) => (value === null || value === undefined ? null : String(Number(value)).replace('.', ','));

const formatDocument = (d) => {
  const digits = String(d || '');
  if (digits.length === 11) return digits.replace(/(\d{3})(\d{3})(\d{3})(\d{2})/, 'CPF $1.$2.$3-$4');
  if (digits.length === 14) return digits.replace(/(\d{2})(\d{3})(\d{3})(\d{4})(\d{2})/, 'CNPJ $1.$2.$3/$4-$5');
  return null;
};
const party = (person) => [person.name, formatDocument(person.document)].filter(Boolean).join(', ');
const signerFrom = (role, person) => ({
  role, name: person.name || '', document: person.document || '', phone: person.phone || '', email: person.email || '',
});

function cleanContent({ kind, title, body }) {
  if (!AGREEMENT_KINDS.includes(kind)) throw imobError('Tipo de contrato inválido.');
  const cleanTitle = clip(title, 200);
  if (!cleanTitle || cleanTitle.length < 3) throw imobError('Informe o título do contrato.');
  const cleanBody = String(body ?? '').replace(/\r\n/g, '\n').trim();
  if (cleanBody.length < 20) throw imobError('Escreva o texto do contrato.');
  if (cleanBody.length > MAX_BODY) throw imobError('Texto longo demais.');
  return { kind, title: cleanTitle, body: cleanBody };
}

function cleanSigners(list) {
  const signers = (Array.isArray(list) ? list : []).map((s) => {
    const name = clip(s?.name, 160);
    if (!name) throw imobError('Informe o nome de quem vai confirmar.');
    const document = String(s?.document ?? '').replace(/\D/g, '') || null;
    if (document && document.length !== 11 && document.length !== 14) throw imobError(`CPF/CNPJ inválido de ${name}.`);
    return { role: clip(s?.role, 40), name, document, phone: clip(s?.phone, 40), email: clip(s?.email, 255) };
  });
  if (!signers.length) throw imobError('Inclua quem vai confirmar o contrato.');
  if (signers.length > MAX_SIGNERS) throw imobError(`No máximo ${MAX_SIGNERS} pessoas por contrato.`);
  return signers;
}

export function createImobAgreements({ db, getImobTenant, toClient, ensureSchema, tenantColumns, onSigned = null }) {
  /** Corretor vê os que criou e os dos leads dele; gestor vê todos. `$2` é o brokerScope. */
  const VISIBLE = `($2::varchar IS NULL OR a.broker_id = $2
      OR EXISTS (SELECT 1 FROM ig_leads l WHERE l.id = a.lead_id AND l.tenant_id = a.tenant_id AND l.assigned_to = $2))`;

  async function findAgreement(q, ctx, id, lock = false) {
    if (!UUID_RE.test(String(id || ''))) throw imobError('Contrato não encontrado.', 404);
    const res = await q.query(
      `SELECT a.* FROM ig_agreements a WHERE a.tenant_id = $1 AND ${VISIBLE} AND a.id = $3${lock ? ' FOR UPDATE OF a' : ''}`,
      [ctx.tenant.id, brokerScope(ctx), id],
    );
    if (!res.rows[0]) throw imobError('Contrato não encontrado.', 404);
    return res.rows[0];
  }

  async function signersOf(q, agreementId) {
    const res = await q.query('SELECT * FROM ig_agreement_signers WHERE agreement_id = $1 ORDER BY position', [agreementId]);
    return res.rows;
  }

  async function listAgreements(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const res = await db.query(
      `SELECT a.id, a.kind, a.title, a.status, a.lead_id, a.created_at, a.completed_at,
              (SELECT COUNT(*)::int FROM ig_agreement_signers s WHERE s.agreement_id = a.id) AS signer_count,
              (SELECT COUNT(*)::int FROM ig_agreement_signers s WHERE s.agreement_id = a.id AND s.accepted_at IS NOT NULL) AS accepted_count
         FROM ig_agreements a WHERE a.tenant_id = $1 AND ${VISIBLE} ORDER BY a.created_at DESC LIMIT 300`,
      [ctx.tenant.id, brokerScope(ctx)],
    );
    return res.rows.map(toClient);
  }

  async function getAgreement(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const agreement = await findAgreement(db, ctx, args.id);
    const open = agreement.status === 'sent' || agreement.status === 'accepted';
    const signers = (await signersOf(db, agreement.id)).map((s) => toClient({ ...s, token: open ? s.token : null }));
    return { ...toClient(agreement), signers };
  }

  // ── Modelos e preenchimento ───────────────────────────────────────────────

  async function templateFor(tenantId, kind) {
    if (!AGREEMENT_KINDS.includes(kind)) throw imobError('Tipo de contrato inválido.');
    const res = await db.query('SELECT title, body FROM ig_agreement_templates WHERE tenant_id = $1 AND kind = $2', [tenantId, kind]);
    return res.rows[0] ? { ...res.rows[0], custom: true } : { ...DEFAULT_TEMPLATES[kind], custom: false };
  }

  async function getTemplate(req, args = {}) {
    const { tenant } = await getImobTenant(req, args);
    return { kind: args.kind, ...(await templateFor(tenant.id, args.kind)) };
  }

  async function saveTemplate(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { kind, title, body } = cleanContent(args);
    await db.query(
      `INSERT INTO ig_agreement_templates (tenant_id, kind, title, body) VALUES ($1, $2, $3, $4)
       ON CONFLICT (tenant_id, kind) DO UPDATE SET title = EXCLUDED.title, body = EXCLUDED.body, updated_at = NOW()`,
      [ctx.tenant.id, kind, title, body],
    );
    return true;
  }

  async function resetTemplate(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    await db.query('DELETE FROM ig_agreement_templates WHERE tenant_id = $1 AND kind = $2', [ctx.tenant.id, String(args.kind || '')]);
    return true;
  }

  async function propertyData(ctx, propertyId) {
    if (!UUID_RE.test(String(propertyId || ''))) return null;
    const res = await db.query('SELECT * FROM ig_properties WHERE id = $1 AND tenant_id = $2', [propertyId, ctx.tenant.id]);
    return res.rows[0] ?? null;
  }

  /** Mesmo critério da ficha: gestor vê todos; corretor, só onde é o captador. */
  async function ownerOf(ctx, propertyId) {
    const res = await db.query(
      'SELECT * FROM ig_property_owners WHERE property_id = $1 AND tenant_id = $2',
      [propertyId, ctx.tenant.id],
    );
    const row = res.rows[0];
    const mine = brokerScope(ctx);
    if (!row || (mine && row.captor_id !== mine)) return null;
    return { name: row.owner_name, phone: row.owner_phone, email: row.owner_email, commission: row.commission_percent };
  }

  const addressOf = (p) => [p?.address, p?.neighborhood, [p?.city, p?.state].filter(Boolean).join('/')].filter(Boolean).join(', ');

  async function rentSource(ctx, rentContractId) {
    await requireErp(db, ctx);
    if (!UUID_RE.test(String(rentContractId))) throw imobError('Contrato de aluguel não encontrado.', 404);
    const res = await db.query(
      `SELECT c.*, to_char(c.start_date, 'YYYY-MM-DD') AS start_date FROM ig_rent_contracts c WHERE c.id = $1 AND c.tenant_id = $2`,
      [rentContractId, ctx.tenant.id],
    );
    const c = res.rows[0];
    if (!c) throw imobError('Contrato de aluguel não encontrado.', 404);
    const people = await db.query('SELECT * FROM ig_people WHERE tenant_id = $1 AND id = ANY($2::uuid[])',
      [ctx.tenant.id, [c.renter_id, c.guarantor_id].filter(Boolean)]);
    const byId = new Map(people.rows.map((p) => [p.id, p]));
    const owners = (await db.query(
      `SELECT p.*, o.share_percent FROM ig_rent_contract_owners o JOIN ig_people p ON p.id = o.person_id
        WHERE o.contract_id = $1 AND p.tenant_id = $2 ORDER BY o.share_percent DESC, p.name`,
      [c.id, ctx.tenant.id],
    )).rows;
    const renter = byId.get(c.renter_id);
    const guarantor = byId.get(c.guarantor_id);
    const property = c.property_id ? await propertyData(ctx, c.property_id) : null;
    const guarantees = { none: 'sem garantia', deposit: 'caução', guarantor: 'fiador', insurance: 'seguro-fiança', other: 'outra, combinada entre as partes' };
    return {
      propertyId: property?.id ?? null,
      rentContractId: c.id,
      values: {
        locadores: owners.map(party).join('; '),
        locatario: renter ? party(renter) : null,
        garantia: guarantor ? `fiador: ${party(guarantor)}` : guarantees[c.guarantee],
        imovel: c.property_title,
        endereco: addressOf(property),
        valor: brl(c.rent_amount),
        condominio: brl(c.condo_amount) || 'não se aplica',
        iptu: brl(c.iptu_amount) || 'não se aplica',
        prazo: c.term_months,
        inicio: brDate(c.start_date),
        vencimento: c.due_day,
        indice: { igpm: 'IGP-M', ipca: 'IPCA' }[c.adjust_index] || 'combinado entre as partes',
        multa_atraso: percentText(c.late_fine_percent) || '10',
        juros: percentText(c.interest_month_percent) || '1',
        multa_rescisao: percentText(c.termination_fine_months) || '3',
      },
      signers: [
        ...(renter ? [signerFrom('Locatário', renter)] : []),
        ...owners.map((o) => signerFrom('Locador', o)),
        ...(guarantor ? [signerFrom('Fiador', guarantor)] : []),
      ],
    };
  }

  async function proposalSource(ctx, proposalId) {
    if (!UUID_RE.test(String(proposalId))) throw imobError('Proposta não encontrada.', 404);
    const res = await db.query(
      `SELECT o.*, to_char(o.valid_until, 'YYYY-MM-DD') AS valid_until, l.name AS lead_name, l.phone AS lead_phone,
              l.email AS lead_email, l.assigned_to
         FROM ig_proposals o JOIN ig_leads l ON l.id = o.lead_id AND l.tenant_id = o.tenant_id
        WHERE o.id = $1 AND o.tenant_id = $2`,
      [proposalId, ctx.tenant.id],
    );
    const o = res.rows[0];
    const mine = brokerScope(ctx);
    if (!o || (mine && o.assigned_to !== mine)) throw imobError('Proposta não encontrada.', 404);
    const property = o.property_id ? await propertyData(ctx, o.property_id) : null;
    const owner = property ? await ownerOf(ctx, property.id) : null;
    const buyer = { name: o.lead_name, phone: o.lead_phone, email: o.lead_email };
    return {
      propertyId: property?.id ?? null,
      leadId: o.lead_id,
      proposalId: o.id,
      values: {
        comprador: buyer.name,
        vendedor: owner?.name,
        imovel: property?.title,
        endereco: addressOf(property),
        valor: brl(o.amount),
        condicoes: o.conditions,
        validade: brDate(o.valid_until),
      },
      signers: [signerFrom('Comprador', buyer), ...(owner?.name ? [signerFrom('Vendedor', owner)] : [])],
    };
  }

  async function propertySource(ctx, kind, propertyId) {
    const property = await propertyData(ctx, propertyId);
    if (!property) throw imobError('Imóvel não encontrado.', 404);
    const owner = await ownerOf(ctx, property.id);
    return {
      propertyId: property.id,
      values: {
        proprietario: owner?.name,
        vendedor: owner?.name,
        imovel: property.title,
        endereco: addressOf(property),
        finalidade: property.purpose === 'sale' ? 'venda' : 'locação',
        valor: brl(property.price),
        comissao: percentText(owner?.commission),
        exclusividade: property.exclusive ? 'com exclusividade' : 'sem exclusividade',
      },
      signers: owner?.name ? [signerFrom(kind === 'sale' ? 'Vendedor' : 'Proprietário', owner)] : [],
    };
  }

  /** Rascunho preenchido a partir da tela de origem. Nada é gravado. */
  async function agreementDraft(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const { tenant } = ctx;
    const template = await templateFor(tenant.id, args.kind);
    let source = { values: {}, signers: [] };
    if (args.kind === 'rent' && args.rentContractId) source = await rentSource(ctx, args.rentContractId);
    else if (args.proposalId) source = await proposalSource(ctx, args.proposalId);
    else if (args.propertyId) source = await propertySource(ctx, args.kind, args.propertyId);

    const values = {
      ...source.values,
      imobiliaria: tenant.name,
      creci: [tenant.creci, tenant.creci_state].filter(Boolean).join('/'),
      cidade: tenant.city,
      data: new Date().toLocaleDateString('pt-BR', { timeZone: 'America/Sao_Paulo' }),
    };
    return {
      title: template.title,
      body: fillTemplate(template.body, values),
      signers: source.signers,
      propertyId: source.propertyId ?? null,
      leadId: source.leadId ?? null,
      rentContractId: source.rentContractId ?? null,
      proposalId: source.proposalId ?? null,
    };
  }

  // ── Ciclo de vida ─────────────────────────────────────────────────────────

  /** Vínculos só entram se forem do mesmo cliente (e, para corretor, lead dele). */
  async function cleanLinks(ctx, args) {
    const check = async (id, sql, params = []) => {
      if (!id) return null;
      if (!UUID_RE.test(String(id))) throw imobError('Vínculo inválido.');
      const res = await db.query(sql, [id, ctx.tenant.id, ...params]);
      if (!res.rows[0]) throw imobError('Vínculo não encontrado.', 404);
      return id;
    };
    return [
      await check(args.propertyId, 'SELECT 1 FROM ig_properties WHERE id = $1 AND tenant_id = $2'),
      await check(args.leadId,
        'SELECT 1 FROM ig_leads WHERE id = $1 AND tenant_id = $2 AND ($3::varchar IS NULL OR assigned_to = $3)',
        [brokerScope(ctx)]),
      await check(args.rentContractId, 'SELECT 1 FROM ig_rent_contracts WHERE id = $1 AND tenant_id = $2'),
      await check(args.proposalId, 'SELECT 1 FROM ig_proposals WHERE id = $1 AND tenant_id = $2'),
    ];
  }

  async function saveAgreement(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const { kind, title, body } = cleanContent(args);
    const signers = cleanSigners(args.signers);
    const links = args.id ? null : await cleanLinks(ctx, args);

    return withTx(db, async (q) => {
      let id;
      if (args.id) {
        const current = await findAgreement(q, ctx, args.id, true);
        if (current.status !== 'draft') throw imobError('Contrato já enviado não muda. Cancele e crie outro.', 409);
        id = current.id;
        await q.query(
          'UPDATE ig_agreements SET kind = $3, title = $4, body = $5, updated_at = NOW() WHERE id = $1 AND tenant_id = $2',
          [id, ctx.tenant.id, kind, title, body],
        );
        await q.query('DELETE FROM ig_agreement_signers WHERE agreement_id = $1', [id]);
      } else {
        const created = await q.query(
          `INSERT INTO ig_agreements (tenant_id, broker_id, kind, title, body, property_id, lead_id, rent_contract_id, proposal_id)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9) RETURNING id`,
          [ctx.tenant.id, brokerScope(ctx), kind, title, body, ...links],
        );
        id = created.rows[0].id;
      }
      for (const [position, s] of signers.entries()) {
        await q.query(
          `INSERT INTO ig_agreement_signers (agreement_id, tenant_id, position, role, name, document, phone, email, token)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
          [id, ctx.tenant.id, position, s.role, s.name, s.document, s.phone, s.email, crypto.randomBytes(18).toString('base64url')],
        );
      }
      return { id };
    });
  }

  async function sendAgreement(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const agreement = await withTx(db, async (q) => {
      const current = await findAgreement(q, ctx, args.id, true);
      if (current.status !== 'draft') throw imobError('Este contrato já foi enviado.', 409);
      const missing = missingFields(`${current.title}\n${current.body}`);
      if (missing.length) throw imobError(`Preencha antes de enviar: ${missing.join(', ')}.`);
      await q.query(
        "UPDATE ig_agreements SET status = 'sent', body_hash = $3, sent_at = NOW(), updated_at = NOW() WHERE id = $1 AND tenant_id = $2",
        [current.id, ctx.tenant.id, sha256(`${current.title}\n\n${current.body}`)],
      );
      return current;
    });
    if (agreement.lead_id) {
      await logLeadEvent(db, ctx.tenant.id, agreement.lead_id, 'agreement_sent', `Contrato enviado: ${agreement.title}`);
    }
    return true;
  }

  async function cancelAgreement(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const current = await findAgreement(db, ctx, args.id);
    const res = await db.query(
      `UPDATE ig_agreements SET status = 'canceled', canceled_at = NOW(), updated_at = NOW()
        WHERE id = $1 AND tenant_id = $2 AND status IN ('draft', 'sent') RETURNING id`,
      [current.id, ctx.tenant.id],
    );
    if (!res.rows[0]) throw imobError('Contrato já confirmado ou cancelado não pode ser cancelado.', 409);
    return true;
  }

  async function deleteAgreement(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const current = await findAgreement(db, ctx, args.id);
    const res = await db.query(
      "DELETE FROM ig_agreements WHERE id = $1 AND tenant_id = $2 AND status = 'draft' RETURNING id",
      [current.id, ctx.tenant.id],
    );
    if (!res.rows[0]) throw imobError('Só rascunho pode ser excluído. Cancele o contrato.', 409);
    return true;
  }

  // ── Público ───────────────────────────────────────────────────────────────

  async function findPublic(slug, token) {
    await ensureSchema();
    const s = String(slug || '').trim().toLowerCase();
    if (!s || !TOKEN_RE.test(String(token || ''))) return null;
    const t = await db.query(`SELECT ${tenantColumns} FROM ig_tenants WHERE slug = $1 AND status = 'active' LIMIT 1`, [s]);
    const tenant = t.rows[0];
    if (!tenant) return null;
    const res = await db.query(
      `SELECT s.id AS signer_id, a.id AS agreement_id FROM ig_agreement_signers s
         JOIN ig_agreements a ON a.id = s.agreement_id AND a.tenant_id = s.tenant_id
        WHERE s.token = $1 AND s.tenant_id = $2 AND a.status <> 'draft'`,
      [token, tenant.id],
    );
    return res.rows[0] ? { tenant, ...res.rows[0] } : null;
  }

  async function publicView(found) {
    const res = await db.query('SELECT * FROM ig_agreements WHERE id = $1', [found.agreement_id]);
    const a = res.rows[0];
    const signers = await signersOf(db, a.id);
    const me = signers.find((s) => s.id === found.signer_id);
    const iso = (d) => (d ? new Date(d).toISOString() : null);
    return {
      tenant: toPublic(found.tenant),
      title: a.title,
      status: a.status,
      body: a.status === 'canceled' ? null : a.body,
      hash: a.body_hash,
      me: {
        role: me.role,
        name: me.name,
        acceptedAt: iso(me.accepted_at),
        acceptedName: me.accepted_name,
        acceptedDocument: maskDocument(me.accepted_document),
      },
      signers: signers.map((s) => ({ role: s.role, name: s.accepted_name || s.name, acceptedAt: iso(s.accepted_at) })),
    };
  }

  async function publicAgreement(slug, token) {
    const found = await findPublic(slug, token);
    return found ? publicView(found) : null;
  }

  /** Chamada pelo navegador: a prévia de link do WhatsApp não conta. */
  async function publicAgreementView(slug, token) {
    const found = await findPublic(slug, token);
    if (!found) throw imobError('Contrato não encontrado.', 404);
    await db.query('UPDATE ig_agreement_signers SET viewed_at = NOW() WHERE id = $1 AND viewed_at IS NULL', [found.signer_id]);
    return { ok: true };
  }

  async function publicAgreementAccept(slug, token, body, req) {
    const found = await findPublic(slug, token);
    if (!found) throw imobError('Contrato não encontrado.', 404);
    const signature = cleanSignature(body);
    const { ip, userAgent } = proofOf(req);

    const completed = await withTx(db, async (q) => {
      // A trava no contrato impede que os dois últimos aceites deixem o status para trás.
      const res = await q.query('SELECT * FROM ig_agreements WHERE id = $1 FOR UPDATE', [found.agreement_id]);
      const agreement = res.rows[0];
      const signer = (await signersOf(q, agreement.id)).find((s) => s.id === found.signer_id);
      if (!signer) throw imobError('Contrato não encontrado.', 404);
      if (signer.accepted_at) return null;
      if (agreement.status !== 'sent') throw imobError('Este contrato não está mais disponível para confirmação.', 409);
      if (signer.document && signer.document !== signature.document) {
        throw imobError('O CPF/CNPJ não confere com o cadastrado. Confira o número ou fale com a imobiliária.');
      }
      await q.query(
        `UPDATE ig_agreement_signers SET accepted_at = NOW(), accepted_name = $2, accepted_document = $3, ip = $4,
                user_agent = $5, accepted_hash = $6 WHERE id = $1`,
        [signer.id, signature.name, signature.document, ip, userAgent, agreement.body_hash],
      );
      const pending = await q.query(
        'SELECT COUNT(*)::int AS n FROM ig_agreement_signers WHERE agreement_id = $1 AND accepted_at IS NULL',
        [agreement.id],
      );
      const done = pending.rows[0].n === 0;
      if (done) {
        await q.query("UPDATE ig_agreements SET status = 'accepted', completed_at = NOW(), updated_at = NOW() WHERE id = $1", [agreement.id]);
      }
      return { agreement, done };
    });

    if (completed) {
      const { agreement, done } = completed;
      const detail = done ? `Contrato confirmado por todos: ${agreement.title}` : `${signature.name} confirmou: ${agreement.title}`;
      if (agreement.lead_id) await logLeadEvent(db, found.tenant.id, agreement.lead_id, 'agreement_accepted', detail);
      onSigned?.({ tenant: found.tenant, agreementId: agreement.id, assignee: agreement.broker_id, detail });
    }
    return publicView(found);
  }

  return {
    queries: {
      'imob:listAgreements': listAgreements,
      'imob:getAgreement': getAgreement,
      'imob:agreementDraft': agreementDraft,
      'imob:getAgreementTemplate': getTemplate,
    },
    mutations: {
      'imob:saveAgreement': saveAgreement,
      'imob:sendAgreement': sendAgreement,
      'imob:cancelAgreement': cancelAgreement,
      'imob:deleteAgreement': deleteAgreement,
      'imob:saveAgreementTemplate': saveTemplate,
      'imob:resetAgreementTemplate': resetTemplate,
    },
    publicAgreement,
    publicAgreementView,
    publicAgreementAccept,
  };
}
