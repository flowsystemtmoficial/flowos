// ImobGrowth — serviço multi-tenant (infraestrutura de IA white-label para corretores).
// Recebe as dependências por injeção para ser testável sem banco real.

import {
  IMOB_ADMIN_ROLES,
  IMOB_TENANT_ROLES,
  TENANT_STATUSES,
  cleanPropertyInput,
  cleanTenantInput,
  cleanTenantSlug,
  imobError,
  slugify,
  toPublic,
} from './core.js';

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
`;

const PUBLIC_TENANT_COLUMNS =
  'id, slug, name, owner_name, whatsapp, creci, creci_state, city, logo_url, primary_color, about, custom_domain';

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
export function createImobService({ db, getEmail, toClient = toPublic }) {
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
    if (IMOB_TENANT_ROLES.has(user.role)) {
      imobSlug = user.organization_slug;
    } else {
      const acc = extras.find((e) => e.app === 'imobgrowth' && IMOB_TENANT_ROLES.has(e.role));
      if (acc) imobSlug = acc.organization_slug;
    }
    imobSlug = String(imobSlug || '').trim().toLowerCase() || null;

    return { ...user, isAdmin, imobSlug };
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
    return { user, tenant, isAdmin };
  }

  async function uniquePropertySlug(tenantId, title, ignoreId = null) {
    const base = slugify(title, 'imovel').slice(0, 70);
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

  async function adminListTenants(req) {
    await requireAdmin(req);
    const res = await db.query(`
      SELECT t.*,
        (SELECT COUNT(*)::int FROM ig_properties p WHERE p.tenant_id = t.id) AS property_count,
        (SELECT COUNT(*)::int FROM ig_properties p WHERE p.tenant_id = t.id AND p.status <> 'hidden') AS published_count,
        (SELECT u.email FROM auth_users u
           WHERE u.organization_slug = t.slug AND u.role = 'imobgrowth_admin'
           ORDER BY u.created_at ASC LIMIT 1) AS login_email
      FROM ig_tenants t
      ORDER BY t.created_at DESC`);
    return res.rows.map(toClient);
  }

  async function adminGetTenant(req, args) {
    await requireAdmin(req);
    if (!args?.id) throw imobError('id é obrigatório.');
    const res = await db.query(
      `SELECT t.*,
        (SELECT COUNT(*)::int FROM ig_properties p WHERE p.tenant_id = t.id) AS property_count,
        (SELECT u.email FROM auth_users u
           WHERE u.organization_slug = t.slug AND u.role = 'imobgrowth_admin'
           ORDER BY u.created_at ASC LIMIT 1) AS login_email
       FROM ig_tenants t WHERE t.id = $1`,
      [args.id],
    );
    if (!res.rows[0]) throw imobError('Cliente não encontrado.', 404);
    return toClient(res.rows[0]);
  }

  async function adminCreateTenant(req, args = {}) {
    const admin = await requireAdmin(req);
    const fields = cleanTenantInput(args);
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
      return toClient(res.rows[0]);
    } catch (err) {
      if (isUniqueViolation(err, 'custom_domain')) throw imobError('Este domínio já está em uso por outro cliente.', 409);
      if (isUniqueViolation(err)) throw imobError(`O slug "${slug}" já está em uso.`, 409);
      throw err;
    }
  }

  async function adminUpdateTenant(req, args = {}) {
    await requireAdmin(req);
    if (!args.id) throw imobError('id é obrigatório.');
    const fields = cleanTenantInput(args);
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
      if (isUniqueViolation(err)) throw imobError('Este domínio já está em uso por outro cliente.', 409);
      throw err;
    }
  }

  // ── Tenant (app do corretor) ──────────────────────────────────────────────

  async function getMyTenant(req, args) {
    const { tenant } = await getImobTenant(req, args);
    return toClient(tenant);
  }

  async function updateMyTenant(req, args = {}) {
    const { tenant } = await getImobTenant(req, args);
    const fields = cleanTenantInput(args);
    delete fields.custom_domain; // domínio é gerenciado pelo Triforce
    if (fields.name === null) throw imobError('Nome é obrigatório.');
    if (!Object.keys(fields).length) return toClient(tenant);
    const { values, sql } = setClause(fields, 2);
    const res = await db.query(
      `UPDATE ig_tenants SET ${sql}, updated_at = NOW() WHERE id = $1 RETURNING *`,
      [tenant.id, ...values],
    );
    return toClient(res.rows[0]);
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
    const res = await db.query(
      `SELECT * FROM ig_properties WHERE ${clauses.join(' AND ')}
       ORDER BY featured DESC, sort_order ASC, created_at DESC`,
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
    const { tenant } = await getImobTenant(req, args);
    const fields = cleanPropertyInput(args);
    if (!fields.title) throw imobError('Título do imóvel é obrigatório.');
    fields.slug = await uniquePropertySlug(tenant.id, fields.title);
    fields.tenant_id = tenant.id;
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
    const res = await db.query(
      `UPDATE ig_properties SET ${sql}, updated_at = NOW()
       WHERE id = $1 AND tenant_id = $2 RETURNING *`,
      [args.id, tenant.id, ...values],
    );
    if (!res.rows[0]) throw imobError('Imóvel não encontrado.', 404);
    return toClient(res.rows[0]);
  }

  async function deleteProperty(req, args = {}) {
    const { tenant } = await getImobTenant(req, args);
    if (!args.id) throw imobError('id é obrigatório.');
    const res = await db.query('DELETE FROM ig_properties WHERE id = $1 AND tenant_id = $2', [args.id, tenant.id]);
    if (!res.rowCount) throw imobError('Imóvel não encontrado.', 404);
    return true;
  }

  async function reorderProperties(req, args = {}) {
    const { tenant } = await getImobTenant(req, args);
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

  // ── Público (site/catálogo) ───────────────────────────────────────────────

  async function publicSite(slug) {
    await ensureSchema();
    const s = String(slug || '').trim().toLowerCase();
    if (!s) return null;
    const t = await db.query(
      `SELECT ${PUBLIC_TENANT_COLUMNS} FROM ig_tenants WHERE slug = $1 AND status = 'active' LIMIT 1`,
      [s],
    );
    const tenant = t.rows[0];
    if (!tenant) return null;
    const p = await db.query(
      `SELECT * FROM ig_properties WHERE tenant_id = $1 AND status <> 'hidden'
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
      `SELECT ${PUBLIC_TENANT_COLUMNS} FROM ig_tenants WHERE slug = $1 AND status = 'active' LIMIT 1`,
      [s],
    );
    const tenant = t.rows[0];
    if (!tenant) return null;
    const p = await db.query(
      `SELECT * FROM ig_properties WHERE tenant_id = $1 AND slug = $2 AND status <> 'hidden' LIMIT 1`,
      [tenant.id, ps],
    );
    if (!p.rows[0]) return null;
    const { tenantId, ...property } = toPublic(p.rows[0]);
    return { tenant: toPublic(tenant), property };
  }

  async function publicDomains() {
    await ensureSchema();
    const res = await db.query(
      `SELECT custom_domain AS host, slug FROM ig_tenants
        WHERE status = 'active' AND custom_domain IS NOT NULL AND custom_domain <> ''`,
    );
    return res.rows.map((r) => ({ host: r.host, slug: r.slug }));
  }

  return {
    ensureSchema,
    getImobTenant,
    queries: {
      'imob:adminListTenants': adminListTenants,
      'imob:adminGetTenant': adminGetTenant,
      'imob:getMyTenant': getMyTenant,
      'imob:listProperties': listProperties,
      'imob:getProperty': getProperty,
    },
    mutations: {
      'imob:adminCreateTenant': adminCreateTenant,
      'imob:adminUpdateTenant': adminUpdateTenant,
      'imob:updateMyTenant': updateMyTenant,
      'imob:createProperty': createProperty,
      'imob:updateProperty': updateProperty,
      'imob:deleteProperty': deleteProperty,
      'imob:reorderProperties': reorderProperties,
    },
    publicSite,
    publicProperty,
    publicDomains,
  };
}
