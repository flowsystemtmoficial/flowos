// ImobGrowth — serviço multi-tenant (infraestrutura de IA white-label para corretores).
// Recebe as dependências por injeção para ser testável sem banco real.

import {
  IMOB_ADMIN_ROLES,
  LOST_REASONS,
  buildAdminPropertyFilter,
  IMOB_TENANT_ROLES,
  TENANT_STATUSES,
  TICKET_STATUSES,
  cleanSupportSettingsInput,
  cleanTicketInput,
  cleanLeadInput,
  cleanLeadTracking,
  cleanPropertyInput,
  cleanPlanCatalogInput,
  cleanTenantBillingInput,
  cleanTenantInput,
  DEFAULT_PLAN_CATALOG,
  DEMO_SLUG,
  cleanTenantSlug,
  imobError,
  slugify,
  toPublic,
} from './core.js';
import {
  IMOB_TEAM_SQL, assignByRotation, brokerScope, createImobTeam, planLimits, requireManager,
} from './team.js';
import { IMOB_DEALS_SQL, createImobDeals } from './deals.js';
import { IMOB_NETWORK_SQL, createImobNetwork } from './network.js';
import { createImobWhatsapp } from './whatsapp.js';
import { IMOB_AI_SQL, createImobAi } from './ai.js';
import { IMOB_MCP_SQL, createImobMcp } from './mcp.js';
import { IMOB_CONTENT_SQL, createImobContent } from './content.js';
import { IMOB_INBOUND_SQL, createImobInbound } from './inbound.js';
import { IMOB_VISITS_SQL, createImobVisits } from './visits.js';
import { IMOB_CRM_SQL, createImobCrm, logLeadEvent, markResponded } from './crm.js';
import { createImobImport } from './import.js';
import { IMOB_SELECTIONS_SQL, createImobSelections } from './selections.js';
import { IMOB_HOME_SQL, createImobHome } from './home.js';
import { IMOB_APP_CLIENTS_SQL, createImobAppClients } from './app_clients.js';
import { createImobStats } from './stats.js';
import { convertLeadToTenant } from './lead_conversion.js';
import { IMOB_STAGES_SQL, activeStages, closedKeys, createImobStages, loadEntryStage } from './stages.js';
import { listingIssues, listingWarnings } from './portal_feed.js';
import { computeKpis } from './kpis.js';
import { IMOB_BILLING_SQL, getOrCreatePix, nextCharge, ymd } from './billing.js';
import { IMOB_REFERRALS_SQL, createImobReferrals, linkReferralTenant, recordReferralLead } from './referrals.js';
import bcrypt from 'bcrypt';
import { generateTempPassword } from '../temp_password.js';
import { SITES_OVERVIEW_SQL, mapSiteOverviewRow } from './sites_overview.js';
import { IMOB_AUDIT_SQL, createImobDatabase } from './database.js';
import { IMOB_ERP_SQL } from './erp/schema.js';
import { hasErp } from './erp/access.js';
import { createImobContracts } from './erp/contracts.js';
import { createImobCharges } from './erp/charges.js';
import { createImobCollections } from './erp/collections.js';
import { createImobFinance } from './erp/finance.js';
import { createImobReconciliation } from './erp/reconciliation.js';
import { createImobFiscal } from './erp/fiscal.js';
import { createImobOrganize } from './erp/organize.js';
import { createImobGateway } from './erp/gateway.js';
import { IMOB_AGREEMENTS_SQL, createImobAgreements } from './agreements.js';
import { IMOB_TERMS_SQL, TERMS_VERSION, createImobTerms, publicTerms } from './terms.js';

export const IMOB_SCHEMA_SQL = `
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TABLE IF NOT EXISTS ig_tenants (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  slug VARCHAR(60) UNIQUE NOT NULL,
  name VARCHAR(160) NOT NULL,
  owner_name VARCHAR(160),
  email VARCHAR(255),
  whatsapp VARCHAR(40),
  creci VARCHAR(40),
  creci_state VARCHAR(4),
  city VARCHAR(120),
  logo_url TEXT,
  primary_color VARCHAR(7) DEFAULT '#0EA5E9',
  about TEXT,
  custom_domain VARCHAR(253) UNIQUE,
  status VARCHAR(20) NOT NULL DEFAULT 'active',
  created_by VARCHAR(255),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Domínio do app web white-label (separado do domínio do site).
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS app_domain VARCHAR(253);
CREATE UNIQUE INDEX IF NOT EXISTS ux_ig_tenants_app_domain ON ig_tenants(app_domain);

CREATE TABLE IF NOT EXISTS ig_properties (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  slug VARCHAR(90) NOT NULL,
  title VARCHAR(200) NOT NULL,
  purpose VARCHAR(10) NOT NULL DEFAULT 'sale',
  property_type VARCHAR(20) NOT NULL DEFAULT 'apartment',
  status VARCHAR(20) NOT NULL DEFAULT 'available',
  price NUMERIC(14,2) DEFAULT 0,
  condo_fee NUMERIC(12,2) DEFAULT 0,
  iptu NUMERIC(12,2) DEFAULT 0,
  area_m2 NUMERIC(10,2) DEFAULT 0,
  bedrooms INTEGER DEFAULT 0,
  suites INTEGER DEFAULT 0,
  bathrooms INTEGER DEFAULT 0,
  parking_spots INTEGER DEFAULT 0,
  neighborhood VARCHAR(160),
  city VARCHAR(120),
  state VARCHAR(4),
  address VARCHAR(255),
  description TEXT,
  photo_urls JSONB NOT NULL DEFAULT '[]'::jsonb,
  featured BOOLEAN NOT NULL DEFAULT FALSE,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE (tenant_id, slug)
);
CREATE INDEX IF NOT EXISTS idx_ig_properties_tenant ON ig_properties(tenant_id, status);
ALTER TABLE ig_properties ADD COLUMN IF NOT EXISTS amenities TEXT[] NOT NULL DEFAULT '{}';

-- Plano e cobrança (manual) + atividade do cliente. Aditivo.
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS plan_name VARCHAR(80);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS monthly_fee NUMERIC(12,2) NOT NULL DEFAULT 0;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS setup_fee NUMERIC(12,2) NOT NULL DEFAULT 0;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS billing_day SMALLINT;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS started_at DATE;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS payment_status VARCHAR(20) NOT NULL DEFAULT 'em_dia';
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS canceled_at DATE;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS billing_notes TEXT;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS last_seen_at TIMESTAMPTZ;

-- Marca do app white-label (nome, cor secundária, vídeo de login, tema). Aditivo.
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS app_name VARCHAR(80);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS secondary_color VARCHAR(7);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS login_video_url TEXT;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS theme_mode VARCHAR(10) NOT NULL DEFAULT 'dark';

-- Leads do site do corretor (formulário e cliques no WhatsApp).
CREATE TABLE IF NOT EXISTS ig_leads (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  property_id UUID REFERENCES ig_properties(id) ON DELETE SET NULL,
  name VARCHAR(160),
  phone VARCHAR(40),
  email VARCHAR(255),
  message TEXT,
  source VARCHAR(20) NOT NULL DEFAULT 'form',
  status VARCHAR(20) NOT NULL DEFAULT 'novo',
  notes TEXT,
  client_key VARCHAR(64),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_leads_tenant ON ig_leads(tenant_id, created_at DESC);

-- Suporte: contato do suporte (singleton, definido no Triforce) e chamados dos corretores. Aditivo.
CREATE TABLE IF NOT EXISTS ig_support_settings (
  id SMALLINT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  whatsapp VARCHAR(20),
  photo_url TEXT,
  display_name VARCHAR(80),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS ig_support_tickets (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  subject VARCHAR(140) NOT NULL,
  message TEXT NOT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'open',
  admin_reply TEXT,
  replied_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_support_tickets_tenant ON ig_support_tickets(tenant_id, created_at DESC);

-- Catálogo de planos do site (singleton): rascunho editado no Triforce e versão publicada em /planos. Aditivo.
CREATE TABLE IF NOT EXISTS ig_plan_catalog (
  id SMALLINT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  draft JSONB,
  published JSONB,
  published_at TIMESTAMPTZ,
  published_by VARCHAR(160),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS plan_id VARCHAR(60);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS site_enabled BOOLEAN NOT NULL DEFAULT TRUE;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS onboarding_done TEXT[] NOT NULL DEFAULT '{}';
${IMOB_BILLING_SQL}
${IMOB_REFERRALS_SQL}
${IMOB_AUDIT_SQL}
${IMOB_CRM_SQL}
${IMOB_SELECTIONS_SQL}
${IMOB_INBOUND_SQL}
${IMOB_TEAM_SQL}
${IMOB_DEALS_SQL}
${IMOB_NETWORK_SQL}
${IMOB_AI_SQL}
${IMOB_CONTENT_SQL}
${IMOB_STAGES_SQL}
${IMOB_HOME_SQL}
${IMOB_ERP_SQL}
${IMOB_VISITS_SQL}
${IMOB_APP_CLIENTS_SQL}
${IMOB_TERMS_SQL}
${IMOB_AGREEMENTS_SQL}
`;

/** Contatos que chegaram sozinhos nos últimos 30 dias e entram no tempo de resposta (fora clique, digitado e importado). */
const PILOT_CONTACTS_SQL = `FROM ig_leads l WHERE l.tenant_id = t.id AND l.response_tracked
          AND l.source NOT IN ('whatsapp_click', 'importado', 'manual') AND l.created_at >= NOW() - INTERVAL '30 days'`;

/** Uso do app pelo piloto. Só na ficha do cliente, para não pesar a lista. */
const PILOT_STATS_SQL = `
        (SELECT COUNT(*)::int FROM ig_properties p WHERE p.tenant_id = t.id AND p.created_at >= NOW() - INTERVAL '30 days') AS pilot_new_properties,
        (SELECT COUNT(*)::int ${PILOT_CONTACTS_SQL}) AS pilot_contacts,
        (SELECT COUNT(l.first_response_at)::int ${PILOT_CONTACTS_SQL}) AS pilot_answered,
        (SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY EXTRACT(EPOCH FROM (l.first_response_at - l.created_at)) / 60) ${PILOT_CONTACTS_SQL}) AS pilot_response_minutes,`;

/** Métricas por cliente usadas no Triforce (mês corrente e últimos 30 dias). */
const TENANT_STATS_SQL = `
        (SELECT COUNT(*)::int FROM ig_properties p WHERE p.tenant_id = t.id) AS property_count,
        (SELECT COUNT(*)::int FROM ig_properties p WHERE p.tenant_id = t.id AND p.status <> 'hidden') AS published_count,
        (SELECT COUNT(*)::int FROM ig_properties p WHERE p.tenant_id = t.id AND p.updated_at >= NOW() - INTERVAL '30 days') AS recent_property_count,
        (SELECT COUNT(*)::int FROM ig_leads l WHERE l.tenant_id = t.id AND l.source = 'form' AND l.created_at >= date_trunc('month', NOW())) AS leads_month,
        (SELECT COUNT(*)::int FROM ig_leads l WHERE l.tenant_id = t.id AND l.source = 'whatsapp_click' AND l.created_at >= date_trunc('month', NOW())) AS whatsapp_clicks_month,
        (SELECT COUNT(*)::int FROM ig_leads l WHERE l.tenant_id = t.id AND l.source = 'form') AS leads_total,
        (SELECT MAX(l.created_at) FROM ig_leads l WHERE l.tenant_id = t.id) AS last_lead_at,`;

const PUBLIC_TENANT_COLUMNS =
  'id, slug, name, owner_name, whatsapp, creci, creci_state, city, logo_url, primary_color, about, custom_domain, ga_id, pixel_id, banner_url, banner_link, team_on_site';

function setClause(fields, startIndex = 1) {
  const cols = Object.keys(fields);
  const values = cols.map((c) => (c === 'photo_urls' ? JSON.stringify(fields[c]) : fields[c]));
  const sql = cols.map((c, i) => `${c} = $${i + startIndex}`).join(', ');
  return { cols, values, sql };
}

function isUniqueViolation(err, hint) {
  return err?.code === '23505' && (!hint || String(err.constraint || err.detail || '').includes(hint));
}

/**
 * @param {object} deps
 * @param {{query: Function}} deps.db         pool do PostgreSQL (ou fake nos testes)
 * @param {(req) => Promise<string|null>} deps.getEmail  e-mail do JWT
 * @param {(row) => object} [deps.toClient]   conversão para o app (padrão: toPublic)
 */
export function createImobService({ db, getEmail, toClient = toPublic, notify = null, createPix = null, getPayment = null, onNewLead = null, onNewMessage = null, onReaction = null, onSalesLead = null, onSigned = null }) {
  let schemaReady = false;
  async function ensureSchema() {
    if (schemaReady) return;
    await db.query(IMOB_SCHEMA_SQL);
    schemaReady = true;
  }

  async function currentUser(req) {
    const email = await getEmail(req);
    if (!email) throw imobError('Não autenticado.', 401);
    const res = await db.query(
      `SELECT id, email, role, app, organization_slug
         FROM auth_users WHERE LOWER(email) = LOWER($1) AND active = true LIMIT 1`,
      [email],
    );
    const user = res.rows[0];
    if (!user) throw imobError('Usuário não encontrado ou inativo.', 401);

    // Acessos extras (user_app_access): o login do Triforce/ImobGrowth pode usar um papel
    // diferente do papel primário de auth_users (mesmo critério do /auth/login).
    const extra = await db.query(
      `SELECT app, role, organization_slug FROM user_app_access
        WHERE user_id = $1 AND app IN ('flowos', 'alinhamento', 'imobgrowth')`,
      [user.id],
    );
    const extras = extra.rows || [];

    const isAdmin =
      IMOB_ADMIN_ROLES.has(user.role) ||
      extras.some((e) => e.app === 'flowos' || IMOB_ADMIN_ROLES.has(e.role));

    let imobSlug = null;
    let imobRole = null;
    if (IMOB_TENANT_ROLES.has(user.role)) {
      imobSlug = user.organization_slug;
      imobRole = user.role;
    } else {
      const acc = extras.find((e) => e.app === 'imobgrowth' && IMOB_TENANT_ROLES.has(e.role));
      if (acc) {
        imobSlug = acc.organization_slug;
        imobRole = acc.role;
      }
    }
    imobSlug = String(imobSlug || '').trim().toLowerCase() || null;

    return { ...user, isAdmin, imobSlug, imobRole };
  }

  async function requireAdmin(req) {
    await ensureSchema();
    const user = await currentUser(req);
    if (!user.isAdmin) throw imobError('Acesso restrito ao administrador.', 403);
    return user;
  }

  /**
   * Resolve o tenant do usuário logado. Admins podem agir em nome de um tenant via args.tenantSlug.
   * Todo handler de tenant passa por aqui e filtra por tenant.id.
   */
  async function getImobTenant(req, args = {}) {
    await ensureSchema();
    const user = await currentUser(req);
    const { isAdmin } = user;
    let slug = null;
    if (isAdmin && args?.tenantSlug) slug = String(args.tenantSlug).trim().toLowerCase();
    else slug = user.imobSlug;
    if (!slug) throw imobError('Usuário sem acesso ao ImobGrowth.', 403);

    const res = await db.query('SELECT * FROM ig_tenants WHERE slug = $1 LIMIT 1', [slug]);
    const tenant = res.rows[0];
    if (!tenant) throw imobError('Conta ImobGrowth não encontrada.', 403);
    if (tenant.status !== 'active' && !isAdmin) throw imobError('Conta ImobGrowth suspensa.', 403);
    if (!isAdmin) touchLastSeen(tenant.id);
    return { user, tenant, isAdmin, isManager: isAdmin || user.imobRole !== 'imobgrowth_corretor' };
  }

  /** Registra o último uso do app pelo corretor (no máximo 1 escrita a cada 10 min). */
  function touchLastSeen(tenantId) {
    Promise.resolve()
      .then(() =>
        db.query(
          `UPDATE ig_tenants SET last_seen_at = NOW()
            WHERE id = $1 AND (last_seen_at IS NULL OR last_seen_at < NOW() - INTERVAL '10 minutes')`,
          [tenantId],
        ),
      )
      .catch(() => {});
  }

  async function uniquePropertySlug(tenantId, title, ignoreId = null) {
    let base = slugify(title, 'imovel').slice(0, 70);
    // Páginas fixas do site: um imóvel com esse endereço ficaria inacessível.
    if (['blog', 'privacidade', 'sobre', 'equipe', 'areas'].includes(base)) base = `imovel-${base}`;
    const res = await db.query(
      `SELECT slug FROM ig_properties WHERE tenant_id = $1 AND (slug = $2 OR slug LIKE $3) AND ($4::uuid IS NULL OR id <> $4::uuid)`,
      [tenantId, base, `${base}-%`, ignoreId],
    );
    const taken = new Set(res.rows.map((r) => r.slug));
    if (!taken.has(base)) return base;
    for (let i = 2; i < 1000; i++) {
      const s = `${base}-${i}`;
      if (!taken.has(s)) return s;
    }
    return `${base}-${Date.now().toString(36)}`;
  }

  // ── Admin (Triforce) ──────────────────────────────────────────────────────

  /** Ao marcar como cancelado sem data, registra o cancelamento hoje. */
  function withCancelDate(billing) {
    if (billing.payment_status === 'cancelado' && billing.canceled_at === undefined) {
      billing.canceled_at = new Date().toISOString().slice(0, 10);
    } else if (billing.payment_status && billing.payment_status !== 'cancelado' && billing.canceled_at === undefined) {
      billing.canceled_at = null;
    }
    return billing;
  }

  /**
   * Gestor ativo que responde pelo login do cliente. Vale o principal (auth_users) e, na falta dele,
   * quem tem acesso extra (user_app_access). Conta desativada nunca entra.
   */
  const managerLoginSql = (column, slug) => `SELECT u.${column} FROM auth_users u
     WHERE u.active = true
       AND ((u.organization_slug = ${slug} AND u.role = 'imobgrowth_admin')
         OR EXISTS (SELECT 1 FROM user_app_access a
                     WHERE a.user_id = u.id AND a.app = 'imobgrowth'
                       AND a.role = 'imobgrowth_admin' AND a.organization_slug = ${slug}))
     ORDER BY COALESCE(u.organization_slug = ${slug} AND u.role = 'imobgrowth_admin', FALSE) DESC, u.created_at ASC
     LIMIT 1`;

  async function adminListTenants(req) {
    await requireAdmin(req);
    const res = await db.query(`
      SELECT t.*,${TENANT_STATS_SQL}
        (${managerLoginSql('email', 't.slug')}) AS login_email,
        (SELECT a.accepted_at FROM ig_terms_acceptances a
          WHERE a.tenant_id = t.id AND a.version = '${TERMS_VERSION}') AS terms_accepted_at
      FROM ig_tenants t
      ORDER BY t.created_at DESC`);
    return res.rows.map(toClient);
  }

  async function adminGetTenant(req, args) {
    await requireAdmin(req);
    if (!args?.id) throw imobError('id é obrigatório.');
    const res = await db.query(
      `SELECT t.*,${TENANT_STATS_SQL}${PILOT_STATS_SQL}
        (${managerLoginSql('email', 't.slug')}) AS login_email
       FROM ig_tenants t WHERE t.id = $1`,
      [args.id],
    );
    if (!res.rows[0]) throw imobError('Cliente não encontrado.', 404);
    return toClient(res.rows[0]);
  }

  /** Base de imóveis de todos os clientes (Triforce › ImobGrowth › Dados). Só leitura, só admin. */
  async function adminListAllProperties(req, args = {}) {
    await requireAdmin(req);
    const { where, params, limit, offset } = buildAdminPropertyFilter(args);
    const from = `FROM ig_properties p JOIN ig_tenants t ON t.id = p.tenant_id ${where}`;
    const total = await db.query(`SELECT COUNT(*)::int AS n ${from}`, params);
    const res = await db.query(
      `SELECT p.*, t.name AS tenant_name, t.slug AS tenant_slug,
              (SELECT COUNT(*)::int FROM ig_leads l WHERE l.property_id = p.id) AS lead_count
         ${from}
        ORDER BY p.updated_at DESC, p.created_at DESC
        LIMIT $${params.length + 1} OFFSET $${params.length + 2}`,
      [...params, limit, offset],
    );
    return { total: total.rows[0]?.n ?? 0, items: res.rows.map(toClient) };
  }

  /** Resumo do mercado a partir da base viva (memória do ImobGrowth). */
  async function adminMarketSummary(req) {
    await requireAdmin(req);
    const q = (sql) => db.query(sql).then((r) => r.rows);
    const [totals, byStatus, byPurpose, byType, byHood, byTenant] = await Promise.all([
      q(`SELECT COUNT(*)::int AS total,
                COUNT(*) FILTER (WHERE status = 'available')::int AS available,
                COUNT(*) FILTER (WHERE updated_at < NOW() - INTERVAL '90 days' AND status = 'available')::int AS stale,
                COUNT(*) FILTER (WHERE jsonb_array_length(photo_urls) = 0)::int AS no_photo,
                COUNT(*) FILTER (WHERE COALESCE(price, 0) = 0)::int AS no_price,
                COUNT(DISTINCT tenant_id)::int AS tenants
           FROM ig_properties`),
      q('SELECT status AS key, COUNT(*)::int AS n FROM ig_properties GROUP BY status ORDER BY n DESC'),
      q('SELECT purpose AS key, COUNT(*)::int AS n FROM ig_properties GROUP BY purpose ORDER BY n DESC'),
      q('SELECT property_type AS key, COUNT(*)::int AS n FROM ig_properties GROUP BY property_type ORDER BY n DESC'),
      q(`SELECT COALESCE(NULLIF(neighborhood, ''), 'Sem bairro') AS neighborhood, city, purpose,
                COUNT(*)::int AS n, AVG(price)::float AS avg_price,
                (AVG(price / NULLIF(area_m2, 0)))::float AS avg_price_m2
           FROM ig_properties WHERE status = 'available' AND price > 0
          GROUP BY 1, 2, 3 ORDER BY n DESC LIMIT 10`),
      q(`SELECT t.name, t.slug, COUNT(p.id)::int AS n
           FROM ig_tenants t LEFT JOIN ig_properties p ON p.tenant_id = t.id
          GROUP BY t.id ORDER BY n DESC LIMIT 10`),
    ]);
    return {
      totals: toClient(totals[0] || {}),
      byStatus: byStatus.map(toClient),
      byPurpose: byPurpose.map(toClient),
      byType: byType.map(toClient),
      topNeighborhoods: byHood.map(toClient),
      byTenant: byTenant.map(toClient),
      generatedAt: new Date().toISOString(),
    };
  }

  /**
   * Status vivo da integração ImobApp → Imob Sites, somando todos os corretores.
   * Somente leitura. "No site" = imóvel não oculto de corretor ativo com site habilitado
   * (mesma regra de publicSite/publicProperty).
   */
  async function adminIntegrationStatus(req) {
    await requireAdmin(req);
    const [props, tenants, leads] = await Promise.all([
      db.query(`SELECT COUNT(*)::int AS in_app,
                       COUNT(*) FILTER (WHERE p.status <> 'hidden' AND t.status = 'active' AND t.site_enabled = TRUE)::int AS on_site,
                       COUNT(*) FILTER (WHERE p.status <> 'hidden' AND (t.status <> 'active' OR t.site_enabled IS NOT TRUE))::int AS blocked_by_site,
                       COUNT(*) FILTER (WHERE p.status = 'hidden')::int AS hidden,
                       COUNT(*) FILTER (WHERE p.status <> 'hidden' AND jsonb_array_length(p.photo_urls) = 0)::int AS no_photo,
                       COUNT(*) FILTER (WHERE p.status <> 'hidden' AND COALESCE(p.price, 0) = 0)::int AS no_price,
                       MAX(p.updated_at) AS last_property_update
                  FROM ig_properties p JOIN ig_tenants t ON t.id = p.tenant_id`),
      db.query(`SELECT COUNT(*)::int AS total,
                       COUNT(*) FILTER (WHERE status = 'active' AND site_enabled = TRUE)::int AS with_site,
                       COUNT(*) FILTER (WHERE status = 'active' AND site_enabled IS NOT TRUE)::int AS site_off
                  FROM ig_tenants`),
      db.query(`SELECT COUNT(*)::int AS total,
                       COUNT(*) FILTER (WHERE created_at > NOW() - INTERVAL '30 days')::int AS last_30d,
                       COUNT(*) FILTER (WHERE source = 'whatsapp_click' AND created_at > NOW() - INTERVAL '30 days')::int AS whatsapp_30d,
                       MAX(created_at) AS last_lead_at
                  FROM ig_leads`),
    ]);
    return {
      properties: toClient(props.rows[0] || {}),
      tenants: toClient(tenants.rows[0] || {}),
      leads: toClient(leads.rows[0] || {}),
      generatedAt: new Date().toISOString(),
    };
  }

  /**
   * Teste de ponta a ponta do contrato `imoveis.catalogo`: usa as MESMAS funções que servem o site público
   * (publicSite/publicProperty) no corretor com mais imóveis visíveis e confere com o que está no banco.
   * Somente leitura.
   */
  async function adminTestCatalog(req) {
    await requireAdmin(req);
    const started = Date.now();
    const top = await db.query(
      `SELECT t.slug, COUNT(p.id)::int AS visible
         FROM ig_tenants t JOIN ig_properties p ON p.tenant_id = t.id AND p.status <> 'hidden'
        WHERE t.status = 'active' AND t.site_enabled = TRUE
        GROUP BY t.id ORDER BY visible DESC, t.slug LIMIT 1`,
    );
    const row = top.rows[0];
    if (!row) return { ok: false, reason: 'Nenhum corretor com site ligado e imóvel visível.', ms: Date.now() - started };
    const site = await publicSite(row.slug);
    const served = site?.properties?.length ?? 0;
    let propertyOk = false;
    if (served > 0) {
      const one = await publicProperty(row.slug, site.properties[0].slug);
      propertyOk = Boolean(one?.property?.slug === site.properties[0].slug);
    }
    const ok = served === row.visible && served > 0 && propertyOk;
    return {
      ok,
      slug: row.slug,
      expected: row.visible,
      served,
      propertyOk,
      reason: ok ? '' : `Site serve ${served} de ${row.visible} imóveis visíveis${propertyOk ? '' : '; página de imóvel falhou'}.`,
      ms: Date.now() - started,
    };
  }

  /** Com `plan_id`, o nome do plano vem do catálogo publicado (mantém `plan_name` coerente). */
  async function withPlanName(fields) {
    if (!fields.plan_id) return fields;
    const res = await db.query('SELECT published FROM ig_plan_catalog WHERE id = 1');
    const plan = (res.rows[0]?.published?.plans || []).find((p) => p.id === fields.plan_id);
    if (!plan) throw imobError('Plano não encontrado no catálogo publicado.');
    return { ...fields, plan_name: plan.name };
  }

  async function adminCreateTenant(req, args = {}) {
    const admin = await requireAdmin(req);
    const fields = await withPlanName({ ...cleanTenantInput(args), ...withCancelDate(cleanTenantBillingInput(args)) });
    if (!fields.name) throw imobError('Nome do cliente é obrigatório.');
    const slug = cleanTenantSlug(args.slug || fields.name);
    const { cols, values } = setClause(fields, 1);
    const allCols = [...cols, 'slug', 'created_by'];
    const allValues = [...values, slug, admin.email];
    const placeholders = allCols.map((_, i) => `$${i + 1}`).join(', ');
    try {
      const res = await db.query(
        `INSERT INTO ig_tenants (${allCols.join(', ')}) VALUES (${placeholders}) RETURNING *`,
        allValues,
      );
      await linkReferralTenant({ db, tenant: res.rows[0] });
      return toClient(res.rows[0]);
    } catch (err) {
      if (isUniqueViolation(err, 'app_domain')) throw imobError('Este domínio de app já está em uso por outro cliente.', 409);
      if (isUniqueViolation(err, 'custom_domain')) throw imobError('Este domínio já está em uso por outro cliente.', 409);
      if (isUniqueViolation(err)) throw imobError(`O slug "${slug}" já está em uso.`, 409);
      throw err;
    }
  }

  /** Prospecção → cliente: cria o cliente a partir de um lead do CRM (gt_leads) com teste grátis. */
  async function adminConvertLead(req, args = {}) {
    const admin = await requireAdmin(req);
    if (!args.leadId) throw imobError('leadId é obrigatório.');
    const res = await db.query('SELECT * FROM gt_leads WHERE id = $1 LIMIT 1', [args.leadId]);
    const { tenant, alreadyConverted } = await convertLeadToTenant({
      db,
      lead: res.rows[0],
      adminEmail: admin.email,
      trialDays: args.trialDays,
    });
    await linkReferralTenant({ db, tenant, leadId: args.leadId });
    return { ...toClient(tenant), alreadyConverted };
  }

  /** Reset de senha pelo admin: gera senha temporária, exige troca no próximo login. Devolve a senha uma única vez. */
  async function adminResetPassword(req, args = {}) {
    await requireAdmin(req);
    if (!args.id) throw imobError('id é obrigatório.');
    const t = await db.query('SELECT slug FROM ig_tenants WHERE id = $1', [args.id]);
    if (!t.rows[0]) throw imobError('Cliente não encontrado.', 404);
    const tempPassword = generateTempPassword();
    const hash = await bcrypt.hash(tempPassword, 12);
    const upd = await db.query(
      `UPDATE auth_users SET password_hash = $1, needs_password_change = true,
              reset_code = NULL, reset_code_expires = NULL
        WHERE id = (${managerLoginSql('id', '$2')})
        RETURNING email`,
      [hash, t.rows[0].slug],
    );
    if (!upd.rows[0]) throw imobError('Este cliente não tem usuário de login vinculado.', 404);
    return { email: upd.rows[0].email, tempPassword };
  }

  async function adminUpdateTenant(req, args = {}) {
    await requireAdmin(req);
    if (!args.id) throw imobError('id é obrigatório.');
    const fields = await withPlanName({ ...cleanTenantInput(args), ...withCancelDate(cleanTenantBillingInput(args)) });
    if (args.status !== undefined) {
      if (!TENANT_STATUSES.has(args.status)) throw imobError('Status inválido.');
      fields.status = args.status;
    }
    if (fields.name === null) throw imobError('Nome do cliente é obrigatório.');
    if (!Object.keys(fields).length) throw imobError('Nada para atualizar.');
    const { values, sql } = setClause(fields, 2);
    try {
      const res = await db.query(
        `UPDATE ig_tenants SET ${sql}, updated_at = NOW() WHERE id = $1 RETURNING *`,
        [args.id, ...values],
      );
      if (!res.rows[0]) throw imobError('Cliente não encontrado.', 404);
      return toClient(res.rows[0]);
    } catch (err) {
      if (isUniqueViolation(err, 'app_domain')) throw imobError('Este domínio de app já está em uso por outro cliente.', 409);
      if (isUniqueViolation(err)) throw imobError('Este domínio já está em uso por outro cliente.', 409);
      throw err;
    }
  }

  /** Marca ou desmarca uma etapa do plano de onboarding (a chave é o texto da etapa). */
  async function adminSetOnboardingStep(req, args = {}) {
    await requireAdmin(req);
    if (!args.id) throw imobError('id é obrigatório.');
    const step = String(args.step ?? '').trim();
    if (!step || step.length > 10000) throw imobError('Etapa inválida.');
    const res = await db.query(
      `UPDATE ig_tenants SET onboarding_done = CASE WHEN $3::boolean
          THEN array_append(array_remove(onboarding_done, $2::text), $2::text)
          ELSE array_remove(onboarding_done, $2::text) END
        WHERE id = $1 RETURNING *`,
      [args.id, step, args.done === true],
    );
    if (!res.rows[0]) throw imobError('Cliente não encontrado.', 404);
    return toClient(res.rows[0]);
  }

  // ── Tenant (app do corretor) ──────────────────────────────────────────────

  /** O corretor vê o próprio cadastro, mas não as anotações internas de cobrança. */
  function forTenant(row) {
    if (!row) return row;
    const { billing_notes: _internal, onboarding_done: _onboarding, ...rest } = row;
    return toClient(rest);
  }

  async function getMyTenant(req, args) {
    const ctx = await getImobTenant(req, args);
    const me = { member_id: String(ctx.user.id), is_manager: ctx.isManager, erp_enabled: await hasErp(db, ctx) };
    if (ctx.isManager) return { ...forTenant(ctx.tenant), ...toClient(me) };
    // Corretor não vê plano, cobrança nem o token de entrada de leads.
    const {
      monthly_fee: _f, setup_fee: _s, billing_day: _d, payment_status: _p, trial_ends_at: _t, lead_token: _k, ...rest
    } = ctx.tenant;
    return { ...forTenant(rest), ...toClient(me) };
  }

  /**
   * Plano do corretor + catálogo publicado (o que está incluso, outros planos e adicionais).
   * Plano personalizado (só `plan_name`) ou fora do catálogo publicado → `plan: null`.
   */
  async function getMyPlan(req, args) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { tenant } = ctx;
    const t = toPublic({
      plan_id: tenant.plan_id ?? null,
      plan_name: tenant.plan_name ?? null,
      monthly_fee: tenant.monthly_fee ?? 0,
      setup_fee: tenant.setup_fee ?? 0,
      billing_day: tenant.billing_day ?? null,
      started_at: tenant.started_at ?? null,
      payment_status: tenant.payment_status ?? 'em_dia',
      status: tenant.status ?? 'active',
      trial_ends_at: ymd(tenant.trial_ends_at),
    });
    const published = (await readCatalogRow())?.published ?? null;
    const plans = Array.isArray(published?.plans) ? published.plans : [];
    const plan = t.planId ? plans.find((p) => p.id === t.planId) ?? null : null;
    return {
      ...t,
      plan,
      otherPlans: plans.filter((p) => p.id !== plan?.id),
      rows: Array.isArray(published?.rows) ? published.rows : [],
      addons: Array.isArray(published?.addons) ? published.addons : [],
      yearlyDiscount: Number(published?.yearlyDiscount ?? 0),
    };
  }

  /** Feed para portais: o que está pronto e o que falta em cada imóvel. */
  async function getMyFeedInfo(req, args) {
    const { tenant } = await getImobTenant(req, args);
    const res = await db.query(
      `SELECT id, title, status, purpose, pending_approval, property_type, price, city, photo_urls, description, zip_code FROM ig_properties
        WHERE tenant_id = $1 AND status <> 'hidden' ORDER BY updated_at DESC`,
      [tenant.id],
    );
    const rows = res.rows.map((r) => toPublic(r));
    const pending = rows
      .map((p) => ({ id: p.id, title: p.title, reasons: listingIssues(p) }))
      .filter((p) => p.reasons.length && !p.reasons.includes('Não está disponível'));
    const ready = rows.filter((p) => listingIssues(p).length === 0).length;
    const warnings = rows
      .filter((p) => listingIssues(p).length === 0)
      .map((p) => ({ id: p.id, title: p.title, reasons: listingWarnings(p) }))
      .filter((p) => p.reasons.length);
    return toClient({ feed_path: `/api/imobgrowth/public/site/${tenant.slug}/feed/vrsync.xml`, ready, pending, warnings });
  }

  /** KPIs do negócio (Triforce › ImobGrowth › KPIs). */
  async function adminKpis(req) {
    await requireAdmin(req);
    const tenants = await db.query(`
      SELECT t.status, t.payment_status, t.monthly_fee, t.created_at, t.canceled_at, t.trial_ends_at, t.last_seen_at,
             (SELECT COUNT(*)::int FROM ig_properties p WHERE p.tenant_id = t.id) AS property_count,
             EXISTS (SELECT 1 FROM ig_invoices i WHERE i.tenant_id = t.id AND i.status = 'paid' AND i.amount > 0) AS has_paid_invoice
        FROM ig_tenants t
       WHERE t.slug <> $1`, [DEMO_SLUG]);
    const paid = await db.query(`
      SELECT to_char(date_trunc('month', paid_at), 'YYYY-MM') AS month, SUM(amount) AS total
        FROM ig_invoices WHERE status = 'paid' AND paid_at >= date_trunc('month', NOW()) - INTERVAL '5 months'
         AND tenant_id NOT IN (SELECT id FROM ig_tenants WHERE slug = $1)
       GROUP BY 1 ORDER BY 1`, [DEMO_SLUG]);
    let funnel = {};
    try {
      const f = await db.query(`SELECT status, COUNT(*)::int AS n FROM gt_leads WHERE product_id = 'imobgrowth' GROUP BY status`);
      funnel = Object.fromEntries(f.rows.map((r) => [r.status, r.n]));
    } catch (err) {
      console.error('[ImobGrowth] KPIs: funil indisponível:', err.message);
    }
    return toClient(
      computeKpis({
        tenants: tenants.rows.map((r) => ({
          status: r.status,
          paymentStatus: r.payment_status,
          monthlyFee: Number(r.monthly_fee || 0),
          createdAt: r.created_at,
          canceledAt: r.canceled_at,
          trialEndsAt: r.trial_ends_at,
          lastSeenAt: r.last_seen_at,
          propertyCount: r.property_count,
          hasPaidInvoice: r.has_paid_invoice,
        })),
        paidByMonth: paid.rows,
        funnel,
      }),
    );
  }

  /** Últimas faturas do corretor (sem o QR do PIX). */
  async function getMyInvoices(req, args) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { tenant } = ctx;
    const res = await db.query(
      `SELECT id, reference_month, amount, due_date, status, paid_at, created_at
         FROM ig_invoices WHERE tenant_id = $1 ORDER BY reference_month DESC LIMIT 12`,
      [tenant.id],
    );
    const last = await db.query(
      `SELECT reference_month FROM ig_invoices WHERE tenant_id = $1 AND status = 'paid' ORDER BY reference_month DESC LIMIT 1`,
      [tenant.id],
    );
    const charge = nextCharge({
      billingDay: tenant.billing_day,
      trialEndsAt: tenant.trial_ends_at,
      lastPaidRef: last.rows[0]?.reference_month ?? null,
      today: ymd(new Date()),
    });
    return {
      invoices: res.rows.map((r) => toClient({ ...r, due_date: ymd(r.due_date) })),
      nextCharge: toClient({ reference_month: charge.referenceMonth, due_date: charge.dueDate, payable: charge.payable }),
    };
  }

  /** Gera (ou reaproveita) o PIX da próxima mensalidade. O corretor só enxerga a própria conta. */
  async function createMyPix(req, args) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { tenant } = ctx;
    const r = await getOrCreatePix({ db, tenant, createPix, getPayment });
    if (!r.payable) return toClient({ payable: false, due_date: r.dueDate, reference_month: r.referenceMonth });
    const i = r.invoice;
    return toClient({
      payable: true,
      invoice_id: i.id,
      reference_month: i.reference_month,
      amount: Number(i.amount),
      due_date: ymd(i.due_date),
      pix_code: i.pix_code,
      pix_qr_base64: i.pix_qr_base64,
    });
  }

  async function updateMyTenant(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { tenant } = ctx;
    const fields = cleanTenantInput(args);
    delete fields.custom_domain; // domínios são gerenciados pelo Triforce
    delete fields.app_domain;
    if (fields.name === null) throw imobError('Nome é obrigatório.');
    if (!Object.keys(fields).length) return forTenant(tenant);
    const { values, sql } = setClause(fields, 2);
    const res = await db.query(
      `UPDATE ig_tenants SET ${sql}, updated_at = NOW() WHERE id = $1 RETURNING *`,
      [tenant.id, ...values],
    );
    return forTenant(res.rows[0]);
  }

  async function listProperties(req, args = {}) {
    const { tenant } = await getImobTenant(req, args);
    const params = [tenant.id];
    const clauses = ['tenant_id = $1'];
    if (args.status && args.status !== 'all') {
      params.push(String(args.status));
      clauses.push(`status = $${params.length}`);
    }
    if (args.purpose && args.purpose !== 'all') {
      params.push(String(args.purpose));
      clauses.push(`purpose = $${params.length}`);
    }
    if (args.search && String(args.search).trim()) {
      params.push(`%${String(args.search).trim()}%`);
      const i = params.length;
      clauses.push(`(title ILIKE $${i} OR neighborhood ILIKE $${i} OR city ILIKE $${i})`);
    }
    // Interesse dos últimos 30 dias por imóvel: formulários e cliques no WhatsApp.
    const res = await db.query(
      `SELECT p.*,
              (SELECT COUNT(*)::int FROM ig_leads l WHERE l.property_id = p.id AND l.source = 'form'
                  AND l.created_at >= NOW() - INTERVAL '30 days') AS leads_30d,
              (SELECT COUNT(*)::int FROM ig_leads l WHERE l.property_id = p.id AND l.source = 'whatsapp_click'
                  AND l.created_at >= NOW() - INTERVAL '30 days') AS whatsapp_30d
         FROM ig_properties p WHERE ${clauses.join(' AND ')}
        ORDER BY p.featured DESC, p.sort_order ASC, p.created_at DESC`,
      params,
    );
    return res.rows.map(toClient);
  }

  async function getProperty(req, args = {}) {
    const { tenant } = await getImobTenant(req, args);
    if (!args.id) throw imobError('id é obrigatório.');
    const res = await db.query('SELECT * FROM ig_properties WHERE id = $1 AND tenant_id = $2', [args.id, tenant.id]);
    if (!res.rows[0]) throw imobError('Imóvel não encontrado.', 404);
    return toClient(res.rows[0]);
  }

  async function createProperty(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const { tenant } = ctx;
    const fields = cleanPropertyInput(args);
    if (!fields.title) throw imobError('Título do imóvel é obrigatório.');
    const { maxProperties } = await planLimits(db, tenant);
    if (!ctx.isAdmin && maxProperties !== null) {
      const count = await db.query('SELECT COUNT(*)::int AS n FROM ig_properties WHERE tenant_id = $1', [tenant.id]);
      if ((count.rows[0]?.n ?? 0) >= maxProperties) {
        throw imobError(`Seu plano permite até ${maxProperties} imóveis. Fale com o suporte para ampliar.`, 409);
      }
    }
    fields.slug = await uniquePropertySlug(tenant.id, fields.title);
    fields.tenant_id = tenant.id;
    // Com aprovação ligada, o que o corretor cadastra só vai ao ar depois do gestor.
    if (tenant.require_approval && !ctx.isManager) fields.pending_approval = true;
    const { cols, values } = setClause(fields, 1);
    const placeholders = cols.map((_, i) => `$${i + 1}`).join(', ');
    const res = await db.query(
      `INSERT INTO ig_properties (${cols.join(', ')}) VALUES (${placeholders}) RETURNING *`,
      values,
    );
    return toClient(res.rows[0]);
  }

  async function updateProperty(req, args = {}) {
    const { tenant } = await getImobTenant(req, args);
    if (!args.id) throw imobError('id é obrigatório.');
    const fields = cleanPropertyInput(args);
    if (fields.title === null) throw imobError('Título do imóvel é obrigatório.');
    if (!Object.keys(fields).length) throw imobError('Nada para atualizar.');
    const { values, sql } = setClause(fields, 3);
    // Selo "Preço reduzido" do site: no SET, `price` ainda é o valor antigo.
    const at = fields.price === undefined ? 0 : Object.keys(fields).indexOf('price') + 3;
    const reduced = at
      ? `, price_reduced_at = CASE WHEN $${at}::numeric > 0 AND $${at}::numeric < price THEN NOW()
                                  WHEN $${at}::numeric > price THEN NULL ELSE price_reduced_at END`
      : '';
    const res = await db.query(
      `UPDATE ig_properties SET ${sql}${reduced}, updated_at = NOW()
       WHERE id = $1 AND tenant_id = $2 RETURNING *`,
      [args.id, tenant.id, ...values],
    );
    if (!res.rows[0]) throw imobError('Imóvel não encontrado.', 404);
    return toClient(res.rows[0]);
  }

  async function deleteProperty(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { tenant } = ctx;
    if (!args.id) throw imobError('id é obrigatório.');
    const res = await db.query('DELETE FROM ig_properties WHERE id = $1 AND tenant_id = $2', [args.id, tenant.id]);
    if (!res.rowCount) throw imobError('Imóvel não encontrado.', 404);
    return true;
  }

  async function reorderProperties(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { tenant } = ctx;
    const ids = Array.isArray(args.ids) ? args.ids.map(String) : [];
    if (!ids.length) return true;
    await db.query(
      `UPDATE ig_properties p SET sort_order = o.ord
         FROM unnest($2::uuid[]) WITH ORDINALITY AS o(id, ord)
        WHERE p.id = o.id AND p.tenant_id = $1`,
      [tenant.id, ids],
    );
    return true;
  }

  // ── Leads (app do corretor) ───────────────────────────────────────────────

  async function listLeads(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const { tenant } = ctx;
    const params = [tenant.id];
    const clauses = ['l.tenant_id = $1'];
    const mine = brokerScope(ctx);
    if (mine) {
      params.push(mine);
      clauses.push(`l.assigned_to = $${params.length}`);
    }
    if (args.status && args.status !== 'all') {
      params.push(String(args.status));
      clauses.push(`l.status = $${params.length}`);
    }
    if (args.source && args.source !== 'all') {
      params.push(String(args.source));
      clauses.push(`l.source = $${params.length}`);
    }
    // Limite separado por grupo: cliques no WhatsApp e atendimentos encerrados não empurram os abertos para fora.
    params.push(closedKeys(tenant));
    const bucket = `CASE WHEN l.source = 'whatsapp_click' THEN 'click'
                         WHEN l.status = ANY($${params.length}) THEN 'closed' ELSE 'open' END`;
    const res = await db.query(
      `SELECT l.*, p.title AS property_title, p.slug AS property_slug, p.photo_urls->>0 AS property_cover,
              p.purpose AS property_purpose, m.name AS assigned_name,
              COALESCE((SELECT MAX(e.created_at) FROM ig_lead_events e
                         WHERE e.tenant_id = l.tenant_id AND e.lead_id = l.id
                           AND e.kind NOT IN ('page_view', 'transfer')), l.created_at) AS last_activity_at,
              EXISTS(SELECT 1 FROM ig_tasks k
                      WHERE k.tenant_id = l.tenant_id AND k.lead_id = l.id
                        AND k.done_at IS NULL AND k.due_at >= NOW()) AS has_next_task
         FROM ig_leads l LEFT JOIN ig_properties p ON p.id = l.property_id AND p.tenant_id = l.tenant_id
         LEFT JOIN ig_members m ON m.user_id = l.assigned_to AND m.tenant_id = l.tenant_id
        WHERE l.id IN (
          SELECT r.id FROM (
            SELECT l.id, ${bucket} AS bucket,
                   ROW_NUMBER() OVER (PARTITION BY ${bucket} ORDER BY l.created_at DESC) AS n
              FROM ig_leads l WHERE ${clauses.join(' AND ')}
          ) r WHERE r.n <= CASE WHEN r.bucket = 'open' THEN 2000 ELSE 300 END)
        ORDER BY l.created_at DESC`,
      params,
    );
    return res.rows.map(toClient);
  }

  async function updateLead(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const { tenant } = ctx;
    if (!args.id) throw imobError('id é obrigatório.');
    const fields = {};
    if (args.status !== undefined) {
      if (!activeStages(tenant).some((s) => s.key === args.status)) throw imobError('Essa etapa não existe no funil. Atualize a tela.');
      fields.status = args.status;
    }
    // Motivo da perda: opcional (o APK antigo não envia) e limpo quando o lead volta ao funil.
    const lost = fields.status && activeStages(tenant).find((s) => s.key === fields.status)?.kind === 'lost';
    if (fields.status && !lost) fields.lost_reason = null;
    else if (args.lostReason) {
      if (!LOST_REASONS.has(args.lostReason)) throw imobError('Motivo da perda inválido.');
      fields.lost_reason = args.lostReason;
    }
    if (args.notes !== undefined) fields.notes = args.notes ? String(args.notes).trim().slice(0, 2000) : null;
    if (!Object.keys(fields).length) throw imobError('Nada para atualizar.');
    const { values, sql } = setClause(fields, 3);
    const mine = brokerScope(ctx);
    const res = await db.query(
      `UPDATE ig_leads SET ${sql}, updated_at = NOW() WHERE id = $1 AND tenant_id = $2${
        mine ? ` AND assigned_to = $${values.length + 3}` : ''} RETURNING *`,
      [args.id, tenant.id, ...values, ...(mine ? [mine] : [])],
    );
    if (!res.rows[0]) throw imobError('Lead não encontrado.', 404);
    if (fields.status) await logLeadEvent(db, tenant.id, args.id, 'status', fields.status);
    await markResponded(db, tenant.id, args.id);
    return toClient(res.rows[0]);
  }

  // ── Suporte ───────────────────────────────────────────────────────────────

  const MAX_OPEN_TICKETS = 5;

  /** Contato do suporte (definido pelo admin no Triforce). Qualquer corretor logado pode ler. */
  async function getSupportInfo(req) {
    await ensureSchema();
    const user = await currentUser(req);
    if (!user.isAdmin && !user.imobSlug) throw imobError('Usuário sem acesso ao ImobGrowth.', 403);
    const res = await db.query('SELECT whatsapp, photo_url, display_name FROM ig_support_settings WHERE id = 1');
    const r = res.rows[0] || {};
    return { whatsapp: r.whatsapp || null, photoUrl: r.photo_url || null, name: r.display_name || null };
  }

  async function adminSaveSupportSettings(req, args = {}) {
    await requireAdmin(req);
    const f = cleanSupportSettingsInput(args);
    await db.query(
      `INSERT INTO ig_support_settings (id, whatsapp, photo_url, display_name, updated_at)
       VALUES (1, $1, $2, $3, NOW())
       ON CONFLICT (id) DO UPDATE SET whatsapp = EXCLUDED.whatsapp, photo_url = EXCLUDED.photo_url,
         display_name = EXCLUDED.display_name, updated_at = NOW()`,
      [f.whatsapp, f.photo_url, f.display_name],
    );
    return { success: true, whatsapp: f.whatsapp, photoUrl: f.photo_url, name: f.display_name };
  }

  async function listMyTickets(req, args = {}) {
    const { tenant } = await getImobTenant(req, args);
    const res = await db.query(
      'SELECT * FROM ig_support_tickets WHERE tenant_id = $1 ORDER BY created_at DESC LIMIT 100',
      [tenant.id],
    );
    return res.rows.map(toClient);
  }

  async function createTicket(req, args = {}) {
    const { tenant } = await getImobTenant(req, args);
    const f = cleanTicketInput(args);
    const open = await db.query(
      "SELECT COUNT(*)::int AS n FROM ig_support_tickets WHERE tenant_id = $1 AND status <> 'closed'",
      [tenant.id],
    );
    if ((open.rows[0]?.n ?? 0) >= MAX_OPEN_TICKETS) {
      throw imobError('Você já tem vários chamados em aberto. Aguarde a resposta antes de abrir outro.', 429);
    }
    const res = await db.query(
      'INSERT INTO ig_support_tickets (tenant_id, subject, message) VALUES ($1, $2, $3) RETURNING *',
      [tenant.id, f.subject, f.message],
    );
    return toClient(res.rows[0]);
  }

  async function adminListTickets(req, args = {}) {
    await requireAdmin(req);
    const params = [];
    let where = '';
    if (args.status && args.status !== 'all') {
      if (!TICKET_STATUSES.has(args.status)) throw imobError('Status inválido.');
      params.push(args.status);
      where = 'WHERE k.status = $1';
    }
    const res = await db.query(
      `SELECT k.*, t.name AS tenant_name, t.slug AS tenant_slug, t.whatsapp AS tenant_whatsapp
         FROM ig_support_tickets k JOIN ig_tenants t ON t.id = k.tenant_id
         ${where}
        ORDER BY (k.status = 'open') DESC, k.created_at DESC LIMIT 300`,
      params,
    );
    return res.rows.map(toClient);
  }

  async function adminReplyTicket(req, args = {}) {
    await requireAdmin(req);
    if (!args.id) throw imobError('id é obrigatório.');
    const reply = args.reply == null ? null : String(args.reply).trim().slice(0, 4000) || null;
    let status = args.status;
    if (status === undefined) status = reply ? 'answered' : null;
    if (status !== null && !TICKET_STATUSES.has(status)) throw imobError('Status inválido.');
    if (!reply && !status) throw imobError('Nada para atualizar.');
    const res = await db.query(
      `UPDATE ig_support_tickets
          SET admin_reply = COALESCE($2, admin_reply),
              replied_at = CASE WHEN $2 IS NOT NULL THEN NOW() ELSE replied_at END,
              status = COALESCE($3, status),
              updated_at = NOW()
        WHERE id = $1 RETURNING *`,
      [args.id, reply, status],
    );
    if (!res.rows[0]) throw imobError('Chamado não encontrado.', 404);
    return toClient(res.rows[0]);
  }

  // ── Público (site/catálogo) ───────────────────────────────────────────────

  /**
   * Registra um lead do site público. [clientKey] identifica o visitante (hash do IP) para
   * não contar o mesmo clique no WhatsApp várias vezes em poucos minutos.
   */
  // Lead do chat do site comercial: interessado no próprio ImobGrowth, então vai para o funil de vendas (gt_leads).
  async function publicCreateSalesLead(body = {}) {
    await ensureSchema();
    const lead = cleanLeadInput(body, 'form');
    const digits = (lead.phone || '').replace(/\D/g, '');
    if (digits.length < 10 || digits.length > 13) throw imobError('Informe um WhatsApp com DDD.');
    const whatsapp = digits.length <= 11 ? `55${digits}` : digits;

    // gt_leads é compartilhada entre produtos: filtrar sempre por product_id.
    const dup = await db.query(
      `SELECT 1 FROM gt_leads WHERE product_id = 'imobgrowth' AND source = 'site_chat' AND whatsapp = $1
          AND created_at >= NOW() - INTERVAL '10 minutes' LIMIT 1`,
      [whatsapp],
    );
    if (dup.rows.length) return { ok: true, duplicate: true };

    const inserted = await db.query(
      `INSERT INTO gt_leads (name, phone, whatsapp, product_id, status, source, notes)
       VALUES ($1, $2, $3, 'imobgrowth', 'novo', 'site_chat', $4) RETURNING id`,
      [lead.name, lead.phone, whatsapp, lead.message],
    );
    // Link de indicação: falhar aqui não pode perder o lead.
    if (body.ref) {
      try {
        const leadId = inserted.rows[0]?.id;
        const by = await recordReferralLead({ db, code: body.ref, leadId, name: lead.name, whatsapp });
        if (by) await db.query(`UPDATE gt_leads SET notes = CONCAT_WS(' · ', notes, $2::text) WHERE id = $1`, [leadId, `Indicação de ${by}`]);
      } catch (err) {
        console.error('[ImobGrowth] indicação do lead:', err.message);
      }
    }
    onSalesLead?.({ lead });
    return { ok: true };
  }

  async function publicCreateLead(slug, body = {}, { source = 'form', clientKey = null } = {}) {
    await ensureSchema();
    const s = String(slug || '').trim().toLowerCase();
    if (!s) throw imobError('Site não encontrado.', 404);
    const t = await db.query("SELECT id, name, email FROM ig_tenants WHERE slug = $1 AND status = 'active' AND site_enabled = TRUE LIMIT 1", [s]);
    const tenant = t.rows[0];
    if (!tenant) throw imobError('Site não encontrado.', 404);
    const lead = cleanLeadInput(body, source);

    let propertyId = null;
    let propertyTitle = null;
    const propertySlug = String(body.propertySlug || '').trim().toLowerCase();
    if (propertySlug) {
      const p = await db.query('SELECT id, title FROM ig_properties WHERE tenant_id = $1 AND slug = $2 LIMIT 1', [tenant.id, propertySlug]);
      propertyId = p.rows[0]?.id ?? null;
      propertyTitle = p.rows[0]?.title ?? null;
    }

    if (source === 'whatsapp_click' && clientKey) {
      const dup = await db.query(
        `SELECT 1 FROM ig_leads WHERE tenant_id = $1 AND source = 'whatsapp_click' AND client_key = $2
            AND property_id IS NOT DISTINCT FROM $3 AND created_at >= NOW() - INTERVAL '10 minutes' LIMIT 1`,
        [tenant.id, clientKey, propertyId],
      );
      if (dup.rows.length) {
        await visits.markSession(tenant.id, body.sessionId, source);
        return { ok: true, duplicate: true };
      }
    }

    const track = cleanLeadTracking(body);
    const inserted = await db.query(
      `INSERT INTO ig_leads (tenant_id, property_id, name, phone, email, message, source, client_key,
                             utm_source, utm_medium, utm_campaign, consent_at, status)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, CASE WHEN $12 THEN NOW() END, $13) RETURNING id`,
      [tenant.id, propertyId, lead.name, lead.phone, lead.email, lead.message, lead.source, clientKey,
        track.utm_source, track.utm_medium, track.utm_campaign, track.consented, await loadEntryStage(db, tenant.id)],
    );
    await visits.markSession(tenant.id, body.sessionId, lead.source);
    if (lead.source === 'form') {
      const assignee = await assignByRotation(db, tenant.id, inserted.rows[0]?.id);
      onNewLead?.({ tenant, lead, leadId: inserted.rows[0]?.id, propertyTitle, assignee, emailed: true });
      greetLead(tenant.id, inserted.rows[0]?.id);
    }
    // Só o formulário traz contato; clique no WhatsApp seria ruído. Falha de envio nunca derruba o lead.
    if (notify && lead.source === 'form' && tenant.email) {
      Promise.resolve()
        .then(() => notify({ tenant, lead, propertyTitle }))
        .catch((err) => console.error('[ImobGrowth] aviso de lead:', err.message));
    }
    return { ok: true };
  }

  async function publicSite(slug) {
    await ensureSchema();
    const s = String(slug || '').trim().toLowerCase();
    if (!s) return null;
    const t = await db.query(
      `SELECT ${PUBLIC_TENANT_COLUMNS} FROM ig_tenants WHERE slug = $1 AND status = 'active' AND site_enabled = TRUE LIMIT 1`,
      [s],
    );
    const tenant = t.rows[0];
    if (!tenant) return null;
    const p = await db.query(
      `SELECT * FROM ig_properties WHERE tenant_id = $1 AND status <> 'hidden' AND pending_approval = FALSE AND NOT EXISTS (SELECT 1 FROM ig_rent_contracts c WHERE c.property_id = ig_properties.id AND c.status = 'active')
       ORDER BY featured DESC, sort_order ASC, created_at DESC`,
      [tenant.id],
    );
    const strip = ({ tenantId, ...rest }) => rest;
    return {
      tenant: toPublic(tenant),
      properties: p.rows.map((r) => strip(toPublic(r))),
    };
  }

  async function publicProperty(slug, propertySlug) {
    await ensureSchema();
    const s = String(slug || '').trim().toLowerCase();
    const ps = String(propertySlug || '').trim().toLowerCase();
    if (!s || !ps) return null;
    const t = await db.query(
      `SELECT ${PUBLIC_TENANT_COLUMNS} FROM ig_tenants WHERE slug = $1 AND status = 'active' AND site_enabled = TRUE LIMIT 1`,
      [s],
    );
    const tenant = t.rows[0];
    if (!tenant) return null;
    const p = await db.query(
      `SELECT * FROM ig_properties WHERE tenant_id = $1 AND slug = $2 AND status <> 'hidden' AND pending_approval = FALSE AND NOT EXISTS (SELECT 1 FROM ig_rent_contracts c WHERE c.property_id = ig_properties.id AND c.status = 'active') LIMIT 1`,
      [tenant.id, ps],
    );
    if (!p.rows[0]) return null;
    const { tenantId, ...property } = toPublic(p.rows[0]);
    return { tenant: toPublic(tenant), property };
  }

  // ── Catálogo de planos do site ────────────────────────────────────────────

  function catalogState(row) {
    const published = row?.published ?? null;
    return {
      draft: row?.draft ?? published ?? DEFAULT_PLAN_CATALOG,
      published,
      publishedAt: row?.published_at ? new Date(row.published_at).toISOString() : null,
      publishedBy: row?.published_by ?? null,
      updatedAt: row?.updated_at ? new Date(row.updated_at).toISOString() : null,
    };
  }

  async function readCatalogRow() {
    const res = await db.query('SELECT * FROM ig_plan_catalog WHERE id = 1');
    return res.rows[0] ?? null;
  }

  async function adminGetPlanCatalog(req) {
    await requireAdmin(req);
    return catalogState(await readCatalogRow());
  }

  async function adminSavePlanCatalog(req, args = {}) {
    await requireAdmin(req);
    const draft = cleanPlanCatalogInput(args.catalog);
    await db.query(
      `INSERT INTO ig_plan_catalog (id, draft, updated_at) VALUES (1, $1::jsonb, NOW())
       ON CONFLICT (id) DO UPDATE SET draft = EXCLUDED.draft, updated_at = NOW()`,
      [JSON.stringify(draft)],
    );
    return catalogState(await readCatalogRow());
  }

  /** Publica o rascunho no site. Com `catalog`, salva e publica numa só chamada. */
  async function adminPublishPlanCatalog(req, args = {}) {
    const admin = await requireAdmin(req);
    let draft = args.catalog === undefined ? null : cleanPlanCatalogInput(args.catalog);
    if (!draft) {
      const row = await readCatalogRow();
      draft = cleanPlanCatalogInput(row?.draft ?? row?.published ?? DEFAULT_PLAN_CATALOG);
    }
    if (!draft.plans.length) throw imobError('Cadastre ao menos um plano antes de publicar.');
    const json = JSON.stringify(draft);
    await db.query(
      `INSERT INTO ig_plan_catalog (id, draft, published, published_at, published_by, updated_at)
       VALUES (1, $1::jsonb, $1::jsonb, NOW(), $2, NOW())
       ON CONFLICT (id) DO UPDATE SET draft = EXCLUDED.draft, published = EXCLUDED.published,
         published_at = NOW(), published_by = EXCLUDED.published_by, updated_at = NOW()`,
      [json, admin.email ?? null],
    );
    return catalogState(await readCatalogRow());
  }

  /** Versão publicada para o site /planos (null enquanto nada foi publicado). */
  async function publicPlans() {
    await ensureSchema();
    const row = await readCatalogRow();
    if (!row?.published) return null;
    return { ...row.published, publishedAt: new Date(row.published_at).toISOString() };
  }

  async function publicDomains() {
    await ensureSchema();
    const res = await db.query(
      `SELECT custom_domain AS host, slug FROM ig_tenants
        WHERE status = 'active' AND site_enabled = TRUE AND custom_domain IS NOT NULL AND custom_domain <> ''`,
    );
    const moved = await db.query(
      `SELECT t.slug, r.from_path, r.to_path FROM ig_redirects r JOIN ig_tenants t ON t.id = r.tenant_id
        WHERE t.status = 'active' AND t.site_enabled = TRUE`,
    );
    const bySlug = {};
    for (const r of moved.rows) (bySlug[r.slug] ||= {})[r.from_path] = r.to_path;
    return res.rows.map((r) => ({ host: r.host, slug: r.slug, ...(bySlug[r.slug] && { redirects: bySlug[r.slug] }) }));
  }

  /** Domínios dos apps web white-label → cliente. */
  async function publicAppDomains() {
    await ensureSchema();
    const res = await db.query(
      `SELECT app_domain AS host, slug FROM ig_tenants
        WHERE status = 'active' AND app_domain IS NOT NULL AND app_domain <> ''`,
    );
    return res.rows.map((r) => ({ host: r.host, slug: r.slug }));
  }

  /** Vitrine pública: todos os sites ativos (com ou sem domínio próprio). Só dados já públicos. */
  async function publicSites() {
    await ensureSchema();
    const res = await db.query(
      `SELECT slug, name, custom_domain AS host FROM ig_tenants
        WHERE status = 'active' AND site_enabled = TRUE
        ORDER BY name ASC`,
    );
    return res.rows.map((r) => ({ slug: r.slug, name: r.name, host: r.host || null }));
  }

  /** Admin (Triforce): sites públicos de todos os clientes, com o estado do liga/desliga. */
  async function adminListSites(req) {
    await requireAdmin(req);
    const res = await db.query(
      `SELECT slug, name, status, site_enabled, custom_domain FROM ig_tenants ORDER BY name ASC`,
    );
    return res.rows.map((r) => ({
      slug: r.slug,
      name: r.name,
      status: r.status,
      enabled: r.site_enabled !== false,
      host: r.custom_domain || null,
    }));
  }

  /** Admin (Triforce): sites com imóveis publicados e leads dos últimos 30 dias (só leitura). */
  async function adminSitesOverview(req) {
    await requireAdmin(req);
    const res = await db.query(SITES_OVERVIEW_SQL);
    return res.rows.map(mapSiteOverviewRow);
  }

  /** Admin (Triforce): liga/desliga o site público do cliente (o app do corretor não é afetado). */
  async function adminSetSiteEnabled(req, slug, enabled) {
    await requireAdmin(req);
    const s = String(slug || '').trim().toLowerCase();
    if (!s) throw imobError('slug é obrigatório.');
    const res = await db.query(
      `UPDATE ig_tenants SET site_enabled = $2, updated_at = NOW() WHERE slug = $1 RETURNING slug, name, site_enabled`,
      [s, enabled !== false],
    );
    if (!res.rows[0]) throw imobError('Cliente não encontrado.', 404);
    return { slug: res.rows[0].slug, name: res.rows[0].name, enabled: res.rows[0].site_enabled };
  }

  /** Lista pública (slug + nome) dos clientes ativos — usada pelo dashboard white-label. */
  async function publicOrganizations() {
    await ensureSchema();
    const res = await db.query(
      "SELECT slug, name FROM ig_tenants WHERE status = 'active' ORDER BY name ASC",
    );
    return res.rows.map((r) => ({ slug: r.slug, name: r.name }));
  }

  /** Marca do app do cliente (sem dados de contato/cobrança). */
  async function publicWhiteLabelConfig(slug) {
    await ensureSchema();
    const s = String(slug || '').trim().toLowerCase();
    if (!s) return null;
    const res = await db.query(
      `SELECT slug, name, app_name, primary_color, secondary_color, logo_url, login_video_url, theme_mode
         FROM ig_tenants WHERE slug = $1 AND status = 'active' LIMIT 1`,
      [s],
    );
    const t = res.rows[0];
    if (!t) return null;
    return {
      org_slug: t.slug,
      app_name: t.app_name || t.name,
      primary_color: (t.primary_color || '#0EA5E9').replace('#', ''),
      secondary_color: (t.secondary_color || '#0B0C10').replace('#', ''),
      logo_url: t.logo_url || '',
      login_video_url: t.login_video_url || '',
      theme_mode: t.theme_mode || 'dark',
    };
  }

  // Falha no WhatsApp nunca derruba o lead. `ai` é criado abaixo; a função só é chamada depois.
  function greetLead(tenantId, leadId) {
    Promise.resolve()
      .then(() => ai.greet({ tenantId, leadId }))
      .catch((err) => console.error('[ImobGrowth] primeira mensagem:', err.message));
  }

  const database = createImobDatabase({ db, requireAdmin });
  const crm = createImobCrm({ db, getImobTenant, toClient });
  const selections = createImobSelections({ db, getImobTenant, toClient, ensureSchema, tenantColumns: PUBLIC_TENANT_COLUMNS, onReaction });
  const team = createImobTeam({ db, getImobTenant, toClient, requireAdmin });
  const network = createImobNetwork({ db, getImobTenant, toClient });
  const deals = createImobDeals({ db, getImobTenant, toClient });
  const ai = createImobAi({
    db, getImobTenant, toClient, onNewMessage,
    // `whatsapp` é criado logo abaixo; a função só é chamada depois.
    listMessages: (req, args) => whatsapp.queries['imob:listLeadMessages'](req, args),
  });
  const content = createImobContent({ db, getImobTenant, toClient, ensureSchema });
  const stages = createImobStages({ db, getImobTenant });
  const visits = createImobVisits({ db, ensureSchema });
  const home = createImobHome({ db, getImobTenant });
  const stats = createImobStats({ db, getImobTenant });
  const appClients = createImobAppClients({ db, getImobTenant, requireAdmin, toClient });
  const mcp = createImobMcp({ db, getImobTenant, ensureSchema });
  const whatsapp = createImobWhatsapp({ db, getImobTenant, toClient, ensureSchema, onNewLead, onNewMessage, onInbound: ai.onInbound });
  const inbound = createImobInbound({ db, getImobTenant, toClient, ensureSchema, onNewLead, onLeadCreated: greetLead });
  const imports = createImobImport({ db, getImobTenant, uniquePropertySlug });
  const contracts = createImobContracts({ db, getImobTenant, toClient });
  const charges = createImobCharges({ db, getImobTenant, toClient });
  const erpCollections = createImobCollections({ db, getImobTenant, toClient });
  const erpFinance = createImobFinance({ db, getImobTenant, toClient });
  const erpReconciliation = createImobReconciliation({ db, getImobTenant, toClient });
  const erpFiscal = createImobFiscal({ db, getImobTenant, toClient });
  const erpOrganize = createImobOrganize({ db, getImobTenant, toClient });
  const gateway = createImobGateway({ db, getImobTenant, ensureSchema, settleCharge: charges.settleCharge });
  const terms = createImobTerms({ db, getImobTenant });
  const referrals = createImobReferrals({ db, getImobTenant, requireManager, requireAdmin, toClient });
  const agreements = createImobAgreements({ db, getImobTenant, toClient, ensureSchema, tenantColumns: PUBLIC_TENANT_COLUMNS, onSigned });
  // Ações que mudam parcelas cancelam, em seguida, o boleto que ficou desatualizado.
  const sweeping = (mutations, names) => Object.fromEntries(
    Object.entries(mutations).map(([path, handler]) => [path, names.includes(path) ? gateway.thenSweep(handler) : handler]),
  );
  const contractMutations = sweeping(contracts.mutations, ['imob:erpEndContract']);
  contractMutations['imob:erpDeleteContract'] = gateway.deletingContract(contractMutations['imob:erpDeleteContract']);
  const chargeMutations = sweeping(charges.mutations, ['imob:erpSaveChargeItems', 'imob:erpPayCharge', 'imob:erpReopenCharge']);
  const collectionMutations = sweeping(erpCollections.mutations, ['imob:erpApplyAdjustment']);

  return {
    ensureSchema,
    getImobTenant,
    publicOrganizations,
    publicWhiteLabelConfig,
    publicTeam: content.publicTeam,
    queries: {
      'imob:adminListTenants': adminListTenants,
      'imob:adminGetTenant': adminGetTenant,
      'imob:adminListAllProperties': adminListAllProperties,
      'imob:adminMarketSummary': adminMarketSummary,
      'imob:adminIntegrationStatus': adminIntegrationStatus,
      'imob:adminTestCatalog': adminTestCatalog,
      'imob:getMyTenant': getMyTenant,
      'imob:getMyPlan': getMyPlan,
      'imob:getMyInvoices': getMyInvoices,
      'imob:getMyFeedInfo': getMyFeedInfo,
      'imob:adminKpis': adminKpis,
      'imob:listProperties': listProperties,
      'imob:getProperty': getProperty,
      'imob:listLeads': listLeads,
      'imob:getSupportInfo': getSupportInfo,
      'imob:listMyTickets': listMyTickets,
      'imob:adminListTickets': adminListTickets,
      'imob:adminGetPlanCatalog': adminGetPlanCatalog,
      'imob:adminDbTables': database.adminDbTables,
      'imob:adminDbRows': database.adminDbRows,
      'imob:adminDbDeletePreview': database.adminDbDeletePreview,
      ...crm.queries,
      ...selections.queries,
      ...inbound.queries,
      ...team.queries,
      ...network.queries,
      ...deals.queries,
      ...whatsapp.queries,
      ...ai.queries,
      ...content.queries,
      ...stages.queries,
      ...home.queries,
      ...stats.queries,
      ...appClients.queries,
      ...mcp.queries,
      ...contracts.queries,
      ...charges.queries,
      ...erpCollections.queries,
      ...erpFinance.queries,
      ...erpReconciliation.queries,
      ...erpFiscal.queries,
      ...erpOrganize.queries,
      ...gateway.queries,
      ...terms.queries,
      ...referrals.queries,
      ...agreements.queries,
    },
    mutations: {
      'imob:adminCreateTenant': adminCreateTenant,
      'imob:adminUpdateTenant': adminUpdateTenant,
      'imob:adminSetOnboardingStep': adminSetOnboardingStep,
      'imob:adminResetPassword': adminResetPassword,
      'imob:adminConvertLead': adminConvertLead,
      'imob:updateMyTenant': updateMyTenant,
      'imob:createMyPix': createMyPix,
      'imob:createProperty': createProperty,
      'imob:updateProperty': updateProperty,
      'imob:deleteProperty': deleteProperty,
      'imob:reorderProperties': reorderProperties,
      'imob:updateLead': updateLead,
      'imob:createTicket': createTicket,
      'imob:adminSaveSupportSettings': adminSaveSupportSettings,
      'imob:adminReplyTicket': adminReplyTicket,
      'imob:adminSavePlanCatalog': adminSavePlanCatalog,
      'imob:adminPublishPlanCatalog': adminPublishPlanCatalog,
      'imob:adminDbSave': database.adminDbSave,
      'imob:adminDbDelete': database.adminDbDelete,
      ...crm.mutations,
      ...selections.mutations,
      ...imports.mutations,
      ...inbound.mutations,
      ...team.mutations,
      ...network.mutations,
      ...deals.mutations,
      ...contractMutations,
      ...chargeMutations,
      ...collectionMutations,
      ...gateway.mutations,
      ...erpFinance.mutations,
      ...erpReconciliation.mutations,
      ...erpFiscal.mutations,
      ...erpOrganize.mutations,
      ...whatsapp.mutations,
      ...ai.mutations,
      ...content.mutations,
      ...stages.mutations,
      ...home.mutations,
      ...appClients.mutations,
      ...mcp.mutations,
      ...terms.mutations,
      ...referrals.mutations,
      ...agreements.mutations,
    },
    asaasWebhook: gateway.webhook,
    publicPlans,
    publicTerms,
    publicAppDomains,
    publicSite,
    publicCreateLead,
    publicSelection: selections.publicSelection,
    publicSelectionView: selections.publicSelectionView,
    publicSelectionReaction: selections.publicSelectionReaction,
    publicAgreement: agreements.publicAgreement,
    publicAgreementView: agreements.publicAgreementView,
    publicAgreementAccept: agreements.publicAgreementAccept,
    publicRegisterVisit: visits.publicRegisterVisit,
    publicRegisterEvent: visits.publicRegisterEvent,
    receiveLead: inbound.receiveLead,
    handleMcp: mcp.handleMcp,
    receiveWhatsapp: whatsapp.receiveMessage,
    publicPosts: content.publicPosts,
    publicPost: content.publicPost,
    feedContactEmail: inbound.feedContactEmail,
    publicCreateSalesLead,
    publicProperty,
    publicDomains,
    publicSites,
    adminListSites,
    adminSitesOverview,
    adminSetSiteEnabled,
  };
}
