// ImobGrowth — entrada automática de leads: Grupo OLX (ZAP, VivaReal, OLX) e integrações (Make, Zapier etc.).
// Cada cliente tem um token secreto na URL. Formato do Grupo OLX:
// https://developers.grupozap.com/webhooks/integration_leads.html

import { loadEntryStage } from './stages.js';
import crypto from 'node:crypto';

import { cleanLeadInput, imobError } from './core.js';
import { listingId } from './portal_feed.js';
import { assignByRotation, planLimits, requireManager } from './team.js';

/** Aditivo. Espelhado em scripts/migrations/imobgrowth.sql. */
export const IMOB_INBOUND_SQL = `
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS lead_token VARCHAR(64);
CREATE UNIQUE INDEX IF NOT EXISTS uq_ig_tenants_lead_token ON ig_tenants(lead_token) WHERE lead_token IS NOT NULL;
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS external_id VARCHAR(120);
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS utm_source VARCHAR(80);
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS utm_medium VARCHAR(80);
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS utm_campaign VARCHAR(120);
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS consent_at TIMESTAMPTZ;
CREATE UNIQUE INDEX IF NOT EXISTS uq_ig_leads_external ON ig_leads(tenant_id, source, external_id) WHERE external_id IS NOT NULL;
ALTER TABLE ig_properties ADD COLUMN IF NOT EXISTS zip_code VARCHAR(8);
`;

const text = (value, max) => String(value ?? '').trim().slice(0, max) || null;
const validEmail = (value) => {
  const email = text(value, 255);
  return email && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) ? email : null;
};

/** JSON do webhook do Grupo OLX → campos do lead. Campos desconhecidos são ignorados (o portal cria novos sem aviso). */
export function mapOlxLead(body = {}) {
  const phone = `${body.ddd ?? ''}${body.phone ?? ''}`.replace(/\D/g, '') || text(body.phoneNumber, 40);
  return {
    name: text(body.name, 160),
    phone,
    email: validEmail(body.email),
    message: text(body.message, 1000),
    externalId: text(body.originLeadId, 120),
    listing: text(body.clientListingId, 120),
  };
}

/** Formato genérico para automações (Make, Zapier, formulários de anúncio). */
export function mapGenericLead(body = {}) {
  return {
    name: text(body.name ?? body.nome, 160),
    phone: text(body.phone ?? body.telefone, 40),
    email: validEmail(body.email),
    message: text(body.message ?? body.mensagem, 1000),
    externalId: text(body.externalId, 120),
    listing: text(body.propertySlug, 120),
    utmSource: text(body.utmSource, 80),
    utmCampaign: text(body.utmCampaign, 120),
  };
}

export function createImobInbound({ db, getImobTenant, toClient, ensureSchema, onNewLead, onLeadCreated }) {
  const paths = (token) => ({
    olx_path: token ? `/api/imobgrowth/public/leads/olx/${token}` : null,
    inbound_path: token ? `/api/imobgrowth/public/leads/inbound/${token}` : null,
  });

  async function getIntegrations(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { tenant } = ctx;
    return toClient(paths(tenant.lead_token));
  }

  /** Cria o endereço de entrada. Com `rotate`, troca o token e o endereço antigo para de funcionar. */
  async function createLeadToken(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { tenant } = ctx;
    if (tenant.lead_token && !args.rotate) return toClient(paths(tenant.lead_token));
    // Quem já ativou pode trocar o endereço; ativação nova depende do plano.
    if (!tenant.lead_token && !ctx.isAdmin && !(await planLimits(db, tenant)).portals) {
      throw imobError('Seu plano não inclui integração com portais.', 403);
    }
    const token = crypto.randomBytes(24).toString('hex');
    await db.query('UPDATE ig_tenants SET lead_token = $2, updated_at = NOW() WHERE id = $1', [tenant.id, token]);
    return toClient(paths(token));
  }

  async function receiveLead(token, kind, body = {}) {
    await ensureSchema();
    if (!/^[a-f0-9]{48}$/.test(String(token || ''))) throw imobError('Endereço inválido.', 404);
    const t = await db.query("SELECT id, name, email FROM ig_tenants WHERE lead_token = $1 AND status = 'active'", [token]);
    const tenant = t.rows[0];
    if (!tenant) throw imobError('Endereço inválido.', 404);

    const source = kind === 'olx' ? 'olx' : 'integracao';
    const raw = kind === 'olx' ? mapOlxLead(body) : mapGenericLead(body);
    if (!raw.name && !raw.phone && !raw.email) throw imobError('Lead sem nome, telefone ou e-mail.');
    const lead = cleanLeadInput(raw, source);

    let property = null;
    if (raw.listing) {
      const props = await db.query('SELECT id, slug, title FROM ig_properties WHERE tenant_id = $1', [tenant.id]);
      property = props.rows.find((p) => p.slug === raw.listing || listingId(p.slug) === raw.listing) || null;
    }

    if (!raw.externalId) {
      const dup = await db.query(
        `SELECT 1 FROM ig_leads WHERE tenant_id = $1 AND source = $2
            AND COALESCE(phone, '') = COALESCE($3, '') AND COALESCE(email, '') = COALESCE($4, '')
            AND property_id IS NOT DISTINCT FROM $5 AND created_at >= NOW() - INTERVAL '10 minutes' LIMIT 1`,
        [tenant.id, source, lead.phone, lead.email, property?.id ?? null],
      );
      if (dup.rows.length) return { ok: true, duplicate: true };
    }

    const res = await db.query(
      `INSERT INTO ig_leads (tenant_id, property_id, name, phone, email, message, source, external_id, utm_source, utm_campaign, status)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
       ON CONFLICT (tenant_id, source, external_id) WHERE external_id IS NOT NULL DO NOTHING
       RETURNING id`,
      [tenant.id, property?.id ?? null, lead.name, lead.phone, lead.email, lead.message, source,
        raw.externalId, raw.utmSource ?? null, raw.utmCampaign ?? null, await loadEntryStage(db, tenant.id)],
    );
    if (!res.rows.length) return { ok: true, duplicate: true };
    const assignee = await assignByRotation(db, tenant.id, res.rows[0].id);
    onNewLead?.({ tenant, lead, leadId: res.rows[0].id, propertyTitle: property?.title ?? null, assignee });
    onLeadCreated?.(tenant.id, res.rows[0].id);
    return { ok: true };
  }

  /**
   * E-mail de contato do feed XML. O portal exige, mas o feed é público: só é incluído depois que o
   * corretor ativa as integrações.
   */
  async function feedContactEmail(slug) {
    await ensureSchema();
    const res = await db.query(
      'SELECT email FROM ig_tenants WHERE slug = $1 AND lead_token IS NOT NULL LIMIT 1',
      [String(slug || '').trim().toLowerCase()],
    );
    return res.rows[0]?.email || null;
  }

  return {
    queries: { 'imob:getIntegrations': getIntegrations },
    mutations: { 'imob:createLeadToken': createLeadToken },
    receiveLead,
    feedContactEmail,
  };
}
