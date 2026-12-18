import crypto from 'node:crypto';

// Telemetria do PDV desktop (GrillFlow Desktop): heartbeat (versão instalada por PC) e erros/avisos
// do AppLog. Alimenta Triforce › Growth Restaurante › Aplicações › Growth Restaurante PDV.
// Schema aditivo criado sob demanda (CREATE ... IF NOT EXISTS), no mesmo padrão de ensureGrillSyncSchema.

export const MAX_ERRORS_PER_BATCH = 50;
export const RETENTION_DAYS = 30;
const MAX_MESSAGE = 1000;
const MAX_STACK = 6000;
const MAX_SHORT = 120;

let schemaPromise = null;
let lastPurge = 0;

export function ensureGrillPdvTelemetrySchema(pool) {
  schemaPromise ??= (async () => {
    await pool.query(`
      CREATE TABLE IF NOT EXISTS grill_pdv_devices (
        organization_slug VARCHAR(100) NOT NULL,
        device_id VARCHAR(100) NOT NULL,
        app_version VARCHAR(40),
        machine_name VARCHAR(120),
        os VARCHAR(120),
        first_seen TIMESTAMP DEFAULT NOW(),
        last_seen TIMESTAMP DEFAULT NOW(),
        PRIMARY KEY (organization_slug, device_id)
      )
    `);
    await pool.query(`
      CREATE TABLE IF NOT EXISTS grill_pdv_errors (
        id BIGSERIAL PRIMARY KEY,
        organization_slug VARCHAR(100) NOT NULL,
        device_id VARCHAR(100),
        app_version VARCHAR(40),
        level VARCHAR(10) NOT NULL DEFAULT 'ERROR',
        source VARCHAR(120),
        message TEXT,
        stack TEXT,
        signature VARCHAR(40) NOT NULL,
        occurred_at TIMESTAMP NOT NULL DEFAULT NOW(),
        created_at TIMESTAMP DEFAULT NOW()
      )
    `);
    await pool.query(
      'CREATE INDEX IF NOT EXISTS idx_grill_pdv_errors_org_time ON grill_pdv_errors (organization_slug, occurred_at DESC)'
    );
    await pool.query('CREATE INDEX IF NOT EXISTS idx_grill_pdv_errors_sig ON grill_pdv_errors (signature)');
  })().catch((err) => {
    schemaPromise = null;
    throw err;
  });
  return schemaPromise;
}

const clip = (v, max) => {
  const s = v == null ? '' : String(v);
  return s.length > max ? s.slice(0, max) : s;
};

export function normalizeLevel(level) {
  const l = String(level || '').trim().toUpperCase();
  return l === 'WARN' || l === 'WARNING' ? 'WARN' : 'ERROR';
}

/** Mensagem sem o que varia a cada ocorrência (números, GUIDs, caminhos), para agrupar o mesmo erro. */
export function errorSignature(source, message) {
  const base = String(message || '')
    .replace(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/gi, '<id>')
    .replace(/[a-z]:\\[^\s"']+/gi, '<path>')
    .replace(/\d+/g, '#')
    .trim()
    .toLowerCase()
    .slice(0, 300);
  return crypto.createHash('sha1').update(`${String(source || '').toLowerCase()}|${base}`).digest('hex').slice(0, 20);
}

export function sanitizeHeartbeat(body = {}) {
  const deviceId = clip(body.deviceId, MAX_SHORT).trim();
  if (!deviceId) throw new Error('deviceId é obrigatório.');
  return {
    deviceId,
    appVersion: clip(body.appVersion, 40).trim() || null,
    machineName: clip(body.machineName, MAX_SHORT).trim() || null,
    os: clip(body.os, MAX_SHORT).trim() || null,
  };
}

export function sanitizeErrorEntries(entries) {
  if (!Array.isArray(entries)) throw new Error('entries deve ser uma lista.');
  if (entries.length > MAX_ERRORS_PER_BATCH) {
    throw new Error(`No máximo ${MAX_ERRORS_PER_BATCH} registros por envio.`);
  }
  const now = Date.now();
  return entries
    .filter((e) => e && String(e.message ?? '').trim() !== '')
    .map((e) => {
      const source = clip(e.source, MAX_SHORT).trim() || 'app';
      const message = clip(e.message, MAX_MESSAGE);
      const when = Date.parse(e.occurredAt);
      // Relógio do PC errado não pode sumir com o registro nem jogá-lo no futuro.
      const occurredAt = Number.isFinite(when) && when <= now + 5 * 60_000 && when > now - RETENTION_DAYS * 86_400_000
        ? new Date(when)
        : new Date(now);
      return {
        level: normalizeLevel(e.level),
        source,
        message,
        stack: e.stack ? clip(e.stack, MAX_STACK) : null,
        signature: errorSignature(source, message),
        occurredAt,
      };
    });
}

export async function recordHeartbeat(pool, orgSlug, body) {
  await ensureGrillPdvTelemetrySchema(pool);
  const hb = sanitizeHeartbeat(body);
  await pool.query(
    `INSERT INTO grill_pdv_devices (organization_slug, device_id, app_version, machine_name, os, first_seen, last_seen)
     VALUES ($1,$2,$3,$4,$5,NOW(),NOW())
     ON CONFLICT (organization_slug, device_id) DO UPDATE
       SET app_version = COALESCE(EXCLUDED.app_version, grill_pdv_devices.app_version),
           machine_name = COALESCE(EXCLUDED.machine_name, grill_pdv_devices.machine_name),
           os = COALESCE(EXCLUDED.os, grill_pdv_devices.os),
           last_seen = NOW()`,
    [orgSlug, hb.deviceId, hb.appVersion, hb.machineName, hb.os]
  );
  return { ok: true };
}

export async function recordErrors(pool, orgSlug, body = {}) {
  await ensureGrillPdvTelemetrySchema(pool);
  const deviceId = clip(body.deviceId, MAX_SHORT).trim() || null;
  const appVersion = clip(body.appVersion, 40).trim() || null;
  const entries = sanitizeErrorEntries(body.entries);
  for (const e of entries) {
    await pool.query(
      `INSERT INTO grill_pdv_errors
         (organization_slug, device_id, app_version, level, source, message, stack, signature, occurred_at)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9)`,
      [orgSlug, deviceId, appVersion, e.level, e.source, e.message, e.stack, e.signature, e.occurredAt]
    );
  }
  // Retenção: limpa no máximo uma vez por hora por processo.
  if (Date.now() - lastPurge > 3_600_000) {
    lastPurge = Date.now();
    pool
      .query(`DELETE FROM grill_pdv_errors WHERE occurred_at < NOW() - INTERVAL '${RETENTION_DAYS} days'`)
      .catch((err) => console.error('[PDV telemetria] Falha ao limpar erros antigos:', err.message));
  }
  return { ok: true, saved: entries.length };
}

const ONLINE_MINUTES = 24 * 60;

/** Dados da tela estratégica do PDV. Só para admin da plataforma (guard fica no handler). */
export async function buildPdvOverview(pool, args = {}) {
  await ensureGrillPdvTelemetrySchema(pool);
  const org = args.orgSlug ? String(args.orgSlug) : null;
  const version = args.version ? String(args.version) : null;
  const level = args.level ? normalizeLevel(args.level) : null;
  const limit = Math.min(Math.max(Number(args.limit) || 100, 1), 300);

  const [devices, byDay, top, recent, perOrg, totals] = await Promise.all([
    pool.query(
      `SELECT organization_slug, device_id, app_version, machine_name, os, first_seen, last_seen
         FROM grill_pdv_devices ORDER BY last_seen DESC LIMIT 500`
    ),
    pool.query(
      `SELECT to_char(d::date, 'YYYY-MM-DD') AS day,
              COALESCE(SUM((e.level = 'ERROR')::int), 0)::int AS error,
              COALESCE(SUM((e.level = 'WARN')::int), 0)::int AS warn
         FROM generate_series(CURRENT_DATE - INTERVAL '13 days', CURRENT_DATE, INTERVAL '1 day') d
         LEFT JOIN grill_pdv_errors e ON e.occurred_at::date = d::date
        GROUP BY d ORDER BY d`
    ),
    pool.query(
      `SELECT signature, MAX(source) AS source, MAX(message) AS message, MAX(level) AS level,
              COUNT(*)::int AS count, COUNT(DISTINCT organization_slug)::int AS orgs,
              MIN(occurred_at) AS first_seen, MAX(occurred_at) AS last_seen,
              (ARRAY_AGG(app_version ORDER BY occurred_at DESC))[1] AS last_version
         FROM grill_pdv_errors
        WHERE occurred_at > NOW() - INTERVAL '14 days'
        GROUP BY signature ORDER BY count DESC, last_seen DESC LIMIT 15`
    ),
    pool.query(
      `SELECT id, organization_slug, device_id, app_version, level, source, message, stack, occurred_at
         FROM grill_pdv_errors
        WHERE ($1::text IS NULL OR organization_slug = $1)
          AND ($2::text IS NULL OR app_version = $2)
          AND ($3::text IS NULL OR level = $3)
        ORDER BY occurred_at DESC LIMIT $4`,
      [org, version, level, limit]
    ),
    pool.query(
      `SELECT d.organization_slug,
              COUNT(*)::int AS devices,
              MAX(d.last_seen) AS last_seen,
              COUNT(*) FILTER (WHERE d.last_seen > NOW() - INTERVAL '${ONLINE_MINUTES} minutes')::int AS online,
              ARRAY_AGG(DISTINCT d.app_version) FILTER (WHERE d.app_version IS NOT NULL) AS versions,
              COALESCE((SELECT COUNT(*) FROM grill_pdv_errors e
                         WHERE e.organization_slug = d.organization_slug
                           AND e.level = 'ERROR' AND e.occurred_at > NOW() - INTERVAL '24 hours'), 0)::int AS errors24h
         FROM grill_pdv_devices d GROUP BY d.organization_slug`
    ),
    pool.query(
      `SELECT COUNT(*) FILTER (WHERE level = 'ERROR' AND occurred_at > NOW() - INTERVAL '24 hours')::int AS errors24h,
              COUNT(*) FILTER (WHERE level = 'WARN' AND occurred_at > NOW() - INTERVAL '24 hours')::int AS warns24h
         FROM grill_pdv_errors`
    ),
  ]);

  const onlineCutoff = Date.now() - ONLINE_MINUTES * 60_000;
  const versionCount = new Map();
  for (const d of devices.rows) {
    const v = d.app_version || 'desconhecida';
    versionCount.set(v, (versionCount.get(v) || 0) + 1);
  }
  const iso = (v) => (v ? new Date(v).toISOString() : null);

  return {
    devices: {
      total: devices.rows.length,
      online24h: devices.rows.filter((d) => new Date(d.last_seen).getTime() >= onlineCutoff).length,
      byVersion: [...versionCount].map(([v, count]) => ({ version: v, count })),
      list: devices.rows.map((d) => ({
        orgSlug: d.organization_slug,
        deviceId: d.device_id,
        appVersion: d.app_version,
        machineName: d.machine_name,
        os: d.os,
        firstSeen: iso(d.first_seen),
        lastSeen: iso(d.last_seen),
      })),
    },
    errors: {
      errors24h: totals.rows[0]?.errors24h ?? 0,
      warns24h: totals.rows[0]?.warns24h ?? 0,
      byDay: byDay.rows,
      top: top.rows.map((r) => ({
        signature: r.signature,
        source: r.source,
        message: r.message,
        level: r.level,
        count: r.count,
        orgs: r.orgs,
        firstSeen: iso(r.first_seen),
        lastSeen: iso(r.last_seen),
        lastVersion: r.last_version,
      })),
      recent: recent.rows.map((r) => ({
        id: String(r.id),
        orgSlug: r.organization_slug,
        deviceId: r.device_id,
        appVersion: r.app_version,
        level: r.level,
        source: r.source,
        message: r.message,
        stack: r.stack,
        occurredAt: iso(r.occurred_at),
      })),
    },
    perOrg: perOrg.rows.map((r) => ({
      orgSlug: r.organization_slug,
      devices: r.devices,
      online: r.online,
      versions: r.versions ?? [],
      lastSeen: iso(r.last_seen),
      errors24h: r.errors24h,
    })),
  };
}
