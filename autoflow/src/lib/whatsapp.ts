export function isValidWhatsApp(whatsapp: string): boolean {
  const digits = whatsapp.replace(/\D/g, "");
  return digits.length >= 10;
}

export function normalizeWhatsAppPhone(whatsapp: string): string {
  const digits = whatsapp.replace(/\D/g, "");
  if (digits.startsWith("55") && digits.length >= 12) return digits;
  if (digits.length >= 10 && digits.length <= 11) return `55${digits}`;
  return digits;
}

export function buildWhatsAppHref(phone: string, message?: string): string {
  const normalized = normalizeWhatsAppPhone(phone);
  if (!normalized || normalized.length < 12) return "";
  const base = `https://wa.me/${normalized}`;
  return message ? `${base}?text=${encodeURIComponent(message)}` : base;
}

export function formatWhatsAppDisplay(phone: string): string {
  const digits = normalizeWhatsAppPhone(phone);
  if (digits.length >= 12 && digits.startsWith("55")) {
    const ddd = digits.slice(2, 4);
    const rest = digits.slice(4);
    if (rest.length === 9) {
      return `+55 (${ddd}) ${rest.slice(0, 5)}-${rest.slice(5)}`;
    }
    if (rest.length === 8) {
      return `+55 (${ddd}) ${rest.slice(0, 4)}-${rest.slice(4)}`;
    }
  }
  return phone.trim() || digits;
}

export function openWhatsApp(whatsapp: string, message?: string): void {
  const url = buildWhatsAppHref(whatsapp, message);
  if (!url) return;
  window.open(url, "_blank", "noopener,noreferrer");
}
