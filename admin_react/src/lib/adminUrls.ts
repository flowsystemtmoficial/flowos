function getMainAppOrigin(): string {
  const protocol = window.location.protocol;
  const hostname = window.location.hostname;
  const port = window.location.port;

  if (hostname === "localhost" || hostname.endsWith(".localhost")) {
    const portSuffix = port ? `:${port}` : "";
    return `${protocol}//localhost${portSuffix}`;
  }

  if (hostname.startsWith("admin.")) {
    return `${protocol}//www.${hostname.slice("admin.".length)}${port ? `:${port}` : ""}`;
  }

  return window.location.origin;
}

export function buildFirstAccessInviteUrl(token: string, email: string): string {
  const base = getMainAppOrigin();
  const params = new URLSearchParams({ token, email });
  return `${base}/primeiro-acesso?${params.toString()}`;
}

export function buildCtSubdomainUrl(subdomain: string, path = ""): string {
  const protocol = window.location.protocol;
  const hostname = window.location.hostname;
  const port = window.location.port;

  const domain =
    hostname === "localhost" || hostname.endsWith(".localhost")
      ? `localhost${port ? `:${port}` : ""}`
      : hostname.replace("admin.", "");

  return `${protocol}//${subdomain}.${domain}${path}`;
}
