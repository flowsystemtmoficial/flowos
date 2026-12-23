// ImobGrowth — propostas, proprietário/captador do imóvel, comissões e indicadores.

import { imobError } from './core.js';
import { logLeadEvent } from './crm.js';
import { brokerScope, requireManager } from './team.js';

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
const STAGES = ['novo', 'em_contato', 'visita', 'proposta', 'fechado'];
const PERIODS = new Set([30, 90, 365]);

const text = (value, max) => String(value ?? '').trim().slice(0, max) || null;

function percent(value, label) {
  if (value === undefined || value === null || value === '') return null;
  const n = Number(String(value).replace(',', '.'));
  if (!Number.isFinite(n) || n < 0 || n > 100) throw imobError(`${label} deve ficar entre 0 e 100.`);
  return n;
}

const share = (amount, ...percents) => percents.reduce((value, p) => (value * Number(p || 0)) / 100, Number(amount) || 0);

/**
 * Indicadores a partir dos leads do período. Cada lead conta na maior etapa que já alcançou
 * (status atual ou histórico), então um lead perdido depois da visita ainda conta na visita.
 *
 * @param {{source: string, status: string, assignedTo: ?string, history: ?string[]}[]} leads
 * @param {{assignedTo: ?string, amount: number, commissionPercent: number, brokerPercent: number}[]} sales
 * @param {Map<string, string>} names  id do membro → nome
 */
export function buildDashboard(leads, sales, names = new Map()) {
  const funnel = STAGES.map((stage) => ({ stage, count: 0 }));
  const sources = new Map();
  const brokers = new Map();
  const bucket = (map, key, seed) => map.get(key) ?? map.set(key, seed).get(key);
  const broker = (id) => bucket(brokers, id ?? '', {
    name: id ? names.get(id) ?? 'Ex-membro' : 'Sem responsável', leads: 0, closed: 0, volume: 0, commission: 0, brokerCommission: 0,
  });

  for (const l of leads) {
    const reached = Math.max(0, ...[l.status, ...(l.history ?? [])].map((s) => STAGES.indexOf(s)));
    for (let i = 0; i <= reached; i++) funnel[i].count++;
    const src = bucket(sources, l.source, { source: l.source, leads: 0, closed: 0 });
    const who = broker(l.assignedTo);
    src.leads++;
    who.leads++;
    if (l.status === 'fechado') {
      src.closed++;
      who.closed++;
    }
  }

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
  };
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
      `SELECT o.*, p.title AS property_title FROM ig_proposals o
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
      `INSERT INTO ig_proposals (tenant_id, lead_id, property_id, kind, amount, conditions, commission_percent, broker_percent)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING *`,
      [ctx.tenant.id, lead.id, property.id, kind, amount, text(args.conditions, 4000), commission, brokerPercent],
    );
    if (['novo', 'em_contato', 'visita'].includes(lead.status)) {
      await db.query("UPDATE ig_leads SET status = 'proposta', updated_at = NOW() WHERE id = $1 AND tenant_id = $2", [lead.id, ctx.tenant.id]);
      await logLeadEvent(db, ctx.tenant.id, lead.id, 'status', 'proposta');
    }
    await logLeadEvent(db, ctx.tenant.id, lead.id, 'note',
      `${kind === 'counter' ? 'Contraproposta' : 'Proposta'} registrada para "${property.title}".`);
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
      await db.query("UPDATE ig_leads SET status = 'fechado', updated_at = NOW() WHERE id = $1 AND tenant_id = $2", [proposal.lead_id, ctx.tenant.id]);
      await logLeadEvent(db, ctx.tenant.id, proposal.lead_id, 'status', 'fechado');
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
    const leads = await db.query(
      `SELECT l.source, l.status, l.assigned_to,
              array_remove(array_agg(e.detail), NULL) AS history
         FROM ig_leads l
         LEFT JOIN ig_lead_events e ON e.lead_id = l.id AND e.tenant_id = l.tenant_id AND e.kind = 'status'
        WHERE l.tenant_id = $1 AND l.source <> 'whatsapp_click' AND l.created_at >= NOW() - make_interval(days => $2)
        GROUP BY l.id`,
      [ctx.tenant.id, days],
    );
    const sales = await db.query(
      `SELECT o.amount, o.commission_percent, o.broker_percent, l.assigned_to
         FROM ig_proposals o JOIN ig_leads l ON l.id = o.lead_id AND l.tenant_id = o.tenant_id
        WHERE o.tenant_id = $1 AND o.status = 'accepted' AND o.decided_at >= NOW() - make_interval(days => $2)`,
      [ctx.tenant.id, days],
    );
    const members = await db.query('SELECT user_id, name FROM ig_members WHERE tenant_id = $1', [ctx.tenant.id]);
    return buildDashboard(
      leads.rows.map((r) => ({ source: r.source, status: r.status, assignedTo: r.assigned_to, history: r.history })),
      sales.rows.map((r) => ({
        assignedTo: r.assigned_to, amount: r.amount, commissionPercent: r.commission_percent, brokerPercent: r.broker_percent,
      })),
      new Map(members.rows.map((m) => [m.user_id, m.name])),
    );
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
         (SELECT COUNT(*)::int FROM ig_properties WHERE tenant_id = $1 AND created_at >= ${since}) AS captured,
         (SELECT COUNT(DISTINCT ${phone('l')})::int FROM ig_leads l
           WHERE l.tenant_id = $1 AND l.source <> 'whatsapp_click' AND l.phone IS NOT NULL AND l.created_at >= ${since}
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
    },
    mutations: {
      'imob:createProposal': createProposal,
      'imob:decideProposal': decideProposal,
      'imob:savePropertyOwner': savePropertyOwner,
      'imob:saveGoals': saveGoals,
    },
  };
}
