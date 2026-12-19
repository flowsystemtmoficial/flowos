// Notas de entrada: compra de insumos que dá entrada no estoque e recalcula o custo médio.
import { normalizeDay, roundMoney } from './driver_settlement.js';
import { normalizeQty, roundQty } from './ingredients.js';
import { brazilToday } from './coupon_rules.js';

export const MAX_ENTRY_ITEMS = 100;

/** Valida a nota: ao menos um item, sem ingrediente repetido, quantidade > 0 e custo >= 0. */
export function normalizeEntry(args) {
  const number = typeof args?.number === 'string' ? args.number.replace(/\s+/g, ' ').trim() : '';
  if (number.length > 30) throw new Error('O número da nota deve ter até 30 caracteres');
  const notes = typeof args?.notes === 'string' ? args.notes.replace(/\s+/g, ' ').trim() : '';
  if (notes.length > 300) throw new Error('As observações devem ter até 300 caracteres');
  const items = normalizeEntryItems(args?.items);
  return {
    number,
    notes,
    supplierId: args?.supplierId ? String(args.supplierId) : null,
    issueDate: args?.issueDate ? normalizeDay(args.issueDate, 'Data da nota') : brazilToday(),
    items,
    total: entryTotal(items),
  };
}

/** Itens de nota ou ordem: ao menos um, sem ingrediente repetido, quantidade > 0 e custo >= 0. */
export function normalizeEntryItems(rawItems) {
  const raw = Array.isArray(rawItems) ? rawItems : [];
  if (raw.length === 0) throw new Error('Inclua ao menos um item na nota');
  if (raw.length > MAX_ENTRY_ITEMS) throw new Error(`A nota pode ter até ${MAX_ENTRY_ITEMS} itens`);
  const seen = new Set();
  return raw.map((r) => {
    const ingredientId = String(r?.ingredientId ?? '').trim();
    if (!ingredientId) throw new Error('Ingrediente inválido na nota');
    if (seen.has(ingredientId)) throw new Error('Ingrediente repetido na nota');
    seen.add(ingredientId);
    const quantity = normalizeQty(r?.quantity, 'Quantidade');
    if (quantity <= 0) throw new Error('A quantidade de cada item deve ser maior que zero');
    const unitCost = r?.unitCost === undefined || r?.unitCost === '' ? 0 : normalizeQty(r.unitCost, 'Custo unitário');
    return { ingredientId, quantity, unitCost };
  });
}

export function entryTotal(items) {
  return roundMoney(items.reduce((s, i) => s + i.quantity * i.unitCost, 0));
}

/** Custo médio ponderado depois da compra. Sem saldo positivo, vale o custo da compra. */
export function weightedCost(stock, cost, quantity, unitCost) {
  const s = Number(stock) || 0;
  if (s <= 0) return roundQty(unitCost);
  const total = s + quantity;
  return roundQty((s * (Number(cost) || 0) + quantity * unitCost) / total);
}
