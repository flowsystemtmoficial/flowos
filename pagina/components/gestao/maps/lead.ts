// Regras dos alvos do Google Maps: celular, prioridade e mensagem de abordagem.
import { STRATEGIES } from "@/lib/gestao/funnel";
import { P } from "@/lib/gestao/product";

/** Resultado de `gt_leads:searchPlaces`. */
export type Place = {
  name?: string; phone?: string | null; whatsapp?: string | null; address?: string | null; city?: string | null;
  website?: string | null; instagram?: string | null; googlePlaceId?: string | null; googleRating?: number | null;
  googleRatingCount?: number | null; googleMapsUrl?: string | null; latitude?: number | null; longitude?: number | null;
  niche?: string | null; alreadyImported?: boolean;
};

export const leadKey = (p: Place) => p.googlePlaceId || `${p.name ?? ""}|${p.address ?? ""}`;

export const href = (url: string) => (/^https?:\/\//.test(url) ? url : `https://${url}`);

/** WhatsApp normalizado (55 + DDD + 9 dígitos começando em 9). Fixo não conta. */
export const isMobile = (whatsapp?: string | null) => /^55\d{2}9\d{8}$/.test((whatsapp ?? "").replace(/\D/g, ""));

/** Rede social ou link de WhatsApp no lugar do site conta como "sem site". */
const hasOwnSite = (url?: string | null) => !!url && !/(instagram\.com|facebook\.com|wa\.me|whatsapp\.com|linktr\.ee)/i.test(url);

export type Tier = "quente" | "morno" | "frio";
export const TIER_COLOR: Record<Tier, string> = { quente: "#10B981", morno: "#F59E0B", frio: "#94A3B8" };

export function priority(p: Place) {
  const broker = /corretor/i.test(`${p.niche ?? ""} ${p.name ?? ""}`);
  const agency = /imobili/i.test(p.niche ?? "");
  const signals: [boolean, number, string][] = [
    [isMobile(p.whatsapp), 40, "celular"],
    [!hasOwnSite(p.website), 30, "sem site"],
    // Os dois sinais abaixo são do setor imobiliário e nunca casam com restaurante nem academia.
    [broker, 15, "corretor"],
    [!broker && agency, 8, "imobiliária"],
    [P.id !== "imobgrowth" && (p.googleRatingCount ?? 0) >= 50, 15, "movimentado"],
    [(p.googleRatingCount ?? 0) >= 5, 10, "5+ avaliações"],
    [!!p.instagram, 5, "Instagram"],
  ];
  const hits = signals.filter(([ok]) => ok);
  const score = hits.reduce((sum, [, points]) => sum + points, 0);
  const tier: Tier = score >= 70 ? "quente" : score >= 45 ? "morno" : "frio";
  return { score, tier, reasons: hits.map(([, , label]) => label) };
}

export type Target = Place & ReturnType<typeof priority> & { key: string };

export const DEFAULT_MESSAGE = STRATEGIES.presencial.etapas().find((e) => e.nome === "Abordagem")?.notas ?? "";

export const fillMessage = (template: string, p: Place, product: string) =>
  template.replace(/\[nome\]/gi, p.name ?? "").replace(/\[lotes\/casas\]/gi, product);

/** Meta de abordagens por dia. */
export const DAILY_TARGET = 20;

// Abordados do dia, usado em CRM > Leads.
const APPROACHED_KEY = "ig-maps-abordados";
const day = () => new Date().toLocaleDateString("sv-SE");

export function loadApproached(): string[] {
  try {
    const saved = JSON.parse(localStorage.getItem(APPROACHED_KEY) ?? "null") as { day: string; keys: string[] } | null;
    return saved?.day === day() ? saved.keys : [];
  } catch {
    return [];
  }
}

export const saveApproached = (keys: string[]) => localStorage.setItem(APPROACHED_KEY, JSON.stringify({ day: day(), keys }));
