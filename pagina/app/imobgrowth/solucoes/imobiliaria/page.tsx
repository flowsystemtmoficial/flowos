import type { Metadata, Viewport } from "next";
import { ImobSolution } from "@/components/imobgrowth/landing/ImobPages";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";

const title = "Para imobiliárias · ImobGrowth";
const description =
  "Equipe no mesmo funil, roleta de leads, propostas e comissões num sistema para imobiliária.";

export const metadata: Metadata = {
  metadataBase: new URL(IMOB_SITE_URL),
  title,
  description,
  applicationName: "ImobGrowth",
  alternates: { canonical: "/solucoes/imobiliaria" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ImobGrowth", title, description, url: "/solucoes/imobiliaria" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#070A14" };

export default function Page() {
  return <ImobSolution profile="imobiliaria" />;
}
