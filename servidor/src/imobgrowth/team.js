// ImobGrowth — equipe: logins de corretor, responsável pelo lead, roleta, ranking e limites do plano.
// Gestor = login `imobgrowth_admin` (ou admin da plataforma). Corretor = `imobgrowth_corretor`.

import { logLeadEvent } from './crm.js';
import { closedKeys, entryStage, wonKeys } from './stages.js';
import bcrypt from 'bcrypt';

import { imobError } from './core.js';
import { generateTempPassword } from '../temp_password.js';

export const BROKER_ROLE = 'imobgrowth_corretor';
const MANAGER_ROLE = 'imobgrowth_admin';

/** Aditivo. Espelhado em scripts/migrations/imobgrowth.sql. `user_id` = auth_users.id como texto. */
export const IMOB_TEAM_SQL = `
CREATE TABLE IF NOT EXISTS ig_members (
  user_id VARCHAR(64) PRIMARY KEY,
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  name VARCHAR(160),
  in_rotation BOOLEAN NOT NULL DEFAULT TRUE,
  last_assigned_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_members_tenant ON ig_members(tenant_id);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS lead_rotation BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS assigned_to VARCHAR(64);
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS assigned_at TIMESTAMPTZ;
ALTER TABLE ig_leads ADD COLUMN IF NOT EXISTS rotation_count SMALLINT NOT NULL DEFAULT 0;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS rotation_sla_minutes INTEGER;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS rotation_sla_since TIMESTAMPTZ;
ALTER TABLE ig_tasks ADD COLUMN IF NOT EXISTS assigned_to VARCHAR(64);
CREATE INDEX IF NOT EXISTS idx_ig_leads_assigned ON ig_leads(tenant_id, assigned_to);
`;

/** Id do corretor quando ele só pode ver o que é dele; null para gestor e admin. */
export const brokerScope = ({ user, isManager }) => (isManager ? null : String(user.id));

export function requireManager(ctx) {
  if (!ctx.isManager) throw imobError('Só o gestor da imobiliária pode fazer isso.', 403);
}

/**
 * Entrega o lead ao próximo corretor da roleta (quem está há mais tempo sem receber).
 * Devolve o id do responsável, ou null. Falha na roleta nunca derruba o lead.
 */
export async function assignByRotation(db, tenantId, leadId) {
  if (!leadId) return null;
  try {
    const res = await db.query(
      `UPDATE ig_members SET last_assigned_at = NOW()
        WHERE user_id = (
          SELECT m.user_id FROM ig_members m
            JOIN auth_users u ON u.id::text = m.user_id AND u.active = true
            JOIN ig_tenants t ON t.id = m.tenant_id AND t.lead_rotation = TRUE
           WHERE m.tenant_id = $1 AND m.in_rotation
           ORDER BY m.last_assigned_at ASC NULLS FIRST, m.created_at ASC
           LIMIT 1 FOR UPDATE OF m SKIP LOCKED)
        RETURNING user_id`,
      [tenantId],
    );
    const userId = res.rows[0]?.user_id ?? null;
    if (userId) await db.query('UPDATE ig_leads SET assigned_to = $3, assigned_at = NOW() WHERE id = $1 AND tenant_id = $2', [leadId, tenantId, userId]);
    return userId;
  } catch (err) {
    console.error('[ImobGrowth] roleta:', err.message);
    return null;
  }
}

/** "até 30" → 30; "1 (…)" → 1; "+100", "ilimitado" ou ausente → sem limite. */
export function limitFromPlanValue(value) {
  if (typeof value !== 'string' || /^\s*\+|ilimitad/i.test(value)) return null;
  const n = value.match(/\d+/);
  return n ? Number(n[0]) : null;
}

/** Limites do plano publicado do cliente. Sem plano ou linha não reconhecida = sem limite. */
export async function planLimits(db, tenant) {
  // O ERP é pago à parte: ao contrário dos outros limites, sem plano ou sem a linha fica desligado.
  const none = { maxUsers: null, maxProperties: null, portals: true, erp: false };
  if (!tenant.plan_id) return none;
  const res = await db.query('SELECT published FROM ig_plan_catalog WHERE id = 1');
  const catalog = res.rows[0]?.published;
  const plan = (catalog?.plans || []).find((p) => p.id === tenant.plan_id);
  if (!plan) return none;
  const value = (id, label) => {
    const row = (catalog.rows || []).find((r) => r.id === id) || (catalog.rows || []).find((r) => label.test(r.label || ''));
    return row ? { found: true, v: plan.items?.[row.id] ?? false } : { found: false };
  };
  const users = value('corretores', /corretores/i);
  const properties = value('imoveis', /^im[óo]veis/i);
  const portals = value('portais', /portais/i);
  const erp = value('erp', /\berp\b/i);
  return {
    maxUsers: limitFromPlanValue(users.v),
    maxProperties: limitFromPlanValue(properties.v),
    portals: portals.found ? portals.v !== false : true,
    erp: erp.found && erp.v !== false,
  };
}

export function createImobTeam({ db, getImobTenant, toClient }) {
  /** Gestores entram na tabela de membros para poderem participar da roleta e do ranking. */
  async function syncManagers(tenant) {
    await db.query(
      `INSERT INTO ig_members (user_id, tenant_id, name)
       SELECT u.id::text, $1, $3 FROM auth_users u
        WHERE u.organization_slug = $2 AND u.role = '${MANAGER_ROLE}' AND u.active = true
       ON CONFLICT (user_id) DO NOTHING`,
      [tenant.id, tenant.slug, tenant.owner_name || tenant.name],
    );
  }

  async function activeUsers(tenant) {
    const res = await db.query(
      `SELECT COUNT(*)::int AS n FROM auth_users
        WHERE organization_slug = $1 AND role IN ('${MANAGER_ROLE}', '${BROKER_ROLE}') AND active = true`,
      [tenant.slug],
    );
    return res.rows[0]?.n ?? 0;
  }

  /** Membros com o desempenho do mês. */
  async function getTeam(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { tenant } = ctx;
    await syncManagers(tenant);
    const res = await db.query(
      `SELECT m.user_id, m.name, m.in_rotation, m.can_erp, u.email, u.role, u.active,
              (SELECT COUNT(*)::int FROM ig_leads l WHERE l.tenant_id = m.tenant_id AND l.assigned_to = m.user_id
                  AND l.source <> 'whatsapp_click' AND l.created_at >= date_trunc('month', NOW())) AS leads_month,
              (SELECT COUNT(*)::int FROM ig_leads l WHERE l.tenant_id = m.tenant_id AND l.assigned_to = m.user_id
                  AND l.status = $2) AS waiting,
              (SELECT COUNT(*)::int FROM ig_leads l WHERE l.tenant_id = m.tenant_id AND l.assigned_to = m.user_id
                  AND l.status = ANY($3) AND l.updated_at >= date_trunc('month', NOW())) AS won_month,
              (SELECT COUNT(*)::int FROM ig_tasks k WHERE k.tenant_id = m.tenant_id AND k.assigned_to = m.user_id
                  AND k.done_at IS NULL AND k.due_at < NOW()) AS late_tasks
         FROM ig_members m JOIN auth_users u ON u.id::text = m.user_id
        WHERE m.tenant_id = $1
        ORDER BY u.active DESC, won_month DESC, leads_month DESC, m.name ASC`,
      [tenant.id, entryStage(tenant), wonKeys(tenant)],
    );
    const limits = await planLimits(db, tenant);
    return {
      members: res.rows.map(toClient),
      rotation: tenant.lead_rotation === true,
      slaMinutes: tenant.rotation_sla_minutes ?? null,
      maxUsers: limits.maxUsers,
    };
  }

  /** Cria o login do corretor e devolve a senha temporária uma única vez. */
  async function addMember(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { tenant } = ctx;
    const name = String(args.name ?? '').trim().slice(0, 160);
    const email = String(args.email ?? '').trim().toLowerCase().slice(0, 255);
    if (!name) throw imobError('Informe o nome do corretor.');
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw imobError('E-mail inválido.');

    const { maxUsers } = await planLimits(db, tenant);
    if (!ctx.isAdmin && maxUsers !== null && (await activeUsers(tenant)) >= maxUsers) {
      throw imobError(`Seu plano permite ${maxUsers} usuário(s). Fale com o suporte para ampliar.`, 409);
    }
    // Nunca reaproveita conta existente: o gestor não pode assumir o login de outra pessoa.
    const taken = await db.query('SELECT 1 FROM auth_users WHERE LOWER(email) = $1 LIMIT 1', [email]);
    if (taken.rows.length) throw imobError('Este e-mail já está em uso.', 409);

    const tempPassword = generateTempPassword();
    const hash = await bcrypt.hash(tempPassword, 12);
    const username = `imob-${tenant.slug}-${generateTempPassword(5).toLowerCase()}`;
    const res = await db.query(
      `INSERT INTO auth_users (username, email, password_hash, role, app, organization_slug, created_by, needs_password_change, active)
       VALUES ($1, $2, $3, '${BROKER_ROLE}', 'imobgrowth', $4, $5, true, true) RETURNING id`,
      [username, email, hash, tenant.slug, ctx.user.email],
    );
    await db.query('INSERT INTO ig_members (user_id, tenant_id, name) VALUES ($1, $2, $3)', [String(res.rows[0].id), tenant.id, name]);
    await syncManagers(tenant);
    return { email, tempPassword };
  }

  async function findMember(tenant, userId) {
    const res = await db.query(
      `SELECT m.user_id, m.name, u.role, u.email, u.active FROM ig_members m JOIN auth_users u ON u.id::text = m.user_id
        WHERE m.user_id = $1 AND m.tenant_id = $2`,
      [String(userId || ''), tenant.id],
    );
    if (!res.rows[0]) throw imobError('Membro não encontrado.', 404);
    return res.rows[0];
  }

  /** Liga/desliga o corretor da roleta, ativa ou desativa o acesso. */
  async function updateMember(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { tenant } = ctx;
    const member = await findMember(tenant, args.userId);
    if (args.inRotation !== undefined) {
      await db.query('UPDATE ig_members SET in_rotation = $2 WHERE user_id = $1', [member.user_id, Boolean(args.inRotation)]);
    }
    if (args.canErp !== undefined) {
      await db.query('UPDATE ig_members SET can_erp = $2 WHERE user_id = $1', [member.user_id, Boolean(args.canErp)]);
    }
    if (args.active !== undefined) {
      if (member.role !== BROKER_ROLE) throw imobError('O acesso do gestor só é alterado pelo suporte.', 403);
      if (args.active && !member.active) {
        const { maxUsers } = await planLimits(db, tenant);
        if (!ctx.isAdmin && maxUsers !== null && (await activeUsers(tenant)) >= maxUsers) {
          throw imobError(`Seu plano permite ${maxUsers} usuário(s).`, 409);
        }
      }
      await db.query('UPDATE auth_users SET active = $2 WHERE id::text = $1 AND organization_slug = $3', [
        member.user_id, Boolean(args.active), tenant.slug,
      ]);
      // Quem saiu não pode ficar segurando atendimento: os abertos voltam para o gestor.
      if (!args.active) {
        await db.query(
          'UPDATE ig_leads SET assigned_to = NULL WHERE tenant_id = $1 AND assigned_to = $2 AND status <> ALL($3)',
          [tenant.id, member.user_id, closedKeys(tenant)],
        );
        await db.query('UPDATE ig_tasks SET assigned_to = NULL WHERE tenant_id = $1 AND assigned_to = $2 AND done_at IS NULL', [
          tenant.id, member.user_id,
        ]);
      }
    }
    return true;
  }

  async function resetMemberPassword(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const member = await findMember(ctx.tenant, args.userId);
    if (member.role !== BROKER_ROLE) throw imobError('A senha do gestor é redefinida pelo suporte.', 403);
    const tempPassword = generateTempPassword();
    const hash = await bcrypt.hash(tempPassword, 12);
    await db.query(
      `UPDATE auth_users SET password_hash = $2, needs_password_change = true, reset_code = NULL, reset_code_expires = NULL
        WHERE id::text = $1 AND organization_slug = $3`,
      [member.user_id, hash, ctx.tenant.slug],
    );
    return { email: member.email, tempPassword };
  }

  /** Posição de quem pergunta na roleta, na mesma ordem de `assignByRotation`. */
  async function getQueue(req, args = {}) {
    const { tenant, user } = await getImobTenant(req, args);
    if (tenant.lead_rotation !== true) return { enabled: false, position: null, total: 0 };
    const res = await db.query(
      `SELECT m.user_id FROM ig_members m
         JOIN auth_users u ON u.id::text = m.user_id AND u.active = true
        WHERE m.tenant_id = $1 AND m.in_rotation
        ORDER BY m.last_assigned_at ASC NULLS FIRST, m.created_at ASC`,
      [tenant.id],
    );
    const index = res.rows.findIndex((r) => r.user_id === String(user.id));
    return { enabled: true, position: index < 0 ? null : index + 1, total: res.rows.length };
  }

  async function setRotation(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    await syncManagers(ctx.tenant);
    await db.query('UPDATE ig_tenants SET lead_rotation = $2, updated_at = NOW() WHERE id = $1', [ctx.tenant.id, Boolean(args.enabled)]);
    return true;
  }

  /** Prazo para o corretor responder antes de o lead voltar para a roleta. Vazio ou 0 desliga. */
  async function setRotationSla(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const minutes = Number(args.minutes) || null;
    if (minutes !== null && (!Number.isInteger(minutes) || minutes < 5 || minutes > 1440)) {
      throw imobError('O prazo deve ser de 5 a 1440 minutos.');
    }
    // `since` marca a ativação: leads anteriores nunca são repassados.
    await db.query(
      `UPDATE ig_tenants SET rotation_sla_minutes = $2::int,
              rotation_sla_since = CASE WHEN $2::int IS NULL THEN NULL ELSE COALESCE(rotation_sla_since, NOW()) END,
              updated_at = NOW() WHERE id = $1`,
      [ctx.tenant.id, minutes],
    );
    return true;
  }

  /** Gestor troca o responsável; visitas e retornos em aberto acompanham o lead. */
  async function assignLead(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const userId = args.userId ? (await findMember(ctx.tenant, args.userId)).user_id : null;
    const before = await db.query('SELECT assigned_to FROM ig_leads WHERE id = $1 AND tenant_id = $2', [args.id, ctx.tenant.id]);
    const res = await db.query(
      'UPDATE ig_leads SET assigned_to = $3, assigned_at = NOW(), updated_at = NOW() WHERE id = $1 AND tenant_id = $2 RETURNING id',
      [args.id, ctx.tenant.id, userId],
    );
    if (!res.rows[0]) throw imobError('Lead não encontrado.', 404);
    // Só troca de um corretor para outro conta como transferência; a primeira atribuição, não.
    const previous = before.rows[0]?.assigned_to;
    if (previous && previous !== userId) {
      const member = userId ? await findMember(ctx.tenant, userId) : null;
      await logLeadEvent(db, ctx.tenant.id, args.id, 'transfer', member ? `Transferido para ${member.name}` : 'Ficou sem responsável');
    }
    await db.query('UPDATE ig_tasks SET assigned_to = $3 WHERE lead_id = $1 AND tenant_id = $2 AND done_at IS NULL', [
      args.id, ctx.tenant.id, userId,
    ]);
    return true;
  }

  return {
    queries: { 'imob:getTeam': getTeam, 'imob:getQueue': getQueue },
    mutations: {
      'imob:addMember': addMember,
      'imob:updateMember': updateMember,
      'imob:resetMemberPassword': resetMemberPassword,
      'imob:setRotation': setRotation,
      'imob:setRotationSla': setRotationSla,
      'imob:assignLead': assignLead,
    },
  };
}
