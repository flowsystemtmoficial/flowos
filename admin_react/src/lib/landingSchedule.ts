export type ScheduleSlot = {
  time: string;
  info: string;
};

export type ScheduleByModality = Record<string, Record<string, ScheduleSlot[]>>;

type CategoryScheduleInput = {
  name?: string;
  schedule?: string;
  time?: string;
  target?: string;
  targetAudience?: string[];
  gender?: string[];
};

function abbreviateDay(dia: string): string {
  const lower = dia.toLowerCase();
  if (lower.startsWith("seg")) return "Seg";
  if (lower.startsWith("ter")) return "Ter";
  if (lower.startsWith("qua")) return "Qua";
  if (lower.startsWith("qui")) return "Qui";
  if (lower.startsWith("sex")) return "Sex";
  if (lower.startsWith("sáb") || lower.startsWith("sab")) return "Sáb";
  if (lower.startsWith("dom")) return "Dom";
  return dia;
}

export function buildScheduleFromCategories(
  categories: CategoryScheduleInput[] | undefined | null,
): ScheduleByModality {
  if (!categories || !Array.isArray(categories)) return {};

  return categories.reduce<ScheduleByModality>((acc, cat) => {
    const modalidade = cat.name || "Modalidade";
    if (!acc[modalidade]) acc[modalidade] = {};

    const diasStr = typeof cat.schedule === "string" ? cat.schedule : "";
    const dias = diasStr
      .split(",")
      .map((d) => d.trim())
      .filter(Boolean);
    const hora = cat.time || "";

    const targetText = cat.targetAudience?.length
      ? cat.targetAudience.join(", ")
      : cat.target || "";
    const genderText = cat.gender?.length ? cat.gender.join(", ") : "";
    const info = [targetText, genderText].filter(Boolean).join(" • ");

    if (dias.length === 0) return acc;

    dias.forEach((dia) => {
      const diaFormatado = abbreviateDay(dia);

      if (!acc[modalidade][diaFormatado]) {
        acc[modalidade][diaFormatado] = [];
      }

      const item: ScheduleSlot = { time: hora, info };
      const slots = acc[modalidade][diaFormatado];
      const isDuplicate = slots.some((i) => i.time === hora && i.info === info);

      if (!isDuplicate) {
        slots.push(item);
        slots.sort((a, b) => a.time.localeCompare(b.time));
      }
    });

    return acc;
  }, {});
}
