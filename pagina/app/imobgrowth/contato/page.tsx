import type { Metadata, Viewport } from "next";
import { ImobContact } from "@/components/imobgrowth/landing/ImobPages";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";

const title = "Contato · ImobGrowth";
const description = "Fale com o ImobGrowth pelo WhatsApp, peça uma demonstração ou agende um encontro em Itapipoca (CE).";

export const metadata: Metadata = {
  metadataBase: new URL(IMOB_SITE_URL),
  title,
  description,
  applicationName: "ImobGrowth",
  alternates: { canonical: "/contato" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ImobGrowth", title, description, url: "/contato" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#070A14" };

export default function Page() {
  return <ImobContact />;
}
