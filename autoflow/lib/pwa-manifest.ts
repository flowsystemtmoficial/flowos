export type PwaManifestIcon = {
  src: string;
  sizes: string;
  type: string;
  purpose?: string;
};

export type PwaManifest = {
  name: string;
  short_name: string;
  description: string;
  theme_color: string;
  background_color: string;
  display: "standalone";
  orientation: "portrait";
  scope: string;
  start_url: string;
  icons: PwaManifestIcon[];
};

export type CtPwaPreview = {
  title: string;
  description: string;
  image: string | null;
  themeColor?: string | null;
};

const PLATFORM_NAME = "AutoFlow";
const PLATFORM_DESCRIPTION =
  "Gestão de veículos para casas de leilão — estoque, custos, FIPE e lucro";

/** @deprecated Use PLATFORM_NAME */
const FIGHTFLOW_NAME = PLATFORM_NAME;
/** @deprecated Use PLATFORM_DESCRIPTION */
const FIGHTFLOW_DESCRIPTION = PLATFORM_DESCRIPTION;
const DEFAULT_THEME_COLOR = "#0F0F0F";
const DEFAULT_BACKGROUND_COLOR = "#0F0F0F";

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

export function resolveSlugFromPathname(pathname: string): string | null {
  const match = pathname.match(/^\/t\/([^/]+)/);
  return match?.[1]?.toLowerCase() ?? null;
}

/** Resolve tenant slug from path `/t/:slug/...` (legacy name kept for API routes). */
export function resolveCtDomainFromHost(
  host: string,
  pathname = "/",
): { domain: string; isCustom: boolean } | null {
  void host;
  const slug = resolveSlugFromPathname(pathname);
  if (!slug) return null;
  return { domain: slug, isCustom: false };
}

/** Resolve tenant slug from manifest request (?slug=, pathname, or Referer). */
export function resolveSlugFromRequest(
  url: URL,
  referer: string | null,
): string | null {
  const querySlug = url.searchParams.get("slug")?.toLowerCase().trim();
  if (querySlug) return querySlug;

  const pathnameSlug = resolveSlugFromPathname(url.pathname);
  if (pathnameSlug) return pathnameSlug;

  if (referer) {
    try {
      const refererPath = new URL(referer).pathname;
      const refererSlug = resolveSlugFromPathname(refererPath);
      if (refererSlug) return refererSlug;
    } catch {
      // ignore invalid Referer
    }
  }

  return null;
}

function truncateShortName(name: string, maxLength = 12): string {
  const trimmed = name.trim();
  if (trimmed.length <= maxLength) return trimmed;
  return `${trimmed.slice(0, maxLength - 1).trim()}…`;
}

function toPwaDisplayName(name: string): string {
  return name.trim().toUpperCase();
}

function buildPlatformIcons(origin: string): PwaManifestIcon[] {
  const base = origin.replace(/\/$/, "");
  return [
    {
      src: `${base}/icon-512.png`,
      sizes: "512x512",
      type: "image/png",
      purpose: "any",
    },
    {
      src: `${base}/icon-192.png`,
      sizes: "192x192",
      type: "image/png",
      purpose: "any",
    },
    {
      src: `${base}/apple-touch-icon.png`,
      sizes: "180x180",
      type: "image/png",
      purpose: "any",
    },
    {
      src: `${base}/icon-512.png`,
      sizes: "512x512",
      type: "image/png",
      purpose: "maskable",
    },
    {
      src: `${base}/favicon.svg`,
      sizes: "any",
      type: "image/svg+xml",
    },
  ];
}

export function logoVersionFromStorage(
  logo: string | null | undefined,
): string | null {
  if (!logo?.trim()) return null;
  const trimmed = logo.trim();
  const segment = trimmed.split("/").pop() ?? trimmed;
  return segment.slice(-8) || null;
}

export function buildPwaIconUrl(
  origin: string,
  slug: string,
  size: 180 | 192 | 512 = 512,
  options?: { maskable?: boolean; logoVersion?: string | null },
): string {
  const base = origin.replace(/\/$/, "");
  const params = new URLSearchParams({
    slug,
    size: String(size),
  });
  if (options?.maskable) params.set("maskable", "1");
  if (options?.logoVersion) params.set("v", options.logoVersion);
  return `${base}/api/pwa-icon?${params}`;
}

function buildCtIcons(
  origin: string,
  slug: string | null,
  logoVersion?: string | null,
): PwaManifestIcon[] {
  if (slug) {
    const icon = (size: "180" | "192" | "512", maskable?: boolean) => ({
      src: buildPwaIconUrl(origin, slug, Number(size) as 180 | 192 | 512, {
        maskable,
        logoVersion,
      }),
      sizes: `${size}x${size}`,
      type: "image/png",
      purpose: maskable ? "maskable" : "any",
    });

    return [icon("512"), icon("192"), icon("180"), icon("512", true)];
  }

  return buildPlatformIcons(origin);
}

export function buildPwaManifestHref(
  slug: string,
  logoVersion?: string | null,
): string {
  const params = new URLSearchParams({ slug });
  if (logoVersion) params.set("v", logoVersion);
  return `/api/pwa-manifest?${params}`;
}

export function buildPlatformManifest(origin: string): PwaManifest {
  return {
    name: PLATFORM_NAME,
    short_name: PLATFORM_NAME,
    description: PLATFORM_DESCRIPTION,
    theme_color: DEFAULT_THEME_COLOR,
    background_color: DEFAULT_BACKGROUND_COLOR,
    display: "standalone",
    orientation: "portrait",
    scope: "/",
    start_url: "/",
    icons: buildPlatformIcons(origin),
  };
}

/** @deprecated Use buildPlatformManifest */
export const buildFightFlowManifest = buildPlatformManifest;

export function buildCtManifest(
  origin: string,
  slug: string,
  ct: CtPwaPreview,
  logoVersion?: string | null,
): PwaManifest {
  const rawName = ct.title.trim() || PLATFORM_NAME;
  const name = toPwaDisplayName(rawName);
  const description =
    ct.description.trim() ||
    `${rawName} — gestão de veículos, custos e lucro para casas de leilão.`;

  return {
    name,
    short_name: truncateShortName(name),
    description,
    theme_color: ct.themeColor?.trim() || DEFAULT_THEME_COLOR,
    background_color: DEFAULT_BACKGROUND_COLOR,
    display: "standalone",
    orientation: "portrait",
    scope: "/",
    start_url: "/",
    icons: buildCtIcons(origin, slug, logoVersion),
  };
}

export function resolvePwaIconUrl(
  origin: string,
  slug: string | null | undefined,
  logoVersion?: string | null,
): string {
  if (slug?.trim()) {
    return buildPwaIconUrl(origin, slug.trim(), 180, { logoVersion });
  }
  return `${origin.replace(/\/$/, "")}/apple-touch-icon.png`;
}

export function isCtLogoUsableForPwa(
  slug: string | null | undefined,
): slug is string {
  return Boolean(slug?.trim());
}
