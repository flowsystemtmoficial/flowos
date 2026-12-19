// Ordem de compra: pedido de insumos a um fornecedor (rascunho -> enviada -> recebida).
import { normalizeDay } from './driver_settlement.js';
import { entryTotal, normalizeEntryItems } from './stock_entries.js';

export const ORDER_STATUSES = ['rascunho', 'enviada', 'recebida', 'cancelada'];
const TRANSITIONS = { rascunho: ['enviada', 'cancelada'], enviada: ['recebida', 'cancelada'], recebida: [], cancelada: [] };

export function canTransition(from, to) {
  return (TRANSITIONS[from] ?? []).includes(to);
}

export function assertTransition(from, to) {
  if (!canTransition(from, to)) throw new Error(`Não é possível passar a ordem de "${from}" para "${to}"`);
}

/** Valida a ordem: fornecedor obrigatório, itens como na nota de entrada, previsão de entrega opcional. */
export function normalizePurchaseOrder(args) {
  const supplierId = args?.supplierId ? String(args.supplierId).trim() : '';
  if (!supplierId) throw new Error('Escolha o fornecedor da ordem de compra');
  const notes = typeof args?.notes === 'string' ? args.notes.replace(/\s+/g, ' ').trim() : '';
  if (notes.length > 300) throw new Error('As observações devem ter até 300 caracteres');
  const items = normalizeEntryItems(args?.items);
  return {
    supplierId,
    notes,
    expectedDate: args?.expectedDate ? normalizeDay(args.expectedDate, 'Previsão de entrega') : null,
    items,
    total: entryTotal(items),
  };
}

/** Ordem recebida vira os argumentos de uma nota de entrada. */
export function entryFromOrder(order, items, today) {
  return {
    number: `OC-${order.order_number}`,
    notes: `Recebimento da ordem de compra ${order.order_number}`,
    supplierId: order.supplier_id ? String(order.supplier_id) : null,
    issueDate: today,
    items: items.map((i) => ({ ingredientId: String(i.ingredient_id), quantity: Number(i.quantity), unitCost: Number(i.unit_cost) })),
  };
}
