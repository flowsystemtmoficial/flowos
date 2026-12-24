// Etapas do funil de atendimentos. Cada imobiliária monta o seu; `ig_leads.status` guarda a `key`.
// A lógica usa o tipo (kind) e a posição da etapa, nunca o nome.

import crypto from 'node:crypto';
import { imobError } from './core.js';
import { requireManager } from './team.js';

export const IMOB_STAGES_SQL = `
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS lead_stages JSONB;
`;

export const DEFAULT_STAGES = [
  { key: 'novo', name: 'Novo', color: '#38BDF8', kind: 'open' },
  { key: 'em_contato', name: 'Em contato', color: '#F59E0B', kind: 'open' },
  { key: 'visita', name: 'Visita', color: '#A78BFA', kind: 'open' },
  { key: 'proposta', name: 'Proposta', color: '#F472B6', kind: 'open', proposal: true },
  { key: 'fechado', name: 'Fechado', color: '#34D399', kind: 'won' },
  { key: 'perdido', name: 'Perdido', color: '#94A3B8', kind: 'lost' },
];

const KINDS = new Set(['open', 'won', 'lost']);
const MAX_STAGES = 12;
const MAX_REMOVED = 30;

/** Todas as etapas, inclusive as excluídas (`removed`), que só servem para nomear o histórico. */
export const stagesOf = (tenant) => (tenant?.lead_stages?.length ? tenant.lead_stages : DEFAULT_STAGES);
export const activeStages = (tenant) => stagesOf(tenant).filter((s) => !s.removed);
const keysOf = (tenant, kind) => activeStages(tenant).filter((s) => s.kind === kind).map((s) => s.key);
export const wonKeys = (tenant) => keysOf(tenant, 'won');
export const closedKeys = (tenant) => [...keysOf(tenant, 'won'), ...keysOf(tenant, 'lost')];
/** Etapas em andamento, na ordem. A primeira recebe os leads novos. */
export const openKeys = (tenant) => keysOf(tenant, 'open');
export const entryStage = (tenant) => openKeys(tenant)[0];

/** Etapa de entrada quando só há o id do cliente (site, portais, WhatsApp). */
export async function loadEntryStage(db, tenantId) {
  const res = await db.query('SELECT lead_stages FROM ig_tenants WHERE id = $1', [tenantId]);
  return entryStage(res?.rows?.[0]);
}

/** Valida o funil enviado pela tela e mantém as excluídas no fim. */
export function cleanStages(input, current) {
  if (!Array.isArray(input)) throw imobError('Envie as etapas do funil.');
  if (input.length > MAX_STAGES) throw imobError(`O funil aceita até ${MAX_STAGES} etapas.`);
  const known = new Set(current.map((s) => s.key));
  const used = new Set();
  const active = input.map((s) => {
    const name = String(s?.name ?? '').trim().slice(0, 40);
    if (!name) throw imobError('Toda etapa precisa de um nome.');
    if (!/^#[0-9a-fA-F]{6}$/.test(String(s.color))) throw imobError('Cor inválida.');
    if (!KINDS.has(s.kind)) throw imobError('Tipo de etapa inválido.');
    const key = known.has(s.key) && !used.has(s.key) ? s.key : `s_${crypto.randomBytes(4).toString('hex')}`;
    used.add(key);
    return { key, name, color: s.color, kind: s.kind, ...(s.kind === 'open' && s.proposal ? { proposal: true } : {}) };
  });
  for (const [kind, label] of [['open', 'em andamento'], ['won', 'de ganho'], ['lost', 'de perda']]) {
    if (!active.some((s) => s.kind === kind)) throw imobError(`O funil precisa de ao menos uma etapa ${label}.`);
  }
  if (active.filter((s) => s.proposal).length > 1) throw imobError('Só uma etapa pode receber as propostas.');
  const removed = current
    .filter((s) => !used.has(s.key))
    .map(({ key, name, color, kind }) => ({ key, name, color, kind, removed: true }))
    .slice(0, MAX_REMOVED);
  return [...active, ...removed];
}

export function createImobStages({ db, getImobTenant }) {
  async function getStages(req, args = {}) {
    const { tenant } = await getImobTenant(req, args);
    return { stages: stagesOf(tenant) };
  }

  /** `moves` = { etapaExcluída: etapaDestino } para os atendimentos que estavam nela. */
  async function saveStages(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { tenant } = ctx;
    const stages = cleanStages(args.stages, stagesOf(tenant));
    const alive = new Set(stages.filter((s) => !s.removed).map((s) => s.key));
    const gone = activeStages(tenant).map((s) => s.key).filter((key) => !alive.has(key));
    const from = [];
    const to = [];
    if (gone.length) {
      const used = await db.query('SELECT DISTINCT status FROM ig_leads WHERE tenant_id = $1 AND status = ANY($2)', [tenant.id, gone]);
      for (const { status } of used.rows) {
        const target = args.moves?.[status];
        if (!alive.has(target)) throw imobError('Escolha para onde vão os atendimentos da etapa excluída.');
        from.push(status);
        to.push(target);
      }
    }
    // Um comando só: move os atendimentos, registra no histórico e grava o funil, tudo ou nada.
    await db.query(
      `WITH m AS (SELECT * FROM unnest($2::text[], $3::text[]) AS m(from_key, to_key)),
            moved AS (UPDATE ig_leads l SET status = m.to_key FROM m
                       WHERE l.tenant_id = $1 AND l.status = m.from_key RETURNING l.id, m.to_key),
            events AS (INSERT INTO ig_lead_events (tenant_id, lead_id, kind, detail)
                       SELECT $1, id, 'status', to_key FROM moved)
       UPDATE ig_tenants SET lead_stages = $4::jsonb, updated_at = NOW() WHERE id = $1`,
      [tenant.id, from, to, JSON.stringify(stages)],
    );
    return { stages };
  }

  return { queries: { 'imob:getStages': getStages }, mutations: { 'imob:saveStages': saveStages } };
}
