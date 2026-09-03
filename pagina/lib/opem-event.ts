export type LotAvailability = "active" | "scheduled" | "full" | "closed";

export interface PriceLot {
  _id: string;
  name: string;
  priceCents: number;
  sortOrder: number;
  maxRegistrations: number | null;
  assignedCount: number;
  status: string;
  opensAt: number | null;
  closesAt: number | null;
  availability: LotAvailability;
}

export interface OpemPublicData {
  event: {
    id: string;
    title: string;
    startsAt: number | null;
    priceCents: number;
  } | null;
  lots: PriceLot[];
  currentLotId: string | null;
  stats: {
    totalRegistrations: number;
    confirmed: number;
    pending: number;
    academies: number;
  } | null;
  athletes?: {
    name: string;
    belt: string;
    academy: string;
    photoUrl: string;
  }[];
}

export function formatLotPrice(cents: number) {
  return (cents / 100).toLocaleString("pt-BR", { style: "currency", currency: "BRL" });
}

export function lotStatusLabel(lot: PriceLot, isCurrent: boolean) {
  if (lot.availability === "active") return isCurrent ? "Atual" : "Aberto";
  if (lot.availability === "scheduled") return "Abre em breve";
  if (lot.availability === "full") return "Esgotado";
  return "Encerrado";
}

export function lotProgressPercent(lot: PriceLot) {
  if (!lot.maxRegistrations) return 0;
  return Math.min(100, Math.round((lot.assignedCount / lot.maxRegistrations) * 100));
}

export function formatLotDate(ts: number | null) {
  if (!ts) return "";
  const dt = new Date(ts);
  const months = ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"];
  const time = `${dt.getHours().toString().padStart(2, "0")}:${dt.getMinutes().toString().padStart(2, "0")}`;
  return `${dt.getDate()} ${months[dt.getMonth()]} ${dt.getFullYear()} · ${time}`;
}

export function formatLotPeriod(opensAt: number | null, closesAt: number | null) {
  if (!opensAt && !closesAt) return "";
  if (opensAt && closesAt) return `${formatLotDate(opensAt)} → ${formatLotDate(closesAt)}`;
  if (opensAt) return `A partir de ${formatLotDate(opensAt)}`;
  return `Até ${formatLotDate(closesAt!)}`;
}

export function lotCanRegister(lot: PriceLot) {
  return lot.availability === "active";
}

export interface BracketCompetitor {
  id: string;
  name: string;
  belt?: string;
  academy?: string;
  weight?: string;
  modality?: string;
  photoUrl?: string | null;
}

export interface BracketMatch {
  matchId: string;
  competitorA: BracketCompetitor | null;
  competitorB: BracketCompetitor | null;
  winnerId: string | null;
}

export interface BracketRound {
  roundIndex: number;
  matches: BracketMatch[];
}

export interface PublicBracket {
  divisionKey: string;
  divisionLabel: string;
  generatedAt: number | null;
  updatedAt: number | null;
  bracket: {
    rounds: BracketRound[];
    generatedAt?: number;
  };
}

export interface OpemPublicBracketsData {
  event: {
    id: string;
    title: string;
    startsAt: number | null;
  } | null;
  brackets: PublicBracket[];
}

export interface MyBracketData {
  divisionKey: string;
  divisionLabel: string;
  myRegistrationId: string;
  currentRoundIndex: number;
  currentMatch: BracketMatch;
  bracket: {
    rounds: BracketRound[];
  };
}
