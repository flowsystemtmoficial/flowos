// ImobGrowth — CRM do corretor: lead manual, ficha, linha do tempo, visitas e tarefas.
// Todo handler resolve o tenant com getImobTenant e filtra por tenant.id.

import { entryStage } from './stages.js';
import { cleanContactInput, cleanLeadInput, cleanNoteText, cleanTaskInput, imobError } from './core.js';
import { brokerScope } from './team.js';

/** Aditivo. Espelhado em scripts/migrations/imobgrowth.sql. */
export const IMOB_CRM_SQL = `
CREATE TABLE IF NOT EXISTS ig_lead_events (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  lead_id UUID NOT NULL REFERENCES ig_leads(id) ON DELETE CASCADE,
  kind VARCHAR(20) NOT NULL,
  detail TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_lead_events_lead ON ig_lead_events(tenant_id, lead_id, created_at DESC);

CREATE TABLE IF NOT EXISTS ig_tasks (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  lead_id UUID REFERENCES ig_leads(id) ON DELETE CASCADE,
  kind VARCHAR(12) NOT NULL DEFAULT 'followup',
  title VARCHAR(160) NOT NULL,
  due_at TIMESTAMPTZ NOT NULL,
  done_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_tasks_open ON ig_tasks(tenant_id, due_at) WHERE done_at IS NULL;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS last_task_reminder_on DATE;
-- Atendimento digitado pelo corretor: venda ou locação e por onde o cliente chegou.
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS purpose VARCHAR(10);
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS channel VARCHAR(20);
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS lost_reason VARCHAR(20);
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS first_response_at TIMESTAMPTZ;
-- Quem já existia fica FALSE (não entra no tempo de resposta nem no repasse); lead novo nasce TRUE.
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS response_tracked BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE ig_leads ALTER COLUMN response_tracked SET DEFAULT TRUE;
`;

const LEAD_PURPOSES = new Set(['sale', 'rent', 'season']);
const LEAD_CHANNELS = new Set(['ligacao', 'indicacao', 'plantao', 'portal', 'instagram', 'outro']);

/** Registra um item na linha do tempo. Falha no histórico nunca derruba a ação principal. */
export async function logLeadEvent(db, tenantId, leadId, kind, detail = null) {
  try {
    await db.query(
      'INSERT INTO ig_lead_events (tenant_id, lead_id, kind, detail) VALUES ($1, $2, $3, $4)',
      [tenantId, leadId, kind, detail],
    );
  } catch (err) {
    console.error('[ImobGrowth] histórico do lead:', err.message);
  }
}

/** Primeira ação de uma pessoa no atendimento. Falha aqui nunca derruba a ação principal. */
export async function markResponded(db, tenantId, leadId) {
  try {
    await db.query(
      'UPDATE ig_leads SET first_response_at = NOW() WHERE id = $1 AND tenant_id = $2 AND first_response_at IS NULL',
      [leadId, tenantId],
    );
  } catch (err) {
    console.error('[ImobGrowth] primeira resposta:', err.message);
  }
}

export function createImobCrm({ db, getImobTenant, toClient }) {
  /** `mine` = id do corretor: ele só acessa os próprios leads. */
  async function findLead(tenantId, leadId, mine = null) {
    if (!leadId) throw imobError('Lead é obrigatório.');
    const res = await db.query(
      `SELECT l.*, p.title AS property_title, p.slug AS property_slug, p.photo_urls->>0 AS property_cover
         FROM ig_leads l LEFT JOIN ig_properties p ON p.id = l.property_id AND p.tenant_id = l.tenant_id
        WHERE l.id = $1 AND l.tenant_id = $2`,
      [leadId, tenantId],
    );
    const lead = res.rows[0];
    if (!lead || (mine && lead.assigned_to !== mine)) throw imobError('Lead não encontrado.', 404);
    return lead;
  }

  /** Lead digitado pelo corretor (ligação, indicação, plantão). */
  async function createLead(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const { tenant } = ctx;
    const mine = brokerScope(ctx);
    const lead = cleanLeadInput(args, 'manual');
    let propertyId = null;
    if (args.propertyId) {
      const p = await db.query('SELECT id FROM ig_properties WHERE id = $1 AND tenant_id = $2', [args.propertyId, tenant.id]);
      if (!p.rows[0]) throw imobError('Imóvel não encontrado.', 404);
      propertyId = p.rows[0].id;
    }
    const res = await db.query(
      `INSERT INTO ig_leads (tenant_id, property_id, name, phone, email, message, source, assigned_to, purpose, channel, status, response_tracked)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, FALSE) RETURNING *`,
      [
        tenant.id, propertyId, lead.name, lead.phone, lead.email, lead.message, lead.source, String(ctx.user.id),
        LEAD_PURPOSES.has(args.purpose) ? args.purpose : null,
        LEAD_CHANNELS.has(args.channel) ? args.channel : null,
        entryStage(tenant),
      ],
    );
    await logLeadEvent(db, tenant.id, res.rows[0].id, 'created');
    return toClient(res.rows[0]);
  }

  async function updateLeadContact(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const { tenant } = ctx;
    const mine = brokerScope(ctx);
    await findLead(tenant.id, args.id, mine);
    const f = cleanContactInput(args);
    const res = await db.query(
      `UPDATE ig_leads SET name = $3, phone = $4, email = $5, updated_at = NOW()
        WHERE id = $1 AND tenant_id = $2 RETURNING *`,
      [args.id, tenant.id, f.name, f.phone, f.email],
    );
    return toClient(res.rows[0]);
  }

  async function getLead(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const { tenant } = ctx;
    const mine = brokerScope(ctx);
    const lead = await findLead(tenant.id, args.id, mine);
    const events = await db.query(
      'SELECT * FROM ig_lead_events WHERE tenant_id = $1 AND lead_id = $2 ORDER BY created_at DESC LIMIT 100',
      [tenant.id, lead.id],
    );
    const tasks = await db.query(
      'SELECT * FROM ig_tasks WHERE tenant_id = $1 AND lead_id = $2 ORDER BY (done_at IS NULL) DESC, due_at ASC LIMIT 100',
      [tenant.id, lead.id],
    );
    return { lead: toClient(lead), events: events.rows.map(toClient), tasks: tasks.rows.map(toClient) };
  }

  async function addLeadNote(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const { tenant } = ctx;
    const mine = brokerScope(ctx);
    const lead = await findLead(tenant.id, args.id, mine);
    await logLeadEvent(db, tenant.id, lead.id, 'note', cleanNoteText(args.text));
    await markResponded(db, tenant.id, lead.id);
    return true;
  }

  /**
   * Visitas e retornos em aberto, do mais atrasado para o mais distante.
   * Com `from` e `to` (agenda), traz o período inteiro, inclusive as concluídas.
   */
  async function listTasks(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const { tenant } = ctx;
    const mine = brokerScope(ctx);
    const from = new Date(args.from ?? '');
    const to = new Date(args.to ?? '');
    const ranged = !Number.isNaN(from.getTime()) && !Number.isNaN(to.getTime());
    const params = [tenant.id];
    let where = 'k.tenant_id = $1';
    if (mine) where += ` AND k.assigned_to = $${params.push(mine)}`;
    where += ranged
      ? ` AND k.due_at >= $${params.push(from.toISOString())} AND k.due_at < $${params.push(to.toISOString())}`
      : ' AND k.done_at IS NULL';
    const res = await db.query(
      `SELECT k.*, l.name AS lead_name, l.phone AS lead_phone, p.title AS property_title
         FROM ig_tasks k
         LEFT JOIN ig_leads l ON l.id = k.lead_id AND l.tenant_id = k.tenant_id
         LEFT JOIN ig_properties p ON p.id = l.property_id AND p.tenant_id = k.tenant_id
        WHERE ${where}
        ORDER BY k.due_at ASC LIMIT ${ranged ? 500 : 200}`,
      params,
    );
    return res.rows.map(toClient);
  }

  async function createTask(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const { tenant } = ctx;
    const mine = brokerScope(ctx);
    const f = cleanTaskInput(args);
    const lead = args.leadId ? await findLead(tenant.id, args.leadId, mine) : null;
    const leadId = lead?.id ?? null;
    // A visita é de quem atende o lead; sem lead ou sem responsável, de quem agendou.
    const res = await db.query(
      'INSERT INTO ig_tasks (tenant_id, lead_id, kind, title, due_at, assigned_to) VALUES ($1, $2, $3, $4, $5, $6) RETURNING *',
      [tenant.id, leadId, f.kind, f.title, f.due_at, lead?.assigned_to || String(ctx.user.id)],
    );
    if (leadId) {
      await logLeadEvent(db, tenant.id, leadId, 'task_created', f.title);
      await markResponded(db, tenant.id, leadId);
    }
    return toClient(res.rows[0]);
  }

  async function updateTask(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const mine = brokerScope(ctx);
    if (!args.id) throw imobError('id é obrigatório.');
    const f = cleanTaskInput(args);
    const res = await db.query(
      `UPDATE ig_tasks SET kind = $3, title = $4, due_at = $5
        WHERE id = $1 AND tenant_id = $2${mine ? ' AND assigned_to = $6' : ''} RETURNING *`,
      [args.id, ctx.tenant.id, f.kind, f.title, f.due_at, ...(mine ? [mine] : [])],
    );
    if (!res.rows[0]) throw imobError('Tarefa não encontrada.', 404);
    return toClient(res.rows[0]);
  }

  async function setTaskDone(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const { tenant } = ctx;
    const mine = brokerScope(ctx);
    if (!args.id) throw imobError('id é obrigatório.');
    const res = await db.query(
      `UPDATE ig_tasks SET done_at = CASE WHEN $3 THEN NOW() ELSE NULL END
        WHERE id = $1 AND tenant_id = $2${mine ? ' AND assigned_to = $4' : ''} RETURNING *`,
      [args.id, tenant.id, args.done !== false, ...(mine ? [mine] : [])],
    );
    const task = res.rows[0];
    if (!task) throw imobError('Tarefa não encontrada.', 404);
    if (task.lead_id && task.done_at) await logLeadEvent(db, tenant.id, task.lead_id, 'task_done', task.title);
    return toClient(task);
  }

  async function deleteTask(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const { tenant } = ctx;
    const mine = brokerScope(ctx);
    if (!args.id) throw imobError('id é obrigatório.');
    const res = await db.query(
      `DELETE FROM ig_tasks WHERE id = $1 AND tenant_id = $2${mine ? ' AND assigned_to = $3' : ''}`,
      [args.id, tenant.id, ...(mine ? [mine] : [])],
    );
    if (!res.rowCount) throw imobError('Tarefa não encontrada.', 404);
    return true;
  }

  /** O corretor abriu o WhatsApp do cliente pelo app: conta como resposta. */
  async function registerContact(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    const lead = await findLead(ctx.tenant.id, args.id, brokerScope(ctx));
    await markResponded(db, ctx.tenant.id, lead.id);
    await logLeadEvent(db, ctx.tenant.id, lead.id, 'contact');
    return true;
  }

  return {
    queries: {
      'imob:getLead': getLead,
      'imob:listTasks': listTasks,
    },
    mutations: {
      'imob:createLead': createLead,
      'imob:registerContact': registerContact,
      'imob:updateLeadContact': updateLeadContact,
      'imob:addLeadNote': addLeadNote,
      'imob:createTask': createTask,
      'imob:updateTask': updateTask,
      'imob:setTaskDone': setTaskDone,
      'imob:deleteTask': deleteTask,
    },
  };
}
