import type { Metadata, Viewport } from "next";
import { ImobPortalsComparison } from "@/components/imobgrowth/landing/ImobPages";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";

const title = "Site próprio ou só portais? · ImobGrowth";
const description =
  "Compare anunciar apenas em portais com ter um site próprio. O envio dos imóveis para os portais chega em breve.";

export const metadata: Metadata = {
  metadataBase: new URL(IMOB_SITE_URL),
  title,
  description,
  applicationName: "ImobGrowth",
  alternates: { canonical: "/comparativo/portais" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ImobGrowth", title, description, url: "/comparativo/portais" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#070A14" };

export default function Page() {
  return <ImobPortalsComparison />;
}
