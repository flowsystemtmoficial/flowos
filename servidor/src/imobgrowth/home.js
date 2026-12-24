// Tela Início do app do corretor (números prontos) e aprovação de imóveis.

import { imobError } from './core.js';
import { brokerScope, requireManager } from './team.js';
import { activeStages, openKeys } from './stages.js';

/** Aditivo. Espelhado em scripts/migrations/imobgrowth.sql. */
export const IMOB_HOME_SQL = `
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS require_approval BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE ig_properties ADD COLUMN IF NOT EXISTS pending_approval BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE ig_properties ADD COLUMN IF NOT EXISTS season_unit VARCHAR(6);
ALTER TABLE ig_proposals ADD COLUMN IF NOT EXISTS valid_until DATE;
`;

const DAY = 24 * 60 * 60 * 1000;
const PURPOSE_KEYS = ['sale', 'rent', 'season'];
const age = (value, now) => Math.floor((now - new Date(value).getTime()) / DAY);

/**
 * Oportunidades por finalidade. O funil é cumulativo (quem chegou à proposta também passou pela visita) e
 * ignora os perdidos; atualização e atividade contam só os atendimentos em andamento.
 */
export function buildOpportunities(leads, stages, open, now = Date.now()) {
  const steps = stages.filter((s) => s.kind !== 'lost');
  const order = steps.map((s) => s.key);
  const lost = new Set(stages.filter((s) => s.kind === 'lost').map((s) => s.key));
  const openSet = new Set(open);
  const blank = () => ({
    funnel: steps.map((s) => ({ stage: s.key, name: s.name, color: s.color, count: 0 })),
    fresh: 0, expiring: 0, expired: 0, created: 0, transferred: 0, idle: 0,
  });
  const out = Object.fromEntries(PURPOSE_KEYS.map((k) => [k, blank()]));
  for (const l of leads) {
    if (lost.has(l.status)) continue;
    const bucket = out[l.purpose] ?? out.sale;
    const reached = Math.max(0, ...[l.status, ...(l.history ?? [])].map((s) => order.indexOf(s)));
    for (let i = 0; i <= reached; i++) bucket.funnel[i].count++;
    if (age(l.created_at, now) <= 30) bucket.created++;
    if (l.transferred) bucket.transferred++;
    if (!openSet.has(l.status)) continue;
    const quiet = age(l.moved_at, now);
    if (quiet <= 7) bucket.fresh++;
    else if (quiet <= 15) bucket.expiring++;
    else bucket.expired++;
    if (!l.has_task) bucket.idle++;
  }
  return out;
}

/** Imóveis disponíveis ou pendentes, pelo tempo desde a última edição. */
export function buildPropertyHealth(properties, now = Date.now()) {
  const out = { total: properties.length, pending: 0, fresh: 0, expiring: 0, outdated: 0 };
  for (const p of properties) {
    if (p.pending_approval) out.pending++;
    else if (age(p.updated_at, now) <= 60) out.fresh++;
    else if (age(p.updated_at, now) <= 90) out.expiring++;
    else out.outdated++;
  }
  return out;
}

/** Leads com o que o funil precisa. `mine` = id do corretor: ele só vê os próprios. */
export async function loadFunnelLeads(db, tenantId, mine = null) {
  const res = await db.query(
    `SELECT COALESCE(l.purpose, p.purpose, 'sale') AS purpose, l.status, l.created_at,
            GREATEST(l.updated_at, (SELECT MAX(e.created_at) FROM ig_lead_events e
                                     WHERE e.tenant_id = l.tenant_id AND e.lead_id = l.id)) AS moved_at,
            EXISTS (SELECT 1 FROM ig_tasks k WHERE k.tenant_id = l.tenant_id AND k.lead_id = l.id AND k.done_at IS NULL) AS has_task,
            EXISTS (SELECT 1 FROM ig_lead_events e WHERE e.tenant_id = l.tenant_id AND e.lead_id = l.id
                      AND e.kind = 'transfer' AND e.created_at >= NOW() - INTERVAL '30 days') AS transferred,
            ARRAY(SELECT e.detail FROM ig_lead_events e
                   WHERE e.tenant_id = l.tenant_id AND e.lead_id = l.id AND e.kind = 'status') AS history
       FROM ig_leads l LEFT JOIN ig_properties p ON p.id = l.property_id AND p.tenant_id = l.tenant_id
      WHERE l.tenant_id = $1 AND l.source <> 'whatsapp_click'${mine ? ' AND l.assigned_to = $2' : ''}`,
    mine ? [tenantId, mine] : [tenantId],
    );
  return res.rows;
}

export function createImobHome({ db, getImobTenant }) {
  async function getHome(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const { tenant } = ctx;
    const mine = brokerScope(ctx);
    const params = mine ? [tenant.id, mine] : [tenant.id];
    const scope = mine ? ' AND l.assigned_to = $2' : '';
    const leads = await loadFunnelLeads(db, tenant.id, mine);
    const properties = await db.query(
      `SELECT pending_approval, updated_at FROM ig_properties
        WHERE tenant_id = $1 AND (status = 'available' OR pending_approval = TRUE)`,
      [tenant.id],
    );
    const today = `(NOW() AT TIME ZONE 'America/Sao_Paulo')::date`;
    const proposals = await db.query(
      `SELECT COUNT(*) FILTER (WHERE o.valid_until IS NULL OR o.valid_until > ${today})::int AS waiting,
              COUNT(*) FILTER (WHERE o.valid_until = ${today})::int AS today,
              COUNT(*) FILTER (WHERE o.valid_until < ${today})::int AS expired
         FROM ig_proposals o JOIN ig_leads l ON l.id = o.lead_id AND l.tenant_id = o.tenant_id
        WHERE o.tenant_id = $1 AND o.status = 'pending'${scope}`,
      params,
    );
    const row = proposals.rows[0] ?? {};
    return {
      opportunities: buildOpportunities(leads, activeStages(tenant), openKeys(tenant)),
      properties: buildPropertyHealth(properties.rows),
      proposals: { waiting: row.waiting ?? 0, today: row.today ?? 0, expired: row.expired ?? 0 },
    };
  }

  /** Aprovar publica; recusar deixa o imóvel oculto. */
  async function approveProperty(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const res = await db.query(
      `UPDATE ig_properties SET pending_approval = FALSE, status = CASE WHEN $3 THEN status ELSE 'hidden' END, updated_at = NOW()
        WHERE id = $1 AND tenant_id = $2 AND pending_approval = TRUE RETURNING id`,
      [args.id, ctx.tenant.id, args.approve === true],
    );
    if (!res.rows[0]) throw imobError('Imóvel não está aguardando aprovação.', 404);
    return true;
  }

  async function setRequireApproval(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    await db.query('UPDATE ig_tenants SET require_approval = $2, updated_at = NOW() WHERE id = $1', [ctx.tenant.id, args.required === true]);
    return true;
  }

  return {
    queries: { 'imob:getHome': getHome },
    mutations: { 'imob:approveProperty': approveProperty, 'imob:setRequireApproval': setRequireApproval },
  };
}
