import type { Metadata, Viewport } from "next";
import { IMOB_APK_URL, IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";
import { ImobDownload, type ApkInfo, type ClientApk } from "@/components/imobgrowth/landing/ImobDownload";
import { IMOB_API_URL } from "@/lib/imobgrowth";

const title = "Baixar o app · ImobGrowth";
const description = "Baixe o ImobGrowth para Android ou instale pelo navegador no iPhone e no computador.";

export const metadata: Metadata = {
  metadataBase: new URL(IMOB_SITE_URL),
  title,
  description,
  alternates: { canonical: "/download" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ImobGrowth", title, description, url: "/download" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#070A14" };
export const revalidate = 60;

const PREFIX = "imobgrowth-";

type Release = { slug: string; versionName?: string; apkUrl?: string; sizeBytes?: number; updatedAt?: string };

async function getJson<T>(path: string): Promise<T | null> {
  try {
    const res = await fetch(`${IMOB_API_URL}${path}`, { next: { revalidate: 60 } });
    return res.ok ? ((await res.json()) as T) : null;
  } catch {
    return null;
  }
}

/** Formatado no servidor para o texto ser o mesmo no navegador. */
const apk = (r: Release): ApkInfo => ({
  url: r.apkUrl ?? `${IMOB_API_URL}/downloads/android/${r.slug}/app.apk`,
  version: r.versionName ?? null,
  size: r.sizeBytes ? `${Math.round(r.sizeBytes / 1_048_576)} MB` : null,
  date: r.updatedAt ? new Date(r.updatedAt).toLocaleDateString("pt-BR", { timeZone: "America/Sao_Paulo" }) : null,
});

export default async function ImobDownloadPage() {
  const releases = (await getJson<{ apps?: Release[] }>("/admin/downloads/android/public"))?.apps ?? [];
  const main = releases.find((r) => r.slug === "imobgrowth");

  // Só entra cliente ativo: a API responde 404 para os demais.
  const clients = await Promise.all(
    releases
      .filter((r) => r.slug.startsWith(PREFIX))
      .map(async (r): Promise<ClientApk | null> => {
        const slug = r.slug.slice(PREFIX.length);
        const brand = await getJson<{ app_name?: string; logo_url?: string }>(
          `/api/imobgrowth/whitelabel/config?slug=${encodeURIComponent(slug)}`,
        );
        return brand ? { ...apk(r), slug, name: brand.app_name || slug, logo: brand.logo_url || null } : null;
      }),
  );

  return (
    <ImobDownload
      app={main ? apk(main) : { url: IMOB_APK_URL, version: null, size: null, date: null }}
      clients={clients.filter((c): c is ClientApk => !!c).sort((a, b) => a.name.localeCompare(b.name, "pt-BR"))}
    />
  );
}
