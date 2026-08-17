/** Fuso padrão para competência de mensalidades (Brasil). */
export const BR_TIMEZONE = "America/Sao_Paulo";

/** Mês de referência YYYY-MM no fuso informado (padrão: São Paulo). */
export function getReferenceMonthInTimeZone(
  date: Date = new Date(),
  timeZone: string = BR_TIMEZONE,
): string {
  const parts = new Intl.DateTimeFormat("en-CA", {
    timeZone,
    year: "numeric",
    month: "2-digit",
  }).formatToParts(date);
  const year = parts.find((p) => p.type === "year")?.value ?? "1970";
  const month = parts.find((p) => p.type === "month")?.value ?? "01";
  return `${year}-${month}`;
}

export function getCurrentReferenceMonth(now = new Date()): string {
  return getReferenceMonthInTimeZone(now);
}

/** Dia civil (1–31) no fuso informado. */
export function getCalendarDayInTimeZone(
  date: Date = new Date(),
  timeZone: string = BR_TIMEZONE,
): number {
  const day = new Intl.DateTimeFormat("en-US", {
    timeZone,
    day: "numeric",
  }).format(date);
  return parseInt(day, 10);
}

/** Mês anterior a YYYY-MM. */
export function getPreviousReferenceMonth(referenceMonth: string): string {
  const [y, m] = referenceMonth.split("-").map(Number);
  const monthIndex = m - 1;
  const prev = new Date(Date.UTC(y, monthIndex - 1, 1));
  return `${prev.getUTCFullYear()}-${String(prev.getUTCMonth() + 1).padStart(2, "0")}`;
}

/** Mês seguinte a YYYY-MM. */
export function getNextReferenceMonth(referenceMonth: string): string {
  const [y, m] = referenceMonth.split("-").map(Number);
  const monthIndex = m - 1;
  const next = new Date(Date.UTC(y, monthIndex + 1, 1));
  return `${next.getUTCFullYear()}-${String(next.getUTCMonth() + 1).padStart(2, "0")}`;
}

/** Extrai o dia (1–31) de uma data ISO YYYY-MM-DD. */
export function extractDueDayFromIsoDate(isoDate?: string): number | undefined {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(isoDate?.trim() ?? "");
  if (!match) return undefined;
  const day = parseInt(match[3], 10);
  if (Number.isNaN(day)) return undefined;
  return Math.min(31, Math.max(1, day));
}

/** Dia de vencimento: prioriza a cobrança do mês, senão o cadastro do aluno. */
export function resolveMonthlyDueDay(dueDateIso?: string, fallbackDueDay?: number): number {
  return (
    extractDueDayFromIsoDate(dueDateIso) ??
    Math.min(31, Math.max(1, Math.floor(fallbackDueDay ?? 1)))
  );
}

/** Data de vencimento mensal YYYY-MM-DD para competência e dia de vencimento. */
export function buildMonthlyDueDate(referenceMonth: string, dueDay: number): string {
  const clamped = Math.min(31, Math.max(1, Math.floor(dueDay)));
  return `${referenceMonth}-${String(clamped).padStart(2, "0")}`;
}

/**
 * Primeira competência mensal de um aluno novo: se o cadastro ocorreu após o
 * dia de vencimento, a cobrança inicial é no mês seguinte.
 */
export function resolveFirstMonthlyReferenceMonth(
  anchorDate: Date = new Date(),
  dueDay: number = 1,
): string {
  const referenceMonth = getCurrentReferenceMonth(anchorDate);
  const todayDay = getCalendarDayInTimeZone(anchorDate);
  const clampedDueDay = Math.min(31, Math.max(1, Math.floor(dueDay)));
  if (todayDay > clampedDueDay) {
    return getNextReferenceMonth(referenceMonth);
  }
  return referenceMonth;
}
