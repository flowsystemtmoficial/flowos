import { normalizeWhatsAppPhone } from "@/lib/crm/whatsapp";

export function buildWaMeUrl(phone: string, message?: string): string {
  const normalized = normalizeWhatsAppPhone(phone);
  const base = `https://wa.me/${normalized}`;
  if (!message) return base;
  return `${base}?text=${encodeURIComponent(message)}`;
}
