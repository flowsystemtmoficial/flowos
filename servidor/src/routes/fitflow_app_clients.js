import { fitflowPool } from '../db_fitflow.js';
import { getUserEmailFromRequest, JWT_SECRET } from './convex_emu_core.js';
import jwt from 'jsonwebtoken';

const VALID_CHANNELS = new Set(['apk', 'pwa_ios', 'pwa_android', 'web']);
const CHANNEL_RANK = { web: 0, pwa_android: 1, pwa_ios: 1, apk: 2 };

fitflowPool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"').then(() => {
  return fitflowPool.query(`
    CREATE TABLE IF NOT EXISTS fit_app_clients (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_id UUID NOT NULL,
      device_id VARCHAR(64) NOT NULL,
      channel VARCHAR(20) NOT NULL DEFAULT 'web',
      is_standalone BOOLEAN NOT NULL DEFAULT false,
      user_id VARCHAR(100),
      user_email VARCHAR(255),
      device_model VARCHAR(100),
      os_version VARCHAR(100),
      app_version VARCHAR(50),
      first_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      installed_at TIMESTAMPTZ,
      UNIQUE (organization_id, device_id)
    )
  `);
}).then(() => Promise.all([
  fitflowPool.query('CREATE INDEX IF NOT EXISTS fit_app_clients_org_last_seen_idx ON fit_app_clients (organization_id, last_seen_at DESC)'),
  fitflowPool.query('CREATE INDEX IF NOT EXISTS fit_app_clients_org_channel_idx ON fit_app_clients (organization_id, channel)'),
])).catch((err) => {
  console.error('[FitFlow Server] Erro ao criar tabela fit_app_clients:', err.message);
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

function requireFlowosAdmin(req) {
  const payload = decodeToken(req);
  if (!payload || (payload.role !== 'flowos_admin' && payload.role !== 'alinhamento_admin')) {
    throw new Error('Não autorizado.');
  }
  return payload;
}

async function resolveOrganization(args, req) {
  const slug = args.organizationSlug || req.headers['x-org-slug'] || null;
  const orgId = asUuidOrNull(args.organizationId);
  if (orgId) {
    const res = await fitflowPool.query(
      'SELECT id, name, slug, subdomain FROM organizations WHERE id = $1 LIMIT 1',
      [orgId],
    );
    return res.rows[0] || null;
  }
  if (!slug || slug === 'fitflow') return null;
  const res = await fitflowPool.query(
    'SELECT id, name, slug, subdomain FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1',
    [String(slug).toLowerCase().trim()],
  );
  return res.rows[0] || null;
}

function normalizeChannel(value) {
  const channel = clip(value, 20);
  if (!channel || !VALID_CHANNELS.has(channel)) return 'web';
  return channel;
}

function pickChannel(current, incoming) {
  const cur = normalizeChannel(current);
  const next = normalizeChannel(incoming);
  return (CHANNEL_RANK[next] ?? 0) >= (CHANNEL_RANK[cur] ?? 0) ? next : cur;
}

function isInstalledChannel(channel, isStandalone) {
  return channel === 'apk' || isStandalone === true;
}

function mapAppClient(row) {
  if (!row) return null;
  return {
    _id: row.id,
    organizationId: row.organization_id,
    deviceId: row.device_id,
    channel: row.channel,
    isStandalone: row.is_standalone,
    userId: row.user_id,
    userEmail: row.user_email,
    deviceModel: row.device_model,
    osVersion: row.os_version,
    appVersion: row.app_version,
    firstSeenAt: row.first_seen_at,
    lastSeenAt: row.last_seen_at,
    installedAt: row.installed_at,
  };
}

export const appClientQueries = {
  'app_clients:stats': async (req, args) => {
    requireFlowosAdmin(req);
    const organizationId = asUuidOrNull(args.organizationId);
    const clauses = [];
    const params = [];
    let i = 1;

    if (organizationId) {
      clauses.push(`organization_id = $${i++}`);
      params.push(organizationId);
    }

    const where = clauses.length ? `WHERE ${clauses.join(' AND ')}` : '';
    const { rows } = await fitflowPool.query(
      `SELECT channel, COUNT(*)::int AS count
       FROM fit_app_clients
       ${where}
       GROUP BY channel`,
      params,
    );

    const totals = { apk: 0, pwa_ios: 0, pwa_android: 0, web: 0 };
    for (const row of rows) {
      if (totals[row.channel] !== undefined) {
        totals[row.channel] = row.count;
      }
    }

    const recentParams = [...params];
    const recentWhere = clauses.length
      ? `WHERE ${clauses.join(' AND ')} AND installed_at IS NOT NULL`
      : 'WHERE installed_at IS NOT NULL';
    const recentResult = await fitflowPool.query(
      `SELECT COUNT(*)::int AS count
       FROM fit_app_clients
       ${recentWhere}
       AND installed_at >= NOW() - INTERVAL '7 days'`,
      recentParams,
    );

    return {
      totals,
      totalDevices: Object.values(totals).reduce((sum, n) => sum + n, 0),
      recentInstalls: recentResult.rows[0]?.count ?? 0,
    };
  },

  'app_clients:list': async (req, args) => {
    requireFlowosAdmin(req);
    const organizationId = asUuidOrNull(args.organizationId);
    const limit = Math.min(Math.max(Number(args.limit) || 50, 1), 200);
    const clauses = [];
    const params = [];
    let i = 1;

    if (organizationId) {
      clauses.push(`c.organization_id = $${i++}`);
      params.push(organizationId);
    }

    const where = clauses.length ? `WHERE ${clauses.join(' AND ')}` : '';
    params.push(limit);
    const { rows } = await fitflowPool.query(
      `SELECT c.*, o.name AS organization_name, o.slug AS organization_slug
       FROM fit_app_clients c
       LEFT JOIN organizations o ON o.id = c.organization_id
       ${where}
       ORDER BY c.last_seen_at DESC
       LIMIT $${i}`,
      params,
    );

    return rows.map((row) => ({
      ...mapAppClient(row),
      organizationName: row.organization_name,
      organizationSlug: row.organization_slug,
    }));
  },
};

export const appClientMutations = {
  'app_clients:heartbeat': async (req, args) => {
    const deviceId = clip(args.deviceId, 64);
    if (!deviceId) return { ok: false, reason: 'device_id_required' };

    const org = await resolveOrganization(args, req);
    const organizationId = org?.id || asUuidOrNull(args.organizationId);
    if (!organizationId) return { ok: false, reason: 'organization_required' };

    const channel = normalizeChannel(args.channel);
    const isStandalone = args.isStandalone === true;
    const emailFromToken = await getUserEmailFromRequest(req);
    const token = decodeToken(req);
    const userEmail = clip(args.userEmail || emailFromToken, 255);
    const userId = clip(args.userId || token?.sub, 100);
    const deviceModel = clip(args.deviceModel, 100);
    const osVersion = clip(args.osVersion, 100);
    const appVersion = clip(args.appVersion, 50);
    const markInstalled = args.pwaInstalled === true || isInstalledChannel(channel, isStandalone);

    try {
      const existing = await fitflowPool.query(
        'SELECT * FROM fit_app_clients WHERE organization_id = $1 AND device_id = $2 LIMIT 1',
        [organizationId, deviceId],
      );

      if (existing.rows.length === 0) {
        const installedAt = markInstalled ? new Date() : null;
        const inserted = await fitflowPool.query(
          `INSERT INTO fit_app_clients (
             id, organization_id, device_id, channel, is_standalone,
             user_id, user_email, device_model, os_version, app_version,
             first_seen_at, last_seen_at, installed_at
           ) VALUES (
             uuid_generate_v4(), $1, $2, $3, $4,
             $5, $6, $7, $8, $9,
             NOW(), NOW(), $10
           )
           RETURNING id, channel, installed_at`,
          [
            organizationId,
            deviceId,
            channel,
            isStandalone,
            userId,
            userEmail,
            deviceModel,
            osVersion,
            appVersion,
            installedAt,
          ],
        );
        return {
          ok: true,
          created: true,
          id: inserted.rows[0].id,
          channel: inserted.rows[0].channel,
          installedAt: inserted.rows[0].installed_at,
        };
      }

      const row = existing.rows[0];
      const nextChannel = pickChannel(row.channel, channel);
      const nextStandalone = row.is_standalone || isStandalone;
      const nextInstalledAt = row.installed_at
        ?? (markInstalled || isInstalledChannel(nextChannel, nextStandalone) ? new Date() : null);

      const updated = await fitflowPool.query(
        `UPDATE fit_app_clients
         SET channel = $3,
             is_standalone = $4,
             user_id = COALESCE($5, user_id),
             user_email = COALESCE($6, user_email),
             device_model = COALESCE($7, device_model),
             os_version = COALESCE($8, os_version),
             app_version = COALESCE($9, app_version),
             last_seen_at = NOW(),
             installed_at = COALESCE(installed_at, $10)
         WHERE organization_id = $1 AND device_id = $2
         RETURNING id, channel, installed_at`,
        [
          organizationId,
          deviceId,
          nextChannel,
          nextStandalone,
          userId,
          userEmail,
          deviceModel,
          osVersion,
          appVersion,
          nextInstalledAt,
        ],
      );

      return {
        ok: true,
        created: false,
        id: updated.rows[0].id,
        channel: updated.rows[0].channel,
        installedAt: updated.rows[0].installed_at,
      };
    } catch (err) {
      console.error('[app_clients:heartbeat] failed:', err.message);
      return { ok: false, reason: 'db_error' };
    }
  },
};
