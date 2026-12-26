// Marca do cliente pelo domínio (só no servidor).
import { headers } from "next/headers";
import { fetchImobBrandLogo, IMOB_API_URL } from "@/lib/imobgrowth";

export type Brand = {
  slug: string | null;
  appName: string;
  primary: string;
  secondary: string;
  logoUrl: string;
  loginVideoUrl: string;
  themeMode: "dark" | "light";
};

export const DEFAULT_BRAND: Brand = {
  slug: null, appName: "ImobGrowth", primary: "#0EA5E9", secondary: "#0B0C10", logoUrl: "", loginVideoUrl: "", themeMode: "dark",
};

const httpUrl = (v: unknown) => (/^https?:\/\//i.test(String(v || "")) ? String(v) : "");

const hex = (v: unknown, fallback: string) => {
  const s = String(v || "").replace("#", "");
  return /^[0-9a-fA-F]{6}$/.test(s) ? `#${s}` : fallback;
};

async function getJson<T>(path: string): Promise<T | null> {
  try {
    const res = await fetch(`${IMOB_API_URL}${path}`, { next: { revalidate: 60 }, signal: AbortSignal.timeout(5000) });
    return res.ok ? ((await res.json()) as T) : null;
  } catch {
    return null;
  }
}

type Domain = { host: string; slug: string };

/** Cliente dono do domínio e o caminho do painel nele: `/app` no domínio do site, `/painel` no do app. */
async function tenantForHost(): Promise<{ slug: string | null; base: "/app" | "/painel" }> {
  const h = await headers();
  const host = (h.get("x-forwarded-host") || h.get("host") || "")
    .split(",")[0].trim().split(":")[0].toLowerCase().replace(/^www\./, "");
  const data = await getJson<{ apps?: Domain[]; domains?: Domain[] }>("/api/imobgrowth/public/domains");
  const app = data?.apps?.find((a) => a.host === host);
  if (app) return { slug: app.slug, base: "/painel" };
  const site = data?.domains?.find((d) => d.host === host);
  if (site) return { slug: site.slug, base: "/app" };
  return { slug: process.env.IMOB_DEV_APP_SLUG || null, base: "/painel" };
}

export async function getPanelBase() {
  return (await tenantForHost()).base;
}

/** Logo do app instalado: a do cliente ou, sem cliente, a da tela Posicionamento › Marca. */
export async function getAppLogo(brand: Brand) {
  return brand.slug ? brand.logoUrl : ((await fetchImobBrandLogo()) ?? "");
}

export async function getBrand(): Promise<Brand> {
  const { slug } = await tenantForHost();
  if (!slug) return DEFAULT_BRAND;
  const c = await getJson<Record<string, string>>(`/api/imobgrowth/whitelabel/config?slug=${encodeURIComponent(slug)}`);
  // Mesmo sem a marca (API fora), o domínio continua preso ao cliente dele.
  if (!c) return { ...DEFAULT_BRAND, slug };
  return {
    slug,
    appName: c.app_name || DEFAULT_BRAND.appName,
    primary: hex(c.primary_color, DEFAULT_BRAND.primary),
    secondary: hex(c.secondary_color, DEFAULT_BRAND.secondary),
    logoUrl: httpUrl(c.logo_url),
    loginVideoUrl: httpUrl(c.login_video_url),
    themeMode: c.theme_mode === "light" ? "light" : "dark",
  };
}
