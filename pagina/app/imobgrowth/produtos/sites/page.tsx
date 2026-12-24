import type { Metadata, Viewport } from "next";
import { ImobSites } from "@/components/imobgrowth/landing/ImobSites";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";

const title = "Site para imobiliária · ImobGrowth Sites";
const description =
  "Site para imobiliária com a sua marca, busca e filtros, página para cada imóvel e leads direto no painel. Domínio próprio como adicional.";

export const metadata: Metadata = {
  metadataBase: new URL(IMOB_SITE_URL),
  title,
  description,
  applicationName: "ImobGrowth",
  alternates: { canonical: "/produtos/sites" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ImobGrowth", title, description, url: "/produtos/sites" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#0B0B14" };

export default function ImobGrowthSitesPage() {
  return <ImobSites />;
}
