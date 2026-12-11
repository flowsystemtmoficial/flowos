/** Formata dígitos como moeda BRL enquanto o usuário digita (ex.: 35000 → 350,00). */
export function formatBrlCurrencyInput(raw: string): string {
  const digits = raw.replace(/\D/g, "");
  if (!digits) return "";

  const value = Number.parseInt(digits, 10) / 100;
  return value.toLocaleString("pt-BR", {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  });
}

/** Converte valor formatado em número (reais). */
export function parseBrlCurrencyInput(formatted: string): number {
  const digits = formatted.replace(/\D/g, "");
  if (!digits) return 0;
  return Number.parseInt(digits, 10) / 100;
}

/** Formata número em reais para exibição no input. */
export function formatBrlCurrencyFromNumber(value: number): string {
  if (!Number.isFinite(value) || value <= 0) return "";
  return value.toLocaleString("pt-BR", {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  });
}

/** Formata dígitos como reais inteiros enquanto o usuário digita (ex.: 10000 → 10.000). */
export function formatBrlWholeReaisInput(raw: string): string {
  const digits = raw.replace(/\D/g, "");
  if (!digits) return "";
  return Number.parseInt(digits, 10).toLocaleString("pt-BR");
}

/** Converte valor formatado em reais inteiros. */
export function parseBrlWholeReaisInput(formatted: string): number {
  const digits = formatted.replace(/\D/g, "");
  if (!digits) return 0;
  return Number.parseInt(digits, 10);
}
