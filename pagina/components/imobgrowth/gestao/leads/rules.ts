// Regras do CRM de Leads: score, fila de ataque e retornos (2 e 5 dias).
import { str, type Obj } from "@/lib/imob-gestao/mapping";
import { isMobile, leadKey, priority, type Place, type Target } from "../maps/lead";

export const STATUS = {
  novo: "Novo", contatado: "Contatado", interessado: "Interessado", demo: "Demo", cliente: "Cliente",
  perdido: "Perdido", numero_invalido: "Número inválido",
};
export type Status = keyof typeof STATUS;
export const STATUS_COLOR: Record<Status, string> = {
  novo: "#3B82F6", contatado: "#6366F1", interessado: "#F59E0B", demo: "#EC4899", cliente: "#10B981",
  perdido: "#94A3B8", numero_invalido: "#64748B",
};
export const PIPELINE: Status[] = ["novo", "contatado", "interessado", "demo", "cliente"];
export const DISCARDED: Status[] = ["perdido", "numero_invalido"];

export const FOLLOW_UP_MESSAGE = "Oi, [nome], montei um exemplo de como fica o seu catálogo. Quer ver?";

export type Lead = Target & {
  id: string;
  /** Chave da empresa no Google Maps, para contar o "abordado hoje". */
  placeKey: string;
  status: Status;
  notes: string;
  nextActionAt: number | null;
  updatedAt: number;
};

const num = (v: unknown) => (v == null || v === "" ? null : Number(v));

export function toLead(row: Obj): Lead {
  const place: Place = {
    name: str(row.name) || "Lead", phone: str(row.phone), whatsapp: str(row.whatsapp), address: str(row.address),
    city: str(row.city), website: str(row.website), niche: str(row.niche), googlePlaceId: str(row.googlePlaceId),
    googleMapsUrl: str(row.googleMapsUrl), latitude: num(row.latitude), longitude: num(row.longitude),
    googleRating: num(row.googleRating),
  };
  const id = str(row._id);
  return {
    ...place,
    ...priority(place),
    id,
    key: id,
    placeKey: leadKey(place),
    status: str(row.status) in STATUS ? (str(row.status) as Status) : "novo",
    notes: str(row.notes),
    nextActionAt: num(row.nextActionDate),
    updatedAt: num(row.updatedAt) ?? 0,
  };
}

const DAY = 86_400_000;

/** Meio-dia de daqui a `days` dias, para o fuso não mudar a data. */
export function inDays(days: number) {
  const d = new Date();
  d.setDate(d.getDate() + days);
  d.setHours(12, 0, 0, 0);
  return d.getTime();
}

export function isDue(l: Lead) {
  if (l.status === "cliente" || DISCARDED.includes(l.status)) return false;
  if (l.nextActionAt) return l.nextActionAt <= new Date().setHours(23, 59, 59, 999);
  // Contatados antigos, sem data marcada.
  return l.status === "contatado" && !l.notes.includes("[retorno 2]") && Date.now() - l.updatedAt > 2 * DAY;
}

/** O que grava quando o WhatsApp é aberto; `null` = nada muda. */
export function contactPatch(l: Lead) {
  if (l.status === "novo") return { status: "contatado", nextActionDate: inDays(2) };
  if (!isDue(l)) return null;
  const second = l.notes.includes("[retorno]");
  return {
    nextActionDate: second ? null : inDays(3),
    notes: [l.notes, second ? "[retorno 2]" : "[retorno]"].filter(Boolean).join("\n"),
  };
}

/** Retornos vencidos primeiro, depois quem ainda não foi abordado, cada grupo pelo score. */
export function attackOrder(leads: Lead[]) {
  const rank = (l: Lead) => (isDue(l) ? 0 : l.status === "novo" ? 1 : DISCARDED.includes(l.status) ? 3 : 2);
  return [...leads].sort((a, b) => rank(a) - rank(b) || b.score - a.score);
}

/** Alvos do destaque: novos que têm celular. */
export const freshTargets = (leads: Lead[]) => attackOrder(leads).filter((l) => l.status === "novo" && !isDue(l) && isMobile(l.whatsapp));

export function lastTouch(l: Lead) {
  if (l.status === "novo") return "nunca abordado";
  const days = Math.floor((Date.now() - l.updatedAt) / DAY);
  return days <= 0 ? "mexido hoje" : `parado há ${days} ${days === 1 ? "dia" : "dias"}`;
}
