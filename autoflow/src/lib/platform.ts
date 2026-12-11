export const PLATFORM_NAME = "AutoFlow";
export const PLATFORM_LOGO_URL = "/logo.svg";
export const PLATFORM_LOGO_MARK_URL = "/favicon.svg";
export const MAIN_DOMAIN = "corretorlink.com.br";
export const LEGACY_MAIN_DOMAIN = "fightflowtm.com.br";
export const AUTH_TOKEN_KEY = "corretor_token";
export const LEGACY_AUTH_TOKEN_KEY = "fightflow_token";

import { tenantPath, buildTenantLoginUrl } from "./urls";

export { buildTenantLoginUrl };

export function migrateAuthToken(): string | null {
  const current = localStorage.getItem(AUTH_TOKEN_KEY);
  if (current) return current;
  const legacy = localStorage.getItem(LEGACY_AUTH_TOKEN_KEY);
  if (legacy) {
    localStorage.setItem(AUTH_TOKEN_KEY, legacy);
    localStorage.removeItem(LEGACY_AUTH_TOKEN_KEY);
    return legacy;
  }
  return null;
}

export function isMainPlatformDomain(hostname: string): boolean {
  return (
    hostname.endsWith(MAIN_DOMAIN) ||
    hostname.endsWith(LEGACY_MAIN_DOMAIN) ||
    hostname === "localhost" ||
    hostname.endsWith(".vercel.app")
  );
}

/** Caminho público do tenant, ex.: `/t/minha-imobiliaria`. */
export function formatSubdomainHost(subdomain: string): string {
  return tenantPath(subdomain);
}
