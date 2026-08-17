export function extractSubdomainAndCustomDomain() {
  const hostname = window.location.hostname;
  const isLocalhost = hostname.endsWith("localhost");
  const isMainDomain = hostname.endsWith("fightflowtm.com.br");
  const isVercel = hostname.endsWith(".vercel.app");

  let subdomain = "";
  let isCustom = false;

  if (isLocalhost) {
    const parts = hostname.split(".");
    if (parts.length > 1) {
      subdomain = parts[0];
    }
  } else if (isMainDomain) {
    const parts = hostname.split(".");
    if (parts.length >= 3) {
      subdomain = parts[0];
    }
  } else if (isVercel) {
    const parts = hostname.split(".");
    if (parts.length > 3) {
      subdomain = parts[0];
    }
  } else {
    subdomain = hostname;
    isCustom = true;
  }

  if (subdomain === "www") {
    subdomain = "";
  }

  return { subdomain, isCustom };
}

export function buildRegistrationUrl(path: string, subdomain?: string | null) {
  if (!subdomain) {
    return `${window.location.origin}${path}`;
  }

  const protocol = window.location.protocol;
  const hostname = window.location.hostname;
  const port = window.location.port;
  const baseDomain =
    hostname === "localhost" ? `localhost:${port}` : hostname.replace("admin.", "");
  return `${protocol}//${subdomain}.${baseDomain}${path}`;
}
