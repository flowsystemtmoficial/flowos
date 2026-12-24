import type { Metadata, Viewport } from "next";
import { ImobComparison } from "@/components/imobgrowth/landing/ImobPages";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";
import { usableCatalog } from "@/components/imobgrowth/landing/plans";
import { fetchImobPlans } from "@/lib/imobgrowth";

const title = "Comparação de sistemas imobiliários · ImobGrowth";
const description = "ImobGrowth, Jetimob, Kenlo, Tecimob e Loft lado a lado: recursos e preços publicados por cada um.";

export const metadata: Metadata = {
  metadataBase: new URL(IMOB_SITE_URL),
  title,
  description,
  applicationName: "ImobGrowth",
  alternates: { canonical: "/comparativo" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ImobGrowth", title, description, url: "/comparativo" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#070A14" };

/** O preço "a partir de" vem do catálogo do Triforce. */
export const revalidate = 60;

export default async function Page() {
  const catalog = usableCatalog(await fetchImobPlans());
  const fromPrice = catalog ? Math.min(...catalog.plans.map((p) => p.monthlyPrice)) : undefined;
  return <ImobComparison fromPrice={fromPrice} />;
}
