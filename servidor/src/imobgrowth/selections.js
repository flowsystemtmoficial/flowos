// ImobGrowth — página do cliente: uma seleção de imóveis por lead, aberta por link secreto.
// Os handlers do corretor resolvem o tenant com getImobTenant; os públicos exigem slug + token.

import crypto from 'node:crypto';
import { imobError, toPublic } from './core.js';
import { logLeadEvent } from './crm.js';
import { brokerScope } from './team.js';

/** Aditivo. Espelhado em scripts/migrations/imobgrowth.sql. */
export const IMOB_SELECTIONS_SQL = `
CREATE TABLE IF NOT EXISTS ig_selections (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  lead_id UUID NOT NULL UNIQUE REFERENCES ig_leads(id) ON DELETE CASCADE,
  token VARCHAR(64) NOT NULL UNIQUE,
  message VARCHAR(600),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  last_viewed_at TIMESTAMPTZ,
  view_logged_at TIMESTAMPTZ,
  revoked_at TIMESTAMPTZ
);
CREATE TABLE IF NOT EXISTS ig_selection_items (
  selection_id UUID NOT NULL REFERENCES ig_selections(id) ON DELETE CASCADE,
  property_id UUID NOT NULL REFERENCES ig_properties(id) ON DELETE CASCADE,
  position SMALLINT NOT NULL DEFAULT 0,
  reaction VARCHAR(10),
  reacted_at TIMESTAMPTZ,
  PRIMARY KEY (selection_id, property_id)
);
`;

export const SELECTION_REACTIONS = {
  interest: 'Gostou',
  info: 'Quer mais informações',
  visit: 'Quer visitar',
  discard: 'Não faz sentido',
};

const MAX_ITEMS = 20;
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const TOKEN_RE = /^[A-Za-z0-9_-]{16,64}$/;

/** Mesmo critério do site público: sem oculto, pendente de aprovação ou alugado por contrato. */
const visibleSql = (alias) => `${alias}.status <> 'hidden' AND ${alias}.pending_approval = FALSE
  AND NOT EXISTS (SELECT 1 FROM ig_rent_contracts c WHERE c.property_id = ${alias}.id AND c.status = 'active')`;

export function createImobSelections({ db, getImobTenant, toClient, ensureSchema, tenantColumns, onReaction = null }) {
  async function findLead(req, args) {
    const ctx = await getImobTenant(req, args);
    const mine = brokerScope(ctx);
    if (!UUID_RE.test(String(args.leadId || ''))) throw imobError('Lead é obrigatório.');
    const res = await db.query('SELECT id, assigned_to FROM ig_leads WHERE id = $1 AND tenant_id = $2', [args.leadId, ctx.tenant.id]);
    const lead = res.rows[0];
    if (!lead || (mine && lead.assigned_to !== mine)) throw imobError('Lead não encontrado.', 404);
    return { tenantId: ctx.tenant.id, lead };
  }

  /** Página ativa do lead com os imóveis e as respostas; null quando não há (ou foi desativada). */
  async function readSelection(tenantId, leadId) {
    const res = await db.query(
      'SELECT * FROM ig_selections WHERE tenant_id = $1 AND lead_id = $2 AND revoked_at IS NULL',
      [tenantId, leadId],
    );
    const sel = res.rows[0];
    if (!sel) return null;
    const items = await db.query(
      `SELECT i.property_id, i.reaction, i.reacted_at, p.title, p.price, (${visibleSql('p')}) AS visible
         FROM ig_selection_items i JOIN ig_properties p ON p.id = i.property_id AND p.tenant_id = $2
        WHERE i.selection_id = $1 ORDER BY i.position`,
      [sel.id, tenantId],
    );
    return {
      ...toClient({ token: sel.token, message: sel.message, last_viewed_at: sel.last_viewed_at }),
      items: items.rows.map((r) => toClient(r)),
    };
  }

  async function getSelection(req, args = {}) {
    const { tenantId, lead } = await findLead(req, args);
    return readSelection(tenantId, lead.id);
  }

  /** Cria ou atualiza mantendo o link. Depois de desativada, o link novo é outro. */
  async function saveSelection(req, args = {}) {
    const { tenantId, lead } = await findLead(req, args);
    const ids = [...new Set((Array.isArray(args.propertyIds) ? args.propertyIds : []).map(String))];
    if (!ids.length) throw imobError('Escolha ao menos um imóvel.');
    if (ids.length > MAX_ITEMS) throw imobError(`A página aceita até ${MAX_ITEMS} imóveis.`);
    if (ids.some((id) => !UUID_RE.test(id))) throw imobError('Imóvel não encontrado.', 404);
    const found = await db.query(
      `SELECT p.id FROM ig_properties p WHERE p.tenant_id = $1 AND p.id = ANY($2::uuid[]) AND ${visibleSql('p')}`,
      [tenantId, ids],
    );
    if (found.rows.length !== ids.length) throw imobError('Há imóvel oculto, pendente ou alugado na seleção. Desmarque e salve de novo.');

    const message = String(args.message ?? '').trim().slice(0, 600) || null;
    const saved = await db.query(
      `INSERT INTO ig_selections AS s (tenant_id, lead_id, token, message) VALUES ($1, $2, $3, $4)
       ON CONFLICT (lead_id) DO UPDATE SET
         token = CASE WHEN s.revoked_at IS NULL THEN s.token ELSE EXCLUDED.token END,
         message = EXCLUDED.message, revoked_at = NULL, updated_at = NOW()
       RETURNING id, (xmax = 0) AS created`,
      [tenantId, lead.id, crypto.randomBytes(18).toString('base64url'), message],
    );
    const selectionId = saved.rows[0].id;
    await db.query('DELETE FROM ig_selection_items WHERE selection_id = $1 AND NOT (property_id = ANY($2::uuid[]))', [selectionId, ids]);
    await db.query(
      `INSERT INTO ig_selection_items (selection_id, property_id, position)
       SELECT $1, x.id, x.n FROM unnest($2::uuid[]) WITH ORDINALITY AS x(id, n)
       ON CONFLICT (selection_id, property_id) DO UPDATE SET position = EXCLUDED.position`,
      [selectionId, ids],
    );
    if (saved.rows[0].created) {
      await logLeadEvent(db, tenantId, lead.id, 'page_created', `Página do cliente criada com ${ids.length} imóvel(is)`);
    }
    return readSelection(tenantId, lead.id);
  }

  async function revokeSelection(req, args = {}) {
    const { tenantId, lead } = await findLead(req, args);
    await db.query('UPDATE ig_selections SET revoked_at = NOW() WHERE tenant_id = $1 AND lead_id = $2', [tenantId, lead.id]);
    return true;
  }

  // ── Público ───────────────────────────────────────────────────────────────

  async function findPublic(slug, token) {
    await ensureSchema();
    const s = String(slug || '').trim().toLowerCase();
    if (!s || !TOKEN_RE.test(String(token || ''))) return null;
    const t = await db.query(
      `SELECT ${tenantColumns} FROM ig_tenants WHERE slug = $1 AND status = 'active' AND site_enabled = TRUE LIMIT 1`,
      [s],
    );
    const tenant = t.rows[0];
    if (!tenant) return null;
    const res = await db.query(
      `SELECT s.id, s.lead_id, s.message, l.name AS lead_name, l.assigned_to
         FROM ig_selections s JOIN ig_leads l ON l.id = s.lead_id AND l.tenant_id = s.tenant_id
        WHERE s.token = $1 AND s.tenant_id = $2 AND s.revoked_at IS NULL`,
      [token, tenant.id],
    );
    return res.rows[0] ? { tenant, selection: res.rows[0] } : null;
  }

  /** Do lead sai só o primeiro nome: quem tiver o link não vê telefone nem e-mail. */
  async function publicSelection(slug, token) {
    const found = await findPublic(slug, token);
    if (!found) return null;
    const { tenant, selection } = found;
    const res = await db.query(
      `SELECT i.reaction AS selection_reaction, p.*
         FROM ig_selection_items i JOIN ig_properties p ON p.id = i.property_id AND p.tenant_id = $2
        WHERE i.selection_id = $1 AND ${visibleSql('p')} ORDER BY i.position`,
      [selection.id, tenant.id],
    );
    return {
      tenant: toPublic(tenant),
      firstName: String(selection.lead_name || '').trim().split(/\s+/)[0] || null,
      message: selection.message,
      items: res.rows.map((row) => {
        const { tenantId, selectionReaction, ...property } = toPublic(row);
        return { reaction: selectionReaction, property };
      }),
    };
  }

  /**
   * Chamada pelo navegador do cliente, não na renderização: a prévia de link do WhatsApp não conta.
   * No histórico entra no máximo uma abertura por dia.
   */
  async function publicSelectionView(slug, token) {
    const found = await findPublic(slug, token);
    if (!found) throw imobError('Página não encontrada.', 404);
    const { tenant, selection } = found;
    await db.query('UPDATE ig_selections SET last_viewed_at = NOW() WHERE id = $1', [selection.id]);
    const first = await db.query(
      `UPDATE ig_selections SET view_logged_at = NOW()
        WHERE id = $1 AND (view_logged_at IS NULL OR view_logged_at < NOW() - INTERVAL '1 day') RETURNING id`,
      [selection.id],
    );
    if (first.rows.length) await logLeadEvent(db, tenant.id, selection.lead_id, 'page_view', 'Abriu a página de imóveis');
    return { ok: true };
  }

  /** `reaction` vazio desmarca. Repetir a mesma resposta não gera histórico nem aviso. */
  async function publicSelectionReaction(slug, token, body = {}) {
    const found = await findPublic(slug, token);
    if (!found) throw imobError('Página não encontrada.', 404);
    const { tenant, selection } = found;
    const propertyId = String(body.propertyId || '');
    const reaction = body.reaction || null;
    if (!UUID_RE.test(propertyId)) throw imobError('Imóvel não encontrado.', 404);
    if (reaction && !Object.hasOwn(SELECTION_REACTIONS, reaction)) throw imobError('Resposta inválida.');
    const item = await db.query(
      `SELECT i.reaction, p.title FROM ig_selection_items i
         JOIN ig_properties p ON p.id = i.property_id AND p.tenant_id = $3
        WHERE i.selection_id = $1 AND i.property_id = $2 AND ${visibleSql('p')}`,
      [selection.id, propertyId, tenant.id],
    );
    if (!item.rows[0]) throw imobError('Imóvel não encontrado.', 404);
    const changed = await db.query(
      `UPDATE ig_selection_items SET reaction = $3, reacted_at = NOW()
        WHERE selection_id = $1 AND property_id = $2 AND reaction IS DISTINCT FROM $3 RETURNING property_id`,
      [selection.id, propertyId, reaction],
    );
    if (changed.rows.length && reaction) {
      const detail = `${SELECTION_REACTIONS[reaction]}: ${item.rows[0].title}`;
      await logLeadEvent(db, tenant.id, selection.lead_id, 'page_reaction', detail);
      onReaction?.({ tenant, leadId: selection.lead_id, assignee: selection.assigned_to, detail });
    }
    return { ok: true };
  }

  return {
    queries: { 'imob:getSelection': getSelection },
    mutations: { 'imob:saveSelection': saveSelection, 'imob:revokeSelection': revokeSelection },
    publicSelection,
    publicSelectionView,
    publicSelectionReaction,
  };
}
