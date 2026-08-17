import { normalizeWhatsAppPhone, openWhatsApp } from "@/lib/whatsapp";

export { normalizeWhatsAppPhone, openWhatsApp };

export function isValidWhatsApp(whatsapp: string): boolean {
  const digits = whatsapp.replace(/\D/g, "");
  return digits.length >= 10;
}
