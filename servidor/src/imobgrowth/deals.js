// ImobGrowth — propostas, proprietário/captador do imóvel, comissões e indicadores.

import { DEFAULT_STAGES, activeStages, wonKeys } from './stages.js';
import { imobError } from './core.js';
import { logLeadEvent, markResponded } from './crm.js';
import { brokerScope, requireManager } from './team.js';
import { loadVisitStats } from './visits.js';
import { rate } from './stats.js';

/**
 * Aditivo. Espelhado em scripts/migrations/imobgrowth.sql.
 * O proprietário fica fora de ig_properties porque o site público devolve todas as colunas do imóvel.
 */
export const IMOB_DEALS_SQL = `
CREATE TABLE IF NOT EXISTS ig_property_owners (
  property_id UUID PRIMARY KEY REFERENCES ig_properties(id) ON DELETE CASCADE,
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  owner_name VARCHAR(160),
  owner_phone VARCHAR(40),
  owner_email VARCHAR(255),
  captor_id VARCHAR(64),
  commission_percent NUMERIC(5,2),
  notes TEXT,
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS ig_proposals (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  lead_id UUID NOT NULL REFERENCES ig_leads(id) ON DELETE CASCADE,
  property_id UUID REFERENCES ig_properties(id) ON DELETE SET NULL,
  kind VARCHAR(10) NOT NULL DEFAULT 'offer',
  amount NUMERIC(14,2) NOT NULL,
  conditions TEXT,
  status VARCHAR(10) NOT NULL DEFAULT 'pending',
  commission_percent NUMERIC(5,2) NOT NULL DEFAULT 0,
  broker_percent NUMERIC(5,2) NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  decided_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_ig_proposals_lead ON ig_proposals(tenant_id, lead_id, created_at DESC);
CREATE TABLE IF NOT EXISTS ig_goals (
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  month DATE NOT NULL,
  captures INTEGER NOT NULL DEFAULT 0,
  sales INTEGER NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (tenant_id, month)
);
ALTER TABLE ig_properties ADD COLUMN IF NOT EXISTS imported BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE ig_goals ADD COLUMN IF NOT EXISTS clients INTEGER NOT NULL DEFAULT 0;
ALTER TABLE ig_goals ADD COLUMN IF NOT EXISTS visits INTEGER NOT NULL DEFAULT 0;
ALTER TABLE ig_goals ADD COLUMN IF NOT EXISTS proposals INTEGER NOT NULL DEFAULT 0;
`;

/** Primeiro instante do mês corrente no horário de Brasília. */
const GOAL_KEYS = ['captures', 'clients', 'visits', 'proposals', 'sales'];
const MONTH_START = `date_trunc('month', NOW() AT TIME ZONE 'America/Sao_Paulo')`;

function goalCount(value, label) {
  const n = Number(value ?? 0);
  if (!Number.isInteger(n) || n < 0 || n > 9999) throw imobError(`${label} deve ser um número inteiro de 0 a 9999.`);
  return n;
}

const KINDS = new Set(['offer', 'counter']);
const DECISIONS = new Set(['accepted', 'rejected']);
const PERIODS = new Set([30, 90, 365]);

const text = (value, max) => String(value ?? '').trim().slice(0, max) || null;

function percent(value, label) {
  if (value === undefined || value === null || value === '') return null;
  const n = Number(String(value).replace(',', '.'));
  if (!Number.isFinite(n) || n < 0 || n > 100) throw imobError(`${label} deve ficar entre 0 e 100.`);
  return n;
}

const median = (values) => {
  if (!values.length) return null;
  const v = [...values].sort((a, b) => a - b);
  const mid = Math.floor(v.length / 2);
  return Math.round(v.length % 2 ? v[mid] : (v[mid - 1] + v[mid]) / 2);
};

const share = (amount, ...percents) => percents.reduce((value, p) => (value * Number(p || 0)) / 100, Number(amount) || 0);

/**
 * Indicadores a partir dos leads do período. Cada lead conta na maior etapa que já alcançou
 * (status atual ou histórico), então um lead perdido depois da visita ainda conta na visita.
 *
 * @param {{source: string, status: string, assignedTo: ?string, history: ?string[]}[]} leads
 * @param {{assignedTo: ?string, amount: number, commissionPercent: number, brokerPercent: number}[]} sales
 * Tempo de resposta considera só leads com `tracked`; `responseMinutes` null = ainda sem resposta.
 *
 * @param {Map<string, string>} names  id do membro → nome
 */
export function buildDashboard(leads, sales, names = new Map(), stages = DEFAULT_STAGES) {
  const steps = stages.filter((s) => !s.removed && s.kind !== 'lost');
  const order = steps.map((s) => s.key);
  const won = new Set(steps.filter((s) => s.kind === 'won').map((s) => s.key));
  const funnel = steps.map((s) => ({ stage: s.key, name: s.name, color: s.color, count: 0 }));
  const lost = new Set(stages.filter((s) => s.kind === 'lost').map((s) => s.key));
  const lostReasons = new Map();
  const times = [];
  const brokerTimes = new Map();
  let unanswered = 0;
  const sources = new Map();
  const brokers = new Map();
  const bucket = (map, key, seed) => map.get(key) ?? map.set(key, seed).get(key);
  const broker = (id) => bucket(brokers, id ?? '', {
    name: id ? names.get(id) ?? 'Ex-membro' : 'Sem responsável', unanswered: 0, leads: 0, closed: 0, volume: 0, commission: 0, brokerCommission: 0,
  });

  for (const l of leads) {
    const reached = Math.max(0, ...[l.status, ...(l.history ?? [])].map((s) => order.indexOf(s)));
    for (let i = 0; i <= reached; i++) funnel[i].count++;
    const src = bucket(sources, l.source, { source: l.source, leads: 0, closed: 0 });
    const who = broker(l.assignedTo);
    src.leads++;
    who.leads++;
    if (won.has(l.status)) {
      src.closed++;
      who.closed++;
    }
    if (lost.has(l.status)) {
      const reason = l.lostReason || 'nao_informado';
      lostReasons.set(reason, (lostReasons.get(reason) ?? 0) + 1);
    }
    if (!l.tracked) continue;
    if (l.responseMinutes !== null && l.responseMinutes !== undefined) {
      times.push(Number(l.responseMinutes));
      bucket(brokerTimes, who, []).push(Number(l.responseMinutes));
    } else if (!won.has(l.status) && !lost.has(l.status)) {
      unanswered++;
      who.unanswered++;
    }
  }
  for (const [who, values] of brokerTimes) who.responseMinutes = median(values);

  const totals = { sales: 0, volume: 0, commission: 0, brokerCommission: 0 };
  for (const s of sales) {
    const commission = share(s.amount, s.commissionPercent);
    const forBroker = share(s.amount, s.commissionPercent, s.brokerPercent);
    totals.sales++;
    totals.volume += Number(s.amount) || 0;
    totals.commission += commission;
    totals.brokerCommission += forBroker;
    const who = broker(s.assignedTo);
    who.volume += Number(s.amount) || 0;
    who.commission += commission;
    who.brokerCommission += forBroker;
  }

  return {
    leads: leads.length,
    funnel,
    sources: [...sources.values()].sort((a, b) => b.leads - a.leads),
    brokers: [...brokers.values()].sort((a, b) => b.volume - a.volume || b.leads - a.leads),
    totals,
    lostReasons: [...lostReasons].map(([reason, count]) => ({ reason, count })).sort((a, b) => b.count - a.count),
    response: { medianMinutes: median(times), answered: times.length, unanswered },
  };
}

/**
 * Intervalos do mês pedido (`YYYY-MM`, padrão o atual) e do anterior, no horário de Brasília (UTC-3, sem verão).
 * No mês em andamento, o anterior é cortado no mesmo ponto, para comparar períodos do mesmo tamanho.
 */
export function monthRanges(month, now = new Date()) {
  const OFFSET = 3 * 60 * 60 * 1000;
  const local = new Date(now.getTime() - OFFSET);
  const currentKey = local.toISOString().slice(0, 7);
  const key = String(month || currentKey);
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(key) || key > currentKey) throw imobError('Mês inválido.');
  const [y, m] = key.split('-').map(Number);
  const startOf = (offset) => new Date(Date.UTC(y, m - 1 + offset, 1) + OFFSET);
  const partial = key === currentKey;
  const range = (from, to) => ({
    from,
    to,
    fromDay: new Date(from.getTime() - OFFSET).toISOString().slice(0, 10),
    toDay: new Date(to.getTime() - OFFSET - 1).toISOString().slice(0, 10),
  });
  const start = startOf(0);
  const previousStart = startOf(-1);
  const previousEnd = partial
    ? new Date(Math.min(previousStart.getTime() + (now.getTime() - start.getTime()), start.getTime()))
    : start;
  return { month: key, partial, current: range(start, partial ? now : startOf(1)), previous: range(previousStart, previousEnd) };
}

/**
 * Comissão das propostas aceitas, no total e das que vieram do formulário do site.
 * `null` = nenhuma venda com % de comissão preenchido (sem dados, não zero).
 */
export function summarizeCommission(sales, monthlyFee) {
  const sum = (rows) => {
    const filled = rows.filter((r) => Number(r.commissionPercent) > 0);
    return filled.length ? filled.reduce((total, r) => total + share(r.amount, r.commissionPercent), 0) : null;
  };
  const site = sales.filter((r) => r.source === 'form');
  const siteCommission = sum(site);
  const fee = Number(monthlyFee) || 0;
  return {
    sales: sales.length,
    volume: sales.reduce((total, r) => total + (Number(r.amount) || 0), 0),
    commission: sum(sales),
    siteSales: site.length,
    siteCommission,
    returnRatio: siteCommission !== null && fee > 0 ? siteCommission / fee : null,
  };
}

async function loadMonthResult(db, tenant, range) {
  const dashboard = await loadDashboard(db, tenant, range);
  const sales = await db.query(
    `SELECT o.amount, o.commission_percent, l.source
       FROM ig_proposals o JOIN ig_leads l ON l.id = o.lead_id AND l.tenant_id = o.tenant_id
      WHERE o.tenant_id = $1 AND o.status = 'accepted' AND o.decided_at >= $2 AND o.decided_at < $3`,
    [tenant.id, range.from, range.to],
  );
  const days = [tenant.id, range.fromDay, range.toDay];
  const visits = await db.query(
    'SELECT COALESCE(SUM(views), 0)::int AS views FROM ig_site_visits WHERE tenant_id = $1 AND day >= $2::date AND day <= $3::date',
    days,
  );
  // Mesma regra de stats.js: "measured" ignora contatos anteriores ao primeiro acesso contado.
  const contacts = await db.query(
    `WITH c AS (
       SELECT (created_at AT TIME ZONE 'America/Sao_Paulo')::date AS day FROM ig_leads
        WHERE tenant_id = $1 AND source IN ('form', 'whatsapp_click')
     ), first AS (SELECT MIN(day) AS day FROM ig_site_visits WHERE tenant_id = $1)
     SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE c.day >= first.day)::int AS measured
       FROM c CROSS JOIN first WHERE c.day >= $2::date AND c.day <= $3::date`,
    days,
  );
  const views = visits.rows[0]?.views ?? 0;
  return {
    visits: views,
    contacts: contacts.rows[0]?.total ?? 0,
    conversionPct: rate(contacts.rows[0]?.measured ?? 0, views),
    leads: dashboard.leads,
    medianMinutes: dashboard.response.medianMinutes,
    unanswered: dashboard.response.unanswered,
    ...summarizeCommission(
      sales.rows.map((r) => ({ amount: r.amount, commissionPercent: r.commission_percent, source: r.source })),
      tenant.monthly_fee,
    ),
  };
}

/** Leads que chegaram e propostas aceitas (painel, MCP e resultado do mês). `period`: dias ou `{ from, to }`. */
export async function loadDashboard(db, tenant, period) {
  const byDays = typeof period === 'number' || typeof period === 'string';
  const within = (column) => (byDays ? `${column} >= NOW() - make_interval(days => $2)` : `${column} >= $2 AND ${column} < $3`);
  const params = byDays ? [tenant.id, period] : [tenant.id, period.from, period.to];
  const leads = await db.query(
    `SELECT l.source, l.status, l.assigned_to, l.lost_reason, l.response_tracked,
            EXTRACT(EPOCH FROM (l.first_response_at - l.created_at)) / 60 AS response_minutes,
            array_remove(array_agg(e.detail), NULL) AS history
       FROM ig_leads l
       LEFT JOIN ig_lead_events e ON e.lead_id = l.id AND e.tenant_id = l.tenant_id AND e.kind = 'status'
      WHERE l.tenant_id = $1 AND l.source NOT IN ('whatsapp_click', 'importado') AND ${within('l.created_at')}
      GROUP BY l.id`,
    params,
  );
  const sales = await db.query(
    `SELECT o.amount, o.commission_percent, o.broker_percent, l.assigned_to
       FROM ig_proposals o JOIN ig_leads l ON l.id = o.lead_id AND l.tenant_id = o.tenant_id
      WHERE o.tenant_id = $1 AND o.status = 'accepted' AND ${within('o.decided_at')}`,
    params,
  );
  const members = await db.query('SELECT user_id, name FROM ig_members WHERE tenant_id = $1', [tenant.id]);
  return buildDashboard(
    leads.rows.map((r) => ({
      source: r.source, status: r.status, assignedTo: r.assigned_to, history: r.history,
      lostReason: r.lost_reason, tracked: r.response_tracked, responseMinutes: r.response_minutes,
    })),
    sales.rows.map((r) => ({
      assignedTo: r.assigned_to, amount: r.amount, commissionPercent: r.commission_percent, brokerPercent: r.broker_percent,
    })),
    new Map(members.rows.map((m) => [m.user_id, m.name])),
    activeStages(tenant),
  );
}

export function createImobDeals({ db, getImobTenant, toClient }) {
  async function findLead(ctx, leadId) {
    const res = await db.query('SELECT * FROM ig_leads WHERE id = $1 AND tenant_id = $2', [leadId, ctx.tenant.id]);
    const lead = res.rows[0];
    const mine = brokerScope(ctx);
    if (!lead || (mine && lead.assigned_to !== mine)) throw imobError('Lead não encontrado.', 404);
    return lead;
  }

  async function findProperty(tenantId, propertyId) {
    const res = await db.query('SELECT id, title FROM ig_properties WHERE id = $1 AND tenant_id = $2', [propertyId, tenantId]);
    if (!res.rows[0]) throw imobError('Imóvel não encontrado.', 404);
    return res.rows[0];
  }

  async function listProposals(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const lead = await findLead(ctx, args.leadId);
    const res = await db.query(
      `SELECT o.*, to_char(o.valid_until, 'YYYY-MM-DD') AS valid_until, p.title AS property_title FROM ig_proposals o
         LEFT JOIN ig_properties p ON p.id = o.property_id AND p.tenant_id = o.tenant_id
        WHERE o.tenant_id = $1 AND o.lead_id = $2 ORDER BY o.created_at DESC`,
      [ctx.tenant.id, lead.id],
    );
    return res.rows.map(toClient);
  }

  async function createProposal(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const lead = await findLead(ctx, args.leadId);
    const kind = String(args.kind || 'offer');
    if (!KINDS.has(kind)) throw imobError('Tipo de proposta inválido.');
    const amount = Number(args.amount);
    if (!Number.isFinite(amount) || amount <= 0) throw imobError('Informe o valor da proposta.');
    const validUntil = String(args.validUntil || '').trim() || null;
    if (validUntil && !/^\d{4}-\d{2}-\d{2}$/.test(validUntil)) throw imobError('Data de validade inválida.');
    const propertyId = args.propertyId || lead.property_id;
    if (!propertyId) throw imobError('Escolha o imóvel da proposta.');
    const property = await findProperty(ctx.tenant.id, propertyId);

    // Comissão vem da captação; só o gestor define um valor diferente.
    const owner = await db.query(
      'SELECT commission_percent FROM ig_property_owners WHERE property_id = $1 AND tenant_id = $2',
      [property.id, ctx.tenant.id],
    );
    const commission = (ctx.isManager ? percent(args.commissionPercent, 'Comissão') : null)
      ?? owner.rows[0]?.commission_percent ?? 0;
    const brokerPercent = (ctx.isManager ? percent(args.brokerPercent, 'Parte do corretor') : null) ?? 0;

    const res = await db.query(
      `INSERT INTO ig_proposals (tenant_id, lead_id, property_id, kind, amount, conditions, commission_percent, broker_percent, valid_until)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9) RETURNING *, to_char(valid_until, 'YYYY-MM-DD') AS valid_until`,
      [ctx.tenant.id, lead.id, property.id, kind, amount, text(args.conditions, 4000), commission, brokerPercent, validUntil],
    );
    const steps = activeStages(ctx.tenant);
    const target = steps.findIndex((s) => s.proposal);
    const current = steps.findIndex((s) => s.key === lead.status);
    if (current >= 0 && current < target && steps[current].kind === 'open') {
      await db.query('UPDATE ig_leads SET status = $3, updated_at = NOW() WHERE id = $1 AND tenant_id = $2', [lead.id, ctx.tenant.id, steps[target].key]);
      await logLeadEvent(db, ctx.tenant.id, lead.id, 'status', steps[target].key);
    }
    await logLeadEvent(db, ctx.tenant.id, lead.id, 'note',
      `${kind === 'counter' ? 'Contraproposta' : 'Proposta'} registrada para "${property.title}".`);
    await markResponded(db, ctx.tenant.id, lead.id);
    return toClient(res.rows[0]);
  }

  /** Aceitar fecha o lead e reserva o imóvel; o corretor não aceita nem recusa sozinho. */
  async function decideProposal(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    if (!DECISIONS.has(args.status)) throw imobError('Decisão inválida.');
    const brokerPercent = percent(args.brokerPercent, 'Parte do corretor');
    const commission = percent(args.commissionPercent, 'Comissão');
    const res = await db.query(
      `UPDATE ig_proposals SET status = $3, decided_at = NOW(),
              commission_percent = COALESCE($4, commission_percent), broker_percent = COALESCE($5, broker_percent)
        WHERE id = $1 AND tenant_id = $2 AND status = 'pending' RETURNING *`,
      [args.id, ctx.tenant.id, args.status, commission, brokerPercent],
    );
    const proposal = res.rows[0];
    if (!proposal) throw imobError('Proposta não encontrada ou já decidida.', 404);
    if (args.status === 'accepted') {
      const [won] = wonKeys(ctx.tenant);
      await db.query('UPDATE ig_leads SET status = $3, updated_at = NOW() WHERE id = $1 AND tenant_id = $2', [proposal.lead_id, ctx.tenant.id, won]);
      await logLeadEvent(db, ctx.tenant.id, proposal.lead_id, 'status', won);
      await db.query(
        "UPDATE ig_properties SET status = 'reserved', updated_at = NOW() WHERE id = $1 AND tenant_id = $2 AND status = 'available'",
        [proposal.property_id, ctx.tenant.id],
      );
    }
    await logLeadEvent(db, ctx.tenant.id, proposal.lead_id, 'note',
      args.status === 'accepted' ? 'Proposta aceita.' : 'Proposta recusada.');
    return toClient(proposal);
  }

  async function ownerRow(tenantId, propertyId) {
    const res = await db.query(
      'SELECT * FROM ig_property_owners WHERE property_id = $1 AND tenant_id = $2',
      [propertyId, tenantId],
    );
    return res.rows[0] ?? null;
  }

  /** Contato do proprietário: gestor vê todos; corretor, só onde é o captador ou ainda não há cadastro. */
  function canSeeOwner(ctx, row) {
    const mine = brokerScope(ctx);
    return !mine || !row || row.captor_id === mine;
  }

  async function getPropertyOwner(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const property = await findProperty(ctx.tenant.id, args.propertyId);
    const row = await ownerRow(ctx.tenant.id, property.id);
    if (!canSeeOwner(ctx, row)) throw imobError('Só o gestor e o captador veem o proprietário.', 403);
    return toClient(row ?? { property_id: property.id });
  }

  async function savePropertyOwner(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const property = await findProperty(ctx.tenant.id, args.propertyId);
    const row = await ownerRow(ctx.tenant.id, property.id);
    if (!canSeeOwner(ctx, row)) throw imobError('Só o gestor e o captador alteram o proprietário.', 403);

    let captor = row?.captor_id ?? String(ctx.user.id);
    let commission = row?.commission_percent ?? null;
    if (ctx.isManager) {
      if (args.captorId !== undefined) {
        captor = text(args.captorId, 64);
        if (captor) {
          const member = await db.query('SELECT 1 FROM ig_members WHERE user_id = $1 AND tenant_id = $2', [captor, ctx.tenant.id]);
          if (!member.rows.length) throw imobError('Captador não encontrado.', 404);
        }
      }
      if (args.commissionPercent !== undefined) commission = percent(args.commissionPercent, 'Comissão');
    }
    await db.query(
      `INSERT INTO ig_property_owners
         (property_id, tenant_id, owner_name, owner_phone, owner_email, captor_id, commission_percent, notes, updated_at)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, NOW())
       ON CONFLICT (property_id) DO UPDATE SET owner_name = EXCLUDED.owner_name, owner_phone = EXCLUDED.owner_phone,
         owner_email = EXCLUDED.owner_email, captor_id = EXCLUDED.captor_id,
         commission_percent = EXCLUDED.commission_percent, notes = EXCLUDED.notes, updated_at = NOW()`,
      [property.id, ctx.tenant.id, text(args.ownerName, 160), text(args.ownerPhone, 40), text(args.ownerEmail, 255),
        captor, commission, text(args.notes, 2000)],
    );
    return true;
  }

  async function getDashboard(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const days = PERIODS.has(Number(args.days)) ? Number(args.days) : 30;
    const dashboard = await loadDashboard(db, ctx.tenant, days);
    return { ...dashboard, ...(await loadVisitStats(db, ctx.tenant.id, days)) };
  }

  /** Resultado de um mês comparado ao anterior. */
  async function getMonthlyResult(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { month, partial, current, previous } = monthRanges(args.month);
    return {
      month,
      partial,
      monthlyFee: Number(ctx.tenant.monthly_fee) || null,
      current: await loadMonthResult(db, ctx.tenant, current),
      previous: await loadMonthResult(db, ctx.tenant, previous),
    };
  }

  /**
   * Meta do mês da imobiliária e o realizado: imóveis cadastrados, telefones de primeiro contato,
   * visitas concluídas, propostas criadas e propostas aceitas.
   */
  async function getGoals(req, args = {}) {
    const { tenant } = await getImobTenant(req, args);
    const since = `${MONTH_START} AT TIME ZONE 'America/Sao_Paulo'`;
    const phone = (alias) => `regexp_replace(${alias}.phone, '\\D', '', 'g')`;
    const goal = (column) =>
      `COALESCE((SELECT ${column} FROM ig_goals WHERE tenant_id = $1 AND month = ${MONTH_START}::date), 0) AS ${column}`;
    const res = await db.query(
      `SELECT ${GOAL_KEYS.map(goal).join(', ')},
         (SELECT COUNT(*)::int FROM ig_properties WHERE tenant_id = $1 AND NOT imported AND created_at >= ${since}) AS captured,
         (SELECT COUNT(DISTINCT ${phone('l')})::int FROM ig_leads l
           WHERE l.tenant_id = $1 AND l.source NOT IN ('whatsapp_click', 'importado') AND l.phone IS NOT NULL AND l.created_at >= ${since}
             AND NOT EXISTS (SELECT 1 FROM ig_leads o WHERE o.tenant_id = $1 AND o.source <> 'whatsapp_click'
                   AND o.created_at < ${since} AND ${phone('o')} = ${phone('l')})) AS new_clients,
         (SELECT COUNT(*)::int FROM ig_tasks WHERE tenant_id = $1 AND kind = 'visit' AND done_at >= ${since}) AS visited,
         (SELECT COUNT(*)::int FROM ig_proposals WHERE tenant_id = $1 AND kind = 'offer' AND created_at >= ${since}) AS proposed,
         (SELECT COUNT(*)::int FROM ig_proposals WHERE tenant_id = $1 AND status = 'accepted' AND decided_at >= ${since}) AS sold`,
      [tenant.id],
    );
    const row = res.rows[0] ?? {};
    const n = (key) => Number(row[key]) || 0;
    return {
      captures: n('captures'), clients: n('clients'), visits: n('visits'), proposals: n('proposals'), sales: n('sales'),
      captured: n('captured'), newClients: n('new_clients'), visited: n('visited'), proposed: n('proposed'), sold: n('sold'),
    };
  }

  async function saveGoals(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const values = GOAL_KEYS.map((key) => goalCount(args[key], `Meta (${key})`));
    await db.query(
      `INSERT INTO ig_goals (tenant_id, month, ${GOAL_KEYS.join(', ')})
       VALUES ($1, ${MONTH_START}::date, ${GOAL_KEYS.map((_, i) => `$${i + 2}`).join(', ')})
       ON CONFLICT (tenant_id, month) DO UPDATE SET
         ${GOAL_KEYS.map((k) => `${k} = EXCLUDED.${k}`).join(', ')}, updated_at = NOW()`,
      [ctx.tenant.id, ...values],
    );
    return true;
  }

  return {
    queries: {
      'imob:getGoals': getGoals,
      'imob:listProposals': listProposals,
      'imob:getPropertyOwner': getPropertyOwner,
      'imob:getDashboard': getDashboard,
      'imob:getMonthlyResult': getMonthlyResult,
    },
    mutations: {
      'imob:createProposal': createProposal,
      'imob:decideProposal': decideProposal,
      'imob:savePropertyOwner': savePropertyOwner,
      'imob:saveGoals': saveGoals,
    },
  };
}
