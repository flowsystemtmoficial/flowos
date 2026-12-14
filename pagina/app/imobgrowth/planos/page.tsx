import type { Metadata, Viewport } from "next";
import { ImobPlans } from "@/components/imobgrowth/landing/ImobPlans";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";
import { usableCatalog } from "@/components/imobgrowth/landing/plans";
import { fetchImobPlans } from "@/lib/imobgrowth";

const title = "Planos e preços · ImobGrowth";
const description =
  "Compare os planos ImobGrowth: site com catálogo, cadastro de imóveis, funil de leads, domínio próprio e app com a marca da sua imobiliária.";

export const metadata: Metadata = {
  metadataBase: new URL(IMOB_SITE_URL),
  title,
  description,
  applicationName: "ImobGrowth",
  alternates: { canonical: "/planos" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ImobGrowth", title, description, url: "/planos" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#0B0B14" };

/** Planos vêm do Triforce; a página é regenerada a cada 60s. */
export const revalidate = 60;

export default async function ImobGrowthPlansPage() {
  const catalog = usableCatalog(await fetchImobPlans());
  return <ImobPlans catalog={catalog} />;
}
