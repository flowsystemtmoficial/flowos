// ImobGrowth — visualizações do site do cliente, contadas por dia, imóvel e campanha.
// Só contagem agregada: nada identifica o visitante (sem IP, cookie ou id), por isso não depende de aceite.

import { cleanLeadTracking } from './core.js';

const TODAY = "(NOW() AT TIME ZONE 'America/Sao_Paulo')::date";
// A página inicial não tem imóvel; o índice único troca o NULL por este valor para somar na mesma linha.
const NO_PROPERTY = "'00000000-0000-0000-0000-000000000000'::uuid";

/** Aditivo. Espelhado em scripts/migrations/imobgrowth.sql. */
export const IMOB_VISITS_SQL = `
CREATE TABLE IF NOT EXISTS ig_site_visits (
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  day DATE NOT NULL,
  property_id UUID REFERENCES ig_properties(id) ON DELETE CASCADE,
  utm_source VARCHAR(80) NOT NULL DEFAULT '',
  utm_campaign VARCHAR(120) NOT NULL DEFAULT '',
  views INTEGER NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS ux_ig_site_visits
  ON ig_site_visits (tenant_id, day, (COALESCE(property_id, ${NO_PROPERTY})), utm_source, utm_campaign);
CREATE TABLE IF NOT EXISTS ig_site_devices (
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  day DATE NOT NULL,
  device VARCHAR(8) NOT NULL,
  views INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (tenant_id, day, device)
);
`;

const DEVICES = new Set(['mobile', 'tablet', 'desktop']);

export function createImobVisits({ db, ensureSchema }) {
  /** Soma uma visualização. Site desligado ou imóvel de outro cliente não grava nada. */
  async function publicRegisterVisit(slug, body = {}) {
    await ensureSchema();
    const track = cleanLeadTracking(body);
    // O aparelho só é somado quando a visualização vale (mesma linha do INSERT principal).
    await db.query(
      `WITH hit AS (
         INSERT INTO ig_site_visits (tenant_id, day, property_id, utm_source, utm_campaign, views)
         SELECT t.id, ${TODAY}, p.id, $3, $4, 1
           FROM ig_tenants t
           LEFT JOIN ig_properties p ON p.tenant_id = t.id AND p.slug = $2::text
          WHERE t.slug = $1 AND t.status = 'active' AND t.site_enabled = TRUE AND ($2::text = '' OR p.id IS NOT NULL)
         ON CONFLICT (tenant_id, day, (COALESCE(property_id, ${NO_PROPERTY})), utm_source, utm_campaign)
         DO UPDATE SET views = ig_site_visits.views + 1
         RETURNING tenant_id, day
       )
       INSERT INTO ig_site_devices (tenant_id, day, device, views)
       SELECT tenant_id, day, $5::text, 1 FROM hit WHERE $5::text <> ''
       ON CONFLICT (tenant_id, day, device) DO UPDATE SET views = ig_site_devices.views + 1`,
      [
        String(slug || '').trim().toLowerCase(),
        String(body.propertySlug || '').trim().toLowerCase(),
        track.utm_source || '',
        track.utm_campaign || '',
        DEVICES.has(body.device) ? body.device : '',
      ],
    );
    return { ok: true };
  }

  return { publicRegisterVisit };
}

/**
 * Visualizações, imóveis mais vistos e campanhas dos últimos [days] dias de um cliente.
 * Chamado pelo getDashboard, que já resolveu o tenant e exigiu o gestor.
 */
export async function loadVisitStats(db, tenantId, days) {
  const params = [tenantId, days];
  const visitDays = `v.day > ${TODAY} - $2::int`;
  const leads = "l.tenant_id = $1 AND l.source NOT IN ('whatsapp_click', 'importado') AND l.created_at >= NOW() - make_interval(days => $2)";
  const total = await db.query(
    `SELECT COALESCE(SUM(v.views), 0)::int AS views FROM ig_site_visits v WHERE v.tenant_id = $1 AND ${visitDays}`,
    params,
  );
  const top = await db.query(
    `SELECT p.title, SUM(v.views)::int AS views,
            (SELECT COUNT(*)::int FROM ig_leads l WHERE ${leads} AND l.property_id = p.id) AS leads
       FROM ig_site_visits v
       JOIN ig_properties p ON p.id = v.property_id AND p.tenant_id = v.tenant_id
      WHERE v.tenant_id = $1 AND ${visitDays}
      GROUP BY p.id, p.title
      ORDER BY views DESC, p.title LIMIT 10`,
    params,
  );
  const campaigns = await db.query(
    `SELECT source, campaign, SUM(views)::int AS views, SUM(leads)::int AS leads FROM (
       SELECT v.utm_source AS source, v.utm_campaign AS campaign, v.views, 0 AS leads
         FROM ig_site_visits v
        WHERE v.tenant_id = $1 AND ${visitDays} AND (v.utm_source <> '' OR v.utm_campaign <> '')
       UNION ALL
       SELECT COALESCE(l.utm_source, ''), COALESCE(l.utm_campaign, ''), 0, 1
         FROM ig_leads l
        WHERE ${leads} AND (l.utm_source IS NOT NULL OR l.utm_campaign IS NOT NULL)
     ) x
     GROUP BY source, campaign
     ORDER BY views DESC, leads DESC LIMIT 10`,
    params,
  );
  return {
    visits: Number(total.rows[0]?.views) || 0,
    topProperties: top.rows.map((r) => ({ title: r.title, views: Number(r.views) || 0, leads: Number(r.leads) || 0 })),
    campaigns: campaigns.rows.map((r) => ({
      name: [r.source, r.campaign].filter(Boolean).join(' · '),
      views: Number(r.views) || 0,
      leads: Number(r.leads) || 0,
    })),
  };
}
