import type { Metadata, Viewport } from "next";
import { ImobAbout } from "@/components/imobgrowth/landing/ImobPages";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";

const title = "Sobre nós · ImobGrowth";
const description = "O ImobGrowth é uma plataforma da FGA Group para corretores e imobiliárias, nascida em Itapipoca (CE).";

export const metadata: Metadata = {
  metadataBase: new URL(IMOB_SITE_URL),
  title,
  description,
  applicationName: "ImobGrowth",
  alternates: { canonical: "/sobre" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ImobGrowth", title, description, url: "/sobre" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#070A14" };

export default function Page() {
  return <ImobAbout />;
}
