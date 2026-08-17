export type CategoryDisplayFields = {
  name: string;
  modalities?: string[];
  targetAudience?: string[];
  gender?: string[];
  target?: string;
};

export type CategoryScheduleFields = CategoryDisplayFields & {
  schedule?: string;
  time?: string;
  startTime?: string;
  endTime?: string;
  days?: number[];
};

const DAY_SHORT_PT: Record<number, string> = {
  0: "Dom",
  1: "Seg",
  2: "Ter",
  3: "Qua",
  4: "Qui",
  5: "Sex",
  6: "Sáb",
};

function isMistoAndMisto(cat: CategoryDisplayFields): boolean {
  const targetMisto =
    cat.targetAudience?.some((t) => t.toLowerCase() === "misto") ||
    cat.target?.toLowerCase() === "misto";
  const genderMisto = cat.gender?.some((g) => g.toLowerCase() === "misto") ?? false;
  return Boolean(targetMisto && genderMisto);
}

/** Quando público e gênero são Misto, exibe só a modalidade (sem repetir "Misto"). */
export function formatCategoryDisplayName(cat: CategoryDisplayFields): string {
  if (isMistoAndMisto(cat)) {
    if (cat.modalities?.length) {
      return cat.modalities.join(" + ");
    }
    return (
      cat.name
        .replace(/\s+misto/gi, "")
        .replace(/\s+/g, " ")
        .trim() || cat.name
    );
  }
  return cat.name.replace(/\s+Misto(\s+Misto)+$/i, " Misto").trim();
}

export function formatCategoryScheduleDays(cat: CategoryScheduleFields): string {
  const daysFromArray = cat.days?.length
    ? cat.days.map((d) => DAY_SHORT_PT[d] ?? "?").join(", ")
    : "";
  return daysFromArray || cat.schedule?.trim() || "—";
}

export function formatCategoryScheduleTime(cat: CategoryScheduleFields): string {
  if (cat.startTime && cat.endTime) {
    return `${cat.startTime} – ${cat.endTime}`;
  }
  const time = cat.startTime || cat.endTime || cat.time?.trim();
  return time || "—";
}

export function formatCategoryScheduleAudience(cat: CategoryScheduleFields): string | null {
  if (isMistoAndMisto(cat)) return null;
  const targetText = cat.targetAudience?.length
    ? cat.targetAudience.join(", ")
    : cat.target?.trim() || "";
  const genderText = cat.gender?.length ? cat.gender.join(", ") : "";
  const audienceLine = [targetText, genderText].filter(Boolean).join(" – ");
  return audienceLine || null;
}

/** Dias e horário; sem repetir modalidade no subtítulo quando for turma mista mista. */
export function formatCategoryScheduleSubtitle(cat: CategoryScheduleFields): string {
  const days = formatCategoryScheduleDays(cat);
  const time = formatCategoryScheduleTime(cat);
  const scheduleLine = [days === "—" ? "" : days, time === "—" ? "" : time]
    .filter(Boolean)
    .join(" · ");

  if (isMistoAndMisto(cat)) {
    return scheduleLine || "Horário a definir";
  }

  const audienceLine = formatCategoryScheduleAudience(cat) ?? "";

  if (scheduleLine && audienceLine) return `${scheduleLine} | ${audienceLine}`;
  return scheduleLine || audienceLine || "Horário a definir";
}
