import { buildWhatsAppHref, normalizeWhatsAppPhone } from "@/lib/whatsapp";

export const FIGHTFLOW_SUPPORT_WHATSAPP =
  (import.meta.env.VITE_FIGHTFLOW_WHATSAPP as string | undefined)?.trim() || undefined;

export const FIGHTFLOW_SUPPORT_MESSAGE = "Olá! Preciso de ajuda com o Fight Flow.";

export function getFightFlowSupportHref(): string | null {
  if (!FIGHTFLOW_SUPPORT_WHATSAPP) return null;
  const normalized = normalizeWhatsAppPhone(FIGHTFLOW_SUPPORT_WHATSAPP);
  if (normalized.length < 12) return null;
  return buildWhatsAppHref(normalized, FIGHTFLOW_SUPPORT_MESSAGE);
}
