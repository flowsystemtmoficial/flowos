// Qualidade do anúncio e contatos: usados no Início e na tela de Imóveis.
import { priceText, type Property } from "@/lib/imob-app/types";

/** O que um anúncio completo precisa; os pesos somam 100. */
export const CHECKS: { weight: number; todo: string; ok: (p: Property) => boolean }[] = [
  { weight: 35, todo: "5 fotos ou mais", ok: (p) => (p.photoUrls?.length ?? 0) >= 5 },
  { weight: 25, todo: "preço", ok: (p) => Number(p.price) > 0 },
  { weight: 20, todo: "descrição completa", ok: (p) => (p.description?.trim().length ?? 0) >= 150 },
  { weight: 10, todo: "bairro", ok: (p) => !!p.neighborhood },
  { weight: 10, todo: "área", ok: (p) => Number(p.areaM2) > 0 },
];

export const score = (p: Property) => CHECKS.reduce((sum, c) => sum + (c.ok(p) ? c.weight : 0), 0);
export const missing = (p: Property) => CHECKS.filter((c) => !c.ok(p)).map((c) => c.todo).join(", ");
export const scoreColor = (value: number) => (value < 50 ? "#EF4444" : value < 80 ? "#F59E0B" : "#34A853");
export const contacts = (p: Property) => (p.leads30d ?? 0) + (p.whatsapp30d ?? 0);
/** Só anúncio no ar (ou reservado) conta como "a completar". */
export const isActive = (p: Property) => p.status === "available" || p.status === "reserved";

/** Mensagem de WhatsApp pronta, sem número: o corretor escolhe para quem vai. */
export const shareUrl = (p: Property, url: string) =>
  `https://wa.me/?text=${encodeURIComponent(`${p.title}${p.neighborhood ? ` · ${p.neighborhood}` : ""}\n${priceText(p)}\n${url}`)}`;
