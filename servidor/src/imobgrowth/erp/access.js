// ImobGrowth ERP — acesso, validação de entrada e transação.

import { imobError } from '../core.js';
import { planLimits } from '../team.js';

/** Gestor, ou membro que o gestor liberou na tela Equipe. */
async function allowedMember(db, ctx) {
  if (ctx.isManager) return true;
  const res = await db.query('SELECT can_erp FROM ig_members WHERE user_id = $1 AND tenant_id = $2', [String(ctx.user.id), ctx.tenant.id]);
  return res.rows[0]?.can_erp === true;
}

/** Admin sempre passa; os demais precisam do ERP no plano e de permissão. */
export async function hasErp(db, ctx) {
  if (ctx.isAdmin) return true;
  return (await planLimits(db, ctx.tenant)).erp && allowedMember(db, ctx);
}

export async function requireErp(db, ctx) {
  if (ctx.isAdmin) return;
  if (!(await planLimits(db, ctx.tenant)).erp) throw imobError('Seu plano não inclui o ERP.', 403);
  if (!(await allowedMember(db, ctx))) throw imobError('Seu usuário não tem acesso ao ERP.', 403);
}

/** Contexto de um handler do ERP, já com o acesso conferido. */
export const erpContext = (db, getImobTenant) => async (req, args) => {
  const ctx = await getImobTenant(req, args);
  await requireErp(db, ctx);
  return ctx;
};

export function monthOf(value) {
  const month = String(value || '');
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(month)) throw imobError('Mês inválido.');
  return month;
}

export const TODAY_SQL = "(NOW() AT TIME ZONE 'America/Sao_Paulo')::date";

export async function withTx(db, fn) {
  if (!db.connect) return fn(db);
  const client = await db.connect();
  try {
    await client.query('BEGIN');
    const result = await fn(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    throw err;
  } finally {
    client.release();
  }
}

export const text = (value, max) => String(value ?? '').trim().slice(0, max) || null;

export function money(value, label, { required = false } = {}) {
  const n = value === undefined || value === null || value === '' ? 0 : Number(value);
  if (!Number.isFinite(n) || n < 0 || n > 1e9 || (required && n <= 0)) throw imobError(`Valor inválido em ${label}.`);
  return Math.round(n * 100) / 100;
}

export function integer(value, label, min, max) {
  const n = Number(value);
  if (!Number.isInteger(n) || n < min || n > max) throw imobError(`${label} deve ficar entre ${min} e ${max}.`);
  return n;
}

export function percentage(value, label, max = 100) {
  const n = value === undefined || value === null || value === '' ? 0 : Number(value);
  if (!Number.isFinite(n) || n < 0 || n > max) throw imobError(`${label} deve ficar entre 0 e ${max}.`);
  return Math.round(n * 100) / 100;
}

export function isoDate(value, label) {
  const s = String(value ?? '').slice(0, 10);
  const valid = /^\d{4}-\d{2}-\d{2}$/.test(s) && new Date(`${s}T00:00:00Z`).toJSON()?.startsWith(s);
  if (!valid) throw imobError(`Data inválida em ${label}.`);
  return s;
}

export function option(value, allowed, label) {
  const s = String(value ?? '');
  if (!allowed.includes(s)) throw imobError(`Valor inválido em ${label}.`);
  return s;
}

export const PAY_METHODS = ['pix', 'boleto', 'transfer', 'cash', 'card', 'other'];
