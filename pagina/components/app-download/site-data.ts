export const TITLE = "JOHNTOP TEAM — Baixe o App";
export const DESCRIPTION =
  "Baixe o app oficial do JOHNTOP TEAM. Aulas, treinos, graduações e a gestão do seu CT de artes marciais na palma da mão.";

export const APP_NAME = "JOHNTOP TEAM";
export const APP_TAGLINE = "Centro de Treinamento de Artes Marciais";
export const FEATURED_APP_SLUG = "ctjhowntopteam";
/** Fonte única: VPS (upload HTTPS atualiza aqui). Fallback local só em dev. */
export const MANIFEST_URL =
  process.env.NEXT_PUBLIC_APK_MANIFEST_URL ||
  "https://api.fgaos.com.br/downloads/manifest.json";

/** Cores da organização — paleta só dourado/amarelo (sem azul) */
export const brand = {
  orgSlug: "ctjhowntopteam",
  primaryColor: "D4AF37",
  accentColor: "F5D76E",
  highlightColor: "FFE9A8",
} as const;

export const images = {
  logo: "/images/app-download/johntop-logo.png",
} as const;

export type DownloadApp = {
  id: string;
  slug: string;
  name: string;
  file: string;
  versionName: string | null;
  buildNumber: string | null;
  abi: string | null;
  sizeBytes: number;
  featured: boolean;
  logo?: string | null;
  updatedAt: string;
};

export type DownloadsManifest = {
  updatedAt: string;
  apps: DownloadApp[];
};
