// Lançamentos financeiros do GrillFlow: receitas e despesas avulsas classificadas por categoria.
import { normalizeDay, normalizeMoney, normalizeRange, roundMoney } from './driver_settlement.js';

export const LEDGER_TYPES = ['income', 'expense'];
const LIMITS = { description: 120, category: 60 };

/** Tipo da categoria financeira equivalente ao tipo do lançamento. */
export function categoryTypeFor(ledgerType) {
  return ledgerType === 'income' ? 'receita' : 'despesa';
}

function normalizeType(value) {
  const t = String(value ?? '').trim().toLowerCase();
  if (!LEDGER_TYPES.includes(t)) throw new Error('Tipo do lançamento inválido (receita ou despesa)');
  return t;
}

export function normalizeLedgerEntry(args) {
  const description = typeof args?.description === 'string' ? args.description.replace(/\s+/g, ' ').trim() : '';
  if (!description) throw new Error('Informe a descrição do lançamento');
  if (description.length > LIMITS.description) throw new Error(`A descrição deve ter até ${LIMITS.description} caracteres`);
  const category = typeof args?.category === 'string' ? args.category.replace(/\s+/g, ' ').trim() : '';
  if (category.length > LIMITS.category) throw new Error(`A categoria deve ter até ${LIMITS.category} caracteres`);
  const amount = normalizeMoney(args?.amount, 'Valor');
  if (amount <= 0) throw new Error('O valor do lançamento deve ser maior que zero');
  return {
    type: normalizeType(args?.type),
    amount,
    description,
    category,
    date: args?.date ? normalizeDay(args.date, 'Data') : null,
  };
}

/** Filtro da lista: período obrigatório; tipo e categoria opcionais. */
export function normalizeLedgerFilter(args) {
  const { from, to } = normalizeRange(args?.from, args?.to);
  const type = args?.type ? normalizeType(args.type) : null;
  const category = typeof args?.category === 'string' && args.category.trim() ? args.category.trim() : null;
  return { from, to, type, category };
}

export function ledgerTotals(rows) {
  let income = 0;
  let expense = 0;
  for (const r of rows) {
    const a = Number(r.amount) || 0;
    if (r.type === 'income') income += a;
    else if (r.type === 'expense') expense += a;
  }
  return { income: roundMoney(income), expense: roundMoney(expense), balance: roundMoney(income - expense) };
}
