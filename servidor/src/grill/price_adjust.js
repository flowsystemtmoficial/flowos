// Alteração de preços em lote do cardápio do GrillFlow.
import { isStoreAdminRole } from './store_admin.js';

export const MAX_BULK_PRICE_ITEMS = 500;

/** Só administradores alteram preços em lote. */
export function canBulkEditPrices(role) {
  return isStoreAdminRole(role);
}

/**
 * Valida a lista enviada pelo app. Dois formatos:
 *  - { id, preco }: preço-base de um produto;
 *  - { groupId, optionNome, preco }: preço de uma opção (variação) de um grupo global.
 * Preço precisa ser número finito, >= 0 no produto e > 0 na variação (arredondado a centavos);
 * repetidos valem pelo último.
 * Retorna os itens de produto primeiro e depois as opções de grupo.
 */
export function normalizeBulkPrices(input) {
  if (!Array.isArray(input) || input.length === 0) throw new Error('Nenhum preço para alterar');
  if (input.length > MAX_BULK_PRICE_ITEMS) throw new Error('Itens demais em uma única alteração');

  const byId = new Map();
  const byOption = new Map();
  for (const raw of input) {
    const preco = Number(raw?.preco);
    const groupId = typeof raw?.groupId === 'string' ? raw.groupId.trim() : '';
    if (groupId) {
      const optionNome = typeof raw?.optionNome === 'string' ? raw.optionNome.trim() : '';
      if (!optionNome) throw new Error('Variação inválida');
      // Variação substitui o preço do produto, então zero não vale.
      if (!Number.isFinite(preco) || Math.round(preco * 100) <= 0) throw new Error('Preço inválido');
      byOption.set(JSON.stringify([groupId, optionNome.toLowerCase()]), {
        groupId,
        optionNome,
        preco: Math.round(preco * 100) / 100,
      });
      continue;
    }
    const id = typeof raw?.id === 'string' ? raw.id.trim() : '';
    if (!id) throw new Error('Item inválido');
    if (!Number.isFinite(preco) || preco < 0) throw new Error('Preço inválido');
    byId.set(id, Math.round(preco * 100) / 100);
  }
  return [...[...byId].map(([id, preco]) => ({ id, preco })), ...byOption.values()];
}

/**
 * Aplica as alterações de opções aos grupos globais (linhas de grill_option_groups).
 * Retorna só os grupos que mudaram: [{ id, opcoes, produtoIds }]. Opção/grupo inexistente lança erro.
 */
export function applyOptionPriceChanges(groups, changes) {
  const byGroup = new Map();
  for (const c of changes) {
    if (!byGroup.has(c.groupId)) byGroup.set(c.groupId, []);
    byGroup.get(c.groupId).push(c);
  }

  const out = [];
  for (const [groupId, list] of byGroup) {
    const group = groups.find((g) => String(g.id) === groupId);
    if (!group) throw new Error('Grupo de variações não encontrado.');
    const opcoes = (group.opcoes || []).map((o) => ({ ...o }));
    for (const c of list) {
      const target = opcoes.find((o) => String(o.nome).trim().toLowerCase() === c.optionNome.toLowerCase());
      if (!target) throw new Error(`Variação "${c.optionNome}" não encontrada.`);
      target.preco = c.preco;
    }
    out.push({ id: group.id, opcoes, produtoIds: (group.produtoIds || []).map(String) });
  }
  return out;
}
