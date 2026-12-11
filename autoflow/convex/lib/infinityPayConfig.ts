/**
 * InfinityPay — modelo de integração (AutoFlow)
 *
 * A API pública do Checkout Integrado NÃO oferece OAuth, marketplace nem split.
 * Integrações documentadas: Checkout (links) e InfiniteTap.
 *
 * Multi-recebedor no AutoFlow: cada CT cadastra sua InfiniteTag (`handle`).
 * O dinheiro cai 100% na conta InfinityPay daquele handle — sem repasse pela plataforma.
 *
 * Secrets no Convex:
 * - APP_URL — redirect_url após pagamento (frontend)
 * - CONVEX_SITE_URL — base do webhook (*.convex.site)
 * - INFINITYPAY_WEBHOOK_TOKEN — token na querystring do webhook
 *
 * Parcerias/API enterprise: parcerias@cloudwalk.io
 */

import { getAppUrl } from "./platform";

export const INFINITYPAY_LINKS_URL = "https://api.checkout.infinitepay.io/links";
export const INFINITYPAY_PAYMENT_CHECK_URL =
  "https://api.checkout.infinitepay.io/payment_check";

export const INFINITYPAY_SIGNUP_URL =
  "https://buy.infinitepay.io/cadastro/onboarding/checkout-integrado/celular";
export const INFINITYPAY_CHECKOUT_DOCS_URL = "https://www.infinitepay.io/checkout";

/** Preço mínimo em centavos (API exige total > 1 centavo; usamos R$ 1,00). */
export const INFINITYPAY_MIN_PRICE_CENTS = 100;

export function getConvexSiteBaseUrl(): string {
  const site = process.env.CONVEX_SITE_URL ?? process.env.VITE_CONVEX_SITE_URL;
  if (site) return site.replace(/\/$/, "");

  const cloud =
    process.env.CONVEX_URL ??
    process.env.VITE_CONVEX_URL ??
    process.env.NEXT_PUBLIC_CONVEX_URL;
  if (!cloud) {
    throw new Error(
      "CONVEX_SITE_URL não configurada. Defina no painel do Convex ou derive de CONVEX_URL.",
    );
  }
  return cloud.replace(/\.convex\.cloud\/?$/i, ".convex.site");
}

export function requireAppUrl(): string {
  const appUrl = process.env.APP_URL ?? getAppUrl();
  if (!appUrl) {
    throw new Error("APP_URL não está configurada no Convex.");
  }
  return appUrl.replace(/\/$/, "");
}

export function requireWebhookToken(): string {
  const token = process.env.INFINITYPAY_WEBHOOK_TOKEN;
  if (!token) {
    throw new Error("INFINITYPAY_WEBHOOK_TOKEN não está configurado no Convex.");
  }
  return token;
}

export function buildInfinityPayWebhookUrl(): string {
  const convexSite = getConvexSiteBaseUrl();
  const token = requireWebhookToken();
  return `${convexSite}/api/webhooks/infinitypay?token=${encodeURIComponent(token)}`;
}

export function normalizeHandle(handle: string): string {
  return handle.replace(/^\$/, "").toLowerCase().trim();
}

/** Formato esperado pela InfinityPay: +5511999887766 */
export function formatInfinityPayPhoneNumber(phone: string): string | undefined {
  const digits = phone.replace(/\D/g, "");
  if (digits.length < 10) return undefined;
  if (digits.startsWith("55") && digits.length >= 12) return `+${digits}`;
  if (digits.length === 10 || digits.length === 11) return `+55${digits}`;
  return `+${digits}`;
}

export type InfinityPayCustomer = {
  name?: string;
  email?: string;
  phone_number?: string;
};

export function buildInfinityPayCustomer(input: {
  name?: string;
  email?: string;
  phone?: string;
}): InfinityPayCustomer | undefined {
  const name = input.name?.trim();
  const email = input.email?.trim();
  const phone_number = input.phone ? formatInfinityPayPhoneNumber(input.phone) : undefined;

  if (!name && !email && !phone_number) return undefined;

  return {
    ...(name ? { name } : {}),
    ...(email ? { email } : {}),
    ...(phone_number ? { phone_number } : {}),
  };
}
