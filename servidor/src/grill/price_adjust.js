// Alteração de preços em lote do cardápio do GrillFlow.
import { isStoreAdminRole } from './store_admin.js';

export const MAX_BULK_PRICE_ITEMS = 500;

/** Só administradores alteram preços em lote. */
export function canBulkEditPrices(role) {
  return isStoreAdminRole(role);
}

/**
 * Valida a lista [{ id, preco }] enviada pelo app.
 * Preço precisa ser número finito >= 0 (arredondado a centavos); ids repetidos valem pelo último.
 */
export function normalizeBulkPrices(input) {
  if (!Array.isArray(input) || input.length === 0) throw new Error('Nenhum preço para alterar');
  if (input.length > MAX_BULK_PRICE_ITEMS) throw new Error('Itens demais em uma única alteração');

  const byId = new Map();
  for (const raw of input) {
    const id = typeof raw?.id === 'string' ? raw.id.trim() : '';
    if (!id) throw new Error('Item inválido');
    const preco = Number(raw?.preco);
    if (!Number.isFinite(preco) || preco < 0) throw new Error('Preço inválido');
    byId.set(id, Math.round(preco * 100) / 100);
  }
  return [...byId].map(([id, preco]) => ({ id, preco }));
}
