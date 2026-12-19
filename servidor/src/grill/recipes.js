// Ficha técnica: ingredientes e quantidades de cada produto, com custo e margem.
import { roundMoney } from './driver_settlement.js';
import { normalizeQty } from './ingredients.js';

export const MAX_RECIPE_ITEMS = 60;

/** Valida a ficha: lista de {ingredientId, quantity > 0} sem ingrediente repetido. Lista vazia limpa a ficha. */
export function normalizeRecipe(args) {
  const menuItemId = String(args?.menuItemId ?? '').trim();
  if (!menuItemId) throw new Error('Produto inválido');
  const raw = Array.isArray(args?.items) ? args.items : [];
  if (raw.length > MAX_RECIPE_ITEMS) throw new Error(`A ficha pode ter até ${MAX_RECIPE_ITEMS} ingredientes`);
  const seen = new Set();
  const items = raw.map((r) => {
    const ingredientId = String(r?.ingredientId ?? '').trim();
    if (!ingredientId) throw new Error('Ingrediente inválido na ficha');
    if (seen.has(ingredientId)) throw new Error('Ingrediente repetido na ficha');
    seen.add(ingredientId);
    const quantity = normalizeQty(r?.quantity, 'Quantidade');
    if (quantity <= 0) throw new Error('A quantidade de cada ingrediente deve ser maior que zero');
    return { ingredientId, quantity };
  });
  return { menuItemId, items };
}

/** Custo da ficha: soma de quantidade x custo unitário de cada ingrediente. */
export function recipeCost(lines) {
  return roundMoney(lines.reduce((s, l) => s + (Number(l.quantity) || 0) * (Number(l.unit_cost ?? l.unitCost) || 0), 0));
}

/** Lucro e margem (% sobre o preço de venda). Sem preço, margem 0. */
export function marginOf(price, cost) {
  const p = Number(price) || 0;
  const c = Number(cost) || 0;
  const profit = roundMoney(p - c);
  return { profit, marginPercent: p > 0 ? Math.round((profit / p) * 1000) / 10 : 0 };
}

/**
 * Estoque estimado do produto em porções: o menor (estoque ÷ quantidade) entre os ingredientes da ficha.
 * Sem ficha o estoque não é controlado.
 */
export function estimatedStock(ingredientCount, minPortions) {
  if (!(Number(ingredientCount) > 0) || minPortions === null || minPortions === undefined) {
    return { stockControlled: false, stock: 0 };
  }
  const n = Number(minPortions);
  return { stockControlled: true, stock: Number.isFinite(n) ? Math.floor(n * 1000) / 1000 : 0 };
}
