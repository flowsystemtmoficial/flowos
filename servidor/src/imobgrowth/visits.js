// ImobGrowth — coleta do Analytics do site do cliente: visualizações, sessões, buscas e funil do formulário.
// Sem cookie e sem guardar IP: o visitante vira um hash com sal que troca todo dia, por isso não depende de aceite.

import crypto from 'node:crypto';
import { cleanAmenities, cleanLeadTracking } from './core.js';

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
CREATE TABLE IF NOT EXISTS ig_site_salt (
  day DATE PRIMARY KEY,
  salt VARCHAR(64) NOT NULL
);
CREATE TABLE IF NOT EXISTS ig_site_sessions (
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  id VARCHAR(36) NOT NULL,
  day DATE NOT NULL,
  visitor VARCHAR(32) NOT NULL,
  device VARCHAR(8) NOT NULL DEFAULT '',
  city VARCHAR(80) NOT NULL DEFAULT '',
  region VARCHAR(8) NOT NULL DEFAULT '',
  channel VARCHAR(10) NOT NULL DEFAULT 'direto',
  utm_source VARCHAR(80) NOT NULL DEFAULT '',
  utm_campaign VARCHAR(120) NOT NULL DEFAULT '',
  started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  duration_s INTEGER NOT NULL DEFAULT 0,
  pages INTEGER NOT NULL DEFAULT 1,
  form_viewed BOOLEAN NOT NULL DEFAULT FALSE,
  form_started BOOLEAN NOT NULL DEFAULT FALSE,
  form_sent BOOLEAN NOT NULL DEFAULT FALSE,
  whatsapp BOOLEAN NOT NULL DEFAULT FALSE,
  PRIMARY KEY (tenant_id, id)
);
CREATE INDEX IF NOT EXISTS idx_ig_site_sessions_day ON ig_site_sessions(tenant_id, day);
CREATE TABLE IF NOT EXISTS ig_site_session_properties (
  tenant_id UUID NOT NULL,
  session_id VARCHAR(36) NOT NULL,
  property_id UUID NOT NULL REFERENCES ig_properties(id) ON DELETE CASCADE,
  PRIMARY KEY (tenant_id, session_id, property_id),
  FOREIGN KEY (tenant_id, session_id) REFERENCES ig_site_sessions(tenant_id, id) ON DELETE CASCADE
);
CREATE TABLE IF NOT EXISTS ig_site_searches (
  tenant_id UUID NOT NULL,
  session_id VARCHAR(36) NOT NULL,
  signature VARCHAR(400) NOT NULL,
  day DATE NOT NULL,
  purpose VARCHAR(10) NOT NULL DEFAULT '',
  property_type VARCHAR(20) NOT NULL DEFAULT '',
  bedrooms SMALLINT NOT NULL DEFAULT 0,
  bathrooms SMALLINT NOT NULL DEFAULT 0,
  parking SMALLINT NOT NULL DEFAULT 0,
  query VARCHAR(60) NOT NULL DEFAULT '',
  amenities TEXT[] NOT NULL DEFAULT '{}',
  results INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (tenant_id, session_id, signature),
  FOREIGN KEY (tenant_id, session_id) REFERENCES ig_site_sessions(tenant_id, id) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS idx_ig_site_searches_day ON ig_site_searches(tenant_id, day);
`;

const DEVICES = new Set(['mobile', 'tablet', 'desktop']);
const PURPOSES = new Set(['sale', 'rent', 'season']);
const BOTS = /bot|crawl|spider|slurp|facebookexternalhit|headless|lighthouse/i;

const text = (value, max) => String(value ?? '').trim().slice(0, max);
const small = (value) => Math.min(Math.max(Math.round(Number(value) || 0), 0), 10);
const siteSlug = (value) => String(value || '').trim().toLowerCase();

/** Id de sessão sorteado pelo navegador; qualquer outra coisa é ignorada. */
export const cleanSessionId = (value) => (/^[a-zA-Z0-9-]{8,36}$/.test(String(value || '')) ? String(value) : '');

/** Canal de origem pela campanha (utm_source) ou, sem ela, pelo site que trouxe a visita. */
export function siteChannel(utmSource, referrer) {
  let host = '';
  try {
    host = new URL(referrer).hostname;
  } catch {
    // sem referrer: acesso direto
  }
  const from = String(utmSource || host).toLowerCase();
  if (!from) return 'direto';
  if (/whats|wa\.me/.test(from)) return 'whatsapp';
  if (/instagram|facebook|tiktok|youtube|linkedin|twitter|^(fb|ig|meta|x\.com|t\.co)$/.test(from)) return 'social';
  if (/zapimoveis|^zap$|vivareal|olx|imovelweb|chavesnamao/.test(from)) return 'portais';
  if (/google|bing|yahoo|duckduckgo|ecosia/.test(from)) return 'busca';
  return 'outros';
}

/** Texto digitado na busca. Descarta o que parece contato ou documento. */
export function cleanSearchText(value) {
  const query = text(value, 60).toLowerCase().replace(/\s+/g, ' ');
  return /@|\d[\d .()-]{6,}\d/.test(query) ? '' : query;
}

export function createImobVisits({ db, ensureSchema }) {
  let salt = null;

  /** Sal do dia. O anterior é apagado: depois disso ninguém liga o hash a um IP. */
  async function dailySalt() {
    const day = new Date().toLocaleDateString('en-CA', { timeZone: 'America/Sao_Paulo' });
    if (salt?.day === day) return salt.value;
    await db.query(
      'INSERT INTO ig_site_salt (day, salt) VALUES ($1, $2) ON CONFLICT (day) DO NOTHING',
      [day, crypto.randomBytes(32).toString('hex')],
    );
    const res = await db.query('SELECT salt FROM ig_site_salt WHERE day = $1', [day]);
    await db.query('DELETE FROM ig_site_salt WHERE day < $1', [day]);
    salt = { day, value: res.rows[0]?.salt || '' };
    return salt.value;
  }

  async function activeTenantId(slug) {
    const res = await db.query(
      "SELECT id FROM ig_tenants WHERE slug = $1 AND status = 'active' AND site_enabled = TRUE LIMIT 1",
      [siteSlug(slug)],
    );
    return res.rows[0]?.id ?? null;
  }

  /** Abre a sessão no primeiro acesso e soma uma página (e o imóvel visto) nos seguintes. */
  async function registerSession(slug, body, { ip, userAgent }) {
    const sessionId = cleanSessionId(body.sessionId);
    if (!sessionId) return;
    const tenantId = await activeTenantId(slug);
    if (!tenantId) return;
    const track = cleanLeadTracking(body);
    const visitor = crypto
      .createHash('sha256')
      .update(`${await dailySalt()}|${tenantId}|${ip || ''}|${userAgent || ''}`)
      .digest('hex')
      .slice(0, 32);
    await db.query(
      `INSERT INTO ig_site_sessions (tenant_id, id, day, visitor, device, city, region, channel, utm_source, utm_campaign)
       VALUES ($1, $2, ${TODAY}, $3, $4, $5, $6, $7, $8, $9)
       ON CONFLICT (tenant_id, id) DO UPDATE SET pages = ig_site_sessions.pages + 1`,
      [
        tenantId,
        sessionId,
        visitor,
        DEVICES.has(body.device) ? body.device : '',
        text(body.city, 80),
        text(body.region, 8),
        siteChannel(track.utm_source, body.referrer),
        track.utm_source || '',
        track.utm_campaign || '',
      ],
    );
    const propertySlug = siteSlug(body.propertySlug);
    if (!propertySlug) return;
    await db.query(
      `INSERT INTO ig_site_session_properties (tenant_id, session_id, property_id)
       SELECT $1::uuid, $2::varchar, id FROM ig_properties WHERE tenant_id = $1::uuid AND slug = $3
       ON CONFLICT DO NOTHING`,
      [tenantId, sessionId, propertySlug],
    );
  }

  /** Soma uma visualização. Site desligado, robô ou imóvel de outro cliente não grava nada. */
  async function publicRegisterVisit(slug, body = {}, meta = {}) {
    await ensureSchema();
    if (BOTS.test(meta.userAgent || '')) return { ok: true };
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
        siteSlug(slug),
        siteSlug(body.propertySlug),
        track.utm_source || '',
        track.utm_campaign || '',
        DEVICES.has(body.device) ? body.device : '',
      ],
    );
    await registerSession(slug, body, meta);
    return { ok: true };
  }

  /** Eventos de uma sessão já aberta: permanência, busca e passos do formulário. */
  async function publicRegisterEvent(slug, body = {}) {
    await ensureSchema();
    const sessionId = cleanSessionId(body.sessionId);
    const tenantId = sessionId ? await activeTenantId(slug) : null;
    if (!tenantId) return { ok: true };
    const where = 'WHERE tenant_id = $1 AND id = $2';

    if (body.type === 'ping') {
      const seconds = Math.min(Math.max(Math.round(Number(body.seconds) || 0), 0), 3600);
      await db.query(`UPDATE ig_site_sessions SET duration_s = GREATEST(duration_s, $3::int) ${where}`, [tenantId, sessionId, seconds]);
    } else if (body.type === 'form_view') {
      await db.query(`UPDATE ig_site_sessions SET form_viewed = TRUE ${where}`, [tenantId, sessionId]);
    } else if (body.type === 'form_start') {
      await db.query(`UPDATE ig_site_sessions SET form_started = TRUE ${where}`, [tenantId, sessionId]);
    } else if (body.type === 'search') {
      const search = [
        PURPOSES.has(body.purpose) ? body.purpose : '',
        /^[a-z_]{1,20}$/.test(body.propertyType || '') ? body.propertyType : '',
        small(body.bedrooms),
        small(body.bathrooms),
        small(body.parking),
        cleanSearchText(body.query),
        (cleanAmenities(body.amenities) || []).sort(),
      ];
      if (!search.some((v) => (Array.isArray(v) ? v.length : v))) return { ok: true };
      const results = Math.min(Math.max(Math.round(Number(body.results) || 0), 0), 100000);
      await db.query(
        `INSERT INTO ig_site_searches (tenant_id, session_id, signature, day, purpose, property_type, bedrooms, bathrooms, parking, query, amenities, results)
         SELECT tenant_id, id, $3::varchar, ${TODAY}, $4::varchar, $5::varchar, $6::smallint, $7::smallint, $8::smallint, $9::varchar, $10::text[], $11::int FROM ig_site_sessions ${where}
         ON CONFLICT (tenant_id, session_id, signature) DO UPDATE SET results = EXCLUDED.results`,
        [tenantId, sessionId, JSON.stringify(search).slice(0, 400), ...search, results],
      );
    }
    return { ok: true };
  }

  /** Marca a conversão na sessão. Chamado ao gravar o lead; nunca derruba o contato. */
  async function markSession(tenantId, sessionId, source) {
    const id = cleanSessionId(sessionId);
    const column = source === 'form' ? 'form_sent' : source === 'whatsapp_click' ? 'whatsapp' : null;
    if (!id || !column) return;
    try {
      await db.query(`UPDATE ig_site_sessions SET ${column} = TRUE WHERE tenant_id = $1 AND id = $2`, [tenantId, id]);
    } catch (err) {
      console.error('[ImobGrowth] conversão na sessão:', err.message);
    }
  }

  return { publicRegisterVisit, publicRegisterEvent, markSession };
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
