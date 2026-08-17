/** Fuso padrão das academias (evita UTC marcar o dia errado à noite no Brasil). */
export const BRAZIL_TIME_ZONE = "America/Sao_Paulo";

/** Data civil YYYY-MM-DD no fuso informado (en-CA → ISO). */
export function getCalendarDateISO(date = new Date(), timeZone: string = BRAZIL_TIME_ZONE): string {
  return new Intl.DateTimeFormat("en-CA", { timeZone }).format(date);
}

export function isValidCalendarDateString(iso: string): boolean {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(iso);
  if (!match) return false;
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  if (month < 1 || month > 12 || day < 1 || day > 31) return false;
  const parsed = new Date(year, month - 1, day);
  return (
    parsed.getFullYear() === year && parsed.getMonth() === month - 1 && parsed.getDate() === day
  );
}

/** Compara datas ISO (YYYY-MM-DD) sem ambiguidade de fuso. */
export function isCalendarDateBefore(a: string, b: string): boolean {
  return a < b;
}

/** Normaliza dueDate (YYYY-MM-DD ou ISO) para data civil. */
export function normalizeCalendarDateIso(value: string): string {
  const match = /^(\d{4}-\d{2}-\d{2})/.exec(value.trim());
  return match?.[1] ?? value.slice(0, 10);
}

/** Dias corridos após o vencimento (0 se ainda não venceu). */
export function calendarDaysPastDue(
  dueDateIso: string,
  todayIso: string = getCalendarDateISO(),
): number {
  const due = normalizeCalendarDateIso(dueDateIso);
  if (todayIso <= due) return 0;
  const [y1, m1, d1] = due.split("-").map(Number);
  const [y2, m2, d2] = todayIso.split("-").map(Number);
  const start = Date.UTC(y1, m1 - 1, d1);
  const end = Date.UTC(y2, m2 - 1, d2);
  return Math.floor((end - start) / (1000 * 60 * 60 * 24));
}

/** Só considera inadimplente após N dias corridos do vencimento (padrão: 3). */
export const LATE_GRACE_DAYS = 3;

export function isLateByDueDate(
  dueDate: string,
  now: Date = new Date(),
  graceDays: number = LATE_GRACE_DAYS,
): boolean {
  const today = getCalendarDateISO(now);
  return calendarDaysPastDue(dueDate, today) >= graceDays;
}

/** Desloca uma data ISO em dias (negativo = passado). */
export function shiftCalendarDateISO(iso: string, dayDelta: number): string {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(iso);
  if (!match) return iso;
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  const shifted = new Date(year, month - 1, day);
  shifted.setDate(shifted.getDate() + dayDelta);
  const y = shifted.getFullYear();
  const m = String(shifted.getMonth() + 1).padStart(2, "0");
  const d = String(shifted.getDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

/** Pacote de diárias: permite pagar aulas dos últimos N dias (ex.: treino de ontem). */
export const PACK_SESSION_MAX_PAST_DAYS = 60;

export function getPackSessionMinDate(timeZone: string = BRAZIL_TIME_ZONE): string {
  return shiftCalendarDateISO(
    getCalendarDateISO(new Date(), timeZone),
    -PACK_SESSION_MAX_PAST_DAYS,
  );
}
