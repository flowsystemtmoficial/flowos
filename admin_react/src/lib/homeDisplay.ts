import { getPaymentDisplayStatus } from "@/lib/paymentDisplayStatus";
import { MEMBERS_ROUTES } from "@/lib/membersRoutes";

export const DAY_SHORT: Record<number, string> = {
  0: "Dom",
  1: "Seg",
  2: "Ter",
  3: "Qua",
  4: "Qui",
  5: "Sex",
  6: "Sáb",
};

export const HIDE_VALUES_STORAGE_KEY = "fitflow-home-hide-values";
export const HIDDEN_CURRENCY_LABEL = "R$ ••••";

export type CategoryScheduleItem = {
  categoryId?: string;
  _id?: string;
  categoryName?: string;
  name?: string;
  days?: number[];
  startTime?: string;
  endTime?: string;
  time?: string;
  schedule?: string;
  studentCount?: number;
  modalities?: string[];
  targetAudience?: string[];
  gender?: string[];
  target?: string;
  iconType?: string;
};

export type ActionInboxItem = {
  id: string;
  priority: number;
  title: string;
  description: string;
  behavior: "accordion" | "link";
  href?: string;
  tone: "danger" | "warning" | "info" | "success";
};

export type CategoryTheme = {
  color: string;
  emoji: string;
  bg: string;
};

export function getTimeGreeting(date = new Date()): string {
  const hour = date.getHours();
  if (hour < 12) return "Bom dia";
  if (hour < 18) return "Boa tarde";
  return "Boa noite";
}

export function formatDaysLabel(days?: number[]): string {
  if (!days?.length) return "—";
  return days.map((d) => DAY_SHORT[d] ?? "?").join(" · ");
}

export function formatTurmaTitle(cat: {
  modalities?: string[];
  targetAudience?: string[];
  gender?: string[];
  target?: string;
  categoryName?: string;
  name?: string;
}) {
  const mods = cat.modalities?.join(" + ") || cat.categoryName || cat.name || "Turma";
  const isMisto =
    (cat.targetAudience?.some((t) => t.toLowerCase() === "misto") ||
      cat.target?.toLowerCase() === "misto") &&
    cat.gender?.some((g) => g.toLowerCase() === "misto");
  if (isMisto) return `${mods} · Misto`;
  const parts = [
    mods,
    cat.targetAudience?.length ? cat.targetAudience.join(" / ") : "",
    cat.gender?.length ? cat.gender.join(" / ") : "",
  ].filter(Boolean);
  return parts.join(" · ");
}

export function getCategoryTheme(cat: {
  iconType?: string;
  categoryName?: string;
  name?: string;
  target?: string;
  modalities?: string[];
}): CategoryTheme {
  if (cat.iconType) {
    switch (cat.iconType) {
      case "boxing":
        return { color: "#EF4444", emoji: "🥊", bg: "bg-red-500/20" };
      case "wrestling":
        return { color: "#8B5CF6", emoji: "🤼", bg: "bg-purple-500/20" };
      case "gym":
        return { color: "#10B981", emoji: "🏋️", bg: "bg-green-500/20" };
      case "mma":
        return { color: "#F97316", emoji: "👊", bg: "bg-orange-500/20" };
      case "karate":
        return { color: "#F97316", emoji: "🥋", bg: "bg-orange-500/20" };
    }
  }

  const name = (cat.categoryName || cat.name || "").toLowerCase();
  const target = (cat.target || "").toLowerCase();
  const modalities = (cat.modalities || []).map((m) => m.toLowerCase());

  if (name.includes("baby") || target.includes("baby") || modalities.includes("baby")) {
    return { color: "#FBBF24", emoji: "👶", bg: "bg-yellow-400/30" };
  }
  if (name.includes("infantil") || target.includes("infantil") || modalities.includes("infantil")) {
    return { color: "#3B82F6", emoji: "😊", bg: "bg-blue-500/20" };
  }
  if (
    name.includes("adolescente") ||
    target.includes("adolescente") ||
    name.includes("teen") ||
    modalities.includes("juvenil")
  ) {
    return { color: "#8B5CF6", emoji: "👥", bg: "bg-purple-500/20" };
  }
  return { color: "#F97316", emoji: "🥋", bg: "bg-orange-500/20" };
}

export function getInitials(name: string) {
  return name
    .split(" ")
    .slice(0, 2)
    .map((n) => n[0])
    .join("")
    .toUpperCase();
}

export function filterCategoriesForToday<T extends CategoryScheduleItem>(
  categories: T[],
  date = new Date(),
): T[] {
  const today = date.getDay();
  return categories.filter((c) => c.days?.includes(today));
}

export function sortByStartTime<T extends CategoryScheduleItem>(categories: T[]): T[] {
  return [...categories].sort((a, b) => {
    const timeA = a.startTime || "99:99";
    const timeB = b.startTime || "99:99";
    return timeA.localeCompare(timeB);
  });
}

function parseTimeToMinutes(time?: string): number | null {
  if (!time) return null;
  const [h, m] = time.split(":").map(Number);
  if (Number.isNaN(h) || Number.isNaN(m)) return null;
  return h * 60 + m;
}

export function getNextClassSlot<T extends CategoryScheduleItem>(
  todayClasses: T[],
  now = new Date(),
): { slot: T | null; minutesUntil: number | null; isLive: boolean } {
  const sorted = sortByStartTime(todayClasses);
  const nowMinutes = now.getHours() * 60 + now.getMinutes();

  for (const slot of sorted) {
    const start = parseTimeToMinutes(slot.startTime);
    const end = parseTimeToMinutes(slot.endTime);
    if (start === null) continue;

    if (end !== null && nowMinutes >= start && nowMinutes <= end) {
      return { slot, minutesUntil: 0, isLive: true };
    }
    if (nowMinutes < start) {
      return { slot, minutesUntil: start - nowMinutes, isLive: false };
    }
  }

  return { slot: sorted[sorted.length - 1] ?? null, minutesUntil: null, isLive: false };
}

export function formatCountdown(minutes: number | null): string {
  if (minutes === null) return "";
  if (minutes <= 0) return "Agora";
  if (minutes < 60) return `em ${minutes} min`;
  const h = Math.floor(minutes / 60);
  const m = minutes % 60;
  return m > 0 ? `em ${h}h ${m}min` : `em ${h}h`;
}

export function computeStudentsOnTimePercent(args: {
  activeStudents: number;
  lateStudents: number;
  pendingStudents?: number;
}): number {
  const { activeStudents, lateStudents, pendingStudents = 0 } = args;
  if (activeStudents <= 0) return 100;
  const notOnTime = Math.min(activeStudents, lateStudents + pendingStudents);
  const onTime = activeStudents - notOnTime;
  return Math.round((onTime / activeStudents) * 100);
}

export function computeCtHealthScore(args: {
  receivedRevenue: number;
  expectedRevenue: number;
  lateStudents: number;
  activeStudents: number;
  onboardingProgress?: number;
}): number {
  const { receivedRevenue, expectedRevenue, lateStudents, activeStudents, onboardingProgress } =
    args;

  let score = 50;

  if (expectedRevenue > 0) {
    const collectionRate = Math.min(1, receivedRevenue / expectedRevenue);
    score += collectionRate * 30;
  } else if (activeStudents > 0) {
    score += 20;
  }

  if (activeStudents > 0) {
    const lateRatio = lateStudents / activeStudents;
    score -= Math.min(25, lateRatio * 50);
  } else if (lateStudents === 0) {
    score += 10;
  }

  if (onboardingProgress !== undefined) {
    score += onboardingProgress * 15;
  }

  return Math.round(Math.max(0, Math.min(100, score)));
}

export function buildAdminActionInbox(args: {
  lateStudents: number;
  pendingStudents?: number;
  showOnboardingBanner: boolean;
  onboardingProgress: number;
  nextEvent?: { title: string; startsAt: number; _id: string } | null;
  eventsEnabled?: boolean;
}): ActionInboxItem[] {
  const items: ActionInboxItem[] = [];
  const pendingStudents = args.pendingStudents ?? 0;

  if (args.showOnboardingBanner && args.onboardingProgress < 1) {
    items.push({
      id: "onboarding",
      priority: 0,
      title: "Completar configuração",
      description: `Seu Unidade está ${Math.round(args.onboardingProgress * 100)}% configurado.`,
      behavior: "link",
      href: "/onboarding",
      tone: "warning",
    });
  }

  if (args.lateStudents > 0) {
    items.push({
      id: "late",
      priority: 1,
      title: "Cobrar agora",
      description: `${args.lateStudents} aluno${args.lateStudents !== 1 ? "s" : ""} inadimplente${args.lateStudents !== 1 ? "s" : ""}.`,
      behavior: "accordion",
      tone: "danger",
    });
  }

  if (pendingStudents > 0) {
    items.push({
      id: "pending",
      priority: 3,
      title: "Confirmações de pagamento",
      description: `${pendingStudents} aluno${pendingStudents !== 1 ? "s" : ""} aguardando confirmação de pagamento.`,
      behavior: "accordion",
      tone: "warning",
    });
  }

  if (args.eventsEnabled && args.nextEvent) {
    const daysUntil = Math.ceil((args.nextEvent.startsAt - Date.now()) / (24 * 60 * 60 * 1000));
    items.push({
      id: "event",
      priority: 6,
      title: args.nextEvent.title,
      description:
        daysUntil <= 0
          ? "Evento hoje — confira inscrições e check-in."
          : `Em ${daysUntil} dia${daysUntil !== 1 ? "s" : ""} — prepare inscrições.`,
      behavior: "link",
      href: "/eventos",
      tone: "info",
    });
  }

  if (items.length === 0) {
    items.push({
      id: "all-good",
      priority: 99,
      title: "Tudo em dia no modalidades ativas",
      description: "Nenhuma pendência urgente. Bom treino!",
      behavior: "link",
      href: MEMBERS_ROUTES.alunos,
      tone: "success",
    });
  }

  return items.sort((a, b) => a.priority - b.priority).slice(0, 4);
}

export function partitionAdminInbox(items: ActionInboxItem[]): {
  urgent: ActionInboxItem[];
  isAllClear: boolean;
  allClearItem: ActionInboxItem | null;
} {
  const isAllClear = items.length === 1 && items[0]?.id === "all-good";
  if (isAllClear) {
    return { urgent: [], isAllClear: true, allClearItem: items[0] ?? null };
  }
  return { urgent: items, isAllClear: false, allClearItem: null };
}

const MOTIVATION_LINES: Record<"morning" | "afternoon" | "evening", string[]> = {
  morning: [
    "O modalidades ativas te espera — turmas e alunos num só lugar.",
    "Revise a caixa de ação antes do primeiro treino de hoje.",
    "Um bom dia no Unidade começa com quem treina organizado.",
  ],
  afternoon: [
    "A tarde é hora de acompanhar quem está no modalidades ativas.",
    "Mensalidades e turmas continuam aqui na caixa de ação.",
    "Mantenha o ritmo: pendências surgem assim que aparecem.",
  ],
  evening: [
    "Feche o dia tranquilo — o essencial está na caixa de ação.",
    "Boa noite no Unidade. Amanhã o modalidades ativas recomeça.",
    "Confira turmas e finanças antes de encerrar o dia.",
  ],
};

export function getHomeMotivationLine(date = new Date()): string {
  const hour = date.getHours();
  const period: keyof typeof MOTIVATION_LINES =
    hour < 12 ? "morning" : hour < 18 ? "afternoon" : "evening";
  const lines = MOTIVATION_LINES[period];
  const dayIndex = date.getDate() % lines.length;
  return lines[dayIndex] ?? lines[0];
}

/** Exibição amigável de nomes de Unidade sem espaços (slug, camelCase, etc.). */
export function formatCtDisplayName(name: string): string {
  const trimmed = name.trim();
  if (!trimmed) return trimmed;
  if (trimmed.includes(" ")) return trimmed;

  const fromSeparators = trimmed
    .replace(/[-_]+/g, " ")
    .split(/\s+/)
    .filter(Boolean)
    .map((w) => w.charAt(0).toUpperCase() + w.slice(1).toLowerCase())
    .join(" ");
  if (fromSeparators !== trimmed) return fromSeparators;

  const fromCamel = trimmed
    .replace(/([a-z])([A-Z])/g, "$1 $2")
    .replace(/([A-Z]+)([A-Z][a-z])/g, "$1 $2");
  if (fromCamel.includes(" ")) {
    return fromCamel
      .split(/\s+/)
      .map((w) => w.charAt(0).toUpperCase() + w.slice(1).toLowerCase())
      .join(" ");
  }

  return trimmed.charAt(0).toUpperCase() + trimmed.slice(1);
}

export function formatAdminCtSubtitle(ctName: string): string {
  return `Seu Unidade · ${formatCtDisplayName(ctName)}`;
}

export type AdminHomeMotivationArgs = {
  loading?: boolean;
  lateStudents: number;
  pendingStudents?: number;
  showOnboardingBanner: boolean;
  onboardingProgress: number;
  isAllClear: boolean;
  nextEvent?: { title: string; startsAt: number } | null;
  eventsEnabled?: boolean;
  date?: Date;
};

/** Linha motivacional do hero admin — mesma prioridade da caixa de ação. */
export function getAdminHomeMotivationLine(args: AdminHomeMotivationArgs): string | undefined {
  if (args.loading) return undefined;

  const pendingStudents = args.pendingStudents ?? 0;

  if (args.lateStudents > 0) {
    return args.lateStudents === 1
      ? "1 aluno inadimplente — comece pela cobrança."
      : `${args.lateStudents} alunos inadimplentes — comece pela cobrança.`;
  }

  if (pendingStudents > 0) {
    return pendingStudents === 1
      ? "1 confirmação de pagamento pendente — confira na caixa de ação."
      : `${pendingStudents} confirmações de pagamento pendentes — confira na caixa de ação.`;
  }

  if (args.showOnboardingBanner && args.onboardingProgress < 1) {
    const pct = Math.round(args.onboardingProgress * 100);
    return `Seu Unidade está ${pct}% configurado — complete na caixa de ação.`;
  }

  if (args.eventsEnabled && args.nextEvent) {
    const daysUntil = Math.ceil((args.nextEvent.startsAt - Date.now()) / (24 * 60 * 60 * 1000));
    if (daysUntil <= 0) {
      return `${args.nextEvent.title} é hoje — confira inscrições e check-in.`;
    }
    return `${args.nextEvent.title} em ${daysUntil} dia${daysUntil !== 1 ? "s" : ""} — prepare inscrições.`;
  }

  if (args.isAllClear) {
    const hour = (args.date ?? new Date()).getHours();
    if (hour < 12) return "Nada urgente no modalidades ativas. Bom dia de treino.";
    if (hour < 18) return "Nada urgente no modalidades ativas. Boa tarde de treino.";
    return "Nada urgente no modalidades ativas. Boa noite no Unidade.";
  }

  return getHomeMotivationLine(args.date);
}

export function sortCategoriesBySchedule<T extends CategoryScheduleItem>(categories: T[]): T[] {
  return [...categories].sort((a, b) => {
    const dayA = a.days && a.days.length > 0 ? (a.days[0] === 0 ? 7 : a.days[0]) : 99;
    const dayB = b.days && b.days.length > 0 ? (b.days[0] === 0 ? 7 : b.days[0]) : 99;
    if (dayA !== dayB) return dayA - dayB;
    const timeA = a.startTime || "00:00";
    const timeB = b.startTime || "00:00";
    return timeA.localeCompare(timeB);
  });
}

export type UpcomingTrainingSource = CategoryScheduleItem & {
  teacher?: string;
  isDefaultCatchAll?: boolean;
  active?: boolean;
};

export type UpcomingTraining = {
  id: string;
  categoryId: string;
  title: string;
  scheduleLabel: string;
  imageUrl?: string;
  theme: CategoryTheme;
};

export function buildModalityImageMap(
  modalities?: Array<{ name?: string; image?: string }>,
): Map<string, string> {
  const map = new Map<string, string>();
  for (const item of modalities ?? []) {
    const name = item.name?.trim();
    const image = item.image?.trim();
    if (name && image) map.set(name.toLowerCase(), image);
  }
  return map;
}

function resolveModalityImage(
  cat: CategoryScheduleItem,
  images: Map<string, string>,
): string | undefined {
  for (const mod of cat.modalities ?? []) {
    const img = images.get(mod.trim().toLowerCase());
    if (img) return img;
  }
  const name = (cat.categoryName || cat.name)?.trim().toLowerCase();
  if (name && images.has(name)) return images.get(name);
  return undefined;
}

export function formatUpcomingTrainingTitle(cat: {
  modalities?: string[];
  categoryName?: string;
  name?: string;
  targetAudience?: string[];
  target?: string;
  teacher?: string;
}): string {
  const modality = cat.modalities?.[0]?.trim() || cat.categoryName || cat.name || "Treino";
  const level = cat.targetAudience?.find((t) => t.trim())?.trim() || cat.target?.trim();
  const instructorFirst = cat.teacher?.trim().split(/\s+/)[0];

  const base =
    level && !modality.toLowerCase().includes(level.toLowerCase())
      ? `${modality} ${level}`
      : modality;

  return instructorFirst ? `${base} - ${instructorFirst}` : base;
}

function formatUpcomingScheduleLabel(
  dayOffset: number,
  startTime: string | undefined,
  date: Date,
): string {
  const time = startTime?.trim();
  if (dayOffset === 0) return time ? `Hoje, ${time}` : "Hoje";
  if (dayOffset === 1) return time ? `Amanhã, ${time}` : "Amanhã";
  const dayLabel = DAY_SHORT[date.getDay()] ?? "";
  return time ? `${dayLabel}, ${time}` : dayLabel;
}

export function buildUpcomingTrainings(args: {
  categories: UpcomingTrainingSource[];
  modalityImages?: Map<string, string>;
  limit?: number;
  horizonDays?: number;
  now?: Date;
}): UpcomingTraining[] {
  const {
    categories,
    modalityImages = new Map(),
    limit = 5,
    horizonDays = 7,
    now = new Date(),
  } = args;

  const eligible = categories.filter(
    (cat) =>
      cat.active !== false && !cat.isDefaultCatchAll && cat.days?.length && cat.startTime?.trim(),
  );

  const nowMinutes = now.getHours() * 60 + now.getMinutes();
  const slots: Array<{
    category: UpcomingTrainingSource;
    dayOffset: number;
    date: Date;
  }> = [];

  for (let dayOffset = 0; dayOffset < horizonDays; dayOffset++) {
    const date = new Date(now);
    date.setHours(0, 0, 0, 0);
    date.setDate(date.getDate() + dayOffset);
    const dayOfWeek = date.getDay();

    for (const category of eligible) {
      if (!category.days?.includes(dayOfWeek)) continue;

      const start = parseTimeToMinutes(category.startTime);
      if (start === null) continue;

      if (dayOffset === 0) {
        const end = parseTimeToMinutes(category.endTime);
        const cutoff = end ?? start;
        if (nowMinutes > cutoff) continue;
      }

      slots.push({ category, dayOffset, date });
    }
  }

  slots.sort((a, b) => {
    if (a.dayOffset !== b.dayOffset) return a.dayOffset - b.dayOffset;
    const timeA = a.category.startTime || "99:99";
    const timeB = b.category.startTime || "99:99";
    return timeA.localeCompare(timeB);
  });

  return slots.slice(0, limit).map((slot, index) => {
    const categoryId = slot.category.categoryId ?? slot.category._id ?? String(index);
    return {
      id: `${categoryId}-${slot.dayOffset}-${slot.category.startTime}`,
      categoryId,
      title: formatUpcomingTrainingTitle(slot.category),
      scheduleLabel: formatUpcomingScheduleLabel(
        slot.dayOffset,
        slot.category.startTime,
        slot.date,
      ),
      imageUrl: resolveModalityImage(slot.category, modalityImages),
      theme: getCategoryTheme(slot.category),
    };
  });
}

export function findNextUpcomingEvent<
  T extends { startsAt: number; status?: string; title: string; _id: string },
>(events: T[], withinDays = 7): T | null {
  const now = Date.now();
  const limit = now + withinDays * 24 * 60 * 60 * 1000;
  const upcoming = events
    .filter((e) => e.startsAt >= now && e.startsAt <= limit)
    .filter((e) => !e.status || e.status === "published" || e.status === "active")
    .sort((a, b) => a.startsAt - b.startsAt);
  return upcoming[0] ?? null;
}

export type StudentFinancialStatus = "new" | "up-to-date" | "pending" | "late";

export function getStudentFinancialStatus(args: {
  payments: Array<{
    status: string;
    referenceMonth: string;
    dueDate?: string;
    paidAt?: number;
    _creationTime: number;
  }>;
  dueDay: number;
}): StudentFinancialStatus {
  const { payments, dueDay } = args;
  const hasPaid = payments.some((p) => p.status === "paid");
  if (!hasPaid && payments.length === 0) return "new";

  const today = new Date();
  const currentMonth = `${today.getFullYear()}-${String(today.getMonth() + 1).padStart(2, "0")}`;
  const currentMonthPayment = payments.find((p) => p.referenceMonth === currentMonth);
  if (currentMonthPayment?.status === "paid") return "up-to-date";

  if (
    currentMonthPayment?.dueDate &&
    getPaymentDisplayStatus({
      status: currentMonthPayment.status,
      dueDate: currentMonthPayment.dueDate,
    }) === "late"
  ) {
    return "late";
  }

  const currentDay = today.getDate();
  const daysUntilDue = dueDay - currentDay;
  if (daysUntilDue >= 0 && daysUntilDue <= 5) return "pending";

  return "up-to-date";
}

export function studentFinancialStatusLabel(status: StudentFinancialStatus): string {
  switch (status) {
    case "up-to-date":
      return "Em dia";
    case "late":
      return "Atrasado";
    case "pending":
      return "Pendente";
    default:
      return "Novo aluno";
  }
}
