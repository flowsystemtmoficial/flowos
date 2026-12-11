import type { TvCategory } from "@/lib/ct-patrocinios";
import { getModalityCoverUrl } from "@/lib/modality-covers";

export interface ClassSession {
  id: string;
  name: string;
  start: string;
  end: string;
  teacher?: string;
  instructorPhotoUrl?: string;
  coverUrl?: string;
  modalities?: string[];
}

export interface DisplaySessionsResult {
  sessions: ClassSession[];
  periodLabel: string;
}

const DAY_NAMES = ["Domingo", "Segunda", "Terça", "Quarta", "Quinta", "Sexta", "Sábado"];
const MAX_DISPLAY_SESSIONS = 6;

function normalizeTime(value: string): string {
  const [h = "0", m = "0"] = value.trim().split(":");
  return `${h.padStart(2, "0")}:${m.padStart(2, "0")}`;
}

function addOneHour(start: string): string {
  const [h = 0, m = 0] = start.split(":").map(Number);
  const total = h * 60 + m + 60;
  const nh = Math.floor(total / 60) % 24;
  const nm = total % 60;
  return `${String(nh).padStart(2, "0")}:${String(nm).padStart(2, "0")}`;
}

function jsDayToCategoryDay(jsDay: number): number {
  return jsDay === 0 ? 7 : jsDay;
}

function isCategoryOnDay(category: TvCategory, dayIndex: number): boolean {
  if (category.days?.length) {
    return category.days.includes(dayIndex);
  }

  const schedule = (category.schedule ?? "").toLowerCase();
  if (!schedule) return false;

  const dayMatchers: Record<number, string[]> = {
    1: ["seg", "2ª", "2a"],
    2: ["ter", "3ª", "3a"],
    3: ["qua", "4ª", "4a"],
    4: ["qui", "5ª", "5a"],
    5: ["sex", "6ª", "6a"],
    6: ["sab", "sáb"],
    7: ["dom"],
  };

  if ((dayMatchers[dayIndex] ?? []).some((token) => schedule.includes(token))) {
    return true;
  }
  if (schedule.includes("diari") || schedule.includes("todos os dias")) return true;
  if (schedule.includes("segunda a sexta") && dayIndex <= 5) return true;
  if (schedule.includes("segunda a sábado") && dayIndex <= 6) return true;

  return false;
}

function resolveTimes(category: TvCategory): { start: string; end: string } | null {
  const start = category.startTime || category.time;
  if (!start?.trim()) return null;
  const end = category.endTime || addOneHour(start);
  return { start: normalizeTime(start), end: normalizeTime(end) };
}

function toMinutes(hhmm: string) {
  const [h = 0, m = 0] = hhmm.split(":").map(Number);
  return h * 60 + m;
}

function sessionsForDay(categories: TvCategory[], referenceDate: Date): ClassSession[] {
  const dayIndex = jsDayToCategoryDay(referenceDate.getDay());
  const sessions: ClassSession[] = [];

  for (const category of categories) {
    if (!isCategoryOnDay(category, dayIndex)) continue;
    const times = resolveTimes(category);
    if (!times) continue;

    const teacher = category.teacher?.trim();
    const coverUrl = getModalityCoverUrl(category.modalities);
    sessions.push({
      id: category._id,
      name: category.name,
      start: times.start,
      end: times.end,
      ...(category.modalities?.length ? { modalities: category.modalities } : {}),
      ...(coverUrl ? { coverUrl } : {}),
      ...(teacher && teacher !== "Sem Instrutor" ? { teacher } : {}),
      ...(category.instructorPhotoUrl ? { instructorPhotoUrl: category.instructorPhotoUrl } : {}),
    });
  }

  return sessions.sort((a, b) => toMinutes(a.start) - toMinutes(b.start));
}

export function categoriesToTodaySessions(
  categories: TvCategory[],
  referenceDate: Date = new Date(),
): ClassSession[] {
  return sessionsForDay(categories, referenceDate);
}

export function categoriesToDisplaySessions(
  categories: TvCategory[],
  now: Date = new Date(),
  maxSessions = MAX_DISPLAY_SESSIONS,
): DisplaySessionsResult {
  const currentMinutes = now.getHours() * 60 + now.getMinutes();

  const upcomingToday = sessionsForDay(categories, now)
    .filter((session) => toMinutes(session.end) > currentMinutes)
    .slice(0, maxSessions);

  if (upcomingToday.length > 0) {
    return { sessions: upcomingToday, periodLabel: "Hoje" };
  }

  const tomorrow = new Date(now);
  tomorrow.setDate(tomorrow.getDate() + 1);

  const tomorrowSessions = sessionsForDay(categories, tomorrow).slice(0, maxSessions);
  const dayName = DAY_NAMES[tomorrow.getDay()] ?? "Amanhã";

  return {
    sessions: tomorrowSessions,
    periodLabel: `Amanhã · ${dayName}`,
  };
}
