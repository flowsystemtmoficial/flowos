import { v } from "convex/values";
import type { Id } from "../_generated/dataModel";
import type { QueryCtx } from "../_generated/server";

export const heroStatSourceValidator = v.union(
  v.literal("activeVehicles"),
  v.literal("activeProperties"),
  v.literal("activeStudents"),
  v.literal("yearsSinceFounded"),
);

export const heroStatValidator = v.object({
  value: v.string(),
  label: v.string(),
  source: v.optional(heroStatSourceValidator),
});

export type HeroStatSource =
  | "activeVehicles"
  | "activeProperties"
  | "yearsSinceFounded";

export type HeroStat = {
  value: string;
  label: string;
  source?: HeroStatSource | "activeStudents";
};

const ACTIVE_VEHICLES_LABEL = /ve[ií]culos?\s*(em\s*)?estoque|ve[ií]culos?\s*ativos/i;
const ACTIVE_PROPERTIES_LABEL = /im[oó]veis?\s*ativos/i;
const YEARS_SINCE_FOUNDED_LABEL = /anos?\s*(de\s*)?hist[oó]ria/i;

export const MIN_FOUNDED_YEAR = 1980;

export function getCurrentYear(): number {
  return new Date().getFullYear();
}

export function validateFoundedYear(year: number, nowYear = getCurrentYear()): void {
  if (!Number.isInteger(year) || year < MIN_FOUNDED_YEAR || year > nowYear) {
    throw new Error(
      `Informe um ano de abertura entre ${MIN_FOUNDED_YEAR} e ${nowYear}.`,
    );
  }
}

export function yearsSinceFounded(
  foundedYear: number,
  nowYear = getCurrentYear(),
): number {
  return Math.max(0, nowYear - foundedYear);
}

/** Ex.: 0 anos → "1+", 12 anos → "12+" */
export function formatYearsOfHistory(
  foundedYear: number,
  nowYear = getCurrentYear(),
): string {
  const years = yearsSinceFounded(foundedYear, nowYear);
  const display = years === 0 ? 1 : years;
  return `${display}+`;
}

export function isActiveInventoryStat(stat: {
  label: string;
  source?: string;
}): boolean {
  return (
    stat.source === "activeVehicles" ||
    stat.source === "activeProperties" ||
    stat.source === "activeStudents" ||
    ACTIVE_VEHICLES_LABEL.test(stat.label) ||
    ACTIVE_PROPERTIES_LABEL.test(stat.label)
  );
}

export function heroStatsNeedActiveCount(stats: HeroStat[] | undefined): boolean {
  return stats?.some(isActiveInventoryStat) ?? false;
}

export function isYearsSinceFoundedStat(stat: {
  label: string;
  source?: string;
}): boolean {
  return (
    stat.source === "yearsSinceFounded" || YEARS_SINCE_FOUNDED_LABEL.test(stat.label)
  );
}

export function formatActiveInventoryCount(count: number): string {
  return String(Math.max(0, count));
}

export async function countActiveVehicles(
  ctx: QueryCtx,
  ctId: Id<"cts">,
): Promise<number> {
  const vehicles = await ctx.db
    .query("vehicles")
    .withIndex("by_agency", (q) => q.eq("agencyId", ctId))
    .collect();
  return vehicles.filter((v) => v.status === "em_estoque").length;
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

  const formattedInventory = formatActiveInventoryCount(activeCount);
  const formattedYears =
    foundedYear !== undefined
      ? formatYearsOfHistory(foundedYear, nowYear)
      : undefined;

  return stats.map((stat) => {
    if (isActiveInventoryStat(stat)) {
      return {
        ...stat,
        value: formattedInventory,
        source: "activeVehicles" as const,
      };
    }
    if (isYearsSinceFoundedStat(stat) && formattedYears !== undefined) {
      return { ...stat, value: formattedYears, source: "yearsSinceFounded" as const };
    }
    return stat;
  });
}

/** Persiste source em stats legadas; zera valores dinâmicos no save. */
export function normalizeHeroStatsForSave(
  stats: HeroStat[] | undefined,
): HeroStat[] | undefined {
  if (!stats) return stats;
  return stats.map((stat) => {
    if (isActiveInventoryStat(stat)) {
      return {
        ...stat,
        source: "activeVehicles" as const,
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
