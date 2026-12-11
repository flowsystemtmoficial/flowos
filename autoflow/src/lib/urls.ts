export const ADMIN_BASE = "/admin";

export function adminPath(path: string): string {
  if (!path || path === "/") return ADMIN_BASE;
  if (path.startsWith(ADMIN_BASE)) return path;
  return `${ADMIN_BASE}${path.startsWith("/") ? path : `/${path}`}`;
}

export function tenantPath(slug: string, path = ""): string {
  const normalized = slug.toLowerCase().trim();
  const suffix = path
    ? path.startsWith("/")
      ? path
      : `/${path}`
    : "";
  return `/t/${normalized}${suffix}`;
}

export function isAdminRoute(path: string): boolean {
  const base = path.split("?")[0] ?? path;
  return base === ADMIN_BASE || base.startsWith(`${ADMIN_BASE}/`);
}

const LEGACY_ADMIN_PREFIXES = [
  "/crm",
  "/validacao",
  "/mapa",
  "/calendario",
  "/tarefas",
  "/conta",
  "/backup",
] as const;

/** Paths that lived on admin.* subdomain before /admin/* migration. */
export function isLegacyAdminRoute(path: string): boolean {
  const base = path.split("?")[0] ?? path;
  if (isAdminRoute(base)) return false;
  return LEGACY_ADMIN_PREFIXES.some(
    (prefix) => base === prefix || base.startsWith(`${prefix}/`),
  );
}

export function legacyAdminRedirect(path: string): string {
  const queryIndex = path.indexOf("?");
  const pathname = queryIndex >= 0 ? path.slice(0, queryIndex) : path;
  const query = queryIndex >= 0 ? path.slice(queryIndex) : "";
  return `${adminPath(pathname)}${query}`;
}

export function parseTenantRoute(path: string): { slug: string; rest: string } | null {
  const base = path.split("?")[0] ?? path;
  const match = base.match(/^\/t\/([^/]+)(\/.*)?$/);
  if (!match?.[1]) return null;
  return {
    slug: decodeURIComponent(match[1]),
    rest: match[2] ?? "",
  };
}

export function buildTenantLoginUrl(slug: string, queryParams = ""): string {
  const q = queryParams
    ? queryParams.startsWith("?")
      ? queryParams
      : `?${queryParams}`
    : "";
  const path = tenantPath(slug, `/login${q}`);
  if (typeof window !== "undefined") {
    return `${window.location.origin}${path}`;
  }
  return path;
}

export function buildTenantPortalUrl(slug: string, subPath = "/autoatendimento"): string {
  const path = tenantPath(slug, subPath);
  if (typeof window !== "undefined") {
    return `${window.location.origin}${path}`;
  }
  return path;
}

export function buildAdminUrl(path: string): string {
  const full = adminPath(path);
  if (typeof window !== "undefined") {
    return `${window.location.origin}${full}`;
  }
  return full;
}

export function buildFirstAccessInviteUrl(token: string, email: string): string {
  const origin = typeof window !== "undefined" ? window.location.origin : "";
  const params = new URLSearchParams({ token, email });
  return `${origin}/primeiro-acesso?${params.toString()}`;
}

/** @deprecated Use buildTenantLoginUrl */
export function buildCtSubdomainUrl(subdomain: string, path = ""): string {
  if (path === "/login" || path === "login") {
    return buildTenantLoginUrl(subdomain);
  }
  return buildTenantPortalUrl(subdomain, path || "/autoatendimento");
}
