import type { Doc } from "../_generated/dataModel";

export const DEFAULT_CATCH_ALL_NAME = "Turma padrão";

export const ALL_WEEK_DAYS = [0, 1, 2, 3, 4, 5, 6] as const;

const DAY_SHORT_LABELS = ["Dom", "Seg", "Ter", "Qua", "Qui", "Sex", "Sáb"];

const FALLBACK_START = "06:00";
const FALLBACK_END = "22:00";

type RegularCategory = Pick<
  Doc<"categories">,
  "startTime" | "endTime" | "modalities" | "isDefaultCatchAll" | "active"
>;

function timeToMinutes(time: string): number {
  const [h, m] = time.split(":").map(Number);
  return (h ?? 0) * 60 + (m ?? 0);
}

function minTime(a: string, b: string): string {
  return timeToMinutes(a) <= timeToMinutes(b) ? a : b;
}

function maxTime(a: string, b: string): string {
  return timeToMinutes(a) >= timeToMinutes(b) ? a : b;
}

/** Remove duplicatas ignorando maiúsculas/minúsculas; preserva a primeira grafia. */
export function dedupeModalityNames(names: string[]): string[] {
  const seen = new Set<string>();
  const result: string[] = [];
  for (const name of names) {
    const trimmed = name.trim();
    if (!trimmed) continue;
    const key = trimmed.toLowerCase();
    if (seen.has(key)) continue;
    seen.add(key);
    result.push(trimmed);
  }
  return result;
}

export function buildDefaultCatchAllPayload(
  regularCategories: RegularCategory[],
  ctModalities: string[] | undefined,
): {
  name: string;
  description: string;
  days: number[];
  startTime: string;
  endTime: string;
  schedule: string;
  time: string;
  modalities: string[];
  targetAudience: string[];
  gender: string[];
  target: string;
  iconType: string;
} {
  const activeRegular = regularCategories.filter((c) => c.active !== false && !c.isDefaultCatchAll);

  const modalityMap = new Map<string, string>();
  for (const m of ctModalities ?? []) {
    for (const trimmed of dedupeModalityNames([m])) {
      modalityMap.set(trimmed.toLowerCase(), trimmed);
    }
  }
  for (const cat of activeRegular) {
    for (const trimmed of dedupeModalityNames(cat.modalities ?? [])) {
      modalityMap.set(trimmed.toLowerCase(), trimmed);
    }
  }

  let startTime = FALLBACK_START;
  let endTime = FALLBACK_END;
  for (const cat of activeRegular) {
    if (cat.startTime) startTime = minTime(startTime, cat.startTime);
    if (cat.endTime) endTime = maxTime(endTime, cat.endTime);
  }

  const schedule = ALL_WEEK_DAYS.map((d) => DAY_SHORT_LABELS[d]).join(", ");

  return {
    name: DEFAULT_CATCH_ALL_NAME,
    description:
      "Acesso geral a todas as modalidades e horários da academia. Esta turma não aparece na grade pública do site.",
    days: [...ALL_WEEK_DAYS],
    startTime,
    endTime,
    schedule,
    time: `${startTime}-${endTime}`,
    modalities: Array.from(modalityMap.values()).sort((a, b) => a.localeCompare(b, "pt-BR")),
    targetAudience: ["Misto"],
    gender: ["Misto"],
    target: "Misto",
    iconType: "gym",
  };
}

export function isDefaultCatchAllCategory(
  cat: Pick<Doc<"categories">, "isDefaultCatchAll">,
): boolean {
  return cat.isDefaultCatchAll === true;
}
