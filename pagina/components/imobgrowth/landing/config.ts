/** Configuração da landing comercial do ImobGrowth (imobgrowth.fgaos.com.br). */

export const IMOB_SITE_URL = "https://imobgrowth.fgaos.com.br";

/** App Flutter do corretor: hash routing servido em /app (ver scripts/ci/unified-vercel.mjs). */
export const IMOB_APP_URL = `${IMOB_SITE_URL}/app#/login`;
/** APK padrão publicado pelo workflow build-imobgrowth-apk (slug `imobgrowth`). */
export const IMOB_APK_URL = "https://api.fgaos.com.br/downloads/android/imobgrowth/app.apk";

/**
 * WhatsApp comercial, só dígitos com DDI. É o mesmo número do suporte (Triforce › Configurações):
 * se trocar lá, troque aqui. NEXT_PUBLIC_IMOB_WHATSAPP na Vercel tem prioridade.
 */
export const IMOB_WHATSAPP = (process.env.NEXT_PUBLIC_IMOB_WHATSAPP || "5588996625261").replace(/\D/g, "");

/** Link com este href abre o formulário de demonstração (ver `DemoForm`). */
export const DEMO_HREF = "#demonstracao";

/** Sem número configurado, o botão abre o formulário em vez de um link quebrado. */
export function whatsappLink(message = "Olá! Quero conhecer o ImobGrowth para minha imobiliária.") {
  if (!IMOB_WHATSAPP) return DEMO_HREF;
  return `https://wa.me/${IMOB_WHATSAPP}?text=${encodeURIComponent(message)}`;
}

const demoSlug = process.env.NEXT_PUBLIC_IMOB_DEMO_SLUG?.trim();

/** Site público do cliente de demonstração; null esconde o link "Ver site de exemplo". */
export const IMOB_DEMO_SITE_URL = demoSlug ? `https://sites.fgaos.com.br/imoveis/${demoSlug}` : null;
