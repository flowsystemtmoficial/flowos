import type { Metadata, Viewport } from "next";
import { ImobProducts } from "@/components/imobgrowth/landing/ImobProducts";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";

const title = "Produtos · ImobGrowth";
const description =
  "ImobGrowth Gestão, Sites e App: gestão de imóveis e leads, site com a sua marca e app para cadastrar e atender. Domínio próprio e app com a sua marca são adicionais.";

export const metadata: Metadata = {
  metadataBase: new URL(IMOB_SITE_URL),
  title,
  description,
  applicationName: "ImobGrowth",
  alternates: { canonical: "/produtos" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ImobGrowth", title, description, url: "/produtos" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#0B0B14" };

export default function ImobGrowthProductsPage() {
  return <ImobProducts />;
}
