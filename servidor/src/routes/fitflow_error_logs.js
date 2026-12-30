import { fitflowPool } from '../db_fitflow.js';
import { getUserEmailFromRequest, JWT_SECRET } from './convex_emu_core.js';
import { hasAdminRole } from '../access_guard.js';
import jwt from 'jsonwebtoken';

const MAX_MESSAGE_LEN = 4000;
const MAX_STACK_LEN = 20000;
const MAX_BREADCRUMBS = 10;

fitflowPool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"').then(() => {
  return fitflowPool.query(`
    CREATE TABLE IF NOT EXISTS app_error_logs (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      fingerprint VARCHAR(64) NOT NULL,
      error_type VARCHAR(20) NOT NULL DEFAULT 'flutter',
      message TEXT NOT NULL,
      stack TEXT,
      occurrence_count INTEGER NOT NULL DEFAULT 1,
      status VARCHAR(20) NOT NULL DEFAULT 'open',
      source_app VARCHAR(50) DEFAULT 'fitflow',
      user_email VARCHAR(255),
      user_id VARCHAR(100),
      user_role VARCHAR(50),
      organization_id UUID,
      organization_name VARCHAR(255),
      organization_slug VARCHAR(100),
      current_route VARCHAR(512),
      platform VARCHAR(20),
      os_version VARCHAR(100),
      device_model VARCHAR(100),
      app_name VARCHAR(100),
      app_version VARCHAR(50),
      screen_size VARCHAR(50),
      breadcrumbs JSONB,
      extra JSONB,
      last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      resolved_at TIMESTAMPTZ,
      resolved_by VARCHAR(255)
    )
  `);
}).then(() => Promise.all([
  fitflowPool.query('ALTER TABLE app_error_logs ADD COLUMN IF NOT EXISTS source_app VARCHAR(50) DEFAULT \'fitflow\''),
  fitflowPool.query('CREATE INDEX IF NOT EXISTS app_error_logs_last_seen_idx ON app_error_logs (last_seen_at DESC)'),
  fitflowPool.query('CREATE INDEX IF NOT EXISTS app_error_logs_fingerprint_org_idx ON app_error_logs (fingerprint, organization_id, status)'),
  fitflowPool.query('CREATE INDEX IF NOT EXISTS app_error_logs_status_idx ON app_error_logs (status)'),
  fitflowPool.query('CREATE INDEX IF NOT EXISTS app_error_logs_source_app_idx ON app_error_logs (source_app)'),
])).catch(err => {
  console.error('[FitFlow Server] Erro ao criar tabela app_error_logs:', err.message);
});

function clip(value, max) {
  if (value == null) return null;
  const text = String(value);
  return text.length > max ? text.slice(0, max) : text;
}

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

function asUuidOrNull(value) {
  if (value == null) return null;
  const text = String(value).trim();
  return UUID_RE.test(text) ? text : null;
}

function jsonbOrNull(value) {
  if (value == null) return null;
  try {
    // String JSON: o driver pg converte arrays JS em array do Postgres ({...}), o que
    // quebra colunas jsonb ("invalid input syntax for type json").
    return JSON.stringify(value);
  } catch {
    return null;
  }
}

function mapErrorLog(row, { includeDetails = false } = {}) {
  if (!row) return null;
  const mapped = {
    _id: row.id,
    fingerprint: row.fingerprint,
    errorType: row.error_type,
    message: includeDetails ? row.message : clip(row.message, 220),
    occurrenceCount: row.occurrence_count,
    status: row.status,
    sourceApp: row.source_app || 'fitflow',
    userEmail: row.user_email,
    userId: row.user_id,
    userRole: row.user_role,
    organizationId: row.organization_id,
    organizationName: row.organization_name,
    organizationSlug: row.organization_slug,
    currentRoute: row.current_route,
    platform: row.platform,
    osVersion: row.os_version,
    deviceModel: row.device_model,
    appName: row.app_name,
    appVersion: row.app_version,
    screenSize: row.screen_size,
    lastSeenAt: row.last_seen_at,
    createdAt: row.created_at,
    resolvedAt: row.resolved_at,
    resolvedBy: row.resolved_by,
  };
  if (includeDetails) {
    mapped.stack = row.stack;
    mapped.breadcrumbs = row.breadcrumbs || [];
    mapped.extra = row.extra || {};
  }
  return mapped;
}

function decodeToken(req) {
  let token = null;
  const authHeader = req.headers['authorization'];
  if (authHeader && authHeader.startsWith('Bearer ')) {
    token = authHeader.substring(7);
  } else if (req.body?.args?.token) {
    token = req.body.args.token;
  }
  if (!token) return null;
  try {
    return jwt.verify(token, JWT_SECRET);
  } catch {
    return null;
  }
}

async function requireFlowosAdmin(req) {
  const payload = decodeToken(req);
  if (payload?.role === 'flowos_admin' || payload?.role === 'alinhamento_admin') return payload;
  // O papel do token pode ser outro: o acesso de plataforma também vem de user_app_access.
  const email = await getUserEmailFromRequest(req);
  if (email && (await hasAdminRole(email, 'platform'))) return { ...payload, email };
  throw new Error('Não autorizado.');
}

async function resolveOrganization(args, req) {
  const slug = args.organizationSlug || req.headers['x-org-slug'] || null;
  const orgId = asUuidOrNull(args.organizationId);
  if (orgId) {
    const res = await fitflowPool.query(
      'SELECT id, name, slug, subdomain FROM organizations WHERE id = $1 LIMIT 1',
      [orgId]
    );
    return res.rows[0] || null;
  }
  if (!slug || slug === 'fitflow') return null;
  const res = await fitflowPool.query(
    'SELECT id, name, slug, subdomain FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1',
    [slug]
  );
  return res.rows[0] || null;
}

function normalizeBreadcrumbs(raw) {
  if (!Array.isArray(raw)) return [];
  return raw.slice(-MAX_BREADCRUMBS).map((item) => ({
    path: clip(item?.path, 200),
    status: item?.status ?? null,
    at: item?.at ?? null,
    snippet: clip(item?.snippet, 300),
  }));
}

function resolveSourceApp(args, req) {
  const headerFlavor = req.headers['x-app-flavor'];
  if (args.sourceApp) return clip(args.sourceApp, 50);
  if (headerFlavor) return clip(headerFlavor, 50);
  return 'fitflow';
}

/** Lista de apps de origem (escopo de telas por produto). Retorna null se vazia/inválida. */
function cleanSourceApps(raw) {
  if (!Array.isArray(raw)) return null;
  const list = raw.map((v) => clip(v, 50)).filter(Boolean).slice(0, 20);
  return list.length ? list : null;
}

export const appErrorQueries = {
  'app_errors:list': async (req, args) => {
    await requireFlowosAdmin(req);
    const status = args.status || 'open';
    const errorType = args.errorType || null;
    const organizationId = args.organizationId || null;
    const sourceApp = args.sourceApp || null;
    const search = (args.search || '').trim();
    const limit = Math.min(Math.max(Number(args.limit) || 80, 1), 200);

    const clauses = [];
    const params = [];
    let i = 1;

    if (status && status !== 'all') {
      clauses.push(`status = $${i++}`);
      params.push(status);
    }
    if (errorType) {
      clauses.push(`error_type = $${i++}`);
      params.push(errorType);
    }
    if (organizationId) {
      clauses.push(`organization_id = $${i++}`);
      params.push(organizationId);
    }
    if (sourceApp && sourceApp !== 'all') {
      clauses.push(`source_app = $${i++}`);
      params.push(sourceApp);
    } else if (cleanSourceApps(args.sourceApps)) {
      clauses.push(`source_app = ANY($${i++})`);
      params.push(cleanSourceApps(args.sourceApps));
    }
    if (search) {
      clauses.push(`(message ILIKE $${i} OR user_email ILIKE $${i} OR organization_name ILIKE $${i} OR current_route ILIKE $${i} OR source_app ILIKE $${i})`);
      params.push(`%${search}%`);
      i++;
    }

    const where = clauses.length ? `WHERE ${clauses.join(' AND ')}` : '';
    params.push(limit);
    const orderBy = args.sort === 'count'
      ? 'occurrence_count DESC, last_seen_at DESC'
      : 'last_seen_at DESC';
    const { rows } = await fitflowPool.query(
      `SELECT * FROM app_error_logs ${where} ORDER BY ${orderBy} LIMIT $${i}`,
      params
    );
    return rows.map((row) => mapErrorLog(row));
  },

  'app_errors:get': async (req, args) => {
    await requireFlowosAdmin(req);
    const id = args.id;
    if (!id) throw new Error('id é obrigatório.');
    const { rows } = await fitflowPool.query(
      'SELECT * FROM app_error_logs WHERE id = $1 LIMIT 1',
      [id]
    );
    return mapErrorLog(rows[0], { includeDetails: true });
  },
};

export const appErrorMutations = {
  'app_errors:report': async (req, args) => {
    const fingerprint = clip(args.fingerprint, 64);
    const message = clip(args.message, MAX_MESSAGE_LEN);
    if (!fingerprint || !message) return { ok: false };

    const emailFromToken = await getUserEmailFromRequest(req);
    const token = decodeToken(req);
    const org = await resolveOrganization(args, req);
    const sourceApp = resolveSourceApp(args, req);

    const errorType = clip(args.errorType || 'flutter', 20);
    const userEmail = clip(args.userEmail || emailFromToken, 255);
    const userId = clip(args.userId || token?.sub, 100);
    const userRole = clip(args.userRole || token?.role, 50);
    const organizationId = org?.id || asUuidOrNull(args.organizationId);
    const organizationName = clip(args.organizationName || org?.name, 255);
    const organizationSlug = clip(args.organizationSlug || org?.slug || org?.subdomain, 100);

    try {
      // Agrupa: mesmo fingerprint + app + organização já existente (aberto ou resolvido → reabre como regressão).
      const existing = await fitflowPool.query(
        `SELECT id FROM app_error_logs
         WHERE fingerprint = $1
           AND COALESCE(source_app, '') = COALESCE($2, '')
           AND organization_id IS NOT DISTINCT FROM $3::uuid
           AND status IN ('open', 'resolved', 'ignored')
         ORDER BY (status = 'open') DESC, last_seen_at DESC
         LIMIT 1`,
        [fingerprint, sourceApp, organizationId]
      );
      if (existing.rows[0]) {
        const updated = await fitflowPool.query(
          `UPDATE app_error_logs SET
             occurrence_count = occurrence_count + 1,
             last_seen_at = NOW(),
             -- 'ignored' continua ignorado; 'resolved' reabre (regressão).
             resolved_at = CASE WHEN status = 'ignored' THEN resolved_at ELSE NULL END,
             resolved_by = CASE WHEN status = 'ignored' THEN resolved_by ELSE NULL END,
             status = CASE WHEN status = 'ignored' THEN 'ignored' ELSE 'open' END,
             user_email = COALESCE($2, user_email),
             current_route = COALESCE($3, current_route),
             app_version = COALESCE(NULLIF($4, ''), app_version),
             stack = COALESCE(stack, $5),
             breadcrumbs = COALESCE($6::jsonb, breadcrumbs),
             extra = COALESCE($7::jsonb, extra)
           WHERE id = $1
           RETURNING id`,
          [
            existing.rows[0].id,
            userEmail,
            clip(args.currentRoute, 512),
            clip(args.appVersion, 50),
            clip(args.stack, MAX_STACK_LEN),
            JSON.stringify(normalizeBreadcrumbs(args.breadcrumbs)),
            args.extra && typeof args.extra === 'object' ? JSON.stringify(args.extra) : null,
          ]
        );
        return { ok: true, id: updated.rows[0].id, grouped: true };
      }

      const inserted = await fitflowPool.query(
      `INSERT INTO app_error_logs (
         id, fingerprint, error_type, message, stack, source_app,
         user_email, user_id, user_role,
         organization_id, organization_name, organization_slug,
         current_route, platform, os_version, device_model,
         app_name, app_version, screen_size, breadcrumbs, extra
       ) VALUES (
         uuid_generate_v4(), $1, $2, $3, $4, $5,
         $6, $7, $8,
         $9, $10, $11,
         $12, $13, $14, $15,
         $16, $17, $18, $19::jsonb, $20::jsonb
       ) RETURNING id`,
      [
        fingerprint,
        errorType,
        message,
        clip(args.stack, MAX_STACK_LEN),
        sourceApp,
        userEmail,
        userId,
        userRole,
        organizationId,
        organizationName,
        organizationSlug,
        clip(args.currentRoute, 512),
        clip(args.platform, 20),
        clip(args.osVersion, 100),
        clip(args.deviceModel, 100),
        clip(args.appName, 100),
        clip(args.appVersion, 50),
        clip(args.screenSize, 50),
        jsonbOrNull(normalizeBreadcrumbs(args.breadcrumbs)),
        jsonbOrNull(args.extra && typeof args.extra === 'object' ? args.extra : null),
      ]
    );
      return { ok: true, id: inserted.rows[0].id, grouped: false };
    } catch (err) {
      console.error('[app_errors:report] insert failed:', err.message);
      return { ok: false };
    }
  },

  'app_errors:resolve': async (req, args) => {
    const admin = await requireFlowosAdmin(req);
    const id = args.id;
    if (!id) throw new Error('id é obrigatório.');
    const { rows } = await fitflowPool.query(
      `UPDATE app_error_logs
       SET status = 'resolved', resolved_at = NOW(), resolved_by = $2
       WHERE id = $1
       RETURNING *`,
      [id, admin.email || 'flowos_admin']
    );
    return mapErrorLog(rows[0], { includeDetails: true });
  },

  // Marca como 'ignored' (ruído conhecido) ou reabre ('open').
  'app_errors:setStatus': async (req, args) => {
    const admin = await requireFlowosAdmin(req);
    const id = args.id;
    const status = args.status;
    if (!id) throw new Error('id é obrigatório.');
    if (!['open', 'ignored', 'resolved'].includes(status)) throw new Error('status inválido.');
    const { rows } = await fitflowPool.query(
      `UPDATE app_error_logs
       SET status = $2,
           resolved_at = CASE WHEN $2 = 'open' THEN NULL ELSE NOW() END,
           resolved_by = CASE WHEN $2 = 'open' THEN NULL ELSE $3 END
       WHERE id = $1
       RETURNING *`,
      [id, status, admin.email || 'flowos_admin']
    );
    return mapErrorLog(rows[0], { includeDetails: true });
  },

  // Resolve/ignora em lote todos os erros ABERTOS que batem com os filtros.
  'app_errors:resolveMany': async (req, args) => {
    const admin = await requireFlowosAdmin(req);
    const status = args.status === 'ignored' ? 'ignored' : 'resolved';
    const clauses = [`status = 'open'`];
    const params = [status, admin.email || 'flowos_admin'];
    let i = 3;
    if (args.errorType) {
      clauses.push(`error_type = $${i++}`);
      params.push(args.errorType);
    }
    if (args.sourceApp && args.sourceApp !== 'all') {
      clauses.push(`source_app = $${i++}`);
      params.push(args.sourceApp);
    } else if (cleanSourceApps(args.sourceApps)) {
      clauses.push(`source_app = ANY($${i++})`);
      params.push(cleanSourceApps(args.sourceApps));
    }
    if (args.organizationId) {
      clauses.push(`organization_id = $${i++}`);
      params.push(args.organizationId);
    }
    const message = (args.messageContains || '').trim();
    if (message) {
      clauses.push(`message ILIKE $${i++}`);
      params.push(`%${message}%`);
    }
    // Exige ao menos um filtro além de status para evitar limpar tudo sem querer.
    if (clauses.length === 1) throw new Error('Informe ao menos um filtro.');
    const { rowCount } = await fitflowPool.query(
      `UPDATE app_error_logs SET status = $1, resolved_at = NOW(), resolved_by = $2
       WHERE ${clauses.join(' AND ')}`,
      params
    );
    return { ok: true, updated: rowCount };
  },
};
