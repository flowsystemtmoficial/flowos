import { AsyncLocalStorage } from 'node:async_hooks';

// Dados da venda feita offline, válidos só durante o reenvio pela fila do PDV:
// há quanto tempo ela aconteceu (ageMs) e quem a fez (operator).
export const offlineContext = new AsyncLocalStorage();

export const offlineAgeMs = () => offlineContext.getStore()?.ageMs ?? null;

export const offlineOperator = () => offlineContext.getStore()?.operator ?? null;

const MAX_AGE_MS = 7 * 24 * 60 * 60 * 1000;

/** Idade da operação em ms; null se ausente ou fora do intervalo aceito (usa a hora do servidor). */
export function ageFromOccurredAt(occurredAt, now = Date.now()) {
  const age = now - Number(occurredAt);
  return Number.isFinite(age) && age > 0 && age <= MAX_AGE_MS ? Math.round(age) : null;
}

/** Falha de infraestrutura do banco: vale a pena tentar de novo em vez de recusar. */
export function isTransientDbError(err) {
  const code = String(err?.code || '');
  return /^(08|53|57|40)[0-9A-Z]{3}$/.test(code)
    || ['ECONNREFUSED', 'ECONNRESET', 'ETIMEDOUT', 'EPIPE'].includes(code)
    || /Connection terminated|timeout exceeded when trying to connect/i.test(err?.message || '');
}
