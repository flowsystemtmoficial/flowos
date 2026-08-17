export type CtDomainInfo = {
  subdomain: string;
  isCustom: boolean;
  hasCtContext: boolean;
};

export function ctDomainFromMobileOverride(subdomain: string, isCustom: boolean): CtDomainInfo {
  const normalized = subdomain.trim();
  return {
    subdomain: normalized,
    isCustom,
    hasCtContext: Boolean(normalized),
  };
}

/**
 * Resolve subdomain or custom domain from the current browser hostname.
 * Mirrors logic used on public registration and Unidade landing pages.
 */
export function extractCtDomainFromHostname(
  hostname: string = typeof window !== "undefined" ? window.location.hostname : "",
): CtDomainInfo {
  const parts = hostname.split(".");
  const isLocalhost = hostname.endsWith("localhost");
  const isMainDomain = hostname.endsWith("fightflowtm.com.br");
  const isVercel = hostname.endsWith(".vercel.app");

  let subdomain = "";
  let isCustom = false;

  if (isLocalhost) {
    if (parts.length > 1) subdomain = parts[0];
  } else if (isMainDomain) {
    if (parts.length >= 3) subdomain = parts[0];
  } else if (isVercel) {
    if (parts.length > 3) subdomain = parts[0];
  } else {
    subdomain = hostname;
    isCustom = true;
  }

  if (subdomain === "www" || subdomain === "app") {
    subdomain = "";
  }

  const hasCtContext = Boolean(subdomain);

  return { subdomain, isCustom, hasCtContext };
}

export function getPublicPortalPath(): string {
  return "/autoatendimento";
}

export function getPublicPortalStorePath(): string {
  return "/autoatendimento?action=loja";
}

export function getPublicPortalTutorialsPath(): string {
  return "/autoatendimento?action=tutoriais";
}

export function getPublicPortalUrl(origin: string = window.location.origin): string {
  return `${origin}${getPublicPortalPath()}`;
}

export function getPublicRegistrationPath(): string {
  return "/autoatendimento?action=matricula";
}

export function getPublicInstructorRegistrationPath(): string {
  return "/autoatendimento?action=instrutor";
}

export function getPublicSponsorSignupPath(): string {
  return "/autoatendimento?action=apoiador";
}

export function getPublicStorePath(): string {
  return "/loja";
}

/** URL pública do Unidade (cadastro / autoatendimento) a partir do subdomínio ou domínio customizado. */
export function getCtPublicOrigin(
  unidade: { subdomain?: string; customDomain?: string },
  fallbackOrigin: string = typeof window !== "undefined" ? window.location.origin : "",
): string {
  if (!unidade.subdomain && !unidade.customDomain) return fallbackOrigin;

  const port =
    typeof window !== "undefined" && window.location.port ? `:${window.location.port}` : "";
  const protocol = typeof window !== "undefined" ? window.location.protocol : "https:";

  if (unidade.customDomain?.trim()) {
    return `${protocol}//${unidade.customDomain.trim()}${port}`;
  }

  const subdomain = unidade.subdomain?.trim();
  if (!subdomain) return fallbackOrigin;

  if (typeof window !== "undefined" && window.location.hostname.endsWith("localhost")) {
    return `${protocol}//${subdomain}.localhost${port}`;
  }

  if (typeof window !== "undefined" && window.location.hostname.endsWith("fightflowtm.com.br")) {
    return `${protocol}//${subdomain}.fightflowtm.com.br`;
  }

  return fallbackOrigin;
}

function stripProtocol(domainOrUrl: string): string {
  return domainOrUrl.trim().replace(/^https?:\/\//, "");
}

/**
 * URL canônica do Unidade para compartilhamento público (sempre https e domínio real),
 * independente do ambiente atual (ex.: dev em localhost).
 */
export function getCtCanonicalPublicOrigin(
  unidade: { subdomain?: string; customDomain?: string },
  fallbackOrigin: string = typeof window !== "undefined" ? window.location.origin : "",
): string {
  const rawCustom = unidade.customDomain?.trim() ?? "";
  if (rawCustom) return `https://${stripProtocol(rawCustom)}`;

  const subdomain = unidade.subdomain?.trim() ?? "";
  if (subdomain) return `https://${subdomain}.fightflowtm.com.br`;

  return fallbackOrigin;
}

export function getCtPublicPortalStoreUrl(unidade: {
  subdomain?: string;
  customDomain?: string;
}): string {
  return `${getCtCanonicalPublicOrigin(unidade)}${getPublicPortalStorePath()}`;
}

export function getCtPublicRegistrationUrl(unidade: {
  subdomain?: string;
  customDomain?: string;
}): string {
  return `${getCtPublicOrigin(unidade)}${getPublicRegistrationPath()}`;
}
