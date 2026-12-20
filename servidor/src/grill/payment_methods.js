// Formas de pagamento do GrillFlow (cadastro) e o resumo por forma do relatório de vendas.
import { roundMoney } from './driver_settlement.js';

export const PAYMENT_TYPES = ['cash', 'pix', 'debit', 'credit', 'credit_account', 'voucher', 'other'];
const NAME_MAX = 60;

export function normalizePaymentMethod(args) {
  const name = typeof args?.name === 'string' ? args.name.replace(/\s+/g, ' ').trim() : '';
  if (!name) throw new Error('Informe o nome da forma de pagamento');
  if (name.length > NAME_MAX) throw new Error(`O nome deve ter até ${NAME_MAX} caracteres`);
  const type = String(args?.type ?? 'other').trim().toLowerCase() || 'other';
  if (!PAYMENT_TYPES.includes(type)) throw new Error('Tipo de pagamento inválido');
  return { name, type, active: args?.active !== false, ...normalizePaymentSettlement(args) };
}

const has = (args, key) => args != null && Object.prototype.hasOwnProperty.call(args, key);

/**
 * Taxa, prazo de recebimento, conta e troco. Campo ausente vira `undefined` (o UPDATE mantém o valor
 * gravado, para clientes antigos que só mandam nome/tipo/ativa); presente é validado.
 */
export function normalizePaymentSettlement(args) {
  const out = {};
  if (has(args, 'feePercent')) {
    const fee = Number(args.feePercent ?? 0);
    if (!Number.isFinite(fee) || fee < 0 || fee > 100) throw new Error('A taxa deve estar entre 0 e 100%');
    out.feePercent = Math.round(fee * 100) / 100;
  }
  if (has(args, 'receiveDays')) {
    const days = Number(args.receiveDays ?? 0);
    if (!Number.isInteger(days) || days < 0 || days > 365) throw new Error('Os dias para recebimento devem estar entre 0 e 365');
    out.receiveDays = days;
  }
  if (has(args, 'bankAccountId')) {
    const id = String(args.bankAccountId ?? '').trim();
    out.bankAccountId = id || null;
  }
  if (has(args, 'allowsChange')) out.allowsChange = args.allowsChange === true;
  return out;
}

/** Lista de ids na nova ordem: sem repetição e sem vazios. */
export function normalizeOrder(ids) {
  if (!Array.isArray(ids) || ids.length === 0) throw new Error('Ordem inválida');
  const clean = ids.map((i) => String(i ?? '').trim());
  if (clean.some((i) => !i) || new Set(clean).size !== clean.length) throw new Error('Ordem inválida');
  return clean;
}

/** Junta linhas do mesmo nome (sem diferenciar maiúsculas), calcula % e total geral. */
export function summarizePayments(rows) {
  const byName = new Map();
  for (const r of rows) {
    const name = String(r.payment_method_name ?? '').trim() || 'Não informado';
    const key = name.toLowerCase();
    const cur = byName.get(key) ?? { method: name, type: r.payment_type ?? 'other', count: 0, total: 0 };
    cur.count += Number(r.count) || 0;
    cur.total += Number(r.total) || 0;
    byName.set(key, cur);
  }
  const list = [...byName.values()].map((r) => ({ ...r, total: roundMoney(r.total) })).sort((a, b) => b.total - a.total);
  const total = roundMoney(list.reduce((s, r) => s + r.total, 0));
  const count = list.reduce((s, r) => s + r.count, 0);
  return {
    total,
    count,
    rows: list.map((r) => ({ ...r, percent: total > 0 ? Math.round((r.total / total) * 1000) / 10 : 0 })),
  };
}
