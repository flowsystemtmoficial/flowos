// Aparelhos do app GrillFlow (telas App e Web do painel). Mesmo formato de ../imobgrowth/app_clients.js.
const CHANNELS = new Set(['apk', 'web', 'pwa_android', 'pwa_ios']);
const clip = (value, max) => String(value ?? '').trim().slice(0, max) || null;

export function createGrillAppClients({ grillPool, getUser, requireAdmin, ready }) {
  /** O restaurante vem do login: os argumentos não escolhem de quem é o aparelho. */
  async function appHeartbeat(req, args = {}) {
    const user = await getUser(req);
    const deviceId = clip(args.deviceId, 64);
    if (!user?.orgSlug || !deviceId) return false;
    await ready();
    const code = Number.parseInt(args.versionCode, 10);
    await grillPool.query(
      `INSERT INTO grill_app_clients (organization_slug, device_id, channel, app_version, version_code, os)
       VALUES ($1, $2, $3, $4, $5, $6)
       ON CONFLICT (organization_slug, device_id) DO UPDATE SET
         channel = EXCLUDED.channel,
         app_version = COALESCE(EXCLUDED.app_version, grill_app_clients.app_version),
         version_code = COALESCE(EXCLUDED.version_code, grill_app_clients.version_code),
         os = COALESCE(EXCLUDED.os, grill_app_clients.os),
         last_seen_at = NOW()`,
      [
        user.orgSlug,
        deviceId,
        CHANNELS.has(args.channel) ? args.channel : 'web',
        clip(args.appVersion, 30),
        Number.isInteger(code) && code > 0 && code < 2_000_000_000 ? code : null,
        clip(args.os, 40),
      ],
    );
    return true;
  }

  async function adminListAppClients(req) {
    await requireAdmin(req);
    await ready();
    const res = await grillPool.query(
      `SELECT c.device_id, c.channel, c.app_version, c.last_seen_at, c.organization_slug, o.name
         FROM grill_app_clients c LEFT JOIN organizations o ON o.slug = c.organization_slug
        ORDER BY c.last_seen_at DESC
        LIMIT 500`,
    );
    return res.rows.map((r) => ({
      deviceId: r.device_id,
      channel: r.channel,
      appVersion: r.app_version,
      lastSeenAt: r.last_seen_at,
      tenantSlug: r.organization_slug,
      tenantName: r.name || r.organization_slug,
    }));
  }

  return {
    queries: { 'grill:adminListAppClients': adminListAppClients },
    mutations: { 'grill:appHeartbeat': appHeartbeat },
  };
}
