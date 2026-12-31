// Contas a pagar do GrillFlow: despesas com vencimento, pagas total ou parcialmente.
import { normalizeDay, normalizeMoney, roundMoney } from './driver_settlement.js';

export const PAYABLE_STATUS_FILTERS = ['todos', 'aberto', 'vencido', 'pago'];
const LIMITS = { description: 120, category: 60, notes: 300 };

function text(value, field, label) {
  const s = typeof value === 'string' ? value.replace(/\s+/g, ' ').trim() : '';
  if (s.length > LIMITS[field]) throw new Error(`${label} deve ter até ${LIMITS[field]} caracteres`);
  return s;
}

/** Valida a conta recebida do app. `supplierId` é conferido no handler (precisa existir na loja). */
export function normalizePayable(args) {
  const description = text(args?.description, 'description', 'Descrição');
  if (!description) throw new Error('Informe a descrição da conta');
  const amount = normalizeMoney(args?.amount, 'Valor');
  if (amount <= 0) throw new Error('O valor da conta deve ser maior que zero');
  return {
    description,
    amount,
    dueDate: normalizeDay(args?.dueDate, 'Vencimento'),
    category: text(args?.category, 'category', 'Categoria'),
    notes: text(args?.notes, 'notes', 'Observações'),
    supplierId: args?.supplierId ? String(args.supplierId) : null,
  };
}

export function remaining(row) {
  return roundMoney(Number(row.amount) - Number(row.amount_paid ?? 0));
}

/** pago | vencido (aberta e vencimento antes de hoje) | aberto. `today` e due_date em YYYY-MM-DD. */
export function payableStatus(row, today) {
  if (remaining(row) <= 0) return 'pago';
  return row.due_date < today ? 'vencido' : 'aberto';
}

export function matchesPayableFilter(row, filter, today) {
  const f = String(filter ?? 'todos').toLowerCase();
  if (!PAYABLE_STATUS_FILTERS.includes(f)) throw new Error('Filtro de status inválido');
  if (f === 'todos') return true;
  const status = payableStatus(row, today);
  // "Em aberto" inclui as vencidas: ainda há saldo a pagar.
  return f === 'aberto' ? status !== 'pago' : status === f;
}

/** Data do pagamento: vazia = hoje; não pode ser futura. */
export function normalizePaymentDay(value, today) {
  if (value === undefined || value === null || value === '') return today;
  const day = normalizeDay(value, 'Data do pagamento');
  if (day > today) throw new Error('A data do pagamento não pode ser no futuro');
  return day;
}

/** Valor do pagamento: > 0 e no máximo o saldo. */
export function validatePayment(row, amount) {
  const value = normalizeMoney(amount, 'Valor do pagamento');
  const rest = remaining(row);
  if (rest <= 0) throw new Error('Esta conta já está paga');
  if (value <= 0) throw new Error('Informe o valor do pagamento');
  if (value > rest) throw new Error(`O valor passa do saldo da conta (R$ ${rest.toFixed(2).replace('.', ',')})`);
  return value;
}
