// Ingredientes e insumos do GrillFlow: cadastro, grupos e movimentação de estoque.
export const INGREDIENT_UNITS = ['un', 'kg', 'g', 'l', 'ml', 'cx'];
export const ADJUST_MODES = ['entrada', 'saida', 'ajuste'];
const LIMITS = { name: 100, group: 60, notes: 200 };

export function roundQty(n) {
  return Math.round((Number(n) + Number.EPSILON) * 1000) / 1000;
}

/** Quantidade não negativa com até 3 casas (kg/l pedem fração). */
export function normalizeQty(value, label) {
  const n = typeof value === 'string' ? Number(value.replace(',', '.')) : Number(value);
  if (!Number.isFinite(n) || n < 0) throw new Error(`${label} inválido`);
  if (n > 9999999) throw new Error(`${label} muito grande`);
  return roundQty(n);
}

function text(value, field, label) {
  const s = typeof value === 'string' ? value.replace(/\s+/g, ' ').trim() : '';
  if (s.length > LIMITS[field]) throw new Error(`${label} deve ter até ${LIMITS[field]} caracteres`);
  return s;
}

export function normalizeIngredientGroup(args) {
  const name = text(args?.name, 'group', 'Nome');
  if (!name) throw new Error('Informe o nome do grupo');
  const parentId = args?.parentId ? String(args.parentId) : null;
  const composesCmv = args?.composesCmv === undefined || args?.composesCmv === null ? true : args.composesCmv === true;
  return { name, parentId, composesCmv };
}

/**
 * Impede ciclos na árvore: o novo pai não pode ser o próprio grupo nem um descendente dele.
 * `groups` = [{ id, parentId }] da organização.
 */
export function assertValidParent(groups, id, parentId) {
  if (!parentId) return;
  if (id && String(id) === String(parentId)) throw new Error('Um grupo não pode ser subgrupo dele mesmo');
  const byId = new Map(groups.map((g) => [String(g.id), g.parentId ? String(g.parentId) : null]));
  if (!byId.has(String(parentId))) throw new Error('Grupo pai não encontrado');
  let cur = String(parentId);
  const seen = new Set();
  while (cur && !seen.has(cur)) {
    if (id && cur === String(id)) throw new Error('Um grupo não pode ser subgrupo de um descendente dele');
    seen.add(cur);
    cur = byId.get(cur) ?? null;
  }
}

export function normalizeIngredient(args) {
  const name = text(args?.name, 'name', 'Nome');
  if (!name) throw new Error('Informe o nome do ingrediente');
  const unit = String(args?.unit ?? 'un').trim().toLowerCase();
  if (!INGREDIENT_UNITS.includes(unit)) throw new Error('Unidade inválida');
  const cost = args?.cost === undefined || args?.cost === null || args?.cost === '' ? 0 : normalizeQty(args.cost, 'Custo');
  return {
    name,
    unit,
    groupId: args?.groupId ? String(args.groupId) : null,
    supplierId: args?.supplierId ? String(args.supplierId) : null,
    minStock: args?.minStock === undefined || args?.minStock === '' ? 0 : normalizeQty(args.minStock, 'Estoque mínimo'),
    cost,
  };
}

/** zerado (<= 0) | baixo (<= mínimo, com mínimo definido) | ok */
export function stockLevel(row) {
  const cur = Number(row.current_stock) || 0;
  const min = Number(row.min_stock) || 0;
  if (cur <= 0) return 'zerado';
  if (min > 0 && cur <= min) return 'baixo';
  return 'ok';
}

/**
 * Converte o pedido de movimentação em variação (delta) do estoque.
 * entrada/saida: quantity > 0; ajuste: quantity é o novo saldo (>= 0). Saída não deixa o saldo negativo.
 */
export function stockDelta(current, args) {
  const mode = String(args?.mode ?? '').trim().toLowerCase();
  if (!ADJUST_MODES.includes(mode)) throw new Error('Tipo de movimentação inválido');
  const qty = normalizeQty(args?.quantity, 'Quantidade');
  const cur = Number(current) || 0;
  let delta;
  if (mode === 'entrada') delta = qty;
  else if (mode === 'saida') {
    if (qty > cur) throw new Error('Estoque insuficiente para esta saída');
    delta = -qty;
  } else delta = roundQty(qty - cur);
  if (mode !== 'ajuste' && qty <= 0) throw new Error('Informe a quantidade');
  if (delta === 0) throw new Error('A movimentação não altera o estoque');
  const notes = text(args?.notes, 'notes', 'Observação');
  return { mode, delta: roundQty(delta), balance: roundQty(cur + delta), notes };
}
