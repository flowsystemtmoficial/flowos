// Taxa de serviço da casa. 0% é um valor válido: o padrão de 10% só vale quando nada foi gravado.

export const DEFAULT_SERVICE_FEE_PERCENT = 10;

/** Valor do banco (NUMERIC chega como texto) → número. */
export function readServiceFeePercent(stored) {
  return stored == null ? DEFAULT_SERVICE_FEE_PERCENT : Number(stored);
}

/** Valor vindo do app: null quando não informado (mantém o gravado). */
export function parseServiceFeePercent(raw) {
  if (raw == null) return null;
  const n = typeof raw === 'string' && !raw.trim() ? NaN : Number(raw);
  if (!Number.isFinite(n) || n < 0 || n > 100) {
    throw new Error('A taxa de serviço deve ficar entre 0 e 100%.');
  }
  return n;
}
