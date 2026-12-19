// Histórico de movimentações de estoque (ingredientes e produtos) do GrillFlow.
import { normalizeRange } from './driver_settlement.js';

export const MOVEMENT_KINDS = ['todos', 'ingrediente', 'produto'];

export function normalizeMovementFilter(args) {
  const { from, to } = normalizeRange(args?.from, args?.to);
  const kind = String(args?.kind ?? 'todos').trim().toLowerCase() || 'todos';
  if (!MOVEMENT_KINDS.includes(kind)) throw new Error('Tipo de item inválido');
  const type = typeof args?.type === 'string' && args.type.trim() ? args.type.trim().toLowerCase().slice(0, 50) : null;
  const search = typeof args?.search === 'string' && args.search.trim() ? args.search.trim().slice(0, 100) : null;
  return { from, to, kind, type, search };
}

/** Quantidade de entradas (variação positiva) e saídas (negativa); unidades diferentes não se somam. */
export function movementCounts(rows) {
  let entries = 0;
  let exits = 0;
  for (const r of rows) {
    const q = Number(r.quantity) || 0;
    if (q > 0) entries += 1;
    else if (q < 0) exits += 1;
  }
  return { entries, exits };
}
