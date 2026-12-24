import type { Metadata, Viewport } from "next";
import { ImobLanding } from "@/components/imobgrowth/landing/ImobLanding";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";
import { usableCatalog } from "@/components/imobgrowth/landing/plans";
import { fetchImobPlans } from "@/lib/imobgrowth";

const title = "ImobGrowth · Site, catálogo e leads para imobiliárias";
const description =
  "Cadastre seus imóveis, ganhe um site com a sua marca e receba leads direto no WhatsApp. A infraestrutura digital para corretores e imobiliárias.";

export const metadata: Metadata = {
  metadataBase: new URL(IMOB_SITE_URL),
  title,
  description,
  applicationName: "ImobGrowth",
  alternates: { canonical: "/" },
  openGraph: { type: "website", locale: "pt_BR", siteName: "ImobGrowth", title, description, url: "/" },
  twitter: { card: "summary_large_image", title, description },
};

export const viewport: Viewport = { themeColor: "#070A14" };

/**
 * O app Flutter do corretor usa hash routing e mora em /app. Este script roda antes da pintura e
 * leva para lá os links antigos (imobgrowth.fgaos.com.br/#/login) e o PWA já instalado (start_url "/").
 */
const appRedirect = `(function(){try{var h=location.hash;var pwa=window.matchMedia&&window.matchMedia('(display-mode: standalone)').matches;if((h&&h.indexOf('#/')===0)||pwa){location.replace('/app'+(h&&h.indexOf('#/')===0?h:'#/login'));}}catch(e){}})();`;

/** O preço "a partir de" vem do catálogo do Triforce. */
export const revalidate = 60;

export default async function ImobGrowthLandingPage() {
  const catalog = usableCatalog(await fetchImobPlans());
  const fromPrice = catalog ? Math.min(...catalog.plans.map((p) => p.monthlyPrice)) : undefined;
  return (
    <>
      <script dangerouslySetInnerHTML={{ __html: appRedirect }} />
      <ImobLanding fromPrice={fromPrice} />
    </>
  );
}
