// ImobGrowth — tela Estatísticas: tráfego por aparelho, conversões do site e acessos por dia.
// As visualizações vêm de visits.js; contato do site é formulário ou clique no WhatsApp.

import { requireManager } from './team.js';

const TODAY = "(NOW() AT TIME ZONE 'America/Sao_Paulo')::date";
const PERIODS = new Set([30, 90, 365]);

/** Taxa em %, só quando houve acesso medido. */
const rate = (contacts, views) => (views > 0 ? (contacts / views) * 100 : null);

export function createImobStats({ db, getImobTenant }) {
  async function getSiteStats(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const days = PERIODS.has(Number(args.days)) ? Number(args.days) : 30;
    const params = [ctx.tenant.id, days];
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

    const c = contacts.rows[0] ?? {};
    const v = views.rows[0] ?? {};
    const total = c.current ?? 0;
    const form = c.form ?? 0;
    return {
      daily: daily.rows,
      devices: Object.fromEntries(devices.rows.map((r) => [r.device, r.views])),
      conversions: { total, form, whatsapp: total - form, previous: c.previous ?? 0 },
      rate: { current: rate(c.measured ?? 0, v.current), previous: rate(c.measured_previous ?? 0, v.previous) },
    };
  }

  return { queries: { 'imob:getSiteStats': getSiteStats } };
}
