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

const FIGHTFLOW_NAME = "FightFlow";
const FIGHTFLOW_DESCRIPTION =
  "Gestão inteligente para sua academia de artes marciais";
/** Amostrado de resources/icon-source.png — manter em sync com generate-mobile-assets.mjs */
export const FIGHTFLOW_BRAND_COLOR = "#FF5500";
export const FIGHTFLOW_SPLASH_BACKGROUND = "#050505";
const DEFAULT_THEME_COLOR = FIGHTFLOW_BRAND_COLOR;
const DEFAULT_BACKGROUND_COLOR = FIGHTFLOW_SPLASH_BACKGROUND;

export function resolveCtDomainFromHost(
  host: string,
): { domain: string; isCustom: boolean } | null {
  const hostname = host.split(":")[0].toLowerCase().trim();
  const parts = hostname.split(".");

  const isLocalhost =
    hostname === "localhost" || hostname.endsWith(".localhost");
  const isVercel = hostname.endsWith(".vercel.app");
  const isMainDomain = hostname.endsWith("fightflowtm.com.br");

  if (isLocalhost) {
    if (parts.length > 1 && parts[0] !== "www") {
      return { domain: parts[0], isCustom: false };
    }
    return null;
  }

  if (isVercel) {
    if (parts.length > 3 && parts[0] !== "www" && parts[0] !== "admin" && parts[0] !== "app") {
      return { domain: parts[0], isCustom: false };
    }
    return null;
  }

  if (isMainDomain) {
    if (parts.length < 4) return null;
    const subdomain = parts[0];
    if (
      !subdomain ||
      subdomain === "www" ||
      subdomain === "admin" ||
      subdomain === "app"
    ) {
      return null;
    }
    return { domain: subdomain, isCustom: false };
  }

  if (hostname === "www" || hostname.startsWith("admin.") || hostname.startsWith("app.")) {
    return null;
  }

  return { domain: hostname, isCustom: true };
}

function isHttpUrl(value: string): boolean {
  return value.startsWith("http://") || value.startsWith("https://");
}

function isSvgUrl(value: string): boolean {
  const normalized = value.split("?")[0]?.toLowerCase() ?? "";
  return normalized.endsWith(".svg");
}

function guessImageMimeType(url: string): string {
  const normalized = url.split("?")[0]?.toLowerCase() ?? "";
  if (normalized.endsWith(".png")) return "image/png";
  if (normalized.endsWith(".jpg") || normalized.endsWith(".jpeg")) {
    return "image/jpeg";
  }
  if (normalized.endsWith(".webp")) return "image/webp";
  if (normalized.endsWith(".gif")) return "image/gif";
  return "image/png";
}

function truncateShortName(name: string, maxLength = 12): string {
  const trimmed = name.trim();
  if (trimmed.length <= maxLength) return trimmed;
  return `${trimmed.slice(0, maxLength - 1).trim()}…`;
}

function toPwaDisplayName(name: string): string {
  return name.trim().toUpperCase();
}

function buildFightFlowIcons(origin: string): PwaManifestIcon[] {
  const base = origin.replace(/\/$/, "");
  return [
    {
      src: `${base}/pwa-192.png`,
      sizes: "192x192",
      type: "image/png",
      purpose: "any",
    },
    {
      src: `${base}/pwa-512.png`,
      sizes: "512x512",
      type: "image/png",
      purpose: "any",
    },
    {
      src: `${base}/maskable-512.png`,
      sizes: "512x512",
      type: "image/png",
      purpose: "maskable",
    },
  ];
}

function buildCtIcons(origin: string, logoUrl: string | null): PwaManifestIcon[] {
  if (logoUrl && isHttpUrl(logoUrl) && !isSvgUrl(logoUrl)) {
    const type = guessImageMimeType(logoUrl);
    return [
      {
        src: logoUrl,
        sizes: "512x512",
        type,
        purpose: "any",
      },
      {
        src: logoUrl,
        sizes: "192x192",
        type,
        purpose: "any",
      },
    ];
  }

  return buildFightFlowIcons(origin);
}

export function buildFightFlowManifest(origin: string): PwaManifest {
  return {
    name: FIGHTFLOW_NAME,
    short_name: FIGHTFLOW_NAME,
    description: FIGHTFLOW_DESCRIPTION,
    theme_color: DEFAULT_THEME_COLOR,
    background_color: DEFAULT_BACKGROUND_COLOR,
    display: "standalone",
    orientation: "portrait",
    scope: "/",
    start_url: "/",
    icons: buildFightFlowIcons(origin),
  };
}

export function buildCtManifest(origin: string, ct: CtPwaPreview): PwaManifest {
  const rawName = ct.title.trim() || FIGHTFLOW_NAME;
  const name = toPwaDisplayName(rawName);
  const description =
    ct.description.trim() ||
    `Conheça ${rawName} — artes marciais, turmas e matrículas.`;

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
    icons: buildCtIcons(origin, ct.image),
  };
}

export function resolvePwaIconUrl(
  origin: string,
  logoUrl: string | null | undefined,
): string {
  if (logoUrl && isHttpUrl(logoUrl) && !isSvgUrl(logoUrl)) {
    return logoUrl;
  }
  return `${origin.replace(/\/$/, "")}/pwa-512.png`;
}

export function isCtLogoUsableForPwa(
  logoUrl: string | null | undefined,
): logoUrl is string {
  return Boolean(logoUrl && isHttpUrl(logoUrl) && !isSvgUrl(logoUrl));
}
