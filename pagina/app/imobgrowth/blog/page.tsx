import type { Metadata, Viewport } from "next";
import { ImobBlog } from "@/components/imobgrowth/landing/ImobPages";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";

const title = "Blog · ImobGrowth";
const description =
  "Textos curtos sobre anúncio, site e atendimento para corretores e imobiliárias.";

export const metadata: Metadata = {
  metadataBase: new URL(IMOB_SITE_URL),
  title,
  description,
  applicationName: "ImobGrowth",
  alternates: { canonical: "/blog" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ImobGrowth", title, description, url: "/blog" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#070A14" };

export default function Page() {
  return <ImobBlog />;
}
