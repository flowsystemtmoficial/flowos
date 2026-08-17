import { isCtLogoUsableForPwa, resolvePwaIconUrl } from "../../lib/pwa-manifest";

const DEFAULT_TITLE = "FitFlow";
const DEFAULT_DESCRIPTION = "Gestão inteligente para sua academia de artes marciais";
const DEFAULT_THEME_COLOR = "#000000";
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

const TWITTER_KEYS = [
  "twitter:card",
  "twitter:title",
  "twitter:description",
  "twitter:image",
] as const;

function upsertMeta(attr: "name" | "property", key: string, content: string): void {
  const selector = attr === "name" ? `meta[name="${key}"]` : `meta[property="${key}"]`;
  let el = document.querySelector(selector);
  if (!el) {
    el = document.createElement("meta");
    el.setAttribute(attr, key);
    document.head.appendChild(el);
  }
  el.setAttribute("content", content);
}

function removeMeta(attr: "name" | "property", key: string): void {
  const selector = attr === "name" ? `meta[name="${key}"]` : `meta[property="${key}"]`;
  document.querySelector(selector)?.remove();
}

function upsertLink(rel: string, href: string, type?: string): void {
  const selector = type ? `link[rel="${rel}"][type="${type}"]` : `link[rel="${rel}"]:not([type])`;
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

export type CtPageMetaInput = {
  name: string;
  description?: string | null;
  logoUrl?: string | null;
  primaryColor?: string | null;
};

function isHttpLogoUrl(logoUrl: string | null | undefined): logoUrl is string {
  return Boolean(logoUrl && (logoUrl.startsWith("http://") || logoUrl.startsWith("https://")));
}

function isSvgLogoUrl(logoUrl: string): boolean {
  const normalized = logoUrl.split("?")[0]?.toLowerCase() ?? "";
  return normalized.endsWith(".svg");
}

export function applyCtPageMeta(unidade: CtPageMetaInput): void {
  const title = (unidade.name ?? "").trim() || DEFAULT_TITLE;
  const description =
    unidade.description?.trim() || `Conheça ${title} — artes marciais, turmas e matrículas.`;
  const themeColor = unidade.primaryColor?.trim() || DEFAULT_THEME_COLOR;
  const origin = window.location.origin;
  const pwaIconUrl = resolvePwaIconUrl(origin, unidade.logoUrl);

  document.title = title;
  upsertMeta("name", "description", description);
  upsertMeta("name", "theme-color", themeColor);
  upsertMeta("name", "apple-mobile-web-app-title", title.toUpperCase());

  upsertMeta("property", "og:title", title);
  upsertMeta("property", "og:description", description);
  upsertMeta("property", "og:site_name", title);
  upsertMeta("property", "og:type", "website");
  upsertMeta("property", "og:url", window.location.href);

  const image =
    unidade.logoUrl &&
    (unidade.logoUrl.startsWith("http://") || unidade.logoUrl.startsWith("https://"))
      ? unidade.logoUrl
      : null;

  if (image) {
    upsertMeta("property", "og:image", image);
    upsertMeta("name", "twitter:image", image);
  } else {
    removeMeta("property", "og:image");
    removeMeta("name", "twitter:image");
  }

  upsertMeta("name", "twitter:card", image ? "summary_large_image" : "summary");
  upsertMeta("name", "twitter:title", title);
  upsertMeta("name", "twitter:description", description);

  if (isHttpLogoUrl(unidade.logoUrl)) {
    upsertLink(
      "icon",
      unidade.logoUrl,
      isSvgLogoUrl(unidade.logoUrl) ? "image/svg+xml" : undefined,
    );
    if (isCtLogoUsableForPwa(unidade.logoUrl)) {
      upsertLink("apple-touch-icon", pwaIconUrl);
    } else {
      resetLink("apple-touch-icon", DEFAULT_APPLE_TOUCH_ICON);
    }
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
}

export type ProductPageMetaInput = {
  name: string;
  description?: string | null;
  priceCents: number;
  imageUrl?: string | null;
  siteName: string;
  primaryColor?: string | null;
};

function formatProductPriceLabel(priceCents: number): string {
  return (priceCents / 100).toLocaleString("pt-BR", {
    style: "currency",
    currency: "BRL",
  });
}

function buildProductMetaDescription(input: ProductPageMetaInput): string {
  const price = formatProductPriceLabel(input.priceCents);
  const desc = input.description?.trim();
  if (desc) {
    const truncated = desc.length > 160 ? `${desc.slice(0, 157)}...` : desc;
    return `${truncated} · ${price}`;
  }
  return `${price} — ${input.name.trim()}`;
}

export function applyProductPageMeta(input: ProductPageMetaInput): void {
  const title = input.name.trim();
  const description = buildProductMetaDescription(input);
  const siteName = input.siteName.trim() || "Loja";
  const themeColor = input.primaryColor?.trim() || DEFAULT_THEME_COLOR;
  const image =
    input.imageUrl &&
    (input.imageUrl.startsWith("http://") || input.imageUrl.startsWith("https://"))
      ? input.imageUrl
      : null;

  document.title = title;
  upsertMeta("name", "description", description);
  upsertMeta("name", "theme-color", themeColor);

  upsertMeta("property", "og:title", title);
  upsertMeta("property", "og:description", description);
  upsertMeta("property", "og:site_name", siteName);
  upsertMeta("property", "og:type", "product");
  upsertMeta("property", "og:url", window.location.href);

  if (image) {
    upsertMeta("property", "og:image", image);
    upsertMeta("name", "twitter:image", image);
  } else {
    removeMeta("property", "og:image");
    removeMeta("name", "twitter:image");
  }

  upsertMeta("name", "twitter:card", image ? "summary_large_image" : "summary");
  upsertMeta("name", "twitter:title", title);
  upsertMeta("name", "twitter:description", description);
}
