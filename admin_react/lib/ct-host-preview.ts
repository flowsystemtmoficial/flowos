import {
  resolveCtDomainFromHost,
  type CtPwaPreview,
} from "./pwa-manifest.js";

export { resolveCtDomainFromHost, type CtPwaPreview };

export function getConvexSiteBaseUrl(): string | null {
  const site = process.env.CONVEX_SITE_URL || process.env.VITE_CONVEX_SITE_URL;
  if (site) return site.replace(/\/$/, "");

  const cloud =
    process.env.VITE_CONVEX_URL ||
    process.env.CONVEX_URL ||
    process.env.NEXT_PUBLIC_CONVEX_URL;
  if (!cloud) return null;
  return cloud.replace(/\.convex\.cloud\/?$/i, ".convex.site");
}

export function hostLookupVariants(host: string): string[] {
  const hostname = host.split(":")[0].toLowerCase().trim();
  const variants = [hostname];
  if (hostname.startsWith("www.")) {
    variants.push(hostname.slice(4));
  } else if (hostname.split(".").length >= 2) {
    variants.push(`www.${hostname}`);
  }
  return [...new Set(variants)];
}

export async function fetchCtPreview(
  convexSite: string,
  ctQuery: { domain: string; isCustom: boolean },
  host: string,
): Promise<CtPwaPreview | null> {
  if (ctQuery.isCustom) {
    for (const lookupHost of hostLookupVariants(host)) {
      const params = new URLSearchParams({ hostname: lookupHost });
      const preview = await fetchCtPreviewByParams(convexSite, params);
      if (preview) return preview;
    }
    return null;
  }

  const params = new URLSearchParams({
    domain: ctQuery.domain,
    isCustom: "0",
  });
  return fetchCtPreviewByParams(convexSite, params);
}

export async function fetchCtPreviewByParams(
  convexSite: string,
  params: URLSearchParams,
): Promise<CtPwaPreview | null> {
  const res = await fetch(`${convexSite}/api/social-preview?${params}`, {
    headers: { Accept: "application/json" },
  });
  if (!res.ok) return null;

  const data = (await res.json()) as {
    found?: boolean;
    title?: string;
    description?: string;
    image?: string | null;
    themeColor?: string | null;
  };

  if (!data.found || !data.title) return null;

  return {
    title: data.title,
    description: data.description ?? "",
    image: data.image ?? null,
    themeColor: data.themeColor ?? null,
  };
}

export function isHttpImageUrl(value: string | null | undefined): value is string {
  return Boolean(
    value &&
      (value.startsWith("http://") || value.startsWith("https://")),
  );
}

export async function fetchCtBrandFromHost(
  host: string,
): Promise<CtPwaPreview | null> {
  const ctQuery = resolveCtDomainFromHost(host);
  if (!ctQuery) return null;

  const convexSite = getConvexSiteBaseUrl();
  if (!convexSite) return null;

  return fetchCtPreview(convexSite, ctQuery, host);
}
