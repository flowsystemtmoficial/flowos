import type { Metadata, Viewport } from "next";
import { ImobSolution } from "@/components/imobgrowth/landing/ImobPages";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";

const title = "Para corretor autônomo · ImobGrowth";
const description =
  "Catálogo com a sua marca, leads e retornos organizados no celular para o corretor de imóveis autônomo.";

export const metadata: Metadata = {
  metadataBase: new URL(IMOB_SITE_URL),
  title,
  description,
  applicationName: "ImobGrowth",
  alternates: { canonical: "/solucoes/corretor-autonomo" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ImobGrowth", title, description, url: "/solucoes/corretor-autonomo" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#070A14" };

export default function Page() {
  return <ImobSolution profile="autonomo" />;
}
