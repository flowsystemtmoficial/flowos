// ImobGrowth — tela Estatísticas: tráfego, conversões, buscas e inventário do site do cliente.
// Os dados vêm de visits.js; contato do site é formulário ou clique no WhatsApp.

import { requireManager } from './team.js';

const TODAY = "(NOW() AT TIME ZONE 'America/Sao_Paulo')::date";
const PERIODS = new Set([30, 90, 365]);

/** Taxa em %, só quando houve acesso medido. */
export const rate = (contacts, views) => (views > 0 ? (contacts / views) * 100 : null);

const periodDays = (value) => (PERIODS.has(Number(value)) ? Number(value) : 30);
/** Sessões e buscas mais velhas que isto são apagadas. */
const RETENTION_DAYS = 400;

/** Contagem por sessão (e não por busca), para quem digita ou ajusta o filtro não pesar mais. */
const searchRank = (column, filled) => `
  SELECT ${column}::text AS name, COUNT(DISTINCT session_id)::int AS count FROM s
   WHERE ${filled} GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 8`;

export function createImobStats({ db, getImobTenant }) {
  async function getSiteStats(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const days = periodDays(args.days);
    const params = [ctx.tenant.id, days];
    await db.query(`DELETE FROM ig_site_sessions WHERE tenant_id = $1 AND day < ${TODAY} - ${RETENTION_DAYS}`, [ctx.tenant.id]);
    // $2 dias atuais e, antes deles, o período de comparação do mesmo tamanho.
    const current = (column) => `${column} > ${TODAY} - $2::int`;
    const previous = (column) => `${column} <= ${TODAY} - $2::int AND ${column} > ${TODAY} - $2::int * 2`;

    const daily = await db.query(
      `SELECT to_char(g.day, 'YYYY-MM-DD') AS day, COALESCE(SUM(v.views), 0)::int AS views
         FROM generate_series(${TODAY} - ($2::int - 1), ${TODAY}, INTERVAL '1 day') AS g(day)
         LEFT JOIN ig_site_visits v ON v.tenant_id = $1 AND v.day = g.day::date
        GROUP BY g.day ORDER BY g.day`,
      params,
    );
    const devices = await db.query(
      `SELECT device, SUM(views)::int AS views FROM ig_site_devices
        WHERE tenant_id = $1 AND ${current('day')} GROUP BY device`,
      params,
    );
    const views = await db.query(
      `SELECT COALESCE(SUM(views) FILTER (WHERE ${current('day')}), 0)::int AS current,
              COALESCE(SUM(views) FILTER (WHERE ${previous('day')}), 0)::int AS previous
         FROM ig_site_visits WHERE tenant_id = $1`,
      params,
    );
    // "measured" ignora contatos anteriores ao primeiro acesso contado, para a taxa não passar do real.
    const contacts = await db.query(
      `WITH c AS (
         SELECT source, (created_at AT TIME ZONE 'America/Sao_Paulo')::date AS day FROM ig_leads
          WHERE tenant_id = $1 AND source IN ('form', 'whatsapp_click')
       ), first AS (SELECT MIN(day) AS day FROM ig_site_visits WHERE tenant_id = $1)
       SELECT COUNT(*) FILTER (WHERE ${current('c.day')})::int AS current,
              COUNT(*) FILTER (WHERE ${current('c.day')} AND c.source = 'form')::int AS form,
              COUNT(*) FILTER (WHERE ${previous('c.day')})::int AS previous,
              COUNT(*) FILTER (WHERE ${current('c.day')} AND c.day >= first.day)::int AS measured,
              COUNT(*) FILTER (WHERE ${previous('c.day')} AND c.day >= first.day)::int AS measured_previous
         FROM c CROSS JOIN first`,
      params,
    );

    const behavior = await loadBehavior(ctx.tenant.id, days);

    const c = contacts.rows[0] ?? {};
    const v = views.rows[0] ?? {};
    const total = c.current ?? 0;
    const form = c.form ?? 0;
    return {
      daily: daily.rows,
      devices: Object.fromEntries(devices.rows.map((r) => [r.device, r.views])),
      conversions: { total, form, whatsapp: total - form, previous: c.previous ?? 0 },
      rate: { current: rate(c.measured ?? 0, v.current), previous: rate(c.measured_previous ?? 0, v.previous) },
      ...behavior,
    };
  }

  /** Visitantes, canais, cidades, funil do formulário e buscas (tabelas de sessão). */
  async function loadBehavior(tenantId, days) {
    const params = [tenantId, days];
    const current = `day > ${TODAY} - $2::int`;
    const previous = `day <= ${TODAY} - $2::int AND day > ${TODAY} - $2::int * 2`;
    const where = `tenant_id = $1 AND ${current}`;

    // O sal do hash troca todo dia: "visitantes" é a soma dos visitantes únicos de cada dia.
    const traffic = await db.query(
      `SELECT COUNT(DISTINCT (day, visitor)) FILTER (WHERE ${current})::int AS visitors,
              COUNT(DISTINCT (day, visitor)) FILTER (WHERE ${previous})::int AS visitors_previous,
              COUNT(*) FILTER (WHERE ${current})::int AS sessions,
              COUNT(*) FILTER (WHERE ${previous})::int AS sessions_previous,
              COALESCE(SUM(pages) FILTER (WHERE ${current}), 0)::int AS pages,
              COALESCE(AVG(duration_s) FILTER (WHERE ${current} AND duration_s > 0), 0)::int AS seconds,
              to_char(MIN(day), 'YYYY-MM-DD') AS since
         FROM ig_site_sessions WHERE tenant_id = $1`,
      params,
    );
    const channels = await db.query(
      `SELECT channel AS name, COUNT(*)::int AS sessions,
              COUNT(*) FILTER (WHERE form_sent OR whatsapp)::int AS conversions
         FROM ig_site_sessions WHERE ${where} GROUP BY channel ORDER BY sessions DESC`,
      params,
    );
    const cities = await db.query(
      `SELECT concat_ws(' · ', city, NULLIF(region, '')) AS name, COUNT(*)::int AS count
         FROM ig_site_sessions WHERE ${where} AND city <> '' GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 10`,
      params,
    );
    const funnel = await db.query(
      `SELECT COUNT(*) FILTER (WHERE form_viewed OR form_started OR form_sent)::int AS viewed,
              COUNT(*) FILTER (WHERE form_started OR form_sent)::int AS started,
              COUNT(*) FILTER (WHERE form_sent)::int AS sent
         FROM ig_site_sessions WHERE ${where}`,
      params,
    );
    const ranked = async (column, filled) =>
      (await db.query(`WITH s AS (SELECT * FROM ig_site_searches WHERE ${where}) ${searchRank(column, filled)}`, params)).rows;
    const total = await db.query(
      `SELECT COUNT(DISTINCT session_id)::int AS n FROM ig_site_searches WHERE ${where}`,
      params,
    );
    const amenities = await db.query(
      `SELECT a AS name, COUNT(DISTINCT session_id)::int AS count
         FROM ig_site_searches, unnest(amenities) AS a WHERE ${where} GROUP BY a ORDER BY 2 DESC, 1 LIMIT 15`,
      params,
    );
    const empty = await db.query(
      `SELECT purpose, property_type AS "propertyType", bedrooms, bathrooms, parking, query, amenities,
              COUNT(DISTINCT session_id)::int AS count
         FROM ig_site_searches WHERE ${where} AND results = 0
        GROUP BY purpose, property_type, bedrooms, bathrooms, parking, query, amenities
        ORDER BY count DESC LIMIT 15`,
      params,
    );

    const t = traffic.rows[0] ?? {};
    return {
      since: t.since ?? null,
      traffic: {
        visitors: t.visitors ?? 0,
        visitorsPrevious: t.visitors_previous ?? 0,
        sessions: t.sessions ?? 0,
        sessionsPrevious: t.sessions_previous ?? 0,
        pages: t.pages ?? 0,
        seconds: t.seconds ?? 0,
      },
      channels: channels.rows,
      cities: cities.rows,
      funnel: funnel.rows[0] ?? { viewed: 0, started: 0, sent: 0 },
      searches: {
        total: total.rows[0]?.n ?? 0,
        purpose: await ranked('purpose', "purpose <> ''"),
        type: await ranked('property_type', "property_type <> ''"),
        bedrooms: await ranked('bedrooms', 'bedrooms > 0'),
        parking: await ranked('parking', 'parking > 0'),
        places: await ranked('query', "query <> ''"),
        amenities: amenities.rows,
        empty: empty.rows,
      },
    };
  }

  /** Todos os imóveis do site com acessos, visitantes, contatos e taxa do período. */
  async function getSiteInventory(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const days = periodDays(args.days);
    // Contatos anteriores ao primeiro acesso contado ficam de fora, para a taxa não passar do real.
    const res = await db.query(
      `WITH first AS (SELECT MIN(day) AS day FROM ig_site_visits WHERE tenant_id = $1),
       v AS (
         SELECT property_id, SUM(views)::int AS views FROM ig_site_visits
          WHERE tenant_id = $1 AND day > ${TODAY} - $2::int GROUP BY property_id
       ), u AS (
         SELECT sp.property_id, COUNT(DISTINCT (s.day, s.visitor))::int AS visitors
           FROM ig_site_session_properties sp
           JOIN ig_site_sessions s ON s.tenant_id = sp.tenant_id AND s.id = sp.session_id
          WHERE sp.tenant_id = $1 AND s.day > ${TODAY} - $2::int GROUP BY sp.property_id
       ), c AS (
         SELECT l.property_id,
                COUNT(*) FILTER (WHERE l.source = 'form')::int AS form,
                COUNT(*) FILTER (WHERE l.source = 'whatsapp_click')::int AS whatsapp
           FROM ig_leads l, first
          WHERE l.tenant_id = $1 AND l.source IN ('form', 'whatsapp_click')
            AND (l.created_at AT TIME ZONE 'America/Sao_Paulo')::date > ${TODAY} - $2::int
            AND (l.created_at AT TIME ZONE 'America/Sao_Paulo')::date >= first.day
          GROUP BY l.property_id
       )
       SELECT p.id, p.slug, p.title, p.neighborhood, p.price,
              COALESCE(v.views, 0) AS views, COALESCE(u.visitors, 0) AS visitors,
              COALESCE(c.form, 0) AS form, COALESCE(c.whatsapp, 0) AS whatsapp
         FROM ig_properties p
         LEFT JOIN v ON v.property_id = p.id
         LEFT JOIN u ON u.property_id = p.id
         LEFT JOIN c ON c.property_id = p.id
        WHERE p.tenant_id = $1 AND p.status <> 'hidden' AND p.pending_approval = FALSE
        ORDER BY views DESC, p.title`,
      [ctx.tenant.id, days],
    );
    return {
      items: res.rows.map((r) => ({ ...r, price: Number(r.price) || 0, rate: rate(r.form + r.whatsapp, r.views) })),
    };
  }

  return { queries: { 'imob:getSiteStats': getSiteStats, 'imob:getSiteInventory': getSiteInventory } };
}
