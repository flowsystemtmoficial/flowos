import {
  getPackSessionMinDate,
  isCalendarDateBefore,
  isValidCalendarDateString,
  PACK_SESSION_MAX_PAST_DAYS,
} from "./calendarDate";

export const MIN_PACK_SESSIONS = 2;
export const MAX_PACK_SESSIONS = 12;
const DATE_ISO_REGEX = /^\d{4}-\d{2}-\d{2}$/;

/** Valida e ordena datas ISO de um pacote de diárias. */
export function validatePackSessionDates(dates: string[]): string[] {
  if (dates.length < MIN_PACK_SESSIONS) {
    throw new Error(`Informe pelo menos ${MIN_PACK_SESSIONS} datas de aula.`);
  }
  if (dates.length > MAX_PACK_SESSIONS) {
    throw new Error(`O pacote permite no máximo ${MAX_PACK_SESSIONS} aulas.`);
  }

  const minDate = getPackSessionMinDate();
  const unique = [...new Set(dates.map((d) => d.trim()))];

  if (unique.length !== dates.length) {
    throw new Error("Remova datas duplicadas do pacote.");
  }

  for (const date of unique) {
    if (!DATE_ISO_REGEX.test(date)) {
      throw new Error(`Data inválida: ${date}. Use o formato AAAA-MM-DD.`);
    }
    if (!isValidCalendarDateString(date)) {
      throw new Error(`Data inválida: ${date}.`);
    }
    if (isCalendarDateBefore(date, minDate)) {
      throw new Error(
        `Cada data deve estar nos últimos ${PACK_SESSION_MAX_PAST_DAYS} dias ou no futuro.`,
      );
    }
  }

  return unique.sort();
}
