/** Configuração da landing comercial do ImobGrowth (imobgrowth.fgaos.com.br). */

export const IMOB_SITE_URL = "https://imobgrowth.fgaos.com.br";

/** App Flutter do corretor: hash routing servido em /app (ver scripts/ci/unified-vercel.mjs). */
export const IMOB_APP_URL = `${IMOB_SITE_URL}/app#/login`;

/** WhatsApp comercial, só dígitos com DDI (ex.: 5588999999999). Defina NEXT_PUBLIC_IMOB_WHATSAPP na Vercel. */
export const IMOB_WHATSAPP = (process.env.NEXT_PUBLIC_IMOB_WHATSAPP || "5500000000000").replace(/\D/g, "");

export function whatsappLink(message = "Olá! Quero conhecer o ImobGrowth para minha imobiliária.") {
  return `https://wa.me/${IMOB_WHATSAPP}?text=${encodeURIComponent(message)}`;
}
