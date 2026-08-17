import { formatCategoryDisplayName } from "@/lib/categories";
import type { RegistrationCategory } from "@/lib/studentRegistrationTypes";

/** Ordem Seg → Dom para ordenação (Domingo por último). */
const DAY_SORT_ORDER: Record<number, number> = {
  1: 1,
  2: 2,
  3: 3,
  4: 4,
  5: 5,
  6: 6,
  0: 7,
};

const SCHEDULE_DAY_SHORT_TO_ID: Record<string, number> = {
  seg: 1,
  ter: 2,
  qua: 3,
  qui: 4,
  sex: 5,
  sáb: 6,
  sab: 6,
  dom: 0,
};

function parseTimeToMinutes(time?: string): number {
  if (!time) return 24 * 60;
  const m = /^(\d{1,2}):(\d{2})/.exec(time.trim());
  if (!m) return 24 * 60;
  return Number(m[1]) * 60 + Number(m[2]);
}

function getCategoryStartMinutes(cat: RegistrationCategory): number {
  if (cat.startTime) return parseTimeToMinutes(cat.startTime);
  if (cat.time) {
    const part = cat.time.split("-")[0]?.trim();
    return parseTimeToMinutes(part);
  }
  return 24 * 60;
}

function getCategoryFirstDaySortKey(cat: RegistrationCategory): number {
  if (cat.days?.length) {
    return Math.min(...cat.days.map((d) => DAY_SORT_ORDER[d] ?? 99));
  }
  if (cat.schedule) {
    const orders = cat.schedule
      .split(/[,·]/)
      .map((s) => s.trim().slice(0, 3).toLowerCase())
      .map((short) => SCHEDULE_DAY_SHORT_TO_ID[short])
      .filter((id): id is number => id !== undefined)
      .map((id) => DAY_SORT_ORDER[id] ?? 99);
    if (orders.length) return Math.min(...orders);
  }
  return 99;
}

export function sortCategoriesByScheduleAndTime(
  categories: RegistrationCategory[],
): RegistrationCategory[] {
  return [...categories].sort((a, b) => {
    if (a.isDefaultCatchAll && !b.isDefaultCatchAll) return -1;
    if (!a.isDefaultCatchAll && b.isDefaultCatchAll) return 1;
    const dayDiff = getCategoryFirstDaySortKey(a) - getCategoryFirstDaySortKey(b);
    if (dayDiff !== 0) return dayDiff;
    const timeDiff = getCategoryStartMinutes(a) - getCategoryStartMinutes(b);
    if (timeDiff !== 0) return timeDiff;
    return formatCategoryDisplayName(a).localeCompare(formatCategoryDisplayName(b), "pt-BR");
  });
}

function isMistoAndMisto(cat: RegistrationCategory): boolean {
  const targetMisto =
    cat.targetAudience?.some((t) => t.toLowerCase() === "misto") ||
    cat.target?.toLowerCase() === "misto";
  const genderMisto = cat.gender?.some((g) => g.toLowerCase() === "misto") ?? false;
  return Boolean(targetMisto && genderMisto);
}

export function formatCategoryScheduleSubtitle(cat: RegistrationCategory): string {
  const timeRange =
    cat.startTime && cat.endTime
      ? `${cat.startTime} – ${cat.endTime}`
      : cat.startTime || cat.endTime || cat.time || "";
  const days = cat.schedule?.trim() || "";
  const scheduleLine = [days, timeRange].filter(Boolean).join(" · ");

  if (isMistoAndMisto(cat)) {
    return scheduleLine || "Horário a definir";
  }

  const targetText = cat.targetAudience?.length
    ? cat.targetAudience.join(", ")
    : cat.target?.trim() || "";
  const genderText = cat.gender?.length ? cat.gender.join(", ") : "";
  const audienceLine = [targetText, genderText].filter(Boolean).join(" – ");

  if (scheduleLine && audienceLine) return `${scheduleLine} | ${audienceLine}`;
  return scheduleLine || audienceLine || "Horário a definir";
}
