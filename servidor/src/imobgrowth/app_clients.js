// Aparelhos que usam o app ImobGrowth (APK, PWA e web): base de "Adoção" no painel.

/** Aditivo. Espelhado em scripts/migrations/imobgrowth.sql. Sem e-mail: só aparelho e versão. */
export const IMOB_APP_CLIENTS_SQL = `
CREATE TABLE IF NOT EXISTS ig_app_clients (
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  device_id VARCHAR(64) NOT NULL,
  channel VARCHAR(20) NOT NULL DEFAULT 'web',
  app_version VARCHAR(30),
  version_code INTEGER,
  os VARCHAR(40),
  user_id VARCHAR(64),
  first_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (tenant_id, device_id)
);
`;

const CHANNELS = new Set(['apk', 'pwa_ios', 'pwa_android', 'web']);
const clip = (value, max) => String(value ?? '').trim().slice(0, max) || null;

export function createImobAppClients({ db, getImobTenant, requireAdmin, toClient }) {
  /** Cliente e usuário vêm do login: os argumentos não escolhem de quem é o aparelho. */
  async function appHeartbeat(req, args = {}) {
    const { user, tenant } = await getImobTenant(req);
    const deviceId = clip(args.deviceId, 64);
    if (!deviceId) return false;
    const code = Number.parseInt(args.versionCode, 10);
    await db.query(
      `INSERT INTO ig_app_clients (tenant_id, device_id, channel, app_version, version_code, os, user_id)
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       ON CONFLICT (tenant_id, device_id) DO UPDATE SET
         channel = EXCLUDED.channel,
         app_version = COALESCE(EXCLUDED.app_version, ig_app_clients.app_version),
         version_code = COALESCE(EXCLUDED.version_code, ig_app_clients.version_code),
         os = COALESCE(EXCLUDED.os, ig_app_clients.os),
         user_id = EXCLUDED.user_id,
         last_seen_at = NOW()`,
      [
        tenant.id,
        deviceId,
        CHANNELS.has(args.channel) ? args.channel : 'web',
        clip(args.appVersion, 30),
        Number.isInteger(code) && code > 0 && code < 2_000_000_000 ? code : null,
        clip(args.os, 40),
        clip(user.id, 64),
      ],
    );
    return true;
  }

  async function adminListAppClients(req) {
    await requireAdmin(req);
    const res = await db.query(
      `SELECT c.device_id, c.channel, c.app_version, c.version_code, c.os, c.first_seen_at, c.last_seen_at,
              t.slug AS tenant_slug, t.name AS tenant_name
         FROM ig_app_clients c JOIN ig_tenants t ON t.id = c.tenant_id
        ORDER BY c.last_seen_at DESC
        LIMIT 500`,
    );
    return res.rows.map(toClient);
  }

  return {
    queries: { 'imob:adminListAppClients': adminListAppClients },
    mutations: { 'imob:appHeartbeat': appHeartbeat },
  };
}
