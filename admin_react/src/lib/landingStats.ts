export type HeroStatSource = "activeStudents" | "yearsSinceFounded";

export type HeroStat = {
  value: string;
  label: string;
  source?: HeroStatSource;
};

const ACTIVE_STUDENTS_LABEL = /alunos?\s*ativos/i;
const YEARS_SINCE_FOUNDED_LABEL = /anos?\s*(de\s*)?hist[oó]ria/i;

export const MIN_FOUNDED_YEAR = 1980;

export function getCurrentYear(): number {
  return new Date().getFullYear();
}

export function parseFoundedYearInput(value: string): number | null {
  const trimmed = value.trim();
  if (!trimmed) return null;
  const year = Number.parseInt(trimmed, 10);
  if (!Number.isInteger(year)) return null;
  return year;
}

export function validateFoundedYearInput(
  value: string,
  nowYear = getCurrentYear(),
): { ok: true; year: number } | { ok: false; message: string } {
  const year = parseFoundedYearInput(value);
  if (year === null) {
    return { ok: false, message: "Informe o ano de abertura do Unidade." };
  }
  if (year < MIN_FOUNDED_YEAR || year > nowYear) {
    return {
      ok: false,
      message: `O ano deve estar entre ${MIN_FOUNDED_YEAR} e ${nowYear}.`,
    };
  }
  return { ok: true, year };
}

export function yearsSinceFounded(foundedYear: number, nowYear = getCurrentYear()): number {
  return Math.max(0, nowYear - foundedYear);
}

export function formatYearsOfHistory(foundedYear: number, nowYear = getCurrentYear()): string {
  const years = yearsSinceFounded(foundedYear, nowYear);
  const display = years === 0 ? 1 : years;
  return `${display}+`;
}

export function isActiveStudentsStat(stat: { label: string; source?: string }): boolean {
  return stat.source === "activeStudents" || ACTIVE_STUDENTS_LABEL.test(stat.label);
}

export function isYearsSinceFoundedStat(stat: { label: string; source?: string }): boolean {
  return stat.source === "yearsSinceFounded" || YEARS_SINCE_FOUNDED_LABEL.test(stat.label);
}

export function normalizeHeroStatsForSave(stats: HeroStat[]): HeroStat[] {
  return stats.map((stat) => {
    if (isActiveStudentsStat(stat)) {
      return {
        ...stat,
        source: "activeStudents",
        value: "0",
      };
    }
    if (isYearsSinceFoundedStat(stat)) {
      return {
        ...stat,
        source: "yearsSinceFounded",
        value: "0+",
      };
    }
    return stat;
  });
}
