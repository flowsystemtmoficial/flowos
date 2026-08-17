import { v } from "convex/values";
import type { Id } from "../_generated/dataModel";
import type { QueryCtx } from "../_generated/server";

export const heroStatSourceValidator = v.union(
  v.literal("activeStudents"),
  v.literal("yearsSinceFounded"),
);

export const heroStatValidator = v.object({
  value: v.string(),
  label: v.string(),
  source: v.optional(heroStatSourceValidator),
});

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

export function validateFoundedYear(year: number, nowYear = getCurrentYear()): void {
  if (!Number.isInteger(year) || year < MIN_FOUNDED_YEAR || year > nowYear) {
    throw new Error(`Informe um ano de abertura entre ${MIN_FOUNDED_YEAR} e ${nowYear}.`);
  }
}

export function yearsSinceFounded(foundedYear: number, nowYear = getCurrentYear()): number {
  return Math.max(0, nowYear - foundedYear);
}

/** Ex.: 0 anos → "1+", 12 anos → "12+" */
export function formatYearsOfHistory(foundedYear: number, nowYear = getCurrentYear()): string {
  const years = yearsSinceFounded(foundedYear, nowYear);
  const display = years === 0 ? 1 : years;
  return `${display}+`;
}

export function isActiveStudentsStat(stat: { label: string; source?: string }): boolean {
  return stat.source === "activeStudents" || ACTIVE_STUDENTS_LABEL.test(stat.label);
}

export function heroStatsNeedActiveCount(stats: HeroStat[] | undefined): boolean {
  return stats?.some(isActiveStudentsStat) ?? false;
}

export function isYearsSinceFoundedStat(stat: { label: string; source?: string }): boolean {
  return stat.source === "yearsSinceFounded" || YEARS_SINCE_FOUNDED_LABEL.test(stat.label);
}

export function formatActiveStudentCount(count: number): string {
  return String(Math.max(0, count));
}

export async function countActiveStudents(ctx: QueryCtx, ctId: Id<"cts">): Promise<number> {
  const activeStudents = await ctx.db
    .query("members")
    .withIndex("by_ct_student_status", (q) => q.eq("ctId", ctId).eq("studentStatus", "active"))
    .collect();
  return activeStudents.length;
}

export type EnrichHeroStatsOptions = {
  activeCount: number;
  foundedYear?: number;
  nowYear?: number;
};

export function enrichHeroStats(
  stats: HeroStat[] | undefined,
  activeCountOrOptions: number | EnrichHeroStatsOptions,
  legacyFoundedYear?: number,
): HeroStat[] | undefined {
  const options: EnrichHeroStatsOptions =
    typeof activeCountOrOptions === "number"
      ? { activeCount: activeCountOrOptions, foundedYear: legacyFoundedYear }
      : activeCountOrOptions;

  const { activeCount, foundedYear, nowYear = getCurrentYear() } = options;
  if (!stats || stats.length === 0) return stats;

  const formattedStudents = formatActiveStudentCount(activeCount);
  const formattedYears =
    foundedYear !== undefined ? formatYearsOfHistory(foundedYear, nowYear) : undefined;

  return stats.map((stat) => {
    if (isActiveStudentsStat(stat)) {
      return { ...stat, value: formattedStudents };
    }
    if (isYearsSinceFoundedStat(stat) && formattedYears !== undefined) {
      return { ...stat, value: formattedYears, source: "yearsSinceFounded" as const };
    }
    return stat;
  });
}

/** Persiste source em stats legadas; zera valores dinâmicos no save. */
export function normalizeHeroStatsForSave(stats: HeroStat[] | undefined): HeroStat[] | undefined {
  if (!stats) return stats;
  return stats.map((stat) => {
    if (isActiveStudentsStat(stat)) {
      return {
        ...stat,
        source: "activeStudents" as const,
        value: "0",
      };
    }
    if (isYearsSinceFoundedStat(stat)) {
      return {
        ...stat,
        source: "yearsSinceFounded" as const,
        value: "0+",
      };
    }
    return stat;
  });
}
