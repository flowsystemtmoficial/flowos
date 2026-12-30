// Regras da abertura de caixa (sem banco: o handler só aplica o resultado).

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MAX_OFFLINE_AGE_MS = 7 * 24 * 60 * 60 * 1000;
const CLOCK_SKEW_MS = 5 * 60 * 1000;
const cents = (value) => Math.round(value * 100) / 100;

/** Índice único (ver ensureGrillSyncSchema): um caixa aberto por loja e operador. */
export const OPEN_CAIXA_INDEX = 'idx_grill_caixa_one_open_per_operator';
export const CAIXA_JA_ABERTO_MSG = 'Você já tem uma frente de caixa aberta.';

/** Troca a violação do índice (duas aberturas ao mesmo tempo) pela mensagem do operador. */
export function translateOpenCaixaError(err) {
  if (err?.code === '23505' && err.constraint === OPEN_CAIXA_INDEX) return new Error(CAIXA_JA_ABERTO_MSG);
  return err;
}

/** Id gerado pelo PDV (para o mesmo caixa ser reconhecido no sync); inválido vira null. */
export function normalizeCaixaId(raw) {
  return typeof raw === 'string' && UUID_RE.test(raw) ? raw.toLowerCase() : null;
}

/** Hora em que o PDV abriu o caixa (ms). Futura ou com mais de 7 dias vira null: vale a hora do servidor. */
export function normalizeOpenedAt(raw, now = Date.now()) {
  const ms = Number(raw);
  if (!Number.isFinite(ms) || ms <= 0) return null;
  if (ms > now + CLOCK_SKEW_MS || now - ms > MAX_OFFLINE_AGE_MS) return null;
  return ms;
}

/**
 * Compara o valor de abertura com o que ficou no último caixa fechado:
 * o dinheiro contado no fechamento ou, sem contagem, o saldo do sistema.
 */
export function openingComparison(amount, lastClosed) {
  if (!lastClosed) return { previousBalance: null, openingDifference: null };
  const list = Array.isArray(lastClosed.closing_counted) ? lastClosed.closing_counted : [];
  const cash = list.find((c) => String(c?.method ?? '').toLowerCase() === 'dinheiro');
  const previous = cents(Number(cash ? cash.amount : lastClosed.current_balance) || 0);
  return { previousBalance: previous, openingDifference: cents(amount - previous) };
}
