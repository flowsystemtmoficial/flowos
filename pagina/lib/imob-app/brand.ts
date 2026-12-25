// Marca do cliente pelo domínio (só no servidor).
import { headers } from "next/headers";
import { IMOB_API_URL } from "@/lib/imobgrowth";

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

async function slugForHost(): Promise<string | null> {
  const h = await headers();
  const host = (h.get("x-forwarded-host") || h.get("host") || "")
    .split(",")[0].trim().split(":")[0].toLowerCase().replace(/^www\./, "");
  const data = await getJson<{ apps?: { host: string; slug: string }[] }>("/api/imobgrowth/public/domains");
  return data?.apps?.find((a) => a.host === host)?.slug ?? (process.env.IMOB_DEV_APP_SLUG || null);
}

export async function getBrand(): Promise<Brand> {
  const slug = await slugForHost();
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
