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

export const LEDGER_DATE_BASES = ['due', 'issue', 'paid'];
export const LEDGER_STATUSES = ['paid', 'unpaid'];
const METHOD_MAX = 100;

/** Linha legada (sem due_date) conta como paga; as novas dependem de paid_at. */
export const LEDGER_PAID_SQL = '(due_date IS NULL OR paid_at IS NOT NULL)';
/** Transferência entre contas (as duas pernas) não é receita nem despesa: fica fora do DRE e dos totais. */
export const LEDGER_NOT_TRANSFER_SQL = 'transfer_id IS NULL';

function optionalText(value, max, label) {
  const t = typeof value === 'string' ? value.replace(/\s+/g, ' ').trim() : '';
  if (t.length > max) throw new Error(`${label} deve ter até ${max} caracteres`);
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
  const date = args?.date ? normalizeDay(args.date, 'Data') : null;
  const paid = args?.paid === true;
  const bankAccountId = typeof args?.bankAccountId === 'string' && args.bankAccountId.trim() ? args.bankAccountId.trim() : null;
  if (paid && !bankAccountId) throw new Error('Informe a conta para lançar como pago');
  return {
    type: normalizeType(args?.type),
    amount,
    description,
    category,
    date,
    dueDate: args?.dueDate ? normalizeDay(args.dueDate, 'Vencimento') : date,
    paid,
    paidDate: args?.paidDate ? normalizeDay(args.paidDate, 'Pagamento') : null,
    bankAccountId,
    paymentMethod: optionalText(args?.paymentMethod, METHOD_MAX, 'O método de pagamento'),
    supplierName: optionalText(args?.supplierName, 100, 'O fornecedor'),
  };
}

/** Transferência entre duas contas da loja: gera uma despesa na origem e uma receita no destino, ambas pagas. */
export function normalizeLedgerTransfer(args) {
  const fromAccountId = String(args?.fromAccountId ?? '').trim();
  const toAccountId = String(args?.toAccountId ?? '').trim();
  if (!fromAccountId) throw new Error('Informe a conta de origem');
  if (!toAccountId) throw new Error('Informe a conta de destino');
  if (fromAccountId === toAccountId) throw new Error('Origem e destino devem ser contas diferentes');
  const amount = normalizeMoney(args?.amount, 'Valor');
  if (amount <= 0) throw new Error('O valor da transferência deve ser maior que zero');
  return {
    fromAccountId,
    toAccountId,
    amount,
    date: args?.date ? normalizeDay(args.date, 'Data') : null,
    description: optionalText(args?.description, LIMITS.description, 'A descrição'),
  };
}

/** Marcar como pago/não pago: conta é obrigatória ao pagar. */
export function normalizeLedgerPayment(args) {
  const id = String(args?.id ?? '').trim();
  if (!id) throw new Error('Lançamento inválido');
  const paid = args?.paid === true;
  const bankAccountId = typeof args?.bankAccountId === 'string' && args.bankAccountId.trim() ? args.bankAccountId.trim() : null;
  if (paid && !bankAccountId) throw new Error('Informe a conta do pagamento');
  return {
    id,
    paid,
    paidDate: paid && args?.paidDate ? normalizeDay(args.paidDate, 'Pagamento') : null,
    bankAccountId: paid ? bankAccountId : null,
    paymentMethod: paid ? optionalText(args?.paymentMethod, METHOD_MAX, 'O método de pagamento') : '',
  };
}

/** Filtro da lista: período obrigatório; tipo, categoria, situação e base da data opcionais. */
export function normalizeLedgerFilter(args) {
  const { from, to } = normalizeRange(args?.from, args?.to);
  const type = args?.type ? normalizeType(args.type) : null;
  const category = typeof args?.category === 'string' && args.category.trim() ? args.category.trim() : null;
  const status = args?.status ? String(args.status).trim().toLowerCase() : null;
  if (status && !LEDGER_STATUSES.includes(status)) throw new Error('Situação inválida (paga ou não paga)');
  const dateBasis = args?.dateBasis ? String(args.dateBasis).trim().toLowerCase() : 'due';
  if (!LEDGER_DATE_BASES.includes(dateBasis)) throw new Error('Base de data inválida');
  return { from, to, type, category, status, dateBasis };
}

/** Saldo acumulado: recebe as linhas em ordem cronológica (mais antiga primeiro). */
export function withRunningBalance(rows) {
  let acc = 0;
  return rows.map((r) => {
    const a = r.is_transfer ? 0 : Number(r.amount) || 0; // transferência não move o saldo do período
    acc = roundMoney(acc + (r.type === 'income' ? a : -a));
    return { ...r, balance: acc };
  });
}

/** Saldo de uma conta: receitas pagas − despesas pagas vinculadas a ela. */
export function bankAccountBalance(rows) {
  return ledgerTotals(rows).balance;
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
