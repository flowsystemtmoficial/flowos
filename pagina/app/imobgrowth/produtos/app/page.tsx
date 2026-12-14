import type { Metadata, Viewport } from "next";
import { ImobApp } from "@/components/imobgrowth/landing/ImobApp";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";

const title = "App para imobiliária com sua marca · ImobGrowth App";
const description =
  "App white-label com o nome, o logo e as cores da sua imobiliária: cadastre imóveis pelo celular, acompanhe leads e compartilhe seu site.";

export const metadata: Metadata = {
  metadataBase: new URL(IMOB_SITE_URL),
  title,
  description,
  applicationName: "ImobGrowth",
  alternates: { canonical: "/produtos/app" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ImobGrowth", title, description, url: "/produtos/app" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#0B0B14" };

export default function ImobGrowthAppPage() {
  return <ImobApp />;
}
