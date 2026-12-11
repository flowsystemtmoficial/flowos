import {
  isCtLogoUsableForPwa,
  resolvePwaIconUrl,
} from "../../lib/pwa-manifest";

const DEFAULT_TITLE = "AutoFlow";
const DEFAULT_DESCRIPTION =
  "Gestão de veículos para casas de leilão — estoque, custos, FIPE e lucro";
const DEFAULT_THEME_COLOR = "#0F0F0F";
const DEFAULT_FAVICON = "/favicon.svg";
const DEFAULT_APPLE_TOUCH_ICON = "/apple-touch-icon.png";

const OG_KEYS = [
  "og:title",
  "og:description",
  "og:site_name",
  "og:type",
  "og:url",
  "og:image",
] as const;

const TWITTER_KEYS = ["twitter:card", "twitter:title", "twitter:description", "twitter:image"] as const;

function upsertMeta(
  attr: "name" | "property",
  key: string,
  content: string,
): void {
  const selector =
    attr === "name" ? `meta[name="${key}"]` : `meta[property="${key}"]`;
  let el = document.querySelector(selector);
  if (!el) {
    el = document.createElement("meta");
    el.setAttribute(attr, key);
    document.head.appendChild(el);
  }
  el.setAttribute("content", content);
}

function removeMeta(attr: "name" | "property", key: string): void {
  const selector =
    attr === "name" ? `meta[name="${key}"]` : `meta[property="${key}"]`;
  document.querySelector(selector)?.remove();
}

function upsertLink(rel: string, href: string, type?: string): void {
  const selector = type
    ? `link[rel="${rel}"][type="${type}"]`
    : `link[rel="${rel}"]:not([type])`;
  let el = document.querySelector(selector) as HTMLLinkElement | null;
  if (!el) {
    el = document.createElement("link");
    el.rel = rel;
    if (type) el.type = type;
    document.head.appendChild(el);
  }
  el.href = href;
}

function resetLink(rel: string, href: string, type?: string): void {
  upsertLink(rel, href, type);
}

const DEFAULT_MANIFEST_HREF = "/api/pwa-manifest";

export function upsertManifestHref(href: string): void {
  upsertLink("manifest", href);
}

export function resetManifestHref(): void {
  upsertManifestHref(DEFAULT_MANIFEST_HREF);
}

export type CtPageMetaInput = {
  name: string;
  description?: string | null;
  logoUrl?: string | null;
  slug?: string | null;
  logoVersion?: string | null;
  primaryColor?: string | null;
};

export function applyCtPageMeta(ct: CtPageMetaInput): void {
  const rawName = (ct.name ?? "").trim() || DEFAULT_TITLE;
  const displayTitle = rawName.toUpperCase();
  const description =
    ct.description?.trim() ||
    `${rawName} — gestão de veículos, custos e lucro para casas de leilão.`;
  const themeColor = ct.primaryColor?.trim() || DEFAULT_THEME_COLOR;
  const origin = window.location.origin;
  const pwaIconUrl = resolvePwaIconUrl(origin, ct.slug, ct.logoVersion);

  document.title = displayTitle;
  upsertMeta("name", "description", description);
  upsertMeta("name", "theme-color", themeColor);
  upsertMeta("name", "apple-mobile-web-app-title", displayTitle);

  upsertMeta("property", "og:title", displayTitle);
  upsertMeta("property", "og:description", description);
  upsertMeta("property", "og:site_name", displayTitle);
  upsertMeta("property", "og:type", "website");
  upsertMeta("property", "og:url", window.location.href);

  const image =
    ct.logoUrl && (ct.logoUrl.startsWith("http://") || ct.logoUrl.startsWith("https://"))
      ? ct.logoUrl
      : null;

  if (image) {
    upsertMeta("property", "og:image", image);
    upsertMeta("name", "twitter:image", image);
  } else {
    removeMeta("property", "og:image");
    removeMeta("name", "twitter:image");
  }

  upsertMeta("name", "twitter:card", image ? "summary_large_image" : "summary");
  upsertMeta("name", "twitter:title", displayTitle);
  upsertMeta("name", "twitter:description", description);

  if (isCtLogoUsableForPwa(ct.slug)) {
    upsertLink("icon", pwaIconUrl);
    upsertLink("apple-touch-icon", pwaIconUrl);
  } else {
    resetLink("icon", DEFAULT_FAVICON, "image/svg+xml");
    resetLink("apple-touch-icon", DEFAULT_APPLE_TOUCH_ICON);
  }
}

export function resetPageMeta(): void {
  document.title = DEFAULT_TITLE;
  upsertMeta("name", "description", DEFAULT_DESCRIPTION);
  upsertMeta("name", "theme-color", DEFAULT_THEME_COLOR);
  removeMeta("name", "apple-mobile-web-app-title");

  resetLink("icon", DEFAULT_FAVICON, "image/svg+xml");
  resetLink("apple-touch-icon", DEFAULT_APPLE_TOUCH_ICON);

  for (const key of OG_KEYS) {
    removeMeta("property", key);
  }
  for (const key of TWITTER_KEYS) {
    removeMeta("name", key);
  }

  resetManifestHref();
}
